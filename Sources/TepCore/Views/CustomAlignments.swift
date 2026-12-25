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

    let axis: Axis
    let spacing: Double?
    let content: Content
    @State private var measured: [Subview.ID: _GuidedChild] = [:]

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
            guard let known = measured[child.id] else { continue }
            if let horizontal { x[child.id] = known.guide(horizontal) }
            if let vertical { y[child.id] = known.guide(vertical) }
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
                _GuideReader(content: child, horizontal: horizontal, vertical: vertical) { $0(&measured[child.id, default: _GuidedChild()]) }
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

/// What is known of a view that is lined up by its guides.
struct _GuidedChild {
    var size: CGSize?
    var horizontal: [String: CGFloat] = [:]
    var vertical: [String: CGFloat] = [:]

    private var dimensions: ViewDimensions? { size.map { ViewDimensions(width: Double($0.width), height: Double($0.height)) } }

    private func average(_ values: [String: CGFloat]) -> CGFloat? {
        values.isEmpty ? nil : values.values.reduce(0, +) / CGFloat(values.count)
    }

    /// Where the guide is: what the views inside say, or else its default. Nil until the view has been laid out.
    func guide(_ alignment: HorizontalAlignment) -> CGFloat? { dimensions.map { average(horizontal) ?? $0[alignment] } }
    func guide(_ alignment: VerticalAlignment) -> CGFloat? { dimensions.map { average(vertical) ?? $0[alignment] } }

    /// How far `other`, at the same top left corner, has to move for its guides to meet these.
    func distance(to other: _GuidedChild, _ alignment: Alignment) -> CGSize {
        guard let x = guide(alignment.horizontal), let y = guide(alignment.vertical),
              let otherX = other.guide(alignment.horizontal), let otherY = other.guide(alignment.vertical) else { return .zero }
        return CGSize(width: x - otherX, height: y - otherY)
    }
}

/// Measures a view and has the guides inside of it tell where they are.
struct _GuideReader<Content: View>: View {
    let content: Content
    let horizontal: HorizontalAlignment?
    let vertical: VerticalAlignment?
    /// Whether the views further out hear of the guides, too. An overlay has none for them.
    let tellsOthers: Bool
    let update: @MainActor ((inout _GuidedChild) -> Void) -> Void
    @State private var space = UUID().uuidString

    init(
        content: Content, horizontal: HorizontalAlignment?, vertical: VerticalAlignment?, tellsOthers: Bool = true,
        update: @escaping @MainActor ((inout _GuidedChild) -> Void) -> Void
    ) {
        (self.content, self.horizontal, self.vertical, self.tellsOthers, self.update) = (content, horizontal, vertical, tellsOthers, update)
    }

    var body: some View {
        let (space, update) = (space, update)
        content
            .transformEnvironment(\.alignmentTargets) { targets in
                if !tellsOthers { targets = _AlignmentTargets() }
                if let horizontal {
                    targets.horizontal[horizontal, default: []].append(.init(space: space) { name, value in update { $0.horizontal[name] = value } })
                }
                if let vertical {
                    targets.vertical[vertical, default: []].append(.init(space: space) { name, value in update { $0.vertical[name] = value } })
                }
            }
            .coordinateSpace(name: space)
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { size in update { $0.size = size } }
    }
}

/// An overlay or a background that is placed by an alignment of the app's. It has no part in the view's size.
struct _GuidedLayer<Base: View, Layer: View>: View {
    let base: Base
    let layer: Layer
    let alignment: Alignment
    let isBehind: Bool
    @State private var baseGuides = _GuidedChild()
    @State private var guides: [Subview.ID: _GuidedChild] = [:]

    init(base: Base, layer: Layer, alignment: Alignment, isBehind: Bool) {
        (self.base, self.layer, self.alignment, self.isBehind) = (base, layer, alignment, isBehind)
    }

    var body: some View {
        let shown = _GuideReader(content: base, horizontal: alignment.horizontal, vertical: alignment.vertical) { $0(&baseGuides) }
        let placed = ForEach(Array(_extractSubviewsCollection(from: layer))) { child in
            let distance = baseGuides.distance(to: guides[child.id] ?? _GuidedChild(), alignment)
            _GuideReader(content: child, horizontal: alignment.horizontal, vertical: alignment.vertical, tellsOthers: false) { $0(&guides[child.id, default: _GuidedChild()]) }
                .offset(x: distance.width, y: distance.height)
        }
        if isBehind {
            ZStack(alignment: .topLeading, sizedBy: "last") {
                ZStack(alignment: .topLeading) { placed }
                shown
            }
        } else {
            ZStack(alignment: .topLeading, sizedBy: "first") {
                shown
                ZStack(alignment: .topLeading) { placed }
            }
        }
    }
}

/// A frame that places its view by an alignment of the app's.
struct _GuidedFrame<Content: View>: View {
    let content: Content
    let frame: FrameConstraints
    @State private var guides = _GuidedChild()
    @State private var outer = _GuidedChild()

    init(content: Content, frame: FrameConstraints) { (self.content, self.frame) = (content, frame) }

    var body: some View {
        let alignment = frame.alignment
        let distance = outer.distance(to: guides, alignment)
        ModifierView(content: ZStack(alignment: .topLeading) {
            _GuideReader(content: content, horizontal: alignment.horizontal, vertical: alignment.vertical) { $0(&guides) }
                .offset(x: distance.width, y: distance.height)
        }) {
            var frame = frame
            frame.alignment = .topLeading
            $0.frame = frame
        }
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { outer.size = $0 }
    }
}

extension View {
    /// Shows this in place of the view that `node` is for.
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

    /// From the outermost to the nearest.
    var horizontal: [HorizontalAlignment: [Target]] = [:]
    var vertical: [VerticalAlignment: [Target]] = [:]
}

private struct _AlignmentTargetsKey: EnvironmentKey { static var defaultValue: _AlignmentTargets { _AlignmentTargets() } }

extension EnvironmentValues {
    var alignmentTargets: _AlignmentTargets {
        get { self[_AlignmentTargetsKey.self] }
        set { self[_AlignmentTargetsKey.self] = newValue }
    }
}

/// Tells the stacks around where a guide is.
struct _AlignmentReporter<Content: View>: View {
    let content: Content
    let targets: [_AlignmentTargets.Target]
    let isHorizontal: Bool
    let value: (ViewDimensions) -> CGFloat
    @State private var frames: [CGRect] = []
    @State private var name = UUID().uuidString

    init(content: Content, targets: [_AlignmentTargets.Target], isHorizontal: Bool, value: @escaping (ViewDimensions) -> CGFloat) {
        (self.content, self.targets, self.isHorizontal, self.value) = (content, targets, isHorizontal, value)
    }

    private var guides: [CGFloat] {
        frames.map { (isHorizontal ? $0.minX : $0.minY) + value(ViewDimensions(width: Double($0.width), height: Double($0.height))) }
    }

    var body: some View {
        let spaces = targets.map(\.space)
        content
            .onGeometryChange(for: [CGRect].self, of: { proxy in spaces.map { proxy.frame(in: .named($0)) } }) { frames = $0 }
            .onChange(of: guides, initial: true) { for (target, guide) in zip(targets, guides) { target.report(name, guide) } }
            .onDisappear { for target in targets { target.report(name, nil) } }
    }
}
