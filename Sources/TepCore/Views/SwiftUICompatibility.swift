import Foundation

// SwiftUI drop-in compatibility layer:
// - ShapeStyle, HierarchicalShapeStyle, Material
// - ViewModifier protocol & View.modifier(_:)
// - Layout protocol & LayoutSubviews
// - @ScaledMetric
// - SubmitLabel, AccessibilityTraits, ContentShapeKinds, TextSelection, RoundedCornerStyle
// - Common View modifiers (.fixedSize, .autocorrectionDisabled, .contentShape, .allowsHitTesting,
//   .labelsHidden, .offset, .onDelete, .textSelection, .accessibilityAddTraits, 0/1/2-arg .onChange,
//   legacy .overlay(_:alignment:), .background(alignment:), .navigationDestination(item:))

// MARK: - ShapeStyle, HierarchicalShapeStyle & Material

public protocol ShapeStyle: Sendable {
    var resolvedColorValue: ColorValue? { get }
}

public struct OpacityShapeStyle<Base: ShapeStyle>: ShapeStyle, Sendable {
    public let base: Base
    public let opacityValue: Double

    nonisolated public init(base: Base, opacity: Double) {
        self.base = base
        self.opacityValue = opacity
    }

    nonisolated public var resolvedColorValue: ColorValue? {
        guard var resolved = base.resolvedColorValue else { return nil }
        resolved.opacity *= opacityValue
        return resolved
    }
}

public extension ShapeStyle {
    nonisolated func opacity(_ opacity: Double) -> OpacityShapeStyle<Self> {
        OpacityShapeStyle(base: self, opacity: opacity)
    }
}

extension Color: ShapeStyle {
    nonisolated public var resolvedColorValue: ColorValue? { value }
}

extension LinearGradient: ShapeStyle {
    nonisolated public var resolvedColorValue: ColorValue? { gradient.stops.first?.color }
}

extension RadialGradient: ShapeStyle {
    nonisolated public var resolvedColorValue: ColorValue? { gradient.stops.first?.color }
}

public struct AnyGradient: ShapeStyle, Equatable, Hashable, Sendable {
    public let color: Color

    nonisolated public init(color: Color) {
        self.color = color
    }

    nonisolated public var resolvedColorValue: ColorValue? { color.value }
}

public struct HierarchicalShapeStyle: ShapeStyle, Equatable, Hashable, Sendable {
    public let level: Int

    public static let primary = HierarchicalShapeStyle(level: 1)
    public static let secondary = HierarchicalShapeStyle(level: 2)
    public static let tertiary = HierarchicalShapeStyle(level: 3)
    public static let quaternary = HierarchicalShapeStyle(level: 4)

    /// What SwiftUI draws: 10 % of the label color on a desktop, 18 % on a phone.
    #if os(Android)
    static let quaternaryOpacity = 0.18
    #else
    static let quaternaryOpacity = 0.10
    #endif

    public var resolvedColorValue: ColorValue? {
        var color = Self.color(ofLevel: level)
        color.level = Int8(min(max(level, 1), 5))
        return color
    }

    /// What it is where no style is set.
    static func color(ofLevel level: Int) -> ColorValue {
        switch level {
        case 1: return .primary
        case 2: return .secondary
        case 3: return .tertiary
        case 5: return ColorValue(semantic: .tertiary, opacity: Self.quaternaryOpacity / 2)
        default: return ColorValue(semantic: .tertiary, opacity: Self.quaternaryOpacity)
        }
    }
}

public struct Material: ShapeStyle, Equatable, Hashable, Sendable {
    public let name: String

    public static let ultraThinMaterial = Material(name: "ultraThinMaterial")
    public static let thinMaterial = Material(name: "thinMaterial")
    public static let regularMaterial = Material(name: "regularMaterial")
    public static let thickMaterial = Material(name: "thickMaterial")
    public static let ultraThickMaterial = Material(name: "ultraThickMaterial")
    public static let bar = Material(name: "bar")

    public var resolvedColorValue: ColorValue? {
        ColorValue(semantic: .material, red: 0.94, green: 0.94, blue: 0.96, opacity: 0.85)
    }
}

public extension ShapeStyle where Self == Color {
    static var accentColor: Color { .accentColor }
    static var clear: Color { .clear }
    static var red: Color { .red }
    static var green: Color { .green }
    static var blue: Color { .blue }
    static var orange: Color { .orange }
    static var yellow: Color { .yellow }
    static var purple: Color { .purple }
    static var teal: Color { .teal }
    static var indigo: Color { .indigo }
    static var mint: Color { .mint }
    static var cyan: Color { .cyan }
    static var pink: Color { .pink }
    static var brown: Color { .brown }
    static var gray: Color { .gray }
    static var white: Color { .white }
    static var black: Color { .black }
}

public struct SelectionShapeStyle: ShapeStyle, Equatable, Hashable, Sendable {
    nonisolated public init() {}
    public var resolvedColorValue: ColorValue? { Color.accentColor.value }
}

public extension ShapeStyle where Self == SelectionShapeStyle {
    static var selection: SelectionShapeStyle { SelectionShapeStyle() }
}

public extension ShapeStyle where Self == Material {
    static var ultraThinMaterial: Material { .ultraThinMaterial }
    static var thinMaterial: Material { .thinMaterial }
    static var regularMaterial: Material { .regularMaterial }
    static var thickMaterial: Material { .thickMaterial }
    static var ultraThickMaterial: Material { .ultraThickMaterial }
    static var bar: Material { .bar }
}

public extension ShapeStyle where Self == HierarchicalShapeStyle {
    static var quaternary: HierarchicalShapeStyle { .quaternary }
}

public struct TintShapeStyle: ShapeStyle, Equatable, Hashable, Sendable {
    nonisolated public init() {}
    public var resolvedColorValue: ColorValue? { .tint }
}

public struct BackgroundStyle: ShapeStyle, Equatable, Hashable, Sendable {
    public let level: Int
    nonisolated public init(level: Int = 1) { self.level = level }
    public var secondary: BackgroundStyle { BackgroundStyle(level: 2) }
    public var tertiary: BackgroundStyle { BackgroundStyle(level: 3) }
    public var resolvedColorValue: ColorValue? {
        switch level {
        case 1: return ColorValue(semantic: .background, red: 0.98, green: 0.98, blue: 0.99)
        case 2: return ColorValue(semantic: .secondaryBackground, red: 0.94, green: 0.94, blue: 0.96)
        default: return ColorValue(semantic: .tertiaryBackground, red: 0.90, green: 0.90, blue: 0.93)
        }
    }
}

public struct SeparatorShapeStyle: ShapeStyle, Equatable, Hashable, Sendable {
    nonisolated public init() {}
    public var resolvedColorValue: ColorValue? {
        ColorValue(semantic: .separator, red: 0.5, green: 0.5, blue: 0.52, opacity: 0.35)
    }
}

public extension ShapeStyle where Self == TintShapeStyle {
    static var tint: TintShapeStyle { TintShapeStyle() }
}

public extension ShapeStyle where Self == BackgroundStyle {
    static var background: BackgroundStyle { BackgroundStyle() }
}

public extension ShapeStyle where Self == SeparatorShapeStyle {
    static var separator: SeparatorShapeStyle { SeparatorShapeStyle() }
}

// MARK: - ViewModifier Protocol & ModifiedContent

@MainActor @preconcurrency
public protocol ViewModifier {
    associatedtype Body: View
    typealias Content = _ViewModifier_Content<Self>

    @ViewBuilder
    func body(content: Self.Content) -> Self.Body
}

public struct _ViewModifier_Content<Modifier: ViewModifier>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) var wrapped: (any View)?
    let reconcileWrapped: @MainActor (ViewNode, Reconciler, EnvironmentValues, ModifierContext) -> ViewNode

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childNode = reconcileWrapped(node, reconciler, environment, modifiers)
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct ModifiedContent<Content: View, Modifier: ViewModifier>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) public let modifier: Modifier

    nonisolated public init(content: Content, modifier: Modifier) {
        self.content = content
        self.modifier = modifier
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if Modifier.Body.self == Never.self, let effect = modifier as? any GeometryEffect {
            effect.show(content, on: node, reconciler, environment, modifiers)
            return
        }
        reconciler.reconcileModifier(
            content: content,
            modifier: modifier,
            node: node,
            environment: environment,
            modifiers: modifiers
        )
    }
}

// MARK: - @ScaledMetric

@propertyWrapper
public struct ScaledMetric<Value: BinaryFloatingPoint>: Sendable where Value: Sendable {
    public var wrappedValue: Value
    public let relativeTo: Font.TextStyle

    nonisolated public init(wrappedValue: Value, relativeTo: Font.TextStyle = .body) {
        self.wrappedValue = wrappedValue
        self.relativeTo = relativeTo
    }
}

// MARK: - RoundedCornerStyle

public enum RoundedCornerStyle: String, Equatable, Hashable, Sendable {
    case circular
    case continuous
}

// MARK: - SubmitLabel, AccessibilityTraits, ContentShapeKinds & TextSelection

public enum SubmitLabel: String, Equatable, Hashable, Sendable {
    case done
    case go
    case send
    case join
    case route
    case search
    case `return`
    case next
    case `continue`
}

public struct AccessibilityTraits: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: UInt64
    nonisolated public init(rawValue: UInt64) { self.rawValue = rawValue }

    public static let isButton = AccessibilityTraits(rawValue: 1 << 0)
    public static let isHeader = AccessibilityTraits(rawValue: 1 << 1)
    public static let isSelected = AccessibilityTraits(rawValue: 1 << 2)
    public static let isLink = AccessibilityTraits(rawValue: 1 << 3)
    public static let isSearchField = AccessibilityTraits(rawValue: 1 << 4)
    public static let isImage = AccessibilityTraits(rawValue: 1 << 5)
    public static let playsSound = AccessibilityTraits(rawValue: 1 << 6)
    public static let isKeyboardKey = AccessibilityTraits(rawValue: 1 << 7)
    public static let isStaticText = AccessibilityTraits(rawValue: 1 << 8)
    public static let isSummaryElement = AccessibilityTraits(rawValue: 1 << 9)
    public static let updatesFrequently = AccessibilityTraits(rawValue: 1 << 10)
    public static let startsMediaSession = AccessibilityTraits(rawValue: 1 << 11)
    public static let allowsDirectInteraction = AccessibilityTraits(rawValue: 1 << 12)
    public static let causesPageTurn = AccessibilityTraits(rawValue: 1 << 13)
    public static let isModal = AccessibilityTraits(rawValue: 1 << 14)
    public static let isToggle = AccessibilityTraits(rawValue: 1 << 15)
    public static let isTabBar = AccessibilityTraits(rawValue: 1 << 16)
}

public enum AccessibilityChildBehavior: String, Equatable, Hashable, Sendable {
    case ignore
    case contain
    case combine
}

public struct ContentShapeKinds: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }

    public static let interaction = ContentShapeKinds(rawValue: 1 << 0)
    public static let dragPreview = ContentShapeKinds(rawValue: 1 << 1)
    public static let contextMenuPreview = ContentShapeKinds(rawValue: 1 << 2)
    public static let hoverEffect = ContentShapeKinds(rawValue: 1 << 3)
    public static let focusEffect = ContentShapeKinds(rawValue: 1 << 4)
    public static let accessibility = ContentShapeKinds(rawValue: 1 << 5)
}

// MARK: - Custom Layout Protocol & LayoutSubviews

public struct ViewSpacing: Equatable, Hashable, Sendable {
    public static let zero = ViewSpacing()
    nonisolated public init() {}

    public func distance(to next: ViewSpacing, along axis: Axis) -> CGFloat {
        _ = (next, axis)
        return 8
    }

    public mutating func formUnion(_ other: ViewSpacing, edges: Edge.Set = .all) {
        _ = (other, edges)
    }
}

public protocol LayoutValueKey {
    associatedtype Value
    static var defaultValue: Self.Value { get }
}

public struct LayoutSubview: @unchecked Sendable {
    public let id: Int
    public var priority: Double = 0
    public var spacing: ViewSpacing = ViewSpacing()
    public var containerValues: ContainerValues = ContainerValues()
    private var values: [ObjectIdentifier: Any] = [:]
    private let measureHandler: ((ProposedViewSize) -> CGSize)?
    private let placeHandler: ((CGPoint, UnitPoint, ProposedViewSize) -> Void)?

    nonisolated public init(id: Int = 0) {
        self.id = id
        self.measureHandler = nil
        self.placeHandler = nil
    }

    nonisolated internal init(
        id: Int,
        priority: Double = 0,
        containerValues: ContainerValues = ContainerValues(),
        layoutValues: [ObjectIdentifier: Any] = [:],
        measure: @escaping (ProposedViewSize) -> CGSize,
        place: @escaping (CGPoint, UnitPoint, ProposedViewSize) -> Void
    ) {
        self.id = id
        self.priority = priority
        self.containerValues = containerValues
        self.values = layoutValues
        self.measureHandler = measure
        self.placeHandler = place
    }

    public subscript<K: LayoutValueKey>(key: K.Type) -> K.Value {
        get { (values[ObjectIdentifier(key)] as? K.Value) ?? K.defaultValue }
        set { values[ObjectIdentifier(key)] = newValue }
    }

    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        if let measureHandler {
            return measureHandler(proposal)
        }
        return proposal.replacingUnspecifiedDimensions(by: CGSize(width: 44, height: 24))
    }

    public func dimensions(in proposal: ProposedViewSize) -> ViewDimensions {
        let size = sizeThatFits(proposal)
        return ViewDimensions(width: Double(size.width), height: Double(size.height))
    }

    public func place(
        at position: CGPoint,
        anchor: UnitPoint = .topLeading,
        proposal: ProposedViewSize
    ) {
        placeHandler?(position, anchor, proposal)
    }
}

public struct ViewDimensions: Equatable, Sendable {
    public let width: CGFloat
    public let height: CGFloat

    nonisolated public init(width: Double, height: Double) {
        self.width = CGFloat(width)
        self.height = CGFloat(height)
    }

    public subscript(guide: HorizontalAlignment) -> CGFloat {
        guide.value(in: self)
    }

    /// Views don\'t tell the guides that they were given.
    public subscript(explicit guide: HorizontalAlignment) -> CGFloat? { nil }

    public subscript(guide: VerticalAlignment) -> CGFloat {
        guide.value(in: self)
    }

    /// Views don\'t tell the guides that they were given.
    public subscript(explicit guide: VerticalAlignment) -> CGFloat? { nil }
}

public struct LayoutSubviews: RandomAccessCollection, Sendable {
    public typealias Element = LayoutSubview
    public typealias Index = Int

    private let items: [LayoutSubview]

    nonisolated public init(_ items: [LayoutSubview] = []) {
        self.items = items
    }

    public var startIndex: Int { items.startIndex }
    public var endIndex: Int { items.endIndex }
    public subscript(index: Int) -> LayoutSubview { items[index] }
}

public protocol Layout {
    typealias Subviews = LayoutSubviews
    associatedtype Cache = Void

    static var layoutProperties: LayoutProperties { get }
    func makeCache(subviews: Self.Subviews) -> Self.Cache
    func updateCache(_ cache: inout Self.Cache, subviews: Self.Subviews)
    func sizeThatFits(proposal: ProposedViewSize, subviews: Self.Subviews, cache: inout Self.Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Self.Subviews, cache: inout Self.Cache)
}

public struct LayoutProperties: Sendable {
    /// The way in which a stack puts its views, if the layout is one.
    public var stackOrientation: Axis?
    public init() {}
}

public extension Layout {
    static var layoutProperties: LayoutProperties { LayoutProperties() }
}

public extension Layout where Cache == Void {
    func makeCache(subviews: Self.Subviews) -> Void { () }
}

public enum _LayoutContainerFastPath: Sendable {
    case hStack(alignment: VerticalAlignment, spacing: Double?)
    case vStack(alignment: HorizontalAlignment, spacing: Double?)
    case zStack(alignment: Alignment)
    case grid(GridLayout)
}

public extension Layout {
    func updateCache(_ cache: inout Self.Cache, subviews: Self.Subviews) {}

    @MainActor
    func callAsFunction<V: View>(@ViewBuilder content: () -> V) -> AnyLayoutContainer<V> {
        var container = AnyLayoutContainer(
            content: content(),
            fastPath: _fastPath(for: self),
            sizeThatFits: { proposal, subviews in
                var cache = self.makeCache(subviews: subviews)
                return self.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
            },
            placeSubviews: { bounds, proposal, subviews in
                var cache = self.makeCache(subviews: subviews)
                self.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
            }
        )
        container.fillsOfferedSpace = self is _PositionLayout
        return container
    }
}

private func _fastPath<L: Layout>(for layout: L) -> _LayoutContainerFastPath? {
    if let h = layout as? HStackLayout {
        return .hStack(alignment: h.alignment, spacing: h.spacing.map(Double.init))
    }
    if let v = layout as? VStackLayout {
        return .vStack(alignment: v.alignment, spacing: v.spacing.map(Double.init))
    }
    if let z = layout as? ZStackLayout {
        return .zStack(alignment: z.alignment)
    }
    if let grid = layout as? GridLayout { return .grid(grid) }
    return nil
}

public struct AnyLayoutContainer<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    internal let fastPath: _LayoutContainerFastPath?
    /// Takes the space offered in both directions, whatever the views inside need.
    internal var fillsOfferedSpace = false
    nonisolated(unsafe) internal let sizeThatFitsClosure: ((ProposedViewSize, LayoutSubviews) -> CGSize)?
    nonisolated(unsafe) internal let placeSubviewsClosure: ((CGRect, ProposedViewSize, LayoutSubviews) -> Void)?

    nonisolated public init(content: Content) {
        self.content = content
        self.fastPath = .hStack(alignment: .center, spacing: 8)
        self.sizeThatFitsClosure = nil
        self.placeSubviewsClosure = nil
    }

    nonisolated internal init(
        content: Content,
        fastPath: _LayoutContainerFastPath?,
        sizeThatFits: @escaping (ProposedViewSize, LayoutSubviews) -> CGSize,
        placeSubviews: @escaping (CGRect, ProposedViewSize, LayoutSubviews) -> Void
    ) {
        self.content = content
        self.fastPath = fastPath
        self.sizeThatFitsClosure = sizeThatFits
        self.placeSubviewsClosure = placeSubviews
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        // Fast path for canonical HStackLayout / VStackLayout / ZStackLayout -> native stack widget.
        if let fastPath {
            switch fastPath {
            case .hStack(let alignment, let spacing) where alignment.isCustom:
                return _GuidedStack(axis: .horizontal(alignment), spacing: spacing, content: content)
                    .reconciled(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            case .vStack(let alignment, let spacing) where alignment.isCustom:
                return _GuidedStack(axis: .vertical(alignment), spacing: spacing, content: content)
                    .reconciled(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            case .zStack(let alignment) where alignment.isCustom:
                return _GuidedStack(axis: .depth(alignment), content: content)
                    .reconciled(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            case .grid(let layout):
                return Grid(
                    alignment: layout.alignment, horizontalSpacing: layout.horizontalSpacing.map(Double.init),
                    verticalSpacing: layout.verticalSpacing.map(Double.init)
                ) { content }._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            default: break
            }
            var props = WidgetProperties()
            let kind: WidgetKind
            switch fastPath {
            case .hStack(let alignment, let spacing):
                kind = .hStack
                props.verticalAlignment = alignment
                props.spacing = spacing ?? 8
            case .vStack(let alignment, let spacing):
                kind = .vStack
                props.horizontalAlignment = alignment
                props.spacing = spacing ?? 8
            case .zStack(let alignment):
                kind = .zStack
                props.alignment = alignment
            case .grid: return
            }
            modifiers.applying(to: &props, environment: environment)
            _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: kind, properties: props))
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: content,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
            return
        }

        // Real 2-pass custom `Layout` execution: extract subviews, measure via backend,
        // run `sizeThatFits` + `placeSubviews`, and position children at computed coordinates.
        // Hosts lay views out natively, so sizes come from them: each child sits in a slot that
        // reports the size it was laid out at (at the width the layout last proposed), and the
        // container reports the width it was given. A report re-runs the layout with real sizes;
        // until the first one, and on hosts that never report, the backend's estimate stands in.
        let state: _LayoutMeasureState
        if let existing = node.stateBackings[_LayoutMeasureState.slot] as? _LayoutMeasureState {
            state = existing
        } else {
            state = _LayoutMeasureState()
            node.stateBackings[_LayoutMeasureState.slot] = state
        }
        node.environment = environment
        let extracted = _SubviewOwner.during(node) { reconciler.tracked(node) { _extractSubviewsCollection(from: content) } }
        var childNodes: [ViewNode] = []
        childNodes.reserveCapacity(extracted.count)
        let ids = extracted.map(\.id)
        state.forget(allBut: Set(ids))
        for (id, subview) in zip(ids, extracted) {
            let childID = node.identity.appending(.explicit(AnyHashableSendable(id)))
            let slotWidth = state.slotWidths[id] ?? nil
            let childNode = reconciler.reconcile(
                view: _LayoutMeasureSlot(content: subview, width: slotWidth) { [weak node, weak state] size in
                    guard let node, let state else { return }
                    let measured = _LayoutMeasureState.Measured(size: size, width: slotWidth)
                    if slotWidth == nil {
                        state.natural[id] = _LayoutMeasureState.Natural(size: size, limit: nil)
                        state.remeasuring.remove(id)
                    }
                    if let previous = state.measured[id], previous.isClose(to: measured) { return }
                    state.measured[id] = measured
                    node.markDirty()
                },
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            childNodes.append(childNode)
            // New text has a new natural size, which a slot held at the old one cannot show.
            let texts = childNode.layoutTexts()
            if let previous = state.texts[id], previous != texts, slotWidth != nil {
                state.remeasuring.insert(id)
            }
            state.texts[id] = texts
        }
        state.resolveNaturalLimits()

        let availW: Double? = {
            if let w = modifiers.widthInFrame, w.isFinite { return w }
            if let mw = modifiers.maxWidthInFrame, mw.isFinite { return mw }
            if let reported = state.containerWidth { return reported }
            return Double(environment.viewportWidth)
        }()
        let availH: Double? = {
            if let h = modifiers.heightInFrame, h.isFinite { return h }
            if let mh = modifiers.maxHeightInFrame, mh.isFinite { return mh }
            return Double(environment.viewportHeight)
        }()
        let proposalW: CGFloat? = availW.map { CGFloat($0) }
        let proposalH: CGFloat? = availH.map { CGFloat($0) }
        let proposal = ProposedViewSize(width: proposalW, height: proposalH)

        var placedOrigins: [Int: (origin: CGPoint, size: CGSize)] = [:]
        var proposedWidths: [Subview.ID: Double?] = [:]
        var layoutProxies: [LayoutSubview] = []
        layoutProxies.reserveCapacity(childNodes.count)

        for (idx, childNode) in childNodes.enumerated() {
            let handles = (childNode.children.first ?? childNode).collectWidgetHandles()
            let subviewValues = extracted[idx].containerValues
            let reported = state.measured[ids[idx]]
            let natural = state.natural[ids[idx]]
            let measure: (ProposedViewSize) -> CGSize = { subProposal in
                if let reported {
                    // Asked for its ideal, a view that stretches is not as wide as the room it
                    // filled: a row would then squeeze what stands beside it.
                    if subProposal.width == nil, let natural, natural.filledItsContainer,
                       let ideal = childNode.stretchedIdealWidth(reconciler.backend) {
                        return CGSize(width: min(CGFloat(ideal), natural.size.width), height: natural.size.height)
                    }
                    return reported.size(for: subProposal, natural: natural)
                }
                guard let first = handles.first else {
                    return subProposal.replacingUnspecifiedDimensions(by: CGSize(width: 44, height: 24))
                }
                let measured = reconciler.backend.measureWidget(first, proposal: subProposal)
                return CGSize(width: measured.width, height: measured.height)
            }
            let proxy = LayoutSubview(
                id: idx,
                containerValues: subviewValues,
                layoutValues: subviewValues.layoutValues,
                measure: measure,
                place: { point, anchor, subProposal in
                    let measuredSize = measure(subProposal)
                    proposedWidths[ids[idx]] = subProposal.width.flatMap { $0.isFinite ? Double($0) : nil }
                    let origin = CGPoint(
                        x: point.x - measuredSize.width * CGFloat(anchor.x),
                        y: point.y - measuredSize.height * CGFloat(anchor.y)
                    )
                    placedOrigins[idx] = (origin, measuredSize)
                }
            )
            layoutProxies.append(proxy)
        }

        let subviewsCollection = LayoutSubviews(layoutProxies)
        // What the layout reads of the app's objects lays out again when it changes.
        let fittedSize = sizeThatFitsClosure.map { fits in reconciler.tracked(node) { fits(proposal, subviewsCollection) } }
            ?? proposal.replacingUnspecifiedDimensions(by: CGSize(width: 100, height: 40))
        let bounds = CGRect(origin: .zero, size: fittedSize)
        if let placeSubviewsClosure { reconciler.tracked(node) { placeSubviewsClosure(bounds, proposal, subviewsCollection) } }

        // A slot takes the width its child was proposed, so its next report is at that width. Not
        // before the child has reported its natural size: a slot held at an estimate never would.
        if reconciler.backend.reportsLaidOutSizes {
            for id in proposedWidths.keys where state.natural[id] == nil || state.remeasuring.contains(id) {
                proposedWidths[id] = .some(nil)
            }
        }
        var settles = true
        if proposedWidths.count == childNodes.count, proposedWidths != state.slotWidths {
            state.slotWidths = proposedWidths
            node.markDirty()
            settles = false
        }
        // Until the host has measured it, a layout can only guess: its children would show for a
        // few frames in a heap. It stays in place but unseen until then, once, for a few passes
        // at most.
        if !state.hasShown {
            state.passes += 1
            state.hasShown = !reconciler.backend.reportsLaidOutSizes || childNodes.isEmpty
                || (state.containerWidth != nil && (settles || state.passes > 6))
        }

        // The container takes the width offered, to know it. A layout that needs less is where its stack would put it.
        let room = (state.containerWidth ?? 0) - Double(fittedSize.width)
        let inset = room > 0.5 ? CGFloat((room * node.horizontalPlaceInStack(modifiers.frame)).rounded(.down)) : 0

        // Apply placed offsets directly onto each child's root widget descriptor.
        for (idx, childNode) in childNodes.enumerated() {
            guard let placement = placedOrigins[idx],
                  let leafNode = _firstWidgetNode(in: childNode.children.first ?? childNode),
                  let handle = leafNode.widgetHandle,
                  var desc = leafNode.lastDescriptor else {
                continue
            }
            desc.properties.offsetX = Double(placement.origin.x + inset)
            desc.properties.offsetY = Double(placement.origin.y)
            if desc != leafNode.lastDescriptor {
                leafNode.lastDescriptor = desc
                reconciler.backend.updateWidget(handle, descriptor: desc)
            }
        }

        var containerProps = WidgetProperties()
        containerProps.alignment = .topLeading
        containerProps.gestureKind = "geometry"
        var containerFrame = modifiers.frame ?? FrameConstraints(alignment: .topLeading)
        if containerFrame.width == nil && containerFrame.maxWidth == nil {
            // Fill the offered width, so the host reports it (a width fixed from the estimate
            // would only be reported back).
            containerFrame.maxWidth = .infinity
        }
        if fillsOfferedSpace, containerFrame.height == nil, containerFrame.maxHeight == nil {
            containerFrame.maxHeight = .infinity
        } else if containerFrame.height == nil && fittedSize.height > 0 {
            containerFrame.height = Double(fittedSize.height)
        }
        containerProps.frame = containerFrame
        modifiers.applying(to: &containerProps, environment: environment)
        containerProps.frame = containerFrame
        if !state.hasShown { containerProps.opacity = 0 }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .zStack, properties: containerProps),
            geometryChanged: { [weak node, weak state] size in
                guard let node, let state else { return }
                let width = Double(size.width)
                if let previous = state.containerWidth, abs(previous - width) < 0.5 { return }
                state.containerWidth = width
                node.markDirty()
            }
        )
        reconciler.attachChildren(childNodes, to: node)

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

/// What a custom `Layout`'s host reported: each child's laid-out size (and the width it was laid
/// out at), the container's offered width, and the widths the layout last proposed.
@MainActor
final class _LayoutMeasureState {
    static let slot = 94

    struct Measured {
        var size: CGSize
        var width: Double?

        func isClose(to other: Measured) -> Bool {
            abs(size.width - other.size.width) < 0.5 && abs(size.height - other.size.height) < 0.5 && width == other.width
        }

        /// The reported size, adjusted to a proposal at another width: a view keeps its natural
        /// width when offered more; otherwise it takes the offered width, and the next report
        /// (at that width) corrects the height.
        func size(for proposal: ProposedViewSize, natural: Natural?) -> CGSize {
            guard let offered = proposal.width, offered.isFinite else { return natural?.size ?? size }
            if let width, abs(width - Double(offered)) < 0.5 { return size }
            if let natural, natural.size.width <= offered, !natural.filledItsContainer { return natural.size }
            if width == nil, size.width <= offered { return size }
            return CGSize(width: offered, height: size.height)
        }
    }

    /// The size a child took in a slot of no set width, and the container's width at the time.
    struct Natural {
        var size: CGSize
        var limit: Double?

        /// It had no more room to take, so it may be wider in a wider container.
        var filledItsContainer: Bool { limit.map { Double(size.width) >= $0 - 0.5 } ?? false }
    }

    /// A container and its children report in one batch, in any order: a natural size's limit is
    /// the container width known at the layout that follows.
    func resolveNaturalLimits() {
        guard let containerWidth else { return }
        for (idx, natural) in natural where natural.limit == nil { self.natural[idx]?.limit = containerWidth }
    }

    /// Whether the layout has been shown, which it is from its first pass with measured sizes.
    var hasShown = false
    var passes = 0
    var measured: [Subview.ID: Measured] = [:]
    var natural: [Subview.ID: Natural] = [:]
    /// Children whose text changed, laid out without a width until they report again.
    var remeasuring: Set<Subview.ID> = []
    var texts: [Subview.ID: [String]] = [:]
    var slotWidths: [Subview.ID: Double?] = [:]
    var containerWidth: Double?

    func forget(allBut ids: Set<Subview.ID>) {
        guard texts.keys.contains(where: { !ids.contains($0) }) else { return }
        measured = measured.filter { ids.contains($0.key) }
        natural = natural.filter { ids.contains($0.key) }
        texts = texts.filter { ids.contains($0.key) }
        slotWidths = slotWidths.filter { ids.contains($0.key) }
        remeasuring.formIntersection(ids)
    }
}

private extension ViewNode {
    /// Where a view narrower than its room goes in what is around it: 0 for the leading edge, 1 for the trailing one.
    func horizontalPlaceInStack(_ frame: FrameConstraints?) -> Double {
        func place(_ alignment: HorizontalAlignment) -> Double { alignment == .leading ? 0 : alignment == .trailing ? 1 : 0.5 }
        if let frame, frame.width != nil || frame.maxWidth != nil { return place(frame.alignment.horizontal) }
        var ancestor = parent
        while let node = ancestor, node.lastDescriptor == nil { ancestor = node.parent }
        guard let around = ancestor?.lastDescriptor else { return 0.5 }
        switch around.kind {
        case .vStack: return place(around.properties.horizontalAlignment ?? .center)
        case .zStack, .group: return place((around.properties.alignment ?? around.properties.frame?.alignment ?? .center).horizontal)
        case .list, .form, .section, .hStack: return 0
        default: return 0.5
        }
    }

    /// The width this view would take by itself, when a text field in it stretches to the width
    /// offered. Nil when nothing in it does.
    func stretchedIdealWidth(_ backend: any DesktopBackend) -> Double? {
        let nested = children.compactMap { child in child.widthEstimate(backend) }
        return nested.contains { $0.stretches } ? nested.map(\.width).max() : nil
    }

    /// An estimate of the view's ideal width; nil for one that draws nothing.
    private func widthEstimate(_ backend: any DesktopBackend) -> (width: Double, stretches: Bool)? {
        let nested = children.compactMap { $0.widthEstimate(backend) }
        guard let handle = widgetHandle, let descriptor = lastDescriptor else {
            return nested.isEmpty ? nil : (nested.map(\.width).max() ?? 0, nested.contains { $0.stretches })
        }
        let properties = descriptor.properties
        let padding = Double((properties.padding?.leading ?? 0) + (properties.padding?.trailing ?? 0))
        if let width = properties.frame?.width, width.isFinite { return (width + padding, false) }
        var width: Double
        if nested.isEmpty || descriptor.kind == .button {
            width = backend.measureWidget(handle, proposal: .unspecified).width
        } else if descriptor.kind == .hStack {
            width = nested.reduce((properties.spacing ?? 8) * Double(nested.count - 1)) { $0 + $1.width }
        } else {
            width = nested.map(\.width).max() ?? 0
        }
        width = max(width, properties.frame?.minWidth ?? 0)
        return (width + padding, descriptor.kind == .textField || nested.contains { $0.stretches })
    }

    /// Every text shown in this subtree, in order.
    func layoutTexts() -> [String] {
        var found: [String] = []
        if let properties = lastDescriptor?.properties {
            if let text = properties.text { found.append(text) }
            if let title = properties.title { found.append(title) }
            // A picker is as wide as its choice.
            if let options = properties.options, let selected = properties.selectedIndex, options.indices.contains(selected) {
                found.append(options[selected])
            }
        }
        for child in children { found.append(contentsOf: child.layoutTexts()) }
        return found
    }
}

/// Holds one child of a custom `Layout` at the width it was proposed and reports the size it was
/// laid out at.
struct _LayoutMeasureSlot<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let width: Double?
    let report: @MainActor (CGSize) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "geometry"
        // Report the content's own height, not the height of the container it is laid out in
        // (which the layout sized from the previous report): a view that fills its container
        // would otherwise report back whatever height it was first given.
        props.measuresIdealHeight = true
        props.frame = FrameConstraints(width: width, alignment: .topLeading)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            geometryChanged: report
        )
        var childEnvironment = environment
        if let width, width.isFinite, width > 0 {
            childEnvironment.viewportWidth = CGFloat(width)
        }
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: childEnvironment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

@MainActor
private func _firstWidgetNode(in node: ViewNode) -> ViewNode? {
    if node.widgetHandle != nil { return node }
    for child in node.children {
        if let found = _firstWidgetNode(in: child) { return found }
    }
    return nil
}

struct _PositionLayout: Layout, Sendable {
    let point: CGPoint

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let ideal = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        return proposal.replacingUnspecifiedDimensions(by: ideal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let center = CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y)
        for subview in subviews { subview.place(at: center, anchor: .center, proposal: .unspecified) }
    }
}

public struct HStackLayout: Layout, Sendable {
    public var alignment: VerticalAlignment
    public var spacing: CGFloat?

    nonisolated public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let gap = Double(spacing ?? 8)
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = sizes.reduce(0.0) { $0 + Double($1.width) } + gap * Double(max(0, sizes.count - 1))
        let height = sizes.map { Double($0.height) }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let gap = spacing ?? 8
        var x = bounds.minX
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(width: Double(size.width), height: Double(size.height)))
            x += size.width + gap
        }
    }
}

public struct VStackLayout: Layout, Sendable {
    public var alignment: HorizontalAlignment
    public var spacing: CGFloat?

    nonisolated public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let gap = Double(spacing ?? 8)
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = sizes.map { Double($0.width) }.max() ?? 0
        let height = sizes.reduce(0.0) { $0 + Double($1.height) } + gap * Double(max(0, sizes.count - 1))
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let gap = spacing ?? 8
        var y = bounds.minY
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: ProposedViewSize(width: Double(size.width), height: Double(size.height)))
            y += size.height + gap
        }
    }
}

public struct ZStackLayout: Layout, Sendable {
    public var alignment: Alignment

    nonisolated public init(alignment: Alignment = .center) {
        self.alignment = alignment
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(proposal) }
        let width = sizes.map { Double($0.width) }.max() ?? 0
        let height = sizes.map { Double($0.height) }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading, proposal: proposal)
        }
    }
}

public struct AnyLayout {
    private let fastPath: _LayoutContainerFastPath?
    private let _sizeThatFits: (ProposedViewSize, LayoutSubviews) -> CGSize
    private let _placeSubviews: (CGRect, ProposedViewSize, LayoutSubviews) -> Void

    nonisolated public init<L: Layout>(_ layout: L) {
        self.fastPath = _fastPath(for: layout)
        self._sizeThatFits = { proposal, subviews in
            var cache = layout.makeCache(subviews: subviews)
            return layout.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
        }
        self._placeSubviews = { bounds, proposal, subviews in
            var cache = layout.makeCache(subviews: subviews)
            layout.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
        }
    }

    @MainActor
    public func callAsFunction<V: View>(@ViewBuilder content: () -> V) -> AnyLayoutContainer<V> {
        AnyLayoutContainer(
            content: content(),
            fastPath: fastPath,
            sizeThatFits: _sizeThatFits,
            placeSubviews: _placeSubviews
        )
    }
}

// MARK: - Additional SwiftUI View Modifiers

public struct NavigationDestinationItemModifierView<
    Content: View,
    Item: Hashable,
    Destination: View
>: View {
    let content: Content
    let item: Binding<Item?>
    let destination: @MainActor (Item) -> Destination

    public var body: some View {
        let isPresented = Binding<Bool>(
            get: { item.wrappedValue != nil },
            set: { newVal in
                if !newVal { item.wrappedValue = nil }
            }
        )
        content.navigationDestination(isPresented: isPresented) {
            if let current = item.wrappedValue {
                destination(current)
            }
        }
    }
}

public extension View {
    func modifier<T: ViewModifier>(_ modifier: T) -> ModifiedContent<Self, T> {
        ModifiedContent(content: self, modifier: modifier)
    }

    func foregroundStyle<S: ShapeStyle>(_ style: S) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.foregroundColor = style.resolvedColorValue
            $0.foregroundPaint = style.gradientPaint
        }
    }

    internal func foregroundStyle<S: ShapeStyle>(levels primary: S, _ others: [ColorValue?]) -> ModifierView<Self> {
        ModifierView(content: self) {
            let first = primary.resolvedColorValue ?? .primary
            $0.foregroundColor = first
            // It is one of the styles further out, and those inside are of this one.
            if first.level != 0 { $0.foregroundColor = HierarchicalShapeStyle.primary.resolvedColorValue }
            $0.foregroundPaint = primary.gradientPaint
            $0.foregroundLevels = [first] + others.map { $0 ?? .primary }
        }
    }

    func foregroundStyle<S1: ShapeStyle, S2: ShapeStyle>(_ primary: S1, _ secondary: S2) -> ModifierView<Self> {
        foregroundStyle(levels: primary, [secondary.resolvedColorValue])
    }

    func tint(_ color: Color?) -> EnvironmentModifierView<ModifierView<Self>> {
        let value = color?.value
        return EnvironmentModifierView(content: ModifierView(content: self) { $0.tintColor = value }) { env in
            env.tintColor = value
        }
    }

    func tint<S: ShapeStyle>(_ style: S?) -> EnvironmentModifierView<ModifierView<Self>> {
        let value = style?.resolvedColorValue
        return EnvironmentModifierView(content: ModifierView(content: self) { $0.tintColor = value }) { env in
            env.tintColor = value
        }
    }

    func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> _StyledBackground<Self, Rectangle, S> {
        _StyledBackground(content: self, shape: nil, style: style)
    }

    func background<S: ShapeStyle, T: Shape>(
        _ style: S,
        in shape: T,
        fillStyle: FillStyle = FillStyle()
    ) -> _StyledBackground<Self, T, S> {
        _StyledBackground(content: self, shape: shape, style: style, fillStyle: fillStyle)
    }

    @_disfavoredOverload
    func background<V: View>(
        _ background: V,
        alignment: Alignment = .center
    ) -> BackgroundModifierView<Self, V> {
        BackgroundModifierView(content: self, alignment: alignment, backgroundContent: background)
    }

    @_disfavoredOverload
    func overlay<Overlay: View>(
        _ overlay: Overlay,
        alignment: Alignment = .center
    ) -> OverlayModifierView<Self, Overlay> {
        OverlayModifierView(content: self, alignment: alignment, overlayContent: overlay)
    }

    func fixedSize() -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.fixedSizeHorizontal = true
            $0.fixedSizeVertical = true
        }
    }

    func fixedSize(horizontal: Bool, vertical: Bool) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.fixedSizeHorizontal = horizontal
            $0.fixedSizeVertical = vertical
        }
    }

    /// For the text fields inside. Desktop platforms do not correct what is typed.
    nonisolated func autocorrectionDisabled(_ disable: Bool = true) -> ModifierView<Self> {
        ModifierView(content: self) { $0.autocorrectionDisabled = disable }
    }

    /// Gestures already cover a view's whole bounds, which is what `Rectangle()` asks for. Other
    /// shapes are not told apart from it.
    nonisolated func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> Self {
        _ = (shape, eoFill)
        return self
    }

    nonisolated func contentShape<S: Shape>(_ kind: ContentShapeKinds, _ shape: S, eoFill: Bool = false) -> Self {
        _ = (kind, shape, eoFill)
        return self
    }

    func submitLabel(_ submitLabel: SubmitLabel) -> ModifierView<Self> {
        ModifierView(content: self) { $0.submitLabel = submitLabel }
    }

    /// Whether this view and what is inside it take clicks and taps; when not, they reach what is behind.
    func allowsHitTesting(_ enabled: Bool) -> ModifierView<Self> {
        ModifierView(content: self) { if !enabled { $0.allowsHitTesting = false } }
    }

    /// Hides the labels of the controls inside; assistive technologies still read them.
    func labelsHidden() -> ModifierView<Self> {
        ModifierView(content: self) { $0.labelsHidden = true }
    }

    func offset(x: CGFloat = 0, y: CGFloat = 0) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.offsetX = Double(x)
            $0.offsetY = Double(y)
        }
    }

    func offset(_ offset: CGSize) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.offsetX = Double(offset.width)
            $0.offsetY = Double(offset.height)
        }
    }

    /// Hosts announce headers, buttons, images and what is selected; other traits have no
    /// counterpart there.
    func accessibilityAddTraits(_ traits: AccessibilityTraits) -> ModifierView<Self> {
        // Modifiers are applied from the outermost in, and an outer one wins.
        ModifierView(content: self) {
            $0.accessibilityTraits = ($0.accessibilityTraits ?? []).union(traits.subtracting($0.removedAccessibilityTraits))
        }
    }

    /// Takes away traits that were added, not those that a control has by itself.
    func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> ModifierView<Self> {
        ModifierView(content: self) { $0.removedAccessibilityTraits.formUnion(traits) }
    }

    /// `.combine` reads the views inside as one; `.ignore` reads only the label given to this one.
    func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityChildren = children }
    }

    /// Android's screen reader reads what has a higher priority first. Others go by the layout.
    func accessibilitySortPriority(_ priority: Double) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilitySortPriority = priority }
    }

    func onDelete(perform action: (@MainActor (IndexSet) -> Void)?) -> OnDeleteModifierView<Self> {
        OnDeleteModifierView(content: self, action: action)
    }

    func onMove(perform action: (@MainActor (IndexSet, Int) -> Void)?) -> OnMoveModifierView<Self> {
        OnMoveModifierView(content: self, action: action)
    }

    /// SwiftUI 0-argument `.onChange(of:initial:_:)` overload.
    func onChange<V: Equatable>(
        of value: V,
        initial: Bool = false,
        _ action: @escaping @MainActor () -> Void
    ) -> OnChangeView<Self, V> {
        OnChangeView(content: self, value: value, initial: initial) { _, _ in action() }
    }

    /// SwiftUI 2-argument `.onChange(of:initial:_:)` overload with `initial` parameter.
    func onChange<V: Equatable>(
        of value: V,
        initial: Bool,
        _ action: @escaping @MainActor (_ oldValue: V, _ newValue: V) -> Void
    ) -> OnChangeView<Self, V> {
        OnChangeView(content: self, value: value, initial: initial, action: action)
    }

    /// Legacy SwiftUI 1-argument `.onChange(of:perform:)` overload.
    func onChange<V: Equatable>(
        of value: V,
        perform action: @escaping @MainActor (_ newValue: V) -> Void
    ) -> OnChangeView<Self, V> {
        OnChangeView(content: self, value: value) { _, newValue in action(newValue) }
    }

    func navigationDestination<Item: Hashable, Destination: View>(
        item: Binding<Item?>,
        @ViewBuilder destination: @escaping @MainActor (Item) -> Destination
    ) -> NavigationDestinationItemModifierView<Self, Item, Destination> {
        NavigationDestinationItemModifierView(content: self, item: item, destination: destination)
    }

    func scaledToFit() -> ModifierView<Self> {
        aspectRatio(contentMode: .fit)
    }

    func scaledToFill() -> ModifierView<Self> {
        aspectRatio(contentMode: .fill)
    }

    func interactiveDismissDisabled(_ isDisabled: Bool = true) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.interactiveDismissDisabled = isDisabled }
    }

    func handlesExternalEvents(preferring: Set<String>, allowing: Set<String>) -> Self {
        _ = (preferring, allowing)
        return self
    }

    func windowResizability(_ resizability: WindowResizability) -> Self {
        _ = resizability
        _hasNoEffectYet()
        return self
    }

    #if canImport(Darwin)
    func userActivity(_ activityType: String, isActive: Bool = true, _ update: @escaping (NSUserActivity) -> Void) -> Self {
        _ = (activityType, isActive, update)
        return self
    }

    func userActivity<P>(
        _ activityType: String,
        element: P?,
        _ update: @escaping (P, NSUserActivity) -> Void
    ) -> Self {
        _ = (activityType, element, update)
        return self
    }

    func onContinueUserActivity(
        _ activityType: String,
        perform action: @escaping @MainActor (NSUserActivity) -> Void
    ) -> Self {
        _ = (activityType, action)
        _hasNoEffectYet()
        return self
    }
    #else
    func userActivity(_ activityType: String, isActive: Bool = true, _ update: @escaping (TepUserActivity) -> Void) -> Self {
        _ = (activityType, isActive, update)
        return self
    }

    func userActivity<P>(
        _ activityType: String,
        element: P?,
        _ update: @escaping (P, TepUserActivity) -> Void
    ) -> Self {
        _ = (activityType, element, update)
        return self
    }

    func onContinueUserActivity(
        _ activityType: String,
        perform action: @escaping @MainActor (TepUserActivity) -> Void
    ) -> Self {
        _ = (activityType, action)
        _hasNoEffectYet()
        return self
    }
    #endif

    func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> ModifierView<Self> {
        ModifierView(content: self) {
            if let shortcut {
                $0.keyboardShortcut = KeyboardShortcutDescriptor(
                    key: String(shortcut.key.character),
                    modifiers: shortcut.modifiers
                )
            } else {
                $0.keyboardShortcut = nil
            }
        }
    }

    /// Shrinks text that does not fit, to no less than this part of its size. Only on Android so far.
    func minimumScaleFactor(_ factor: CGFloat) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.minimumScaleFactor = Double(factor) }
    }

    /// Where text that does not fit is cut. Android and Windows always cut the end.
    func truncationMode(_ mode: Text.TruncationMode) -> ModifierView<Self> {
        ModifierView(content: self) { $0.truncationMode = mode }
    }

    /// Shows the text inside in upper or lower case. `nil` shows it as written, whatever a
    /// container sets.
    func textCase(_ textCase: Text.Case?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.textCase = .some(textCase) }
    }

    /// Draws the view over its siblings in a `ZStack` with a lower value.
    func zIndex(_ value: Double) -> ModifierView<Self> {
        ModifierView(content: self) { $0.zIndex = value }
    }

    func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.scaleX = Double(s)
            $0.scaleY = Double(s)
            $0.transformAnchor = anchor
        }
    }

    func scaleEffect(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.scaleX = Double(x)
            $0.scaleY = Double(y)
            $0.transformAnchor = anchor
        }
    }

    /// Moves, turns and scales the drawn view from its top left corner. Shear is left out.
    func transformEffect(_ transform: CGAffineTransform) -> ModifierView<Self> {
        let (a, b, c, d) = (Double(transform.a), Double(transform.b), Double(transform.c), Double(transform.d))
        let scaleX = (a * a + b * b).squareRoot()
        #if !os(Windows)
        // What was at a right angle no longer is: no turning and scaling does that.
        if abs(a * c + b * d) > 1e-9 { return _projected(ProjectionTransform(transform)) }
        #endif
        return ModifierView(content: self) {
            $0.offsetX = Double(transform.tx)
            $0.offsetY = Double(transform.ty)
            $0.rotationDegrees = Angle(radians: atan2(b, a)).degrees
            $0.scaleX = scaleX
            $0.scaleY = scaleX == 0 ? 0 : (a * d - b * c) / scaleX
            $0.transformAnchor = .topLeading
        }
    }

    func scaleEffect(_ scale: CGSize, anchor: UnitPoint = .center) -> ModifierView<Self> {
        scaleEffect(x: scale.width, y: scale.height, anchor: anchor)
    }

    func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> ModifierView<Self> {
        ModifierView(content: self) { $0.scrollDismissesKeyboard = mode }
    }

    /// The keyboard's region alone changes nothing: only Android has one, and there it always makes the window smaller.
    nonisolated func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> ModifierView<Self> {
        ModifierView(content: self) {
            guard regions.contains(.container), !edges.isEmpty else { return }
            $0.ignoresSafeArea = true
            $0.safeAreaEdges = ($0.safeAreaEdges ?? 0) | Int(edges.rawValue)
            if edges.contains(.top) { $0.ignoresTopSafeArea = true }
        }
    }

    func navigationSplitViewColumnWidth(_ width: CGFloat) -> ModifierView<Self> {
        ModifierView(content: self) { $0.sidebarWidth = Double(width) }
    }

    func navigationSplitViewColumnWidth(
        min: CGFloat? = nil,
        ideal: CGFloat,
        max: CGFloat? = nil
    ) -> ModifierView<Self> {
        let clamped: Double
        if let minVal = min, ideal < minVal {
            clamped = Double(minVal)
        } else if let maxVal = max, ideal > maxVal {
            clamped = Double(maxVal)
        } else {
            clamped = Double(ideal)
        }
        return ModifierView(content: self) { $0.sidebarWidth = clamped }
    }

    func listRowSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> ModifierView<Self> {
        ModifierView(content: self) {
            if edges.contains(.top) { $0.hidesSeparatorAbove = visibility == .hidden }
            if edges.contains(.bottom) { $0.hidesSeparatorBelow = visibility == .hidden }
        }
    }

    func listRowInsets(_ insets: EdgeInsets?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.listRowInsets = insets }
    }

    func listRowInsets(_ edges: Edge.Set = .all, _ length: CGFloat?) -> ModifierView<Self> {
        ModifierView(content: self) {
            guard let length else { return }
            // An outer one was applied before and wins.
            var insets = $0.listRowInsets ?? _RowWithBackground.insets
            let isSet = $0.listRowInsetEdges
            if edges.contains(.top), !isSet.contains(.top) { insets.top = length }
            if edges.contains(.leading), !isSet.contains(.leading) { insets.leading = length }
            if edges.contains(.bottom), !isSet.contains(.bottom) { insets.bottom = length }
            if edges.contains(.trailing), !isSet.contains(.trailing) { insets.trailing = length }
            $0.listRowInsetEdges = isSet.union(edges)
            $0.listRowInsets = insets
        }
    }

    func listRowBackground(_ color: Color?) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.listRowBackground = color?.value }
    }

    /// Behind each of the rows that this view is.
    func listRowBackground<V: View>(_ view: V?) -> some View {
        // Also without one, so that the row stays the same view when it changes.
        nonisolated(unsafe) let background = view.map { AnyView($0) } ?? AnyView(EmptyView())
        return transformEnvironment(\.rowBackground) { $0 = background }
    }

    /// A screen reader offers the action by name. On Android and Linux.
    func accessibilityAction(named name: String, _ handler: @escaping @MainActor () -> Void) -> ModifierView<Self> {
        _accessibilityAction(.named, name: name) { _ in handler() }
    }

    func accessibilityAction(named name: Text, _ handler: @escaping @MainActor () -> Void) -> ModifierView<Self> {
        _accessibilityAction(.named, name: name.content) { _ in handler() }
    }

    func accessibilityAction(_ handler: @escaping @MainActor () -> Void) -> ModifierView<Self> {
        _accessibilityAction(.default, name: "") { _ in handler() }
    }

    nonisolated internal func _accessibilityAction(
        _ kind: AccessibilityActionEntry.Kind, name: String, _ handler: @escaping @MainActor (Bool) -> Void
    ) -> ModifierView<Self> {
        #if !os(Android)
        if kind == .focus { _hasNoEffectYet("accessibilityFocused") }
        #endif
        return ModifierView(content: self) {
            // Modifiers apply outermost first; the innermost action comes first in the list.
            $0.accessibilityActions = [AccessibilityActionEntry(kind: kind, name: name, handler: handler)]
                + ($0.accessibilityActions ?? [])
        }
    }

    /// How large the buttons inside are. Other controls keep their size.
    func controlSize(_ controlSize: ControlSize) -> ModifierView<Self> {
        ModifierView(content: self) { $0.controlSize = controlSize }
    }

    /// Extra space after each character of the text inside, in points.
    func tracking(_ tracking: CGFloat) -> ModifierView<Self> {
        ModifierView(content: self) { $0.tracking = Double(tracking) }
    }

    func kerning(_ kerning: CGFloat) -> ModifierView<Self> {
        tracking(kerning)
    }

    /// Puts the view's center at a point of the space offered, all of which it takes.
    func position(x: CGFloat = 0, y: CGFloat = 0) -> some View {
        _PositionLayout(point: CGPoint(x: x, y: y)) { self }
    }

    func position(_ position: CGPoint) -> some View {
        _PositionLayout(point: position) { self }
    }

    func onOpenURL(perform action: @escaping @MainActor (URL) -> Void) -> OnOpenURLView<Self> {
        OnOpenURLView(content: self, action: action)
    }

    func onSubmit(of triggers: SubmitTriggers, _ action: @escaping @MainActor () -> Void) -> some View {
        transformEnvironment(\.inheritedStyles.submitActions) { $0 = [_SubmitAction(triggers: triggers, action: action)] + ($0 ?? []) }
    }

    func preference<K: PreferenceKey>(key: K.Type = K.self, value: K.Value) -> PreferenceValueModifierView<Self, K> {
        PreferenceValueModifierView(content: self, value: value)
    }

    func onPreferenceChange<K: PreferenceKey>(
        _ key: K.Type = K.self,
        perform action: @escaping @MainActor (K.Value) -> Void
    ) -> OnPreferenceChangeModifierView<Self, K> where K.Value: Equatable {
        OnPreferenceChangeModifierView(content: self, action: action)
    }

    func backgroundPreferenceValue<K: PreferenceKey, V: View>(
        _ key: K.Type = K.self,
        @ViewBuilder _ transform: @escaping @MainActor (K.Value) -> V
    ) -> BackgroundPreferenceValueModifierView<Self, K, V> {
        BackgroundPreferenceValueModifierView(content: self, transform: transform)
    }

    func overlayPreferenceValue<K: PreferenceKey, V: View>(
        _ key: K.Type = K.self,
        @ViewBuilder _ transform: @escaping @MainActor (K.Value) -> V
    ) -> OverlayPreferenceValueModifierView<Self, K, V> {
        OverlayPreferenceValueModifierView(content: self, transform: transform)
    }

    func gesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> GestureModifierView<Self, T> {
        GestureModifierView(content: self, gesture: gesture, mask: mask)
    }

    func gesture<T: Gesture>(_ gesture: T, isEnabled: Bool) -> GestureModifierView<Self, T> {
        GestureModifierView(content: self, gesture: gesture, mask: isEnabled ? .all : .subviews)
    }

    func simultaneousGesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> GestureModifierView<Self, T> {
        GestureModifierView(content: self, gesture: gesture, mask: mask)
    }

    func simultaneousGesture<T: Gesture>(_ gesture: T, isEnabled: Bool) -> GestureModifierView<Self, T> {
        GestureModifierView(content: self, gesture: gesture, mask: isEnabled ? .all : .subviews)
    }

    func highPriorityGesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> GestureModifierView<Self, T> {
        GestureModifierView(content: self, gesture: gesture, mask: mask, goesFirst: true)
    }

    func highPriorityGesture<T: Gesture>(_ gesture: T, isEnabled: Bool) -> GestureModifierView<Self, T> {
        GestureModifierView(content: self, gesture: gesture, mask: isEnabled ? .all : .subviews, goesFirst: true)
    }

    func onGeometryChange<T: Equatable>(
        for type: T.Type,
        of transform: @escaping (GeometryProxy) -> T,
        action: @escaping @MainActor (_ newValue: T) -> Void
    ) -> GeometryChangeModifierView<Self, T> {
        _ = type
        return GeometryChangeModifierView(content: self, transform: transform, action: { _, newValue in action(newValue) })
    }

    func onGeometryChange<T: Equatable>(
        for type: T.Type,
        of transform: @escaping (GeometryProxy) -> T,
        action: @escaping @MainActor (_ oldValue: T, _ newValue: T) -> Void
    ) -> GeometryChangeModifierView<Self, T> {
        _ = type
        return GeometryChangeModifierView(content: self, transform: transform, action: action)
    }

    func focusedSceneValue<T>(_ keyPath: WritableKeyPath<FocusedValues, T?>, _ value: T?) -> FocusedValueModifierView<Self, T> {
        FocusedValueModifierView(content: self, keyPath: keyPath, value: value)
    }

    func focusedValue<T>(_ keyPath: WritableKeyPath<FocusedValues, T?>, _ value: T?) -> FocusedValueModifierView<Self, T> {
        FocusedValueModifierView(content: self, keyPath: keyPath, value: value)
    }
}

// MARK: - Additional SwiftUI Compatibility Types & Environment Keys

#if !canImport(Darwin)
/// Cross-platform `NSUserActivity` stand-in for `.userActivity` modifiers on Linux, Windows, and Android.
public final class TepUserActivity {
    public let activityType: String
    public var title: String?
    public var userInfo: [AnyHashable: Any]?
    public var webpageURL: URL?
    public var isEligibleForHandoff: Bool = false
    public var isEligibleForSearch: Bool = false

    nonisolated public init(activityType: String) {
        self.activityType = activityType
    }
}

/// Unmodified code that names `NSUserActivity` (handoff, Siri and Spotlight hooks) compiles off Apple.
public typealias NSUserActivity = TepUserActivity
#endif

@MainActor
public protocol DynamicProperty {
    /// Called before each evaluation of the view's body, once the wrappers inside are up to date.
    mutating func update()
}

public enum ImageOrientation: String, Equatable, Hashable, Sendable {
    case up, upMirrored, down, downMirrored, left, leftMirrored, right, rightMirrored
}

public extension Text {
    enum TruncationMode: String, Equatable, Hashable, Sendable {
        case head, tail, middle
    }

    enum Case: String, Equatable, Hashable, Sendable {
        case uppercase, lowercase
    }

    nonisolated init(
        _ key: LocalizedStringKey,
        tableName: String? = nil,
        bundle: Bundle? = nil,
        comment: StaticString? = nil
    ) {
        self.init(LocalizedText(format: key.format, table: tableName, roots: bundle.map(Localization.roots(of:))))
    }
}

public enum CoordinateSpace: Equatable, Hashable, Sendable {
    case local
    case global
    case named(AnyHashableSendable)

    public static func named<T: Hashable & Sendable>(_ name: T) -> CoordinateSpace {
        .named(AnyHashableSendable(name))
    }
}

public enum ControlSize: String, Comparable, Hashable, Sendable, CaseIterable {
    case mini, small, regular, large, extraLarge

    nonisolated private var rank: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    nonisolated public static func < (lhs: ControlSize, rhs: ControlSize) -> Bool { lhs.rank < rhs.rank }
}

public enum WindowResizability: String, Equatable, Hashable, Sendable {
    case automatic, contentSize, contentMinSize
}

public extension Scene {
    func handlesExternalEvents(matching conditions: Set<String>) -> Self {
        _ = conditions
        return self
    }
}

public extension AnyTransition {
    static func move(edge: Edge) -> AnyTransition {
        AnyTransition(name: "move(\(edge))")
    }

    static func scale(scale: CGFloat, anchor: UnitPoint = .center) -> AnyTransition {
        AnyTransition(name: "scale(\(scale),\(anchor.x),\(anchor.y))")
    }

    static func offset(_ offset: CGSize) -> AnyTransition {
        AnyTransition(name: "offset(\(offset.width),\(offset.height))")
    }

    static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition {
        AnyTransition(name: "offset(\(x),\(y))")
    }

    static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition {
        let timing = insertion.timing == nil && removal.timing == nil
            ? nil : _TransitionTiming(insertion: insertion.timing?.insertion, removal: removal.timing?.removal)
        if insertion.own != nil || removal.own != nil { return ownAsymmetric(insertion, removal, timing) }
        return AnyTransition(name: "asymmetric(\(insertion.name),\(removal.name))", timing: timing)
    }

    func combined(with other: AnyTransition) -> AnyTransition {
        let timing = timing ?? other.timing
        if own != nil || other.own != nil { return .ownCombined(self, other, timing) }
        return AnyTransition(name: "\(name)+\(other.name)", timing: timing)
    }
}

public extension Button where LabelView == Text {
    nonisolated init(_ titleKey: LocalizedStringKey, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) {
        self.init(titleKey.stringValue, role: role, action: action)
    }
}

public extension Toggle where LabelView == Text {
    nonisolated init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) {
        self.init(titleKey.stringValue, isOn: isOn)
    }
}

public extension TextField where Label == Text {
    nonisolated init(_ titleKey: LocalizedStringKey, text: Binding<String>) {
        self.init(titleKey.stringValue, text: text)
    }

    nonisolated init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?) {
        self.init(titleKey.stringValue, text: text, prompt: prompt)
    }
}

public extension Label where Title == Text, Icon == Image {
    nonisolated init(_ titleKey: LocalizedStringKey, systemImage: String) {
        self.init(titleKey.stringValue, systemImage: systemImage)
    }
}

public struct SubmitTriggers: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let text = SubmitTriggers(rawValue: 1 << 0)
    public static let search = SubmitTriggers(rawValue: 1 << 1)
}

public protocol PreferenceKey {
    associatedtype Value
    static var defaultValue: Self.Value { get }
    static func reduce(value: inout Self.Value, nextValue: () -> Self.Value)
}

public struct GestureMask: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let none: GestureMask = []
    public static let gesture = GestureMask(rawValue: 1 << 0)
    public static let subviews = GestureMask(rawValue: 1 << 1)
    public static let all: GestureMask = [.gesture, .subviews]
}

public protocol Gesture<Value> {
    associatedtype Body: Gesture
    associatedtype Value = Body.Value
    /// For a gesture of the app's own: the one it is made of.
    @MainActor var body: Body { get }
}

public extension Gesture where Body == Never {
    @MainActor var body: Never { fatalError("This gesture has no body") }
}

extension Never: Gesture {
    public typealias Value = Never
}

public struct DragGesture: Gesture, Sendable {
    public typealias Body = Never
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var location: CGPoint
        public var startLocation: CGPoint
        public var button: GestureEvent.PointerButton
        public var pointerKind: GestureEvent.PointerInputKind
        public var translation: CGSize {
            CGSize(width: location.x - startLocation.x, height: location.y - startLocation.y)
        }
        public var predictedEndLocation: CGPoint { location }
        public var predictedEndTranslation: CGSize { translation }

        nonisolated public init(
            time: Date = Date(),
            location: CGPoint = .zero,
            startLocation: CGPoint = .zero,
            button: GestureEvent.PointerButton = .primary,
            pointerKind: GestureEvent.PointerInputKind = .touch
        ) {
            self.time = time
            self.location = location
            self.startLocation = startLocation
            self.button = button
            self.pointerKind = pointerKind
        }
    }

    public var minimumDistance: CGFloat
    public var coordinateSpace: CoordinateSpace

    nonisolated public init(minimumDistance: CGFloat = 10, coordinateSpace: CoordinateSpace = .local) {
        self.minimumDistance = minimumDistance
        self.coordinateSpace = coordinateSpace
    }
}

public struct TapGesture: Gesture, Sendable {
    public typealias Value = Void
    public typealias Body = Never
    public var count: Int
    nonisolated public init(count: Int = 1) { self.count = count }
}

public struct MagnifyGesture: Gesture, Sendable {
    public typealias Body = Never
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var magnification: CGFloat
        public var velocity: CGFloat
        public var startAnchor: UnitPoint
        public var startLocation: CGPoint

        nonisolated public init(
            time: Date = Date(),
            magnification: CGFloat = 1.0,
            velocity: CGFloat = 0.0,
            startAnchor: UnitPoint = .center,
            startLocation: CGPoint = .zero
        ) {
            self.time = time
            self.magnification = magnification
            self.velocity = velocity
            self.startAnchor = startAnchor
            self.startLocation = startLocation
        }
    }

    public var minimumScaleDelta: CGFloat

    nonisolated public init(minimumScaleDelta: CGFloat = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }
}

public struct GestureCallbackWrapper<Base: Gesture>: Gesture {
    public typealias Value = Base.Value
    public typealias Body = Never
    public let base: Base
    public let onChangedHandler: (@MainActor (Base.Value) -> Void)?
    public let onEndedHandler: (@MainActor (Base.Value) -> Void)?
}

public extension Gesture {
    func onChanged(_ action: @escaping @MainActor (Self.Value) -> Void) -> GestureCallbackWrapper<Self> {
        GestureCallbackWrapper(base: self, onChangedHandler: action, onEndedHandler: nil)
    }

    func onEnded(_ action: @escaping @MainActor (Self.Value) -> Void) -> GestureCallbackWrapper<Self> {
        GestureCallbackWrapper(base: self, onChangedHandler: nil, onEndedHandler: action)
    }
}

public enum ScrollDismissesKeyboardMode: String, Equatable, Hashable, Sendable {
    case automatic, immediately, interactively, never
}

public enum ScrollIndicatorVisibility: String, Equatable, Hashable, Sendable {
    case automatic, visible, hidden, never
}

public struct SafeAreaRegions: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let container = SafeAreaRegions(rawValue: 1 << 0)
    public static let keyboard = SafeAreaRegions(rawValue: 1 << 1)
    public static let all: SafeAreaRegions = [.container, .keyboard]
}

public enum VerticalEdge: Int8, Equatable, Hashable, Sendable {
    case top, bottom
    public struct Set: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: Int8
        nonisolated public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let top = VerticalEdge.Set(rawValue: 1 << 0)
        public static let bottom = VerticalEdge.Set(rawValue: 1 << 1)
        public static let all: VerticalEdge.Set = [.top, .bottom]
    }
}

public struct LabeledContent<LabelView: View, Content: View>: View {
    nonisolated(unsafe) public let label: LabelView
    nonisolated(unsafe) public let content: Content

    @_disfavoredOverload
    nonisolated public init(_ title: String, value: String) where LabelView == Text, Content == Text {
        self.label = Text(title)
        self.content = Text(value)
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, @ViewBuilder content: () -> Content) where LabelView == Text {
        self.label = Text(title)
        self.content = content()
    }

    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> LabelView) {
        self.label = label()
        self.content = content()
    }

    public var body: some View { _LabeledContentBody(label: label, content: content) }
}

// MARK: - ToolbarContent Protocol

@MainActor @preconcurrency
public protocol ToolbarContent: View {}

public typealias ToolbarContentBuilder = ViewBuilder

extension Never: ToolbarContent {}

extension EmptyView: ToolbarContent {}

extension TupleView: ToolbarContent {}

extension OptionalView: ToolbarContent {}

extension ConditionalView: ToolbarContent {}

extension Group: ToolbarContent {}

extension ToolbarItem: ToolbarContent {}

extension ToolbarItemGroup: ToolbarContent {}

public struct ToolbarItemGroup<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let placement: ToolbarItemPlacement
    nonisolated(unsafe) public let content: Content

    nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        _reconcileToolbarItem(placement: placement, content: content, into: node, reconciler: reconciler,
                              environment: environment, modifiers: modifiers)
    }
}

// MARK: - Additional Environment Keys

public enum ScenePhase: String, Comparable, Hashable, Sendable {
    case active, inactive, background

    private var rank: Int { self == .background ? 0 : self == .inactive ? 1 : 2 }
    public static func < (lhs: ScenePhase, rhs: ScenePhase) -> Bool { lhs.rank < rhs.rank }
}

public enum DynamicTypeSize: Int, Comparable, Equatable, Hashable, Sendable, CaseIterable {
    case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge
    case accessibility1, accessibility2, accessibility3, accessibility4, accessibility5
    public static func < (lhs: DynamicTypeSize, rhs: DynamicTypeSize) -> Bool { lhs.rawValue < rhs.rawValue }
    public var isAccessibilitySize: Bool { rawValue >= DynamicTypeSize.accessibility1.rawValue }
}

public enum ControlActiveState: String, Equatable, Hashable, Sendable {
    case key, active, inactive
}

private struct ScenePhaseKey: EnvironmentKey {
    static let defaultValue: ScenePhase = .active
}

private struct AccessibilityReduceMotionKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct DisplayScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 2.0
}

private struct DynamicTypeSizeKey: EnvironmentKey {
    static let defaultValue: DynamicTypeSize = .large
}

private struct ControlActiveStateKey: EnvironmentKey {
    static let defaultValue: ControlActiveState? = nil
}

public extension EnvironmentValues {
    var scenePhase: ScenePhase {
        get { self[ScenePhaseKey.self] }
        set { self[ScenePhaseKey.self] = newValue }
    }

    var accessibilityReduceMotion: Bool {
        get { self[AccessibilityReduceMotionKey.self] }
        set { self[AccessibilityReduceMotionKey.self] = newValue }
    }

    var displayScale: CGFloat {
        get { self[DisplayScaleKey.self] }
        set { self[DisplayScaleKey.self] = newValue }
    }

    var dynamicTypeSize: DynamicTypeSize {
        get { self[DynamicTypeSizeKey.self] }
        set { self[DynamicTypeSizeKey.self] = newValue }
    }

    var controlActiveState: ControlActiveState {
        get { self[ControlActiveStateKey.self] ?? (appearsActive ? .key : .inactive) }
        set { self[ControlActiveStateKey.self] = newValue }
    }

    var requestReview: RequestReviewAction {
        get { self[RequestReviewActionKey.self] }
        set { self[RequestReviewActionKey.self] = newValue }
    }

    var layoutDirection: LayoutDirection {
        get { ownLayoutDirection ?? (Localization.isRightToLeft ? .rightToLeft : .leftToRight) }
        set { ownLayoutDirection = newValue }
    }

    var isFocused: Bool {
        get { self[IsFocusedEnvironmentKey.self] }
        set { self[IsFocusedEnvironmentKey.self] = newValue }
    }
}

public enum LayoutDirection: String, Equatable, Hashable, Sendable, CaseIterable {
    case leftToRight
    case rightToLeft
}

private struct IsFocusedEnvironmentKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

// MARK: - Pass 6 SwiftUI Compatibility (ButtonStyle, ScrollPosition, Presentations, Glass, Chart AX)

public struct ButtonStyleConfiguration {
    public struct Label: View {
        nonisolated(unsafe) let content: AnyView
        public var body: some View { content }
    }

    public let role: ButtonRole?
    public let label: Label
    public let isPressed: Bool

    nonisolated public init(role: ButtonRole? = nil, label: Label, isPressed: Bool = false) {
        self.role = role
        self.label = label
        self.isPressed = isPressed
    }
}

@MainActor @preconcurrency
public protocol ButtonStyle {
    associatedtype Body: View
    typealias Configuration = ButtonStyleConfiguration

    @ViewBuilder
    func makeBody(configuration: Self.Configuration) -> Self.Body
}

public struct ToggleStyleConfiguration {
    public struct Label: View {
        let content: AnyView
        public var body: some View { content }
    }

    public let label: Label
    @Binding public var isOn: Bool

    nonisolated public init(label: Label, isOn: Binding<Bool>) {
        self.label = label
        self._isOn = isOn
    }
}

@MainActor @preconcurrency
public protocol ToggleStyle {
    associatedtype Body: View
    typealias Configuration = ToggleStyleConfiguration

    @ViewBuilder
    func makeBody(configuration: Self.Configuration) -> Self.Body
}

public struct DefaultToggleStyle: ToggleStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }
    }
}

public struct SwitchToggleStyle: ToggleStyle, Sendable {
    private var tint: Color?
    nonisolated public init() {}
    nonisolated public init(tint: Color) { self.tint = tint }
    public func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }.tint(tint)
    }
}

public struct CheckboxToggleStyle: ToggleStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }
    }
}

public struct ButtonToggleStyle: ToggleStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
        }
    }
}

public extension ToggleStyle where Self == DefaultToggleStyle {
    nonisolated static var automatic: DefaultToggleStyle { DefaultToggleStyle() }
}

public extension ToggleStyle where Self == SwitchToggleStyle {
    nonisolated static var `switch`: SwitchToggleStyle { SwitchToggleStyle() }
}

public extension ToggleStyle where Self == CheckboxToggleStyle {
    nonisolated static var checkbox: CheckboxToggleStyle { CheckboxToggleStyle() }
}

public extension ToggleStyle where Self == ButtonToggleStyle {
    nonisolated static var button: ButtonToggleStyle { ButtonToggleStyle() }
}

public extension View {
    nonisolated func toggleStyle<S: ToggleStyle>(_ style: S) -> ModifierView<Self> {
        let styleName: String = switch style {
        case is CheckboxToggleStyle: "checkbox"
        case is ButtonToggleStyle: "button"
        case is SwitchToggleStyle: "switch"
        default: "automatic"
        }
        let custom: _CustomToggleStyle? = style is any _BuiltinControlStyle ? nil : _CustomToggleStyle(style)
        return ModifierView(content: self) {
            $0.toggleStyleName = styleName
            $0.customToggleStyle = custom
        }
    }

    /// The shape that a `ContainerRelativeShape` or `ConcentricRectangle` in this view follows.
    nonisolated func containerShape<S: Shape>(_ shape: S) -> some View {
        let uneven = (shape as? UnevenRoundedRectangle)?.cornerRadii
        return _ShapeContainer(content: self, shape: _ContainerShape(kind: shape.shapeKind, cornerRadius: shape.shapeCornerRadius, radii: uneven))
    }
}

public struct ButtonBorderShape: Equatable, Hashable, Sendable {
    public let name: String
    public static let automatic = ButtonBorderShape(name: "automatic")
    public static let capsule = ButtonBorderShape(name: "capsule")
    public static let circle = ButtonBorderShape(name: "circle")
    public static let roundedRectangle = ButtonBorderShape(name: "roundedRectangle")
    public static func roundedRectangle(radius: CGFloat) -> ButtonBorderShape {
        ButtonBorderShape(name: "roundedRectangle(\(radius))")
    }
}

public struct PresentationDetent: Equatable, Hashable, Sendable {
    public let description: String
    /// The part of the screen's height it takes, or else `fixedHeight` points.
    public private(set) var screenFraction: Double?
    public private(set) var fixedHeight: Double?
    var compute: (@MainActor @Sendable (Context) -> CGFloat?)?

    public static func == (a: Self, b: Self) -> Bool {
        a.description == b.description && a.screenFraction == b.screenFraction && a.fixedHeight == b.fixedHeight
    }

    public func hash(into hasher: inout Hasher) { hasher.combine(description) }

    /// With the height that it has now, if an app computes it.
    @MainActor func resolved(in environment: EnvironmentValues) -> PresentationDetent? {
        guard let compute else { return self }
        return compute(Context(environment: environment)).map { .height($0) }
    }

    public static let medium = PresentationDetent(description: "medium", screenFraction: 0.5)
    public static let large = PresentationDetent(description: "large", screenFraction: 1)
    public static func fraction(_ fraction: CGFloat) -> PresentationDetent {
        PresentationDetent(description: "fraction(\(fraction))", screenFraction: Double(fraction))
    }
    public static func height(_ height: CGFloat) -> PresentationDetent {
        PresentationDetent(description: "height(\(height))", fixedHeight: Double(height))
    }
}

public enum SymbolRenderingMode: String, Equatable, Hashable, Sendable {
    case monochrome, multicolor, hierarchical, palette
}

public struct ContentTransitionSymbolEffect: Equatable, Hashable, Sendable {
    public let name: String
    public static let replace = ContentTransitionSymbolEffect(name: "replace")
    public static let automatic = ContentTransitionSymbolEffect(name: "automatic")
    public var downUp: Self { Self(name: "replace") }
    public var upUp: Self { Self(name: "replace.upUp") }
    public var offUp: Self { Self(name: "replace.offUp") }
    // Symbols have no layers here, and none that they share with another.
    public var byLayer: Self { self }
    public var wholeSymbol: Self { self }
    public func magic(fallback: Self) -> Self { fallback }
}

public struct ContentTransition: Equatable, Hashable, Sendable {
    public let name: String
    public static let identity = ContentTransition(name: "identity")
    public static let interpolate = ContentTransition(name: "interpolate")
    public static let opacity = ContentTransition(name: "opacity")
    public static func numericText(countsDown: Bool = false) -> ContentTransition {
        ContentTransition(name: "numericText(\(countsDown))", countsDown: countsDown)
    }
    public static func numericText(value: Double) -> ContentTransition {
        ContentTransition(name: "numericText(value:\(value))", value: value)
    }
    public static let symbolEffect = ContentTransition(name: "symbolEffect")
    public static func symbolEffect(_ effect: ContentTransitionSymbolEffect, options: SymbolEffectOptions = .default) -> ContentTransition {
        ContentTransition(name: "symbolEffect(\(effect.name))", speed: options.speed)
    }
    var speed = 1.0
    var countsDown = false
    var value: Double?
    /// Whether the digits of a text roll to the next ones.
    var rolls: Bool { name.hasPrefix("numericText") }
    /// Whether a symbol gives way to the next one with an effect.
    var replacesSymbols: Bool { name.hasPrefix("symbolEffect") }
}

public enum ContentMarginPlacement: String, Equatable, Hashable, Sendable {
    case automatic, scrollContent, scrollIndicators
}

public struct FocusInteractions: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let automatic = FocusInteractions(rawValue: 1 << 0)
    public static let activate = FocusInteractions(rawValue: 1 << 1)
    public static let edit = FocusInteractions(rawValue: 1 << 2)
}

public struct TextContentType: Equatable, Hashable, Sendable {
    public let name: String
    public static let emailAddress = TextContentType(name: "emailAddress")
    public static let username = TextContentType(name: "username")
    public static let password = TextContentType(name: "password")
    public static let newPassword = TextContentType(name: "newPassword")
    public static let oneTimeCode = TextContentType(name: "oneTimeCode")
    public static let name = TextContentType(name: "name")
    public static let givenName = TextContentType(name: "givenName")
    public static let familyName = TextContentType(name: "familyName")
    public static let telephoneNumber = TextContentType(name: "telephoneNumber")
    public static let URL = TextContentType(name: "URL")
    public static let streetAddressLine1 = TextContentType(name: "streetAddressLine1")
    public static let postalCode = TextContentType(name: "postalCode")
}

public struct ScrollPosition: Equatable, Sendable {
    public var edge: Edge?
    public var point: CGPoint?
    public var isPositionedByUser: Bool
    private(set) var id: AnyHashableSendable?
    private(set) var anchor: UnitPoint?
    /// Tells a repeated request from no request.
    private(set) var requests = 0

    nonisolated public init<ID: Hashable>(id: ID, anchor: UnitPoint? = nil) {
        self.init()
        self.id = AnyHashableSendable(id)
        self.anchor = anchor
    }

    nonisolated public init(idType: Any.Type = AnyHashable.self, x: CGFloat? = nil, y: CGFloat? = nil) {
        _ = idType
        self.edge = nil
        self.point = x == nil && y == nil ? nil : CGPoint(x: x ?? 0, y: y ?? 0)
        self.isPositionedByUser = false
    }

    nonisolated public init(idType: Any.Type, edge: Edge) { self.init(edge: edge) }
    nonisolated public init(idType: Any.Type, point: CGPoint) { self.init(point: point) }

    /// Where the app scrolled to.
    nonisolated public var x: CGFloat? { point?.x }
    nonisolated public var y: CGFloat? { point?.y }

    nonisolated public init(edge: Edge) {
        self.edge = edge
        self.point = nil
        self.isPositionedByUser = false
    }

    nonisolated public init(point: CGPoint) {
        self.edge = nil
        self.point = point
        self.isPositionedByUser = false
    }

    public mutating func scrollTo(edge: Edge) {
        self.edge = edge
        self.point = nil
        id = nil
        isPositionedByUser = false
        requests += 1
    }

    public mutating func scrollTo(x: CGFloat? = nil, y: CGFloat? = nil) {
        scrollTo(point: CGPoint(x: x ?? point?.x ?? 0, y: y ?? point?.y ?? 0))
    }

    public mutating func scrollTo(point: CGPoint) {
        self.point = point
        edge = nil
        id = nil
        isPositionedByUser = false
        requests += 1
    }

    /// The view that was scrolled to, by the app or the user.
    public func viewID<T: Hashable & Sendable>(type: T.Type) -> T? { id?.base as? T }

    /// Where the user has scrolled to.
    func scrolledByUser(to id: AnyHashableSendable?) -> ScrollPosition {
        var new = self
        new.isPositionedByUser = true
        new.id = id
        new.anchor = nil
        new.edge = nil
        new.point = nil
        return new
    }

    public mutating func scrollTo<ID: Hashable>(id: ID, anchor: UnitPoint? = nil) {
        self.id = AnyHashableSendable(id)
        self.anchor = anchor
        edge = nil
        point = nil
        isPositionedByUser = false
        requests += 1
    }
}

public struct ScrollGeometry: Equatable, Sendable {
    public var contentOffset: CGPoint
    public var contentSize: CGSize
    public var contentInsets: EdgeInsets
    public var containerSize: CGSize
    public var visibleRect: CGRect

    nonisolated public init(
        contentOffset: CGPoint = .zero,
        contentSize: CGSize = .zero,
        contentInsets: EdgeInsets = .zero,
        containerSize: CGSize = .zero
    ) {
        self.contentOffset = contentOffset
        self.contentSize = contentSize
        self.contentInsets = contentInsets
        self.containerSize = containerSize
        self.visibleRect = CGRect(origin: contentOffset, size: containerSize)
    }
}

@propertyWrapper
public struct Namespace: @unchecked Sendable, StatePropertyInstallable {
    public struct ID: Equatable, Hashable, Sendable {
        public let rawID: UUID
        nonisolated public init() { self.rawID = UUID() }
    }

    private final class Box: @unchecked Sendable {
        var id: ID
        nonisolated init(_ id: ID) { self.id = id }
    }

    private let box: Box

    public var wrappedValue: ID {
        box.id
    }

    nonisolated public init() {
        self.box = Box(ID())
    }

    @MainActor
    func installState(into node: ViewNode, slot: Int) {
        if let existing = node.stateBackings[slot] as? Box {
            box.id = existing.id
        } else {
            node.stateBackings[slot] = Box(box.id)
        }
    }
}

public struct MatchedGeometryProperties: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: UInt32
    nonisolated public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let position = MatchedGeometryProperties(rawValue: 1 << 0)
    public static let size = MatchedGeometryProperties(rawValue: 1 << 1)
    public static let frame: MatchedGeometryProperties = [.position, .size]
}

public struct Glass: Equatable, Hashable, Sendable {
    public enum Variant: String, Equatable, Hashable, Sendable {
        case regular
        case clear
        case identity
    }

    public let variant: Variant
    public let tintColor: Color?
    public let isInteractive: Bool

    nonisolated public init(variant: Variant = .regular, tintColor: Color? = nil, isInteractive: Bool = false) {
        self.variant = variant
        self.tintColor = tintColor
        self.isInteractive = isInteractive
    }

    public static var regular: Glass { Glass(variant: .regular) }
    public static var clear: Glass { Glass(variant: .clear) }
    public static var identity: Glass { Glass(variant: .identity) }

    public func tint(_ color: Color?) -> Glass {
        Glass(variant: variant, tintColor: color, isInteractive: isInteractive)
    }

    public func interactive(_ isEnabled: Bool = true) -> Glass {
        Glass(variant: variant, tintColor: tintColor, isInteractive: isEnabled)
    }
}

public struct GlassEffectTransition: Equatable, Hashable, Sendable {
    public let name: String
    public static let matchedGeometry = GlassEffectTransition(name: "matchedGeometry")
    public static let materialize = GlassEffectTransition(name: "materialize")
    public static let identity = GlassEffectTransition(name: "identity")
}

public struct GlassEffectContainer<Content: View>: View {
    nonisolated public let spacing: CGFloat?
    nonisolated(unsafe) public let content: Content

    nonisolated public init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        Group { content }
    }
}

public struct RequestReviewAction: Sendable {
    private let handler: @MainActor @Sendable () -> Void

    nonisolated public init(_ handler: @escaping @MainActor @Sendable () -> Void = {}) {
        self.handler = handler
    }

    @MainActor
    public func callAsFunction() {
        handler()
    }
}

private struct RequestReviewActionKey: EnvironmentKey {
    static let defaultValue = RequestReviewAction()
}

#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(Accessibility)
@_exported import Accessibility
#else
/// Cross-platform `AXChartDescriptor` for non-Apple targets: the same initializers and properties as
/// Apple's Accessibility framework, so chart descriptions written for VoiceOver compile unchanged.
/// Backends may read it to describe a chart to the platform's assistive technology.
public final class AXChartDescriptor {
    public var title: String?
    public var summary: String?
    public var xAxis: any AXDataAxisDescriptor
    public var yAxis: AXNumericDataAxisDescriptor?
    public var additionalAxes: [any AXDataAxisDescriptor]
    public var series: [AXDataSeriesDescriptor]

    nonisolated public init(
        title: String? = nil,
        summary: String? = nil,
        xAxis: any AXDataAxisDescriptor,
        yAxis: AXNumericDataAxisDescriptor? = nil,
        additionalAxes: [any AXDataAxisDescriptor] = [],
        series: [AXDataSeriesDescriptor]
    ) {
        self.title = title
        self.summary = summary
        self.xAxis = xAxis
        self.yAxis = yAxis
        self.additionalAxes = additionalAxes
        self.series = series
    }

    /// A chart with no axes or data, described by its title and summary alone.
    nonisolated public convenience init(title: String? = nil, summary: String? = nil) {
        self.init(title: title, summary: summary,
                  xAxis: AXCategoricalDataAxisDescriptor(title: "", categoryOrder: []), series: [])
    }
}

/// Cross-platform `AccessibilityNotification`: announcements and layout/screen changes post through
/// `UIAccessibility.post(notification:argument:)`, whose `onPost` hook a backend forwards to the
/// platform's assistive technology.
public enum AccessibilityNotification {
    public struct Announcement {
        public let message: String

        nonisolated public init(_ message: String) {
            self.message = message
        }

        @MainActor
        public func post() {
            UIAccessibility.post(notification: .announcement, argument: message)
        }
    }

    public struct LayoutChanged {
        nonisolated public init() {}

        @MainActor
        public func post() {
            UIAccessibility.post(notification: .layoutChanged, argument: nil)
        }
    }

    public struct ScreenChanged {
        nonisolated public init() {}

        @MainActor
        public func post() {
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }
}

/// An axis of an `AXChartDescriptor`.
public protocol AXDataAxisDescriptor: AnyObject {
    var title: String { get set }
}

/// A numeric axis: its range, gridlines, and how a value on it is spoken.
public final class AXNumericDataAxisDescriptor: AXDataAxisDescriptor {
    public enum ScaleType: Int, Sendable {
        case linear, ln, log10
    }

    public var title: String
    public var scaleType: ScaleType = .linear
    public var range: ClosedRange<Double>
    public var gridlinePositions: [Double]
    public var valueDescriptionProvider: (Double) -> String

    nonisolated public init(
        title: String,
        range: ClosedRange<Double>,
        gridlinePositions: [Double],
        valueDescriptionProvider: @escaping (Double) -> String
    ) {
        self.title = title
        self.range = range
        self.gridlinePositions = gridlinePositions
        self.valueDescriptionProvider = valueDescriptionProvider
    }
}

/// A categorical axis, its categories in display order.
public final class AXCategoricalDataAxisDescriptor: AXDataAxisDescriptor {
    public var title: String
    public var categoryOrder: [String]

    nonisolated public init(title: String, categoryOrder: [String]) {
        self.title = title
        self.categoryOrder = categoryOrder
    }
}

/// One series of a chart and its points.
public final class AXDataSeriesDescriptor {
    public var name: String?
    public var isContinuous: Bool
    public var dataPoints: [AXDataPoint]

    nonisolated public init(name: String?, isContinuous: Bool, dataPoints: [AXDataPoint]) {
        self.name = name
        self.isContinuous = isContinuous
        self.dataPoints = dataPoints
    }
}

/// One point of a series: a categorical or numeric x, an optional y, and an optional label.
public final class AXDataPoint {
    /// A value on an axis: a number or a category.
    public struct Value: Sendable, Equatable {
        public var number: Double?
        public var category: String?

        nonisolated public init(number: Double) {
            self.number = number
            self.category = nil
        }

        nonisolated public init(category: String) {
            self.number = nil
            self.category = category
        }
    }

    public var xValue: Value
    public var yValue: Value?
    public var additionalValues: [Value]
    public var label: String?

    nonisolated public init(x: String, y: Double? = nil, additionalValues: [Value] = [], label: String? = nil) {
        self.xValue = Value(category: x)
        self.yValue = y.map { Value(number: $0) }
        self.additionalValues = additionalValues
        self.label = label
    }

    nonisolated public init(x: Double, y: Double? = nil, additionalValues: [Value] = [], label: String? = nil) {
        self.xValue = Value(number: x)
        self.yValue = y.map { Value(number: $0) }
        self.additionalValues = additionalValues
        self.label = label
    }
}
#endif

public protocol AXChartDescriptorRepresentable {
    func makeChartDescriptor() -> AXChartDescriptor
}

public extension View {
    @_disfavoredOverload
    func buttonStyle<S: ButtonStyle>(_ style: S) -> ModifierView<Self> {
        let styleName = String(describing: S.self)
        let custom = _CustomButtonStyle(style)
        return ModifierView(content: self) {
            $0.buttonStyleName = styleName
            $0.customButtonStyle = custom
        }
    }

    func fontWeight(_ weight: Font.Weight?) -> ModifierView<Self> {
        ModifierView(content: self) { ctx in
            if let weight {
                let current = ctx.font ?? .body
                ctx.font = current.weight(weight)
                if weight == .bold || weight == .heavy || weight == .black || weight == .semibold {
                    ctx.isBold = true
                }
            }
        }
    }

    func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> ModifierView<Self> {
        ModifierView(content: self) {
            if let aspectRatio, aspectRatio > 0 {
                $0.aspectRatio = Double(aspectRatio)
            }
            $0.aspectRatioContentMode = contentMode == .fill ? "fill" : "fit"
        }
    }

    func aspectRatio(_ aspectRatio: CGSize, contentMode: ContentMode) -> ModifierView<Self> {
        ModifierView(content: self) {
            if aspectRatio.width > 0 && aspectRatio.height > 0 {
                $0.aspectRatio = Double(aspectRatio.width / aspectRatio.height)
            }
            $0.aspectRatioContentMode = contentMode == .fill ? "fill" : "fit"
        }
    }

    func clipped(antialiased: Bool = false) -> ModifierView<Self> {
        _ = antialiased
        return ModifierView(content: self) { $0.isClipped = true }
    }

    func hidden() -> ModifierView<Self> {
        ModifierView(content: self) { $0.opacity = 0 }
    }

    func textContentType(_ textContentType: TextContentType?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.textContentType = textContentType?.name }
    }

    func menuIndicator(_ visibility: Visibility) -> some View { environment(\.menuIndicatorVisibility, visibility) }

    /// The heights a sheet with this content can have. Android sheets with several start half
    /// open and can be dragged up to the largest. Dialogs in large windows only follow `.height`.
    func presentationDetents(_ detents: Set<PresentationDetent>) -> ModifierView<Self> {
        ModifierView(content: self) { $0.presentationDetents = detents }
    }

    func presentationDetents(
        _ detents: Set<PresentationDetent>,
        selection: Binding<PresentationDetent>
    ) -> ModifierView<Self> {
        // Hosts do not report or set which one is showing.
        _ = selection
        return presentationDetents(detents)
    }

    func presentationDragIndicator(_ visibility: Visibility) -> Self {
        _ = visibility
        return self
    }

    /// Of sheets on Linux. On Android a sheet is as wide as the screen, or as Material allows.
    func presentationSizing(_ sizing: some PresentationSizing) -> ModifierView<Self> {
        #if !os(Linux)
        _hasNoEffectYet()
        #endif
        let size = sizing.resolved
        return ModifierView(content: self) { $0.presentationSizing = size }
    }

    func symbolRenderingMode(_ mode: SymbolRenderingMode?) -> Self {
        _ = mode
        _hasNoEffectYet()
        return self
    }

    /// How a symbol or text inside gives way to another one. A text does so only under an animation.
    nonisolated func contentTransition(_ transition: ContentTransition) -> some View {
        transformEnvironment(\.symbolReplacement) { $0 = transition.replacesSymbols ? transition : nil }
            .transformEnvironment(\.textTransition) { $0 = transition.replacesSymbols || transition == .identity ? nil : transition }
    }

    nonisolated func listSectionSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> Self {
        // No platform draws lines around sections, so there is nothing to hide.
        _ = edges
        if visibility == .visible { _hasNoEffectYet() }
        return self
    }

    /// The view takes the focus, also with Tab. Controls take it without this, and keep it with `false`.
    func focusable(_ isFocusable: Bool = true, interactions: FocusInteractions = .automatic) -> some View {
        _ = interactions
        return _FocusableView(content: self, isFocusable: isFocusable)
    }

    func safeAreaInset<V: View>(
        edge: VerticalEdge,
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        _SafeAreaInsetView(content: self, place: .vertical(edge, alignment), spacing: spacing, inset: content())
    }

    func safeAreaInset<V: View>(
        edge: HorizontalEdge,
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        _SafeAreaInsetView(content: self, place: .horizontal(edge, alignment), spacing: spacing, inset: content())
    }

    /// The same as `safeAreaInset`: what scrolls ends at the bar here, so there is nothing to blur behind it.
    func safeAreaBar<V: View>(
        edge: VerticalEdge,
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        _SafeAreaInsetView(content: self, place: .vertical(edge, alignment), spacing: spacing, inset: content())
    }

    func safeAreaBar<V: View>(
        edge: HorizontalEdge,
        alignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        _SafeAreaInsetView(content: self, place: .horizontal(edge, alignment), spacing: spacing, inset: content())
    }

    func safeAreaPadding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> ModifierView<Self> {
        padding(edges, length)
    }

    func safeAreaPadding(_ length: CGFloat) -> ModifierView<Self> {
        padding(.all, length)
    }

    func safeAreaPadding(_ insets: EdgeInsets) -> ModifierView<Self> {
        padding(insets)
    }

    nonisolated func layoutValue<K: LayoutValueKey>(key: K.Type, value: K.Value) -> ContainerValueModifierView<Self> {
        ContainerValueModifierView(content: self) { values in
            values.layoutValues[ObjectIdentifier(key)] = value
        }
    }

    /// Scrolls when the app changes the position, and tells when the user has scrolled and to which
    /// view of a `scrollTargetLayout`.
    func scrollPosition(_ position: Binding<ScrollPosition>, anchor: UnitPoint? = nil) -> some View {
        _ScrollPositionView(content: self, position: position, anchor: anchor, needsGeometry: true, target: { position in
            let target: _ScrollDestination? = position.id.map { .id($0) } ?? position.edge.map { .edge($0) } ?? position.point.map { .point($0) }
            return target.map { ($0, position.anchor ?? anchor) }
        }, scrolled: { $0.scrolledByUser(to: $1) })
    }

    /// Scrolls when the app changes the id, and sets it to the view of a `scrollTargetLayout` that is
    /// at the anchor, or else nearest to the start, as the user scrolls.
    func scrollPosition<ID: Hashable>(id: Binding<ID?>, anchor: UnitPoint? = nil) -> some View {
        _ScrollPositionView(content: self, position: id, anchor: anchor, target: { id in
            id.map { (.id(AnyHashableSendable($0)), anchor) }
        }, scrolled: { old, new in new?.base as? ID ?? old })
    }

    func accessibilityChartDescriptor<R: AXChartDescriptorRepresentable>(_ representable: R) -> Self {
        _ = representable
        _hasNoEffectYet()
        return self
    }

    func glassEffect(
        _ glass: Glass = .regular,
        in shape: some Shape = DefaultGlassEffectShape()
    ) -> ModifierView<Self> {
        ModifierView(content: self) { props in
            guard glass.variant != .identity else { return }
            props.glassEffect = true
            if let tint = glass.tintColor {
                props.backgroundColor = tint.value
            } else if glass.variant == .regular, props.backgroundColor == nil {
                props.backgroundColor = Material.ultraThinMaterial.resolvedColorValue
            }
            if let radius = shape.shapeCornerRadius {
                props.cornerRadius = radius
            }
        }
    }

    func glassEffectID<ID: Hashable & Sendable>(
        _ id: ID?,
        in namespace: Namespace.ID
    ) -> Self {
        _ = (id, namespace)
        return self
    }

    func glassEffectUnion<ID: Hashable & Sendable>(
        id: ID?,
        namespace: Namespace.ID
    ) -> Self {
        _ = (id, namespace)
        return self
    }

    func glassEffectTransition(_ transition: GlassEffectTransition) -> Self {
        _ = transition
        return self
    }

    func matchedGeometryEffect<ID: Hashable>(
        id: ID,
        in namespace: Namespace.ID,
        properties: MatchedGeometryProperties = .frame,
        anchor: UnitPoint = .center,
        isSource: Bool = true
    ) -> ModifierView<Self> {
        _ = (properties, anchor, isSource)
        let key = "\(namespace.rawID.uuidString):\(String(describing: id))"
        return ModifierView(content: self) { $0.matchedGeometryID = key }
    }

    func transaction(_ transform: @escaping (inout Transaction) -> Void) -> _TransactionView<Self> {
        _TransactionView(content: self, transform: transform)
    }
}

// MARK: - Conformance Corpus SwiftUI API Wave (AnyShapeStyle, SymbolVariants, PreviewProvider, NavigationView, Bar Visibility, ScenePadding, SearchFieldPlacement, IndexSet Collection Helpers)

public struct AnyShapeStyle: ShapeStyle, Sendable {
    public let resolvedColorValue: ColorValue?
    let paint: _ShapePaint?
    let viewStyle: (any _ViewPaintingStyle)?

    nonisolated public init<S: ShapeStyle>(_ style: S) {
        self.viewStyle = style as? any _ViewPaintingStyle
        self.resolvedColorValue = style.resolvedColorValue
        self.paint = (style as? any _PaintingStyle)?.paint
    }

    nonisolated init<S: ShapeStyle>(_ style: S, shadow: ShadowStyle) {
        self.viewStyle = nil
        self.resolvedColorValue = style.resolvedColorValue
        var paint = style.gradientPaint ?? _ShapePaint(color: style.resolvedColorValue ?? .primary)
        paint.shadows.append(shadow)
        self.paint = paint
    }
}

public struct SymbolVariants: Equatable, Hashable, Sendable {
    public let name: String

    nonisolated public init(name: String) {
        self.name = name
    }

    nonisolated public static let none = SymbolVariants(name: "none")
    nonisolated public static let circle = SymbolVariants(name: "circle")
    nonisolated public static let square = SymbolVariants(name: "square")
    nonisolated public static let rectangle = SymbolVariants(name: "rectangle")
    nonisolated public static let fill = SymbolVariants(name: "fill")
    nonisolated public static let slash = SymbolVariants(name: "slash")

    nonisolated public var circle: SymbolVariants { SymbolVariants(name: "\(name).circle") }
    nonisolated public var square: SymbolVariants { SymbolVariants(name: "\(name).square") }
    nonisolated public var rectangle: SymbolVariants { SymbolVariants(name: "\(name).rectangle") }
    nonisolated public var fill: SymbolVariants { SymbolVariants(name: "\(name).fill") }
    nonisolated public var slash: SymbolVariants { SymbolVariants(name: "\(name).slash") }
}

public struct SearchFieldPlacement: Equatable, Hashable, Sendable {
    public enum NavigationBarDrawerDisplayMode: String, Equatable, Hashable, Sendable {
        case automatic
        case always
    }

    public let name: String

    nonisolated public init(name: String) {
        self.name = name
    }

    nonisolated public static let automatic = SearchFieldPlacement(name: "automatic")
    nonisolated public static let toolbar = SearchFieldPlacement(name: "toolbar")
    nonisolated public static let sidebar = SearchFieldPlacement(name: "sidebar")
    nonisolated public static let navigationBarDrawer = SearchFieldPlacement(name: "navigationBarDrawer")
    nonisolated public static func navigationBarDrawer(
        displayMode: NavigationBarDrawerDisplayMode
    ) -> SearchFieldPlacement {
        SearchFieldPlacement(name: "navigationBarDrawer(\(displayMode.rawValue))")
    }
}

public enum TextInputAutocapitalization: String, Equatable, Hashable, Sendable {
    case never
    case words
    case sentences
    case characters
}

public enum ToolbarPlacement: String, Equatable, Hashable, Sendable {
    case automatic
    case navigationBar
    case tabBar
    case bottomBar
    case windowToolbar
}

public struct ScenePadding: Equatable, Hashable, Sendable {
    public let name: String
    nonisolated public static let minimum = ScenePadding(name: "minimum")
    nonisolated public static let navigationBar = ScenePadding(name: "navigationBar")
}

// MARK: - Legacy NavigationView & Navigation Bar Modifiers

public struct NavigationBarItem: Sendable {
    public enum TitleDisplayMode: String, Equatable, Hashable, Sendable {
        case automatic
        case inline
        case large
    }
}

/// Two or three views are columns, the last one the detail. In a narrow window, or with
/// `.navigationViewStyle(.stack)`, only the first shows, and its links push.
public struct NavigationView<Content: View>: View {
    nonisolated(unsafe) public let content: Content

    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        _NavigationViewColumns(columns: (content as? any _ListedViews)?.listedViews ?? [AnyView(content)])
    }
}

private struct _NavigationViewColumns: View {
    let columns: [AnyView]
    @Environment(\.navigationViewIsStack) private var isStack
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        if columns.count < 2 {
            NavigationStack { columns.first ?? AnyView(EmptyView()) }
        } else if isStack || horizontalSizeClass == .compact {
            NavigationStack { columns[0] }
        } else if columns.count == 2 {
            NavigationSplitView { columns[0] } detail: { columns[1] }
        } else {
            NavigationSplitView { columns[0] } content: { columns[1] } detail: { columns[2] }
        }
    }
}

public struct NavigationViewStyleDescriptor: Equatable, Hashable, Sendable {
    public let name: String
    nonisolated public static let automatic = NavigationViewStyleDescriptor(name: "automatic")
    nonisolated public static let stack = NavigationViewStyleDescriptor(name: "stack")
    nonisolated public static let columns = NavigationViewStyleDescriptor(name: "columns")
}

// MARK: - PreviewProvider & Preview Modifiers

@MainActor @preconcurrency
public protocol PreviewProvider {
    associatedtype Previews: View
    @ViewBuilder static var previews: Self.Previews { get }
}

public enum PreviewLayout: Equatable, Hashable, Sendable {
    case device
    case sizeThatFits
    case fixed(width: CGFloat, height: CGFloat)
}

/// The platform of a preview, which only Xcode shows.
public enum PreviewPlatform: Hashable, Sendable { case iOS, macOS, tvOS, watchOS }

public protocol PreviewContextKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public protocol PreviewContext {
    subscript<Key: PreviewContextKey>(key: Key.Type) -> Key.Value { get }
}

public struct PreviewDevice: RawRepresentable, Equatable, Hashable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String

    nonisolated public init(rawValue: String) {
        self.rawValue = rawValue
    }

    nonisolated public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

public enum InterfaceOrientation: String, Equatable, Hashable, Sendable, CaseIterable {
    case portrait
    case portraitUpsideDown
    case landscapeLeft
    case landscapeRight
}

public extension View {

    @_disfavoredOverload
    func navigationBarTitle(_ title: String) -> ModifierView<Self> {
        navigationTitle(title)
    }

    func navigationBarTitle(_ title: Text) -> ModifierView<Self> {
        navigationTitle(title.content)
    }

    @_disfavoredOverload
    func navigationBarTitle(
        _ title: String,
        displayMode: NavigationBarItem.TitleDisplayMode
    ) -> ModifierView<ModifierView<Self>> {
        navigationTitle(title).navigationBarTitleDisplayMode(displayMode)
    }

    func navigationBarTitle(
        _ title: Text,
        displayMode: NavigationBarItem.TitleDisplayMode
    ) -> ModifierView<ModifierView<Self>> {
        navigationTitle(title.content).navigationBarTitleDisplayMode(displayMode)
    }

    /// Android has large titles, for pages that ask for one. Elsewhere titles are in the window's bar.
    nonisolated func navigationBarTitleDisplayMode(_ displayMode: NavigationBarItem.TitleDisplayMode) -> ModifierView<Self> {
        ModifierView(content: self) { if displayMode != .automatic { $0.hasLargeTitle = displayMode == .large } }
    }

    func navigationBarItems<L: View>(leading: L) -> ToolbarModifierView<Self, ToolbarItem<L>> {
        toolbar {
            ToolbarItem(placement: .navigationBarLeading) { leading }
        }
    }

    func navigationBarItems<T: View>(trailing: T) -> ToolbarModifierView<Self, ToolbarItem<T>> {
        toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { trailing }
        }
    }

    func navigationBarItems<L: View, T: View>(
        leading: L,
        trailing: T
    ) -> ToolbarModifierView<Self, TupleView<ToolbarItem<L>, ToolbarItem<T>>> {
        toolbar {
            ToolbarItem(placement: .navigationBarLeading) { leading }
            ToolbarItem(placement: .navigationBarTrailing) { trailing }
        }
    }

    func navigationViewStyle(_ style: NavigationViewStyleDescriptor) -> some View {
        environment(\.navigationViewIsStack, style == .stack)
    }

    nonisolated func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> ModifierView<Self> {
        _toolbarVisibility(visibility, for: bars)
    }

    /// Hides or shows the bar of the navigation stack this is in. `.hidden` for `.windowToolbar` hides
    /// the window's title bar (WinUI). Other desktop windows keep theirs, which has the window's
    /// buttons; other bars cannot be hidden yet.
    nonisolated internal func _toolbarVisibility(_ visibility: Visibility, for bars: [ToolbarPlacement]) -> ModifierView<Self> {
        let isNavigationBar = bars.isEmpty || bars.contains(.automatic) || bars.contains(.navigationBar)
        let hidesWindowToolbar = visibility == .hidden && bars.contains(.windowToolbar)
        if !isNavigationBar && !hidesWindowToolbar { _hasNoEffectYet("toolbarVisibility") }
        return ModifierView(content: self) {
            if hidesWindowToolbar { $0.hidesWindowToolbar = true }
            if isNavigationBar, visibility != .automatic { $0.navigationBarHidden = visibility == .hidden }
        }
    }

    func scenePadding(_ edges: Edge.Set = .all) -> ModifierView<Self> {
        padding(edges, 16)
    }

    func scenePadding(_ padding: ScenePadding, edges: Edge.Set = .all) -> ModifierView<Self> {
        _ = padding
        return self.padding(edges, 16)
    }

    nonisolated func textInputAutocapitalization(_ autocapitalization: TextInputAutocapitalization?) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.autocapitalization = autocapitalization?.rawValue
        }
    }

    nonisolated func previewLayout(_ value: PreviewLayout) -> Self {
        _ = value
        return self
    }

    nonisolated func previewDevice(_ value: PreviewDevice?) -> Self {
        _ = value
        return self
    }

    nonisolated func previewContext<C: PreviewContext>(_ value: C) -> Self {
        _ = value
        return self
    }

    nonisolated func previewDisplayName(_ value: String?) -> Self {
        _ = value
        return self
    }

    nonisolated func previewInterfaceOrientation(_ value: InterfaceOrientation) -> Self {
        _ = value
        return self
    }
}

// MARK: - SwiftUI Collection IndexSet Helpers (.onDelete / .onMove) & EditButton

/// Standard SwiftUI `EditButton` that toggles `@Environment(\.editMode)` between `.inactive` and `.active`.
public struct EditButton: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public init() {}

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let nodeID = node.nodeID
        let binding = environment.editMode
        environment.defaultEditModeStorage.observe(nodeID: nodeID) { [weak node] in
            node?.markDirty()
        }
        let editing = binding?.wrappedValue.isEditing == true
        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(
                into: node,
                reconciler: reconciler,
                environment: node.environment,
                modifiers: modifiers
            )
            reconciler.propagateChildAttachmentUpward(from: node)
        }
        var props = WidgetProperties()
        props.title = editing ? "Done" : "Edit"
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .button, properties: props),
            action: {
                if let binding {
                    binding.wrappedValue = binding.wrappedValue.isEditing ? .inactive : .active
                }
            }
        )
    }
}

public struct OnDeleteModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    public let action: (@MainActor (IndexSet) -> Void)?

    nonisolated public init(content: Content, action: (@MainActor (IndexSet) -> Void)?) {
        self.content = content
        self.action = action
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var childEnv = environment
        childEnv.listOnDelete = action
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: childEnv,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct OnMoveModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    public let action: (@MainActor (IndexSet, Int) -> Void)?

    nonisolated public init(content: Content, action: (@MainActor (IndexSet, Int) -> Void)?) {
        self.content = content
        self.action = action
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var childEnv = environment
        childEnv.listOnMove = action
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: childEnv,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public extension RangeReplaceableCollection where Self: MutableCollection, Index == Int {
    mutating func remove(atOffsets offsets: IndexSet) {
        for index in offsets.sorted(by: >) where indices.contains(index) {
            remove(at: index)
        }
    }
}

public extension MutableCollection where Self: RangeReplaceableCollection, Index == Int {
    mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let validSource = source.filter { indices.contains($0) }.sorted()
        guard !validSource.isEmpty else { return }
        let moving = validSource.map { self[$0] }
        let removedBeforeDestination = validSource.filter { $0 < destination }.count
        for index in validSource.reversed() {
            remove(at: index)
        }
        let targetIndex = Swift.max(0, Swift.min(count, destination - removedBeforeDestination))
        insert(contentsOf: moving, at: targetIndex)
    }
}

// MARK: - NavigationViewStyle, Legacy Alert, Toolbar Style Modifiers & TimelineView (strata-g3v)

public protocol NavigationViewStyle: Sendable {}

public struct DefaultNavigationViewStyle: NavigationViewStyle, Equatable, Sendable {
    nonisolated public init() {}
}

public struct StackNavigationViewStyle: NavigationViewStyle, Equatable, Sendable {
    nonisolated public init() {}
}

public struct DoubleColumnNavigationViewStyle: NavigationViewStyle, Equatable, Sendable {
    nonisolated public init() {}
}

public struct ColumnNavigationViewStyle: NavigationViewStyle, Equatable, Sendable {
    nonisolated public init() {}
}

public extension NavigationViewStyle where Self == DefaultNavigationViewStyle {
    static var automatic: DefaultNavigationViewStyle { DefaultNavigationViewStyle() }
}

public extension NavigationViewStyle where Self == StackNavigationViewStyle {
    static var stack: StackNavigationViewStyle { StackNavigationViewStyle() }
}

public extension NavigationViewStyle where Self == ColumnNavigationViewStyle {
    static var columns: ColumnNavigationViewStyle { ColumnNavigationViewStyle() }
}

/// Legacy SwiftUI `Alert` value type for `.alert(isPresented:content:)`.
public struct Alert: @unchecked Sendable {
    public struct Button: @unchecked Sendable {
        public let label: String
        public let role: ButtonRole?
        public let action: (@MainActor () -> Void)?

        nonisolated public static func `default`(_ label: Text, action: (@MainActor () -> Void)? = nil) -> Alert.Button {
            Alert.Button(label: label.content, role: nil, action: action)
        }

        nonisolated public static func cancel(_ label: Text, action: (@MainActor () -> Void)? = nil) -> Alert.Button {
            Alert.Button(label: label.content, role: .cancel, action: action)
        }

        nonisolated public static func cancel(_ action: (@MainActor () -> Void)? = nil) -> Alert.Button {
            Alert.Button(label: "Cancel", role: .cancel, action: action)
        }

        nonisolated public static func destructive(_ label: Text, action: (@MainActor () -> Void)? = nil) -> Alert.Button {
            Alert.Button(label: label.content, role: .destructive, action: action)
        }
    }

    public let title: String
    public let message: String?
    public let buttons: [Alert.Button]

    nonisolated public init(
        title: Text,
        message: Text? = nil,
        dismissButton: Alert.Button? = nil
    ) {
        self.title = title.content
        self.message = message?.content
        self.buttons = [dismissButton ?? .default(Text("OK"))]
    }

    nonisolated public init(
        title: Text,
        message: Text? = nil,
        primaryButton: Alert.Button,
        secondaryButton: Alert.Button
    ) {
        self.title = title.content
        self.message = message?.content
        self.buttons = [primaryButton, secondaryButton]
    }
}

public struct LegacyAlertModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    public let isPresented: Binding<Bool>
    public let alertBuilder: @MainActor () -> Alert

    nonisolated public init(
        content: Content,
        isPresented: Binding<Bool>,
        alertBuilder: @escaping @MainActor () -> Alert
    ) {
        self.content = content
        self.isPresented = isPresented
        self.alertBuilder = alertBuilder
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let presented = isPresented.wrappedValue
        let builtAlert = presented ? reconciler.tracked(node) { alertBuilder() } : nil
        let binding = isPresented
        let buttons = builtAlert?.buttons ?? []
        let msg = builtAlert?.message
        let bridged = content.alert(builtAlert?.title ?? "", isPresented: binding) {
            VStack {
                ForEach(Array(buttons.enumerated()), id: \.offset) { _, btn in
                    Button(btn.label, role: btn.role) {
                        btn.action?()
                    }
                }
            }
        } message: {
            if let msg {
                Text(msg)
            }
        }
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: bridged,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public extension View {
    func navigationViewStyle<S: NavigationViewStyle>(_ style: S) -> some View {
        environment(\.navigationViewIsStack, style is StackNavigationViewStyle)
    }

    func alert(
        isPresented: Binding<Bool>,
        content: @escaping @MainActor () -> Alert
    ) -> LegacyAlertModifierView<Self> {
        LegacyAlertModifierView(content: self, isPresented: isPresented, alertBuilder: content)
    }

    func toolbarColorScheme(
        _ colorScheme: ColorScheme?,
        for bars: ToolbarPlacement...
    ) -> Self {
        _ = (colorScheme, bars)
        _hasNoEffectYet()
        return self
    }

    func disableAutocorrection(_ disable: Bool?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.autocorrectionDisabled = disable }
    }
}

// MARK: - TimelineView & TimelineSchedule

public protocol TimelineSchedule: Sendable {
    typealias Mode = TimelineScheduleMode
    associatedtype Entries: Sequence where Entries.Element == Date
    /// The dates to update at. The first is the one to show at `startDate`, so not after it if there is such a one.
    nonisolated func entries(from startDate: Date, mode: Mode) -> Entries
}

/// Dates with the same time between them.
public struct _EvenDates: Sequence, IteratorProtocol, Sendable {
    private var upcoming: Date
    let interval: TimeInterval

    /// Those that are whole intervals from `origin`, starting with the last one before `date`.
    nonisolated init(from origin: Date, by interval: TimeInterval, at date: Date) {
        self.interval = Swift.max(interval, 0.01)
        let passed = (date.timeIntervalSince(origin) / self.interval).rounded(.down)
        upcoming = origin.addingTimeInterval(Swift.max(passed, 0) * self.interval)
    }

    nonisolated public mutating func next() -> Date? {
        defer { upcoming += interval }
        return upcoming
    }
}

public struct AnimationTimelineSchedule: TimelineSchedule, Equatable, Sendable {
    public let minimumInterval: Double?
    public let paused: Bool

    nonisolated public init(minimumInterval: Double? = nil, paused: Bool = false) {
        self.minimumInterval = minimumInterval
        self.paused = paused
    }

    /// Whether it wants each frame of the display.
    var followsFrames: Bool { !paused && (minimumInterval ?? 0) <= 1 / 60 }

    nonisolated public func entries(from startDate: Date, mode: TimelineScheduleMode) -> _EvenDates {
        _EvenDates(from: startDate, by: paused ? .greatestFiniteMagnitude : minimumInterval ?? 1 / 30, at: startDate)
    }
}

public struct PeriodicTimelineSchedule: TimelineSchedule, Equatable, Sendable {
    public let startDate: Date
    public let interval: TimeInterval

    nonisolated public init(from startDate: Date, by interval: TimeInterval) {
        self.startDate = startDate
        self.interval = interval
    }

    nonisolated public func entries(from startDate: Date, mode: TimelineScheduleMode) -> _EvenDates {
        _EvenDates(from: self.startDate, by: interval, at: startDate)
    }
}

public struct EveryMinuteTimelineSchedule: TimelineSchedule, Equatable, Sendable {
    nonisolated public init() {}

    nonisolated public func entries(from startDate: Date, mode: TimelineScheduleMode) -> _EvenDates {
        _EvenDates(from: Date(timeIntervalSinceReferenceDate: 0), by: 60, at: startDate)
    }
}

public extension TimelineSchedule where Self == AnimationTimelineSchedule {
    static var animation: AnimationTimelineSchedule { AnimationTimelineSchedule() }

    static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule {
        AnimationTimelineSchedule(minimumInterval: minimumInterval, paused: paused)
    }
}

public extension TimelineSchedule where Self == PeriodicTimelineSchedule {
    static func periodic(from startDate: Date, by interval: TimeInterval) -> PeriodicTimelineSchedule {
        PeriodicTimelineSchedule(from: startDate, by: interval)
    }
}

public extension TimelineSchedule where Self == EveryMinuteTimelineSchedule {
    static var everyMinute: EveryMinuteTimelineSchedule { EveryMinuteTimelineSchedule() }
}

public struct TimelineViewDefaultContext: Equatable, Sendable {
    public enum Cadence: Int, Comparable, Hashable, Sendable {
        case live = 0
        case seconds = 1
        case minutes = 2

        public static func < (lhs: Cadence, rhs: Cadence) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    public let date: Date
    public let cadence: Cadence

    nonisolated public init(date: Date = Date(), cadence: Cadence = .live) {
        self.date = date
        self.cadence = cadence
    }
}

public struct TimelineView<Schedule: TimelineSchedule, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let schedule: Schedule
    public let content: @MainActor (TimelineViewDefaultContext) -> Content

    nonisolated public init(
        _ schedule: Schedule,
        @ViewBuilder content: @escaping @MainActor (TimelineViewDefaultContext) -> Content
    ) {
        self.schedule = schedule
        self.content = content
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let cadence: TimelineViewDefaultContext.Cadence = switch schedule {
        case is EveryMinuteTimelineSchedule: .minutes
        case let periodic as PeriodicTimelineSchedule: periodic.interval >= 60 ? .minutes : periodic.interval >= 1 ? .seconds : .live
        default: .live
        }
        let now = Date()
        let animation = schedule as? AnimationTimelineSchedule
        let dates: _TimelineDates
        if let known = node.timeline, let last = known.schedule as? Schedule, SameInputs.areSame(schedule, last) {
            dates = known
            dates.advance(to: now)
        } else {
            node.activeTask?.cancel()
            node.activeTask = nil
            dates = _TimelineDates(schedule, from: now)
            node.timeline = dates
        }
        // The view around it can change in between, perhaps because of this date: the same one then.
        let isBetween = animation?.followsFrames == true ? reconciler.animator.isWaiting(node) : dates.shown?.current == dates.current
        let date = animation == nil ? dates.current : isBetween ? dates.shown?.date ?? now : now
        dates.shown = (date, dates.current)
        let ctx = TimelineViewDefaultContext(date: date, cadence: cadence)
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: reconciler.tracked(node) { content(ctx) },
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])

        if let animation {
            if animation.paused { return }
            if animation.followsFrames {
                if !isBetween { reconciler.animator.requestFrame(for: node, after: animation.minimumInterval ?? 0) }
                return
            }
        }
        guard node.activeTask == nil else { return }
        node.activeTask = Task { @MainActor [weak node] in
            while !Task.isCancelled, let next = dates.next {
                let seconds = min(max(next.timeIntervalSinceNow, 0.001), 86_400)
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                guard !Task.isCancelled, let node else { break }
                guard next <= Date() else { continue }
                dates.advance(to: Date())
                node.markDirty()
            }
        }
    }
}
