// Views that come and go with a `.transition`: what they look like on the way, and those that have
// been removed but haven't left yet.

import Foundation

/// The animations `.animation(_:)` gave to a transition.
public struct _TransitionTiming: Equatable, Hashable, Sendable {
    var insertion: Animation?
    var removal: Animation?
}

/// How a view differs from itself when it is all the way out.
struct TransitionEffect: Equatable {
    var opacity = 1.0
    var scale = 1.0
    var anchor: UnitPoint?
    var offset = CGSize.zero
    /// In parts of the view's own size.
    var shift = CGSize.zero
    var blur = 0.0

    static let fade = TransitionEffect(opacity: 0)

    /// Reads the names that `AnyTransition` has, such as "move(leading)+opacity".
    init(name: String, isRemoval: Bool, isRightToLeft: Bool = false) {
        for part in Self.split(name, at: "+") {
            let kind = part.prefix { $0 != "(" }
            let values = part.count > kind.count ? Self.split(String(part.dropFirst(kind.count + 1).dropLast()), at: ",") : []
            func number(_ index: Int, _ missing: Double) -> Double {
                values.indices.contains(index) ? Double(values[index]) ?? missing : missing
            }
            let leading: Double = isRightToLeft ? 1 : -1
            switch kind {
            case "identity": break
            case "slide": shift.width = isRemoval ? -leading : leading
            case "move":
                switch values.first {
                case "top": shift.height = -1
                case "bottom": shift.height = 1
                case "trailing": shift.width = -leading
                default: shift.width = leading
                }
            case "offset":
                offset.width += number(0, 0)
                offset.height += number(1, 0)
            case "scale":
                scale *= number(0, 0)
                if values.count == 3 { anchor = UnitPoint(x: number(1, 0.5), y: number(2, 0.5)) }
            case "blurReplace":
                opacity = 0
                scale *= values.first == "upUp" && isRemoval ? 1.15 : 0.85
                blur = 12
            case "asymmetric":
                guard values.count == 2 else { break }
                let own = TransitionEffect(name: values[isRemoval ? 1 : 0], isRemoval: isRemoval, isRightToLeft: isRightToLeft)
                opacity *= own.opacity
                blur = max(blur, own.blur)
                scale *= own.scale
                anchor = own.anchor ?? anchor
                offset = CGSize(width: offset.width + own.offset.width, height: offset.height + own.offset.height)
                shift = CGSize(width: shift.width + own.shift.width, height: shift.height + own.shift.height)
            default: opacity = 0
            }
        }
    }

    init(opacity: Double = 1) { self.opacity = opacity }

    private static func split(_ text: String, at separator: Character) -> [String] {
        var parts = [""]
        var depth = 0
        for character in text {
            if character == "(" { depth += 1 } else if character == ")" { depth -= 1 }
            if character == separator, depth == 0 { parts.append("") } else { parts[parts.count - 1].append(character) }
        }
        return parts
    }

    /// `values` when the view is `amount` of the way out. Springs go beyond 0 and 1.
    func apply(_ amount: Double, to values: inout WidgetProperties.Values) {
        if opacity != 1 { values.opacity = min(max((values.opacity ?? 1) * (1 - amount * (1 - opacity)), 0), 1) }
        if scale != 1 {
            let now = max(1 - amount * (1 - scale), 0.001)
            values.scaleX = (values.scaleX ?? 1) * now
            values.scaleY = (values.scaleY ?? 1) * now
            if let anchor, values.transformAnchor == nil { values.transformAnchor = anchor }
        }
        if blur != 0 { values.blurRadius = (values.blurRadius ?? 0) + max(blur * amount, 0) }
        if offset != .zero {
            values.offsetX = (values.offsetX ?? 0) + offset.width * amount
            values.offsetY = (values.offsetY ?? 0) + offset.height * amount
        }
        if shift != .zero {
            values.shiftX = shift.width * amount
            values.shiftY = shift.height * amount
        }
    }
}

/// A widget on its way in or out.
struct Passage {
    let effect: TransitionEffect
    let animation: Animation
    let start: Double
    /// How far out it was at the start.
    let from: Double
    /// Nil if it comes in.
    var leaving: LeavingView?

    /// How far out it is; nil when it has arrived or left.
    func amount(at time: Double) -> Double? {
        animation.progress(at: time - start).map { from + ((leaving == nil ? 0 : 1) - from) * $0 }
    }
}

/// A view that was removed and is still shown.
@MainActor
final class LeavingView {
    let node: ViewNode
    /// The view it came after, or nil if it was the first.
    let previous: ViewIdentity?
    /// The direction in which it no longer needs room: that of the stack it is in.
    let collapses: String?
    /// How many of its widgets are still to be seen.
    var remaining: Int

    init(node: ViewNode, previous: ViewIdentity?, collapses: String?, remaining: Int) {
        self.node = node
        self.previous = previous
        self.collapses = collapses
        self.remaining = remaining
    }
}

extension ViewNode {
    /// The children that are shown, with those that are leaving in their old places.
    var shownChildren: [ViewNode] {
        if let presentedChildren { return presentedChildren }
        guard !leaving.isEmpty else { return children }
        var shown = children
        for view in leaving {
            let index = view.previous.flatMap { previous in shown.lastIndex { $0.identity == previous } }.map { $0 + 1 } ?? 0
            shown.insert(view.node, at: view.previous == nil ? 0 : min(index, shown.count))
        }
        return shown
    }

    /// The properties with the transition of this widget: its own, or that of the only view in it,
    /// as in `Text().transition(.slide).padding().background(.red)`.
    fileprivate var transitionProperties: WidgetProperties.Values? {
        if let values = lastDescriptor?.properties.values, values.transitionName != nil { return values }
        return children.count == 1 ? children[0].transitionProperties : nil
    }

    fileprivate var isRightToLeft: Bool { environment.layoutDirection == .rightToLeft }
}

extension Reconciler {
    /// Lets a removed view leave with its transition. False if it has none, or none that shows.
    func letLeave(_ child: ViewNode, from parent: ViewNode) -> Bool {
        guard backend.showsTransitionFrames, !transaction.disablesAnimations, keptIdentities == nil else { return false }
        guard let stack = sequence(first: parent, next: \.parent).first(where: { $0.widgetHandle != nil }),
              let kind = stack.lastDescriptor?.kind, [.vStack, .hStack, .zStack].contains(kind) else { return false }
        let widgets = child.collectWidgetNodes()
        let passages: [(ViewNode, TransitionEffect, Animation)?] = widgets.map { widget in
            // Beside one with a transition, the others fade.
            guard let values = widget.transitionProperties, let name = values.transitionName else {
                return transaction.animation.map { (widget, .fade, $0) }
            }
            let effect = TransitionEffect(name: name, isRemoval: true, isRightToLeft: widget.isRightToLeft)
            guard effect != TransitionEffect(), let animation = values.transitionTiming?.removal ?? transaction.animation else { return nil }
            return (widget, effect, animation)
        }
        guard widgets.contains(where: { $0.transitionProperties != nil }), !passages.contains(where: { $0 == nil }) else { return false }
        let index = parent.children.firstIndex { $0 === child } ?? 0
        let view = LeavingView(
            node: child, previous: index > 0 ? parent.children[index - 1].identity : nil,
            collapses: kind == .vStack ? "vertical" : kind == .hStack ? "horizontal" : nil, remaining: widgets.count
        )
        parent.leaving.append(view)
        for case let (widget, effect, animation)? in passages {
            let from = widget.passage?.amount(at: animator.time) ?? 0
            animator.start(Passage(effect: effect, animation: animation, start: animator.time, from: from, leaving: view), of: widget)
            animator.show(widget)
        }
        return true
    }

    func finishLeaving(_ view: LeavingView) {
        guard let parent = view.node.parent, parent.leaving.contains(where: { $0 === view }) else { return }
        parent.leaving.removeAll { $0 === view }
        unmountNode(view.node)
        if parent.widgetHandle != nil { syncNativeChildren(of: parent) } else { propagateChildAttachmentUpward(from: parent) }
    }

    /// A view that is back before it had left starts from where that was.
    func takeOver(from view: LeavingView, of parent: ViewNode) -> Double? {
        let amount = view.node.collectWidgetNodes().first?.passage?.amount(at: animator.time)
        parent.leaving.removeAll { $0 === view }
        unmountNode(view.node)
        return amount
    }

    /// The transition a new widget comes in with.
    func entrance(of node: ViewNode, _ descriptor: WidgetDescriptor) -> Passage? {
        let values = descriptor.properties.values
        guard let name = values.transitionName, !transaction.disablesAnimations else { return nil }
        // With an animation of its own it doesn't need `withAnimation`, but what is there from the start stays still.
        let isAdded = sequence(first: node, next: \.parent).dropFirst().first { $0.widgetHandle != nil }?.hasShownChildren ?? false
        guard let animation = transaction.animation == nil && !isAdded ? nil : values.transitionTiming?.insertion ?? transaction.animation
        else { return nil }
        let effect = TransitionEffect(name: name, isRemoval: false, isRightToLeft: node.isRightToLeft)
        guard effect != TransitionEffect() else { return nil }
        let from = sequence(first: node, next: \.parent).lazy.compactMap(\.entersFrom).first ?? 1
        return Passage(effect: effect, animation: animation, start: animator.time, from: from)
    }
}
