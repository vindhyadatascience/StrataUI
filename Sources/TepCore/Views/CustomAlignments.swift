// Alignments that an app declares, and the stacks that use them.

import Foundation

/// The guide of an alignment that an app declares: `HorizontalAlignment(MyGuide.self)`.
public protocol AlignmentID {
    /// Where the guide is in a view that has no `alignmentGuide` for it.
    static func defaultValue(in context: ViewDimensions) -> CGFloat
}

/// Hosts only know their own alignments. A stack with another one lines its children up at the leading or top edge,
/// each moved by what its guide is short of the longest. A guide can be anywhere inside of a child.
struct _GuidedStack<Content: View>: View {
    enum Axis {
        case vertical(HorizontalAlignment)
        case horizontal(VerticalAlignment)
        case depth(Alignment)
    }

    struct Child {
        var size: CGSize?
        var horizontal: [String: CGFloat] = [:]
        var vertical: [String: CGFloat] = [:]
    }

    let axis: Axis
    let spacing: Double?
    let content: Content
    @State private var measured: [Subview.ID: Child] = [:]
    @State private var name = UUID().uuidString

    init(axis: Axis, spacing: Double? = nil, content: Content) { (self.axis, self.spacing, self.content) = (axis, spacing, content) }

    private var horizontal: HorizontalAlignment? {
        switch axis {
        case .vertical(let alignment): alignment
        case .horizontal: nil
        case .depth(let alignment): alignment.horizontal
        }
    }

    private var vertical: VerticalAlignment? {
        switch axis {
        case .vertical: nil
        case .horizontal(let alignment): alignment
        case .depth(let alignment): alignment.vertical
        }
    }

    /// How far each child is moved, which is never less than 0.
    private func shifts(of children: [Subview]) -> [Subview.ID: CGSize] {
        var x: [Subview.ID: CGFloat] = [:], y: [Subview.ID: CGFloat] = [:]
        for child in children where !child.isSpacer {
            guard let known = measured[child.id], let size = known.size else { continue }
            let dimensions = ViewDimensions(width: Double(size.width), height: Double(size.height))
            func average(_ values: [String: CGFloat]) -> CGFloat? {
                values.isEmpty ? nil : values.values.reduce(0, +) / CGFloat(values.count)
            }
            if let horizontal { x[child.id] = average(known.horizontal) ?? dimensions[horizontal] }
            if let vertical { y[child.id] = average(known.vertical) ?? dimensions[vertical] }
        }
        let right = x.values.max() ?? 0, bottom = y.values.max() ?? 0
        return Dictionary(uniqueKeysWithValues: Set(x.keys).union(y.keys).map { id in
            (id, CGSize(width: x[id].map { right - $0 } ?? 0, height: y[id].map { bottom - $0 } ?? 0))
        })
    }

    var body: some View {
        let children = Array(_extractSubviewsCollection(from: content))
        let shifts = shifts(of: children)
        let views = ForEach(children) { child in
            if child.isSpacer {
                child
            } else {
                let space = "\(name) \(child.id.hashValue)"
                child
                    .transformEnvironment(\.alignmentTargets) { targets in
                        let id = child.id
                        if let horizontal {
                            targets.horizontal[horizontal] = .init(space: space) { measured[id, default: Child()].horizontal[$0] = $1 }
                        }
                        if let vertical {
                            targets.vertical[vertical] = .init(space: space) { measured[id, default: Child()].vertical[$0] = $1 }
                        }
                    }
                    .coordinateSpace(name: space)
                    .onGeometryChange(for: CGSize.self, of: { $0.size }) { measured[child.id, default: Child()].size = $0 }
                    .padding(EdgeInsets(top: shifts[child.id]?.height ?? 0, leading: shifts[child.id]?.width ?? 0))
            }
        }
        switch axis {
        case .vertical: VStack(alignment: .leading, spacing: spacing.map { CGFloat($0) }) { views }
        case .horizontal: HStack(alignment: .top, spacing: spacing.map { CGFloat($0) }) { views }
        case .depth: ZStack(alignment: .topLeading) { views }
        }
    }
}

extension _GuidedStack {
    /// Shows this in place of the stack that `node` is for.
    func reconciled(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        let identity = node.identity.appending(.slot(0))
        reconciler.replaceChildren(of: node, with: [reconciler.reconcile(
            view: self, existing: node.childrenByIdentity[identity], identity: identity,
            environment: environment, modifiers: modifiers, parent: node
        )])
    }
}

/// The stacks around a view that are aligned by a guide of the app's.
struct _AlignmentTargets {
    struct Target {
        /// The coordinate space of the stack's child that the view is in.
        let space: String
        /// Sets where the guide with this name is in that child; nil removes it.
        let report: @MainActor (String, CGFloat?) -> Void
    }

    var horizontal: [HorizontalAlignment: Target] = [:]
    var vertical: [VerticalAlignment: Target] = [:]
}

private struct _AlignmentTargetsKey: EnvironmentKey { static var defaultValue: _AlignmentTargets { _AlignmentTargets() } }

extension EnvironmentValues {
    var alignmentTargets: _AlignmentTargets {
        get { self[_AlignmentTargetsKey.self] }
        set { self[_AlignmentTargetsKey.self] = newValue }
    }
}

/// Tells the stack where a guide is.
struct _AlignmentReporter<Content: View>: View {
    let content: Content
    let target: _AlignmentTargets.Target
    let isHorizontal: Bool
    let value: (ViewDimensions) -> CGFloat
    @State private var frame: CGRect?
    @State private var name = UUID().uuidString

    init(content: Content, target: _AlignmentTargets.Target, isHorizontal: Bool, value: @escaping (ViewDimensions) -> CGFloat) {
        (self.content, self.target, self.isHorizontal, self.value) = (content, target, isHorizontal, value)
    }

    private var guide: CGFloat? {
        frame.map { (isHorizontal ? $0.minX : $0.minY) + value(ViewDimensions(width: Double($0.width), height: Double($0.height))) }
    }

    var body: some View {
        let space = target.space
        content
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(space)) }) { frame = $0 }
            .onChange(of: guide, initial: true) { target.report(name, guide) }
            .onDisappear { target.report(name, nil) }
    }
}
