import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(CoreTransferable)
@_exported import CoreTransferable
#endif

// Pass 9 SwiftUI drop-in compatibility APIs surfaced by real-world iOS app Android ARM64
// cross-compilation trials (`strata-jgi`):
// - Non-Apple `String(localized:)` + `String.LocalizationValue` (with string interpolation)
// - `PreferenceKey` nil default value (`Value: ExpressibleByNilLiteral`)
// - `Alignment` text-baseline constants
// - `UITextContentType` compatibility alias
// - `ContainerValueKey` & `ContainerValues` (paired with `@Entry`)
// - `View.lineSpacing(_:)` (wired into `WidgetProperties.lineSpacing` and Android Compose `Text`)
// - Classic SwiftUI view modifier aliases: `.edgesIgnoringSafeArea(_:)`, `.colorScheme(_:)`,
//   1-argument `.animation(_:)`, and `.accessibility(identifier:/label:/hint:/value:/hidden:)`

// MARK: - PreferenceKey Nil Default

public extension PreferenceKey where Value: ExpressibleByNilLiteral {
    static var defaultValue: Value { nil }
}

// MARK: - Alignment Text-Baseline Constants

public extension Alignment {
    static let leadingFirstTextBaseline = Alignment(horizontal: .leading, vertical: .firstTextBaseline)
    static let centerFirstTextBaseline = Alignment(horizontal: .center, vertical: .firstTextBaseline)
    static let trailingFirstTextBaseline = Alignment(horizontal: .trailing, vertical: .firstTextBaseline)
    static let leadingLastTextBaseline = Alignment(horizontal: .leading, vertical: .lastTextBaseline)
    static let centerLastTextBaseline = Alignment(horizontal: .center, vertical: .lastTextBaseline)
    static let trailingLastTextBaseline = Alignment(horizontal: .trailing, vertical: .lastTextBaseline)
}

// MARK: - UIKit Text Content Type Compatibility

public typealias UITextContentType = TextContentType

// MARK: - ContainerValueKey & ContainerValues (SwiftUI iOS 18+)

public protocol ContainerValueKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public struct ContainerValues: @unchecked Sendable {
    private var storage: [ObjectIdentifier: Any] = [:]
    internal var layoutValues: [ObjectIdentifier: Any] = [:]
    internal var traits: [ObjectIdentifier: Any] = [:]

    nonisolated public init() {}

    public subscript<K: ContainerValueKey>(key: K.Type) -> K.Value {
        get {
            (storage[ObjectIdentifier(key)] as? K.Value) ?? K.defaultValue
        }
        set {
            storage[ObjectIdentifier(key)] = newValue
        }
    }
}

// MARK: - Typography & Classic SwiftUI View Modifier Aliases

public extension View {
    /// Sets the amount of vertical spacing (in points) between lines of text.
    nonisolated func lineSpacing(_ lineSpacing: CGFloat) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.lineSpacing = Double(lineSpacing)
        }
    }

    /// Classic SwiftUI alias for `.ignoresSafeArea(edges:)`.
    nonisolated func edgesIgnoringSafeArea(_ edges: Edge.Set) -> ModifierView<Self> {
        let reachesTop = edges.contains(.top)
        return ModifierView(content: self) {
            $0.ignoresSafeArea = true
            if reachesTop { $0.ignoresTopSafeArea = true }
        }
    }

    /// Classic SwiftUI alias for `.preferredColorScheme(_:)`.
    nonisolated func colorScheme(_ colorScheme: ColorScheme) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env.colorScheme = colorScheme
        }
    }

    /// Classic 1-argument SwiftUI `.animation(_:)` modifier.
    nonisolated func animation(_ animation: Animation?) -> _TransactionView<Self> {
        _TransactionView(content: self) { if !$0.disablesAnimations { $0.animation = animation } }
    }

    /// Classic SwiftUI `.accessibility(identifier:)` alias.
    nonisolated func accessibility(identifier: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityIdentifier = identifier }
    }

    /// Classic SwiftUI `.accessibility(label:)` alias.
    nonisolated func accessibility(label: Text) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityLabel = label.content }
    }

    /// Classic SwiftUI `.accessibility(hint:)` alias.
    nonisolated func accessibility(hint: Text) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityHint = hint.content }
    }

    /// Classic SwiftUI `.accessibility(value:)` alias.
    nonisolated func accessibility(value: Text) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityValue = value.content }
    }

    /// Classic SwiftUI `.accessibility(hidden:)` alias.
    nonisolated func accessibility(hidden: Bool) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityHidden = hidden }
    }

    /// Sets a custom `ContainerValues` entry on this view (SwiftUI iOS 18+).
    nonisolated func containerValue<V>(
        _ keyPath: WritableKeyPath<ContainerValues, V>,
        _ value: V
    ) -> ContainerValueModifierView<Self> {
        nonisolated(unsafe) let kp = keyPath
        nonisolated(unsafe) let val = value
        return ContainerValueModifierView(content: self) { values in
            values[keyPath: kp] = val
        }
    }
}

// MARK: - Color.RGBColorSpace Initializers

public extension Color {
    enum RGBColorSpace: Hashable, Sendable {
        case sRGB
        case sRGBLinear
        case displayP3
    }

    nonisolated init(
        _ colorSpace: RGBColorSpace,
        red: Double,
        green: Double,
        blue: Double,
        opacity: Double = 1
    ) {
        _ = colorSpace
        self.init(red: red, green: green, blue: blue, opacity: opacity)
    }

    nonisolated init(
        _ colorSpace: RGBColorSpace,
        white: Double,
        opacity: Double = 1
    ) {
        _ = colorSpace
        self.init(white: white, opacity: opacity)
    }

    /// Blends this color toward `rhs` by `fraction` (clamped to `0...1`) (SwiftUI iOS 18+).
    nonisolated func mix(
        with rhs: Color,
        by fraction: Double,
        in colorSpace: Gradient.ColorSpace = .perceptual
    ) -> Color {
        _ = colorSpace
        let t = min(max(fraction, 0.0), 1.0)
        let inv = 1.0 - t
        return Color(
            red: value.red * inv + rhs.value.red * t,
            green: value.green * inv + rhs.value.green * t,
            blue: value.blue * inv + rhs.value.blue * t,
            opacity: value.opacity * inv + rhs.value.opacity * t
        )
    }
}

public extension Gradient {
    enum ColorSpace: Hashable, Sendable {
        case device
        case perceptual
    }
}

// MARK: - InsettableShape & ShadowStyle

public protocol InsettableShape: Shape {
    associatedtype InsetShape: InsettableShape
    nonisolated func inset(by amount: CGFloat) -> Self.InsetShape
}

extension Rectangle: InsettableShape {
    nonisolated public func inset(by amount: CGFloat) -> Rectangle {
        _ = amount
        return self
    }
}

extension RoundedRectangle: InsettableShape {
    nonisolated public func inset(by amount: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: max(0, CGFloat(cornerRadius) - amount))
    }
}

extension Circle: InsettableShape {
    nonisolated public func inset(by amount: CGFloat) -> Circle {
        _ = amount
        return self
    }
}

extension Capsule: InsettableShape {
    nonisolated public func inset(by amount: CGFloat) -> Capsule {
        _ = amount
        return self
    }
}

extension Ellipse: InsettableShape {
    nonisolated public func inset(by amount: CGFloat) -> Ellipse {
        _ = amount
        return self
    }
}

extension ContainerRelativeShape: InsettableShape {
    nonisolated public func inset(by amount: CGFloat) -> ContainerRelativeShape {
        var shape = self
        shape.insetAmount += Double(amount)
        return shape
    }
}

public struct ShadowStyle: Equatable, Hashable, Sendable {
    public enum Kind: String, Equatable, Hashable, Sendable {
        case drop
        case inner
    }

    public let kind: Kind
    public let color: ColorValue
    public let radius: Double
    public let x: Double
    public let y: Double

    nonisolated public init(kind: Kind, color: ColorValue, radius: Double, x: Double = 0, y: Double = 0) {
        self.kind = kind
        self.color = color
        self.radius = radius
        self.x = x
        self.y = y
    }

    nonisolated public static func drop(
        color: Color = Color(red: 0, green: 0, blue: 0, opacity: 0.33),
        radius: CGFloat,
        x: CGFloat = 0,
        y: CGFloat = 0
    ) -> ShadowStyle {
        ShadowStyle(kind: .drop, color: color.value, radius: Double(radius), x: Double(x), y: Double(y))
    }

    nonisolated public static func inner(
        color: Color = Color(red: 0, green: 0, blue: 0, opacity: 0.55),
        radius: CGFloat,
        x: CGFloat = 0,
        y: CGFloat = 0
    ) -> ShadowStyle {
        ShadowStyle(kind: .inner, color: color.value, radius: Double(radius), x: Double(x), y: Double(y))
    }
}

public extension ShapeStyle {
    /// Applies a drop or inner shadow style to a `ShapeStyle`, returning a `ShapeStyle`.
    nonisolated func shadow(_ style: ShadowStyle) -> AnyShapeStyle {
        _ = style
        return AnyShapeStyle(self)
    }
}

// MARK: - SwiftUI iOS 18 Custom Container Views (Subview, SubviewsCollection, SectionCollection)

public struct ContainerValueModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) let transform: (inout ContainerValues) -> Void

    nonisolated public init(content: Content, transform: @escaping (inout ContainerValues) -> Void) {
        self.content = content
        self.transform = transform
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct Subview: _BuiltinView, Identifiable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    /// Where the view is in the code that made it, with the IDs of the `ForEach` elements it is for.
    public struct ID: Hashable, Sendable {
        let path: [IdentityComponent]
    }

    public let id: ID
    public internal(set) var containerValues: ContainerValues
    private let content: AnyView

    @MainActor
    init<V: View>(id: ID, view: V, containerValues: ContainerValues = ContainerValues()) {
        self.id = id
        self.containerValues = containerValues
        self.content = AnyView(view)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct SubviewsCollection: RandomAccessCollection, _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public typealias Element = Subview
    public typealias Index = Int

    let elements: [Subview]

    nonisolated public init(_ elements: [Subview] = []) {
        self.elements = elements
    }

    nonisolated public var startIndex: Int { elements.startIndex }
    nonisolated public var endIndex: Int { elements.endIndex }

    nonisolated public subscript(position: Int) -> Subview {
        elements[position]
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var children: [ViewNode] = []
        for subview in elements {
            let childIdentity = node.identity.appending(.explicit(AnyHashableSendable(subview.id)))
            let existing = node.childrenByIdentity[childIdentity]
            let childNode = reconciler.reconcile(
                view: subview,
                existing: existing,
                identity: childIdentity,
                environment: environment,
                modifiers: modifiers,
                parent: node
            )
            children.append(childNode)
        }
        reconciler.replaceChildren(of: node, with: children)
    }
}

public struct SectionConfiguration: Identifiable {
    public struct ID: Hashable, Sendable {
        let path: [IdentityComponent]
    }

    public let id: ID
    public let header: SubviewsCollection
    public let content: SubviewsCollection
    public let footer: SubviewsCollection
    public let containerValues: ContainerValues

    nonisolated init(
        id: [IdentityComponent],
        header: SubviewsCollection = SubviewsCollection(),
        content: SubviewsCollection = SubviewsCollection(),
        footer: SubviewsCollection = SubviewsCollection(),
        containerValues: ContainerValues = ContainerValues()
    ) {
        self.id = ID(path: id)
        self.header = header
        self.content = content
        self.footer = footer
        self.containerValues = containerValues
    }
}

public struct SectionCollection: RandomAccessCollection {
    public typealias Element = SectionConfiguration
    public typealias Index = Int

    let elements: [SectionConfiguration]

    nonisolated public init(_ elements: [SectionConfiguration] = []) {
        self.elements = elements
    }

    nonisolated public var startIndex: Int { elements.startIndex }
    nonisolated public var endIndex: Int { elements.endIndex }

    nonisolated public subscript(position: Int) -> SectionConfiguration {
        elements[position]
    }
}

/// Gives subviews and sections their IDs. Views that may come and go count as one, so that those
/// after them keep theirs.
struct _PlaceCounter {
    private let prefix: [IdentityComponent]
    private var count = 0

    init(_ prefix: [IdentityComponent] = []) { self.prefix = prefix }

    mutating func next() -> [IdentityComponent] {
        defer { count += 1 }
        return prefix + [.slot(count)]
    }

    /// For what is in the next view.
    mutating func inner(_ part: IdentityComponent) -> _PlaceCounter { _PlaceCounter(next() + [part]) }
}

@MainActor
private protocol _SubviewContainerExtractable {
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    )
}

@MainActor
private protocol _SectionContainerExtractable {
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    )
}

@MainActor
private func _collectSubviews<V: View>(
    from view: V,
    into result: inout [Subview],
    nextID: inout _PlaceCounter,
    inheritedValues: ContainerValues
) {
    if let extractable = view as? _SubviewContainerExtractable {
        extractable._extractSubviews(into: &result, nextID: &nextID, inheritedValues: inheritedValues)
        return
    }
    if view is EmptyView {
        return
    }
    result.append(Subview(id: Subview.ID(path: nextID.next()), view: view, containerValues: inheritedValues))
}

@MainActor
private func _collectSections<V: View>(
    from view: V,
    into result: inout [SectionConfiguration],
    pendingContent: inout [Subview],
    nextSectionID: inout _PlaceCounter,
    nextSubviewID: inout _PlaceCounter,
    inheritedValues: ContainerValues
) {
    if let sectionExtractable = view as? _SectionContainerExtractable {
        sectionExtractable._extractSections(
            into: &result,
            pendingContent: &pendingContent,
            nextSectionID: &nextSectionID,
            nextSubviewID: &nextSubviewID,
            inheritedValues: inheritedValues
        )
        return
    }
    if view is EmptyView {
        return
    }
    _collectSubviews(from: view, into: &pendingContent, nextID: &nextSubviewID, inheritedValues: inheritedValues)
}

@MainActor
func _extractSubviewsCollection<V: View>(from view: V) -> SubviewsCollection {
    var result: [Subview] = []
    var nextID = _PlaceCounter()
    _collectSubviews(from: view, into: &result, nextID: &nextID, inheritedValues: ContainerValues())
    return SubviewsCollection(result)
}

@MainActor
func _extractSectionCollection<V: View>(from view: V) -> SectionCollection {
    var sections: [SectionConfiguration] = []
    var pending: [Subview] = []
    var nextSectionID = _PlaceCounter()
    var nextSubviewID = _PlaceCounter()
    _collectSections(
        from: view,
        into: &sections,
        pendingContent: &pending,
        nextSectionID: &nextSectionID,
        nextSubviewID: &nextSubviewID,
        inheritedValues: ContainerValues()
    )
    if !pending.isEmpty {
        sections.append(SectionConfiguration(id: nextSectionID.next(), content: SubviewsCollection(pending)))
    }
    return SectionCollection(sections)
}

extension TupleView: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        for child in repeat each value {
            _collectSubviews(from: child, into: &result, nextID: &nextID, inheritedValues: inheritedValues)
        }
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        for child in repeat each value {
            _collectSections(
                from: child,
                into: &result,
                pendingContent: &pendingContent,
                nextSectionID: &nextSectionID,
                nextSubviewID: &nextSubviewID,
                inheritedValues: inheritedValues
            )
        }
    }
}

extension Group: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        _collectSubviews(from: content, into: &result, nextID: &nextID, inheritedValues: inheritedValues)
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        _collectSections(
            from: content,
            into: &result,
            pendingContent: &pendingContent,
            nextSectionID: &nextSectionID,
            nextSubviewID: &nextSubviewID,
            inheritedValues: inheritedValues
        )
    }
}

extension OptionalView: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        var inner = nextID.inner(.branch(true))
        if let content {
            _collectSubviews(from: content, into: &result, nextID: &inner, inheritedValues: inheritedValues)
        }
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        var innerSection = nextSectionID.inner(.branch(true)), innerSubview = nextSubviewID.inner(.branch(true))
        if let content {
            _collectSections(
                from: content,
                into: &result,
                pendingContent: &pendingContent,
                nextSectionID: &innerSection,
                nextSubviewID: &innerSubview,
                inheritedValues: inheritedValues
            )
        }
    }
}

extension ConditionalView: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        switch self {
        case .first(let content):
            var inner = nextID.inner(.branch(true))
            _collectSubviews(from: content, into: &result, nextID: &inner, inheritedValues: inheritedValues)
        case .second(let content):
            var inner = nextID.inner(.branch(false))
            _collectSubviews(from: content, into: &result, nextID: &inner, inheritedValues: inheritedValues)
        }
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        switch self {
        case .first(let content):
            var innerSection = nextSectionID.inner(.branch(true)), innerSubview = nextSubviewID.inner(.branch(true))
            _collectSections(
                from: content,
                into: &result,
                pendingContent: &pendingContent,
                nextSectionID: &innerSection,
                nextSubviewID: &innerSubview,
                inheritedValues: inheritedValues
            )
        case .second(let content):
            var innerSection = nextSectionID.inner(.branch(false)), innerSubview = nextSubviewID.inner(.branch(false))
            _collectSections(
                from: content,
                into: &result,
                pendingContent: &pendingContent,
                nextSectionID: &innerSection,
                nextSubviewID: &innerSubview,
                inheritedValues: inheritedValues
            )
        }
    }
}

extension ForEach: _SubviewContainerExtractable, _SectionContainerExtractable {
    /// The elements' IDs. Elements with the same one are told apart by their order.
    private func parts() -> [[IdentityComponent]] {
        var seen: [ID: Int] = [:]
        return data.map { element in
            let id = idProvider(element), count = seen[id, default: 0]
            seen[id] = count + 1
            return [.explicit(AnyHashableSendable(id))] + (count == 0 ? [] : [.slot(count)])
        }
    }

    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        let place = nextID.next()
        for (element, part) in zip(data, parts()) {
            var inner = _PlaceCounter(place + part)
            _collectSubviews(from: content(element), into: &result, nextID: &inner, inheritedValues: inheritedValues)
        }
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        let section = nextSectionID.next(), subview = nextSubviewID.next()
        for (element, part) in zip(data, parts()) {
            var innerSection = _PlaceCounter(section + part), innerSubview = _PlaceCounter(subview + part)
            _collectSections(
                from: content(element),
                into: &result,
                pendingContent: &pendingContent,
                nextSectionID: &innerSection,
                nextSubviewID: &innerSubview,
                inheritedValues: inheritedValues
            )
        }
    }
}

extension ContainerValueModifierView: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        var nextValues = inheritedValues
        transform(&nextValues)
        _collectSubviews(from: content, into: &result, nextID: &nextID, inheritedValues: nextValues)
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        var nextValues = inheritedValues
        transform(&nextValues)
        _collectSections(
            from: content,
            into: &result,
            pendingContent: &pendingContent,
            nextSectionID: &nextSectionID,
            nextSubviewID: &nextSubviewID,
            inheritedValues: nextValues
        )
    }
}

extension Section: _SectionContainerExtractable {
    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout _PlaceCounter,
        nextSubviewID: inout _PlaceCounter,
        inheritedValues: ContainerValues
    ) {
        if !pendingContent.isEmpty {
            result.append(SectionConfiguration(id: nextSectionID.next(), content: SubviewsCollection(pendingContent)))
            pendingContent.removeAll()
        }

        var headerSubviews: [Subview] = []
        if let headerView {
            _collectSubviews(from: headerView, into: &headerSubviews, nextID: &nextSubviewID, inheritedValues: inheritedValues)
        } else if let header, !header.isEmpty {
            headerSubviews.append(Subview(id: Subview.ID(path: nextSubviewID.next()), view: Text(header), containerValues: inheritedValues))
        }

        var bodySubviews: [Subview] = []
        _collectSubviews(from: content, into: &bodySubviews, nextID: &nextSubviewID, inheritedValues: inheritedValues)

        var footerSubviews: [Subview] = []
        if let footerView {
            _collectSubviews(from: footerView, into: &footerSubviews, nextID: &nextSubviewID, inheritedValues: inheritedValues)
        }

        result.append(
            SectionConfiguration(
                id: nextSectionID.next(),
                header: SubviewsCollection(headerSubviews),
                content: SubviewsCollection(bodySubviews),
                footer: SubviewsCollection(footerSubviews),
                containerValues: inheritedValues
            )
        )
    }
}

public extension Group {
    @MainActor
    init<Base: View>(
        subviews view: Base,
        @ViewBuilder transform: @escaping @MainActor (SubviewsCollection) -> Content
    ) {
        let collection = _extractSubviewsCollection(from: view)
        self.init {
            transform(collection)
        }
    }

    @MainActor
    init<Base: View>(
        sections view: Base,
        @ViewBuilder transform: @escaping @MainActor (SectionCollection) -> Content
    ) {
        let collection = _extractSectionCollection(from: view)
        self.init {
            transform(collection)
        }
    }
}

public extension ForEach {
    @MainActor
    init<Base: View>(
        subviews view: Base,
        @ViewBuilder content: @escaping @MainActor (Subview) -> Content
    ) where Data == SubviewsCollection, ID == Subview.ID {
        let collection = _extractSubviewsCollection(from: view)
        self.init(collection, content: content)
    }

    @MainActor
    init<Base: View>(
        sections view: Base,
        @ViewBuilder content: @escaping @MainActor (SectionConfiguration) -> Content
    ) where Data == SectionCollection, ID == SectionConfiguration.ID {
        let collection = _extractSectionCollection(from: view)
        self.init(collection, content: content)
    }
}

// MARK: - SwiftUI Accessibility Completeness

public enum AccessibilityLabeledPairRole: Hashable, Sendable {
    case label
    case content
}

public struct AccessibilityCustomContentKey: Hashable, Sendable {
    public let label: String
    public let id: String

    nonisolated public init(_ label: String, id: String? = nil) {
        self.label = label
        self.id = id ?? label
    }

    nonisolated public init(_ label: Text, id: String? = nil) {
        self.label = label.content
        self.id = id ?? label.content
    }
}

public enum AXCustomContent {
    public enum Importance: Int, Hashable, Sendable {
        case `default` = 0
        case high = 1
    }
}

public struct AccessibilityTechnologies: OptionSet, Hashable, Sendable {
    public let rawValue: UInt32
    nonisolated public init(rawValue: UInt32) { self.rawValue = rawValue }

    nonisolated public static let voiceOver = AccessibilityTechnologies(rawValue: 1 << 0)
    nonisolated public static let switchControl = AccessibilityTechnologies(rawValue: 1 << 1)
}

@MainActor
private final class AccessibilityFocusBacking<Value: Hashable> {
    var value: Value
    var onDidSet: (() -> Void)?

    init(initialValue: Value) {
        self.value = initialValue
    }

    func set(_ newValue: Value) {
        guard value != newValue else { return }
        value = newValue
        onDidSet?()
    }
}

@MainActor
private final class AccessibilityFocusLocation<Value: Hashable> {
    var backing: AccessibilityFocusBacking<Value>

    init(initialValue: Value) {
        self.backing = AccessibilityFocusBacking(initialValue: initialValue)
    }
}

@propertyWrapper
@MainActor
public struct AccessibilityFocusState<Value: Hashable>: StatePropertyInstallable {
    @MainActor @propertyWrapper
    public struct Binding {
        let get: @MainActor () -> Value
        let set: @MainActor (Value) -> Void

        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }

        public var projectedValue: Self { self }
    }

    private let location: AccessibilityFocusLocation<Value>

    public init() where Value == Bool {
        self.location = AccessibilityFocusLocation(initialValue: false)
    }

    public init<T: Hashable>() where Value == T? {
        self.location = AccessibilityFocusLocation(initialValue: nil)
    }

    public init(for technologies: AccessibilityTechnologies) where Value == Bool {
        _ = technologies
        self.location = AccessibilityFocusLocation(initialValue: false)
    }

    public init<T: Hashable>(for technologies: AccessibilityTechnologies) where Value == T? {
        _ = technologies
        self.location = AccessibilityFocusLocation(initialValue: nil)
    }

    public var wrappedValue: Value {
        get { location.backing.value }
        nonmutating set { location.backing.set(newValue) }
    }

    public var projectedValue: AccessibilityFocusState<Value>.Binding {
        let loc = location
        return Binding(
            get: { loc.backing.value },
            set: { loc.backing.set($0) }
        )
    }

    func installState(into node: ViewNode, slot: Int) {
        if let existing = node.stateBackings[slot] as? AccessibilityFocusBacking<Value> {
            location.backing = existing
        } else {
            let backing = location.backing
            backing.onDidSet = { [weak node] in
                node?.markDirty()
            }
            node.stateBackings[slot] = backing
        }
    }
}

public extension View {
    nonisolated func accessibilityLabel(_ label: Text) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityLabel = label.content }
    }

    nonisolated func accessibilityHint(_ hint: Text) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityHint = hint.content }
    }

    nonisolated func accessibilityValue(_ value: Text) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityValue = value.content }
    }

    nonisolated func accessibilityLabeledPair<ID: Hashable>(
        role: AccessibilityLabeledPairRole,
        id: ID,
        in namespace: Namespace.ID
    ) -> Self {
        _ = (role, id, namespace)
        return self
    }

    nonisolated func accessibilityLinkedGroup<ID: Hashable>(
        id: ID,
        in namespace: Namespace.ID
    ) -> Self {
        _ = (id, namespace)
        return self
    }

    @_disfavoredOverload
    nonisolated func accessibilityCustomContent(
        _ label: String,
        _ value: String,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (label, value, importance)
        _hasNoEffectYet()
        return self
    }

    nonisolated func accessibilityCustomContent(
        _ label: Text,
        _ value: Text,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (label, value, importance)
        _hasNoEffectYet()
        return self
    }

    nonisolated func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey,
        _ value: String,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (key, value, importance)
        _hasNoEffectYet()
        return self
    }

    nonisolated func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey,
        _ value: Text?,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (key, value, importance)
        _hasNoEffectYet()
        return self
    }

    nonisolated func accessibilityIgnoresInvertColors(_ active: Bool = true) -> Self {
        _ = active
        return self
    }

    /// Without a screen reader the state goes back to false.
    func accessibilityFocused(_ condition: AccessibilityFocusState<Bool>.Binding) -> ModifierView<Self> {
        _accessibilityAction(.focus, name: "\(condition.wrappedValue)") { condition.wrappedValue = $0 }
    }

    func accessibilityFocused<Value: Hashable>(
        _ binding: AccessibilityFocusState<Value>.Binding,
        equals value: Value
    ) -> ModifierView<Self> {
        _accessibilityAction(.focus, name: "\(binding.wrappedValue == value)") { isFocused in
            if isFocused {
                binding.wrappedValue = value
            } else if binding.wrappedValue == value, let none = (Value.self as? any ExpressibleByNilLiteral.Type)?.init(nilLiteral: ()) as? Value {
                binding.wrappedValue = none
            }
        }
    }

    @_disfavoredOverload
    nonisolated func accessibilityRotor<EntryModel: Identifiable>(
        _ label: String,
        entries: [EntryModel],
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        _ = (label, entries, entryLabel)
        _hasNoEffectYet()
        return self
    }

    @_disfavoredOverload
    nonisolated func accessibilityRotor<EntryModel, ID: Hashable>(
        _ label: String,
        entries: [EntryModel],
        entryID: KeyPath<EntryModel, ID>,
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        _ = (label, entries, entryID, entryLabel)
        _hasNoEffectYet()
        return self
    }

    nonisolated func accessibilityRotor<EntryModel: Identifiable>(
        _ label: Text,
        entries: [EntryModel],
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        _ = (label, entries, entryLabel)
        _hasNoEffectYet()
        return self
    }

    nonisolated func speechSpellsOutCharacters(_ value: Bool = true) -> Self {
        _ = value
        return self
    }

    nonisolated func speechAdjustedPitch(_ value: Double) -> Self {
        _ = value
        return self
    }

    nonisolated func speechAlwaysIncludesPunctuation(_ value: Bool = true) -> Self {
        _ = value
        return self
    }

    nonisolated func speechAnnouncementsQueued(_ value: Bool = true) -> Self {
        _ = value
        return self
    }

    nonisolated func accessibilityTextContentType(_ value: AccessibilityTextContentType) -> Self {
        _ = value
        return self
    }

    /// Android's screen reader has headings, but no levels of them.
    nonisolated func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.accessibilityTraits = ($0.accessibilityTraits ?? []).union(.isHeader)
            $0.headingLevel = level == .unspecified ? nil : Int(level.rawValue)
        }
    }
}

public enum AccessibilityHeadingLevel: UInt, Equatable, Hashable, Sendable {
    case unspecified = 0
    case h1 = 1
    case h2 = 2
    case h3 = 3
    case h4 = 4
    case h5 = 5
    case h6 = 6
}

public struct AccessibilityTextContentType: Equatable, Hashable, Sendable {
    public let name: String
    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let plain = AccessibilityTextContentType("plain")
    nonisolated public static let console = AccessibilityTextContentType("console")
    nonisolated public static let fileSystem = AccessibilityTextContentType("fileSystem")
    nonisolated public static let messaging = AccessibilityTextContentType("messaging")
    nonisolated public static let narrative = AccessibilityTextContentType("narrative")
    nonisolated public static let sourceCode = AccessibilityTextContentType("sourceCode")
    nonisolated public static let spreadsheet = AccessibilityTextContentType("spreadsheet")
    nonisolated public static let wordProcessing = AccessibilityTextContentType("wordProcessing")
}

// MARK: - Modern iOS 17-26 Mobile & Multiplatform Modifiers

public struct ScrollEdgeEffectStyle: Equatable, Hashable, Sendable {
    public let name: String
    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let automatic = ScrollEdgeEffectStyle("automatic")
    nonisolated public static let soft = ScrollEdgeEffectStyle("soft")
    nonisolated public static let hard = ScrollEdgeEffectStyle("hard")
}

public struct ToolbarDefaultItemKind: Equatable, Hashable, Sendable {
    public let name: String
    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let title = ToolbarDefaultItemKind("title")
    nonisolated public static let sidebarToggle = ToolbarDefaultItemKind("sidebarToggle")
}

public struct ToolbarRole: Equatable, Hashable, Sendable {
    public let name: String
    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let automatic = ToolbarRole("automatic")
    nonisolated public static let navigationStack = ToolbarRole("navigationStack")
    nonisolated public static let browser = ToolbarRole("browser")
    nonisolated public static let editor = ToolbarRole("editor")
}

public struct MatchedTransitionSourceConfiguration: Sendable {
    nonisolated public init() {}
}

public struct NavigationTransition: Sendable {
    public let name: String
    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let automatic = NavigationTransition("automatic")
    nonisolated public static func zoom(sourceID: some Hashable, in namespace: Namespace.ID) -> NavigationTransition {
        _ = (sourceID, namespace)
        return NavigationTransition("zoom")
    }
}

public extension View {
    nonisolated func backgroundExtensionEffect() -> Self {
        self
    }

    nonisolated func scrollEdgeEffectStyle(_ style: ScrollEdgeEffectStyle?, for edges: Edge.Set) -> Self {
        _ = (style, edges)
        return self
    }

    nonisolated func toolbar(removing defaultItemKind: ToolbarDefaultItemKind?) -> ModifierView<Self> {
        ModifierView(content: self) { if defaultItemKind == .sidebarToggle { $0.removesSidebarToggle = true } }
    }

    nonisolated func toolbarRole(_ role: ToolbarRole) -> Self {
        _ = role
        return self
    }

    nonisolated func containerRelativeFrame(
        _ axes: Axis.Set,
        alignment: Alignment = .center
    ) -> _ContainerRelativeFrameView<Self> {
        _ContainerRelativeFrameView(
            content: self,
            axes: axes,
            alignment: alignment,
            sizer: { dim, _ in dim }
        )
    }

    nonisolated func containerRelativeFrame(
        _ axes: Axis.Set,
        count: Int,
        span: Int = 1,
        spacing: CGFloat,
        alignment: Alignment = .center
    ) -> _ContainerRelativeFrameView<Self> {
        let safeCount = max(1, count)
        let safeSpan = max(1, span)
        return _ContainerRelativeFrameView(
            content: self,
            axes: axes,
            alignment: alignment,
            sizer: { dim, _ in
                let totalSpacing = spacing * CGFloat(max(0, safeCount - 1))
                let unit = max(0, (dim - totalSpacing) / CGFloat(safeCount))
                return unit * CGFloat(safeSpan) + spacing * CGFloat(max(0, safeSpan - 1))
            }
        )
    }

    nonisolated func containerRelativeFrame(
        _ axes: Axis.Set,
        alignment: Alignment = .center,
        _ length: @escaping @Sendable (CGFloat, Axis) -> CGFloat
    ) -> _ContainerRelativeFrameView<Self> {
        _ContainerRelativeFrameView(
            content: self,
            axes: axes,
            alignment: alignment,
            sizer: length
        )
    }

    nonisolated func matchedTransitionSource(
        id: some Hashable,
        in namespace: Namespace.ID
    ) -> Self {
        _ = (id, namespace)
        _hasNoEffectYet()
        return self
    }

    nonisolated func matchedTransitionSource(
        id: some Hashable,
        in namespace: Namespace.ID,
        configuration: (MatchedTransitionSourceConfiguration) -> MatchedTransitionSourceConfiguration
    ) -> Self {
        _ = (id, namespace, configuration)
        _hasNoEffectYet()
        return self
    }

    nonisolated func navigationTransition(_ style: NavigationTransition) -> Self {
        _ = style
        _hasNoEffectYet()
        return self
    }

    /// Scoped animation modifier (SwiftUI iOS 17+): applies `body` to a placeholder representing `self`.
    @MainActor
    func animation<V: View>(
        _ animation: Animation?,
        @ViewBuilder body: (PlaceholderContentView<Self>) -> V
    ) -> _TransactionView<V> {
        _TransactionView(content: body(PlaceholderContentView(self))) { if !$0.disablesAnimations { $0.animation = animation } }
    }

    nonisolated func fontWidth(_ width: Font.Width?) -> Self {
        _ = width
        _hasNoEffectYet()
        return self
    }

    /// Generic `Transferable`/custom-payload `.draggable` overload for non-String/URL drag sources.
    @_disfavoredOverload
    nonisolated func draggable<T>(_ payload: @autoclosure @escaping () -> T) -> ModifierView<Self> {
        let description = String(describing: payload())
        return ModifierView(content: self) { $0.dragPayload = description }
    }

    @_disfavoredOverload
    nonisolated func draggable<T, V: View>(
        _ payload: @autoclosure @escaping () -> T,
        @ViewBuilder preview: () -> V
    ) -> ModifierView<Self> {
        _ = preview
        let description = String(describing: payload())
        return ModifierView(content: self) { $0.dragPayload = description }
    }
}

// MARK: - Default Custom Shape Body, Animatable, PlaceholderContentView, Font.Width & LocalizedStringResource

public struct _CustomShapeView<S: Shape>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let shape: S

    public init(shape: S) {
        self.shape = shape
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if shape.isDrawn(in: modifiers.frame) {
            _ShapeDrawing(path: { shape.path(in: $0) }, fill: modifiers.foregroundColor ?? environment.foregroundColor ?? .primary)
                .reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        var props = WidgetProperties()
        props.shapeKind = shape.shapeKind
        props.cornerRadius = shape.shapeCornerRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public struct PlaceholderContentView<Value>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let content: AnyView

    @MainActor
    public init<V: View>(_ view: V) {
        self.content = AnyView(view)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public extension Font {
    struct Width: Equatable, Hashable, Sendable {
        public let value: CGFloat
        nonisolated public init(_ value: CGFloat) { self.value = value }

        nonisolated public static let compressed = Width(-0.5)
        nonisolated public static let condensed = Width(-0.25)
        nonisolated public static let standard = Width(0.0)
        nonisolated public static let expanded = Width(0.25)
    }

    nonisolated func smallCaps() -> Font { self }
    nonisolated func lowercaseSmallCaps() -> Font { self }
    nonisolated func uppercaseSmallCaps() -> Font { self }
    nonisolated func width(_ width: Font.Width) -> Font {
        _ = width
        return self
    }
}

#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
/// Cross-platform `LocalizedStringResource` compatibility type for non-Apple SwiftUI targets.
public struct LocalizedStringResource: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Equatable, Hashable, Sendable {
    public let key: String
    public let defaultValue: String.LocalizationValue
    public let table: String?
    public let locale: Locale
    public let bundle: BundleDescription

    public enum BundleDescription: Equatable, Hashable, Sendable {
        case main
        case forClass(String)
        case atURL(URL)
    }

    nonisolated public init(
        _ keyAndValue: String.LocalizationValue,
        table: String? = nil,
        locale: Locale = .current,
        bundle: BundleDescription = .main,
        comment: StaticString? = nil
    ) {
        _ = comment
        self.key = keyAndValue.key
        self.defaultValue = keyAndValue
        self.table = table
        self.locale = locale
        self.bundle = bundle
    }

    nonisolated public init(
        _ key: StaticString,
        defaultValue: String.LocalizationValue,
        table: String? = nil,
        locale: Locale = .current,
        bundle: BundleDescription = .main,
        comment: StaticString? = nil
    ) {
        _ = comment
        self.key = "\(key)"
        self.defaultValue = defaultValue
        self.table = table
        self.locale = locale
        self.bundle = bundle
    }

    nonisolated public init(stringLiteral value: String) {
        self.init(String.LocalizationValue(stringLiteral: value))
    }

    nonisolated public init(stringInterpolation: String.LocalizationValue.StringInterpolation) {
        self.init(String.LocalizationValue(stringInterpolation: stringInterpolation))
    }
}

public extension String {
    nonisolated init(localized resource: LocalizedStringResource) {
        let roots: [String]? = switch resource.bundle {
        case .main, .forClass: nil
        case .atURL(let url): Bundle(url: url).map(Localization.roots(of:))
        }
        self = Localization.string(
            LocalizedFormat(verbatim: resource.key), default: resource.defaultValue.format, table: resource.table, roots: roots
        )
    }
}
#endif

public extension Text {
    @_disfavoredOverload
    nonisolated init(_ resource: LocalizedStringResource) {
        self.init(String(localized: resource))
    }
}

public struct SharePreview<PreviewImage, PreviewIcon> {
    public let title: String

    @_disfavoredOverload
    nonisolated public init(_ title: String, image: PreviewImage, icon: PreviewIcon) {
        _ = (image, icon)
        self.title = title
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, image: PreviewImage) where PreviewIcon == Never {
        _ = image
        self.title = title
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, icon: PreviewIcon) where PreviewImage == Never {
        _ = icon
        self.title = title
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String) where PreviewImage == Never, PreviewIcon == Never {
        self.title = title
    }

    nonisolated public init(_ title: Text, image: PreviewImage, icon: PreviewIcon) {
        _ = (image, icon)
        self.title = title.content
    }

    nonisolated public init(_ title: Text, image: PreviewImage) where PreviewIcon == Never {
        _ = image
        self.title = title.content
    }

    @_disfavoredOverload
    nonisolated public init(_ title: LocalizedStringResource, image: PreviewImage, icon: PreviewIcon) {
        _ = (image, icon)
        self.title = String(localized: title)
    }

    @_disfavoredOverload
    nonisolated public init(_ title: LocalizedStringResource, image: PreviewImage) where PreviewIcon == Never {
        _ = image
        self.title = String(localized: title)
    }

    @_disfavoredOverload
    nonisolated public init(_ title: LocalizedStringResource, icon: PreviewIcon) where PreviewImage == Never {
        _ = icon
        self.title = String(localized: title)
    }

    @_disfavoredOverload
    nonisolated public init(_ title: LocalizedStringResource) where PreviewImage == Never, PreviewIcon == Never {
        self.title = String(localized: title)
    }
}

// MARK: - Mask, MeshGradient, VisualEffect, ScrollTransition & ScrollTargetBehavior

public struct MeshGradient: View, ShapeStyle, Sendable {
    public let width: Int
    public let height: Int
    public let points: [SIMD2<Float>]
    public let colors: [Color]
    public let background: Color
    public let smoothsColors: Bool
    public let colorSpace: Gradient.ColorSpace

    nonisolated public init(
        width: Int,
        height: Int,
        points: [SIMD2<Float>],
        colors: [Color],
        background: Color = .clear,
        smoothsColors: Bool = true,
        colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.points = points
        self.colors = colors
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }

    nonisolated public var resolvedColorValue: ColorValue? {
        colors.first?.value ?? background.value
    }

    public var body: some View {
        Canvas { context, size in
            let w = Double(size.width)
            let h = Double(size.height)
            guard width >= 2, height >= 2, colors.count >= width * height else {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colors.first ?? background))
                return
            }
            let subSteps = 4
            let cols = (width - 1) * subSteps
            let rows = (height - 1) * subSteps
            let cellW = w / Double(cols)
            let cellH = h / Double(rows)
            for r in 0..<rows {
                let v = (Double(r) + 0.5) / Double(rows) * Double(height - 1)
                let r0 = min(height - 2, Int(v))
                let ty = v - Double(r0)
                for c in 0..<cols {
                    let u = (Double(c) + 0.5) / Double(cols) * Double(width - 1)
                    let c0 = min(width - 2, Int(u))
                    let tx = u - Double(c0)
                    let c00 = colors[r0 * width + c0].value
                    let c10 = colors[r0 * width + c0 + 1].value
                    let c01 = colors[(r0 + 1) * width + c0].value
                    let c11 = colors[(r0 + 1) * width + c0 + 1].value
                    let red = (1 - tx) * (1 - ty) * c00.red + tx * (1 - ty) * c10.red + (1 - tx) * ty * c01.red + tx * ty * c11.red
                    let green = (1 - tx) * (1 - ty) * c00.green + tx * (1 - ty) * c10.green + (1 - tx) * ty * c01.green + tx * ty * c11.green
                    let blue = (1 - tx) * (1 - ty) * c00.blue + tx * (1 - ty) * c10.blue + (1 - tx) * ty * c01.blue + tx * ty * c11.blue
                    let alpha = (1 - tx) * (1 - ty) * c00.opacity + tx * (1 - ty) * c10.opacity + (1 - tx) * ty * c01.opacity + tx * ty * c11.opacity
                    let rect = CGRect(x: Double(c) * cellW, y: Double(r) * cellH, width: cellW + 0.75, height: cellH + 0.75)
                    context.fill(Path(rect), with: .color(Color(red: red, green: green, blue: blue, opacity: alpha)))
                }
            }
        }
    }
}

public struct _ContainerRelativeFrameView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let axes: Axis.Set
    let alignment: Alignment
    let sizer: @Sendable (CGFloat, Axis) -> CGFloat

    nonisolated public init(
        content: Content,
        axes: Axis.Set,
        alignment: Alignment,
        sizer: @escaping @Sendable (CGFloat, Axis) -> CGFloat
    ) {
        self.content = content
        self.axes = axes
        self.alignment = alignment
        self.sizer = sizer
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var nextModifiers = modifiers
        var frame = nextModifiers.frame ?? FrameConstraints(alignment: alignment)
        if axes.contains(.horizontal) {
            frame.width = Double(max(0, sizer(environment.viewportWidth, .horizontal)))
        }
        if axes.contains(.vertical) {
            frame.height = Double(max(0, sizer(environment.viewportHeight, .vertical)))
        }
        frame.alignment = alignment
        nextModifiers.frame = frame

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: nextModifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public protocol VisualEffect: Sendable {
    var _recordedOpacity: Double? { get }
    var _recordedScaleX: Double? { get }
    var _recordedScaleY: Double? { get }
    var _recordedOffsetX: Double? { get }
    var _recordedOffsetY: Double? { get }
    var _recordedBlurRadius: Double? { get }
    var _recordedRotationDegrees: Double? { get }
    var _recordedRotationX: Double? { get }
    var _recordedRotationY: Double? { get }
    var _recordedColorEffects: [_ColorEffect] { get }
}

public extension VisualEffect {
    var _recordedOpacity: Double? { nil }
    var _recordedScaleX: Double? { nil }
    var _recordedScaleY: Double? { nil }
    var _recordedOffsetX: Double? { nil }
    var _recordedOffsetY: Double? { nil }
    var _recordedBlurRadius: Double? { nil }
    var _recordedRotationDegrees: Double? { nil }
    var _recordedRotationX: Double? { nil }
    var _recordedRotationY: Double? { nil }
    var _recordedColorEffects: [_ColorEffect] { [] }
}

public struct EmptyVisualEffect: VisualEffect, Sendable {
    public var _recordedOpacity: Double?
    public var _recordedScaleX: Double?
    public var _recordedScaleY: Double?
    public var _recordedOffsetX: Double?
    public var _recordedOffsetY: Double?
    public var _recordedBlurRadius: Double?
    public var _recordedRotationDegrees: Double?
    public var _recordedRotationX: Double?
    public var _recordedRotationY: Double?
    public var _recordedColorEffects: [_ColorEffect] = []

    nonisolated public init() {}

    /// Part of the way from one effect to another.
    init(from: any VisualEffect, to: any VisualEffect, part: Double) {
        func mixed(_ a: Double?, _ b: Double?, _ usual: Double) -> Double? {
            a == nil && b == nil ? nil : (a ?? usual) + ((b ?? usual) - (a ?? usual)) * part
        }
        _recordedOpacity = mixed(from._recordedOpacity, to._recordedOpacity, 1)
        _recordedScaleX = mixed(from._recordedScaleX, to._recordedScaleX, 1)
        _recordedScaleY = mixed(from._recordedScaleY, to._recordedScaleY, 1)
        _recordedOffsetX = mixed(from._recordedOffsetX, to._recordedOffsetX, 0)
        _recordedOffsetY = mixed(from._recordedOffsetY, to._recordedOffsetY, 0)
        _recordedBlurRadius = mixed(from._recordedBlurRadius, to._recordedBlurRadius, 0)
        _recordedRotationDegrees = mixed(from._recordedRotationDegrees, to._recordedRotationDegrees, 0)
        _recordedRotationX = mixed(from._recordedRotationX, to._recordedRotationX, 0)
        _recordedRotationY = mixed(from._recordedRotationY, to._recordedRotationY, 0)
        let a = from._recordedColorEffects, b = to._recordedColorEffects
        if a.map(\.kind) == b.map(\.kind) {
            _recordedColorEffects = zip(a, b).map { _ColorEffect(kind: $0.kind, amount: $0.amount + ($1.amount - $0.amount) * part) }
        } else {
            _recordedColorEffects = part < 0.5 ? a : b
        }
    }

    nonisolated public func opacity(_ opacity: Double) -> EmptyVisualEffect {
        var copy = self
        copy._recordedOpacity = opacity
        return copy
    }

    nonisolated public func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> EmptyVisualEffect {
        _ = anchor
        var copy = self
        copy._recordedScaleX = Double(s)
        copy._recordedScaleY = Double(s)
        return copy
    }

    nonisolated public func scaleEffect(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> EmptyVisualEffect {
        _ = anchor
        var copy = self
        copy._recordedScaleX = Double(x)
        copy._recordedScaleY = Double(y)
        return copy
    }

    nonisolated public func scaleEffect(_ scale: CGSize, anchor: UnitPoint = .center) -> EmptyVisualEffect {
        _ = anchor
        var copy = self
        copy._recordedScaleX = Double(scale.width)
        copy._recordedScaleY = Double(scale.height)
        return copy
    }

    nonisolated public func offset(x: CGFloat = 0, y: CGFloat = 0) -> EmptyVisualEffect {
        var copy = self
        copy._recordedOffsetX = (copy._recordedOffsetX ?? 0) + Double(x)
        copy._recordedOffsetY = (copy._recordedOffsetY ?? 0) + Double(y)
        return copy
    }

    nonisolated public func offset(_ offset: CGSize) -> EmptyVisualEffect {
        self.offset(x: offset.width, y: offset.height)
    }

    nonisolated public func blur(radius: CGFloat, opaque: Bool = false) -> EmptyVisualEffect {
        _ = opaque
        var copy = self
        copy._recordedBlurRadius = Double(radius)
        return copy
    }

    nonisolated public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> EmptyVisualEffect {
        _ = anchor
        var copy = self
        copy._recordedRotationDegrees = angle.degrees
        return copy
    }

    nonisolated public func rotation3DEffect(
        _ angle: Angle,
        axis: (x: CGFloat, y: CGFloat, z: CGFloat),
        anchor: UnitPoint = .center,
        anchorZ: CGFloat = 0,
        perspective: CGFloat = 1
    ) -> EmptyVisualEffect {
        let length = (axis.x * axis.x + axis.y * axis.y + axis.z * axis.z).squareRoot()
        let degrees = length == 0 ? 0 : angle.degrees / Double(length)
        var copy = self
        copy._recordedRotationX = degrees * Double(axis.x)
        copy._recordedRotationY = degrees * Double(axis.y)
        if axis.z != 0 { copy._recordedRotationDegrees = degrees * Double(axis.z) }
        return copy
    }

    nonisolated public func saturation(_ amount: Double) -> EmptyVisualEffect { adding(.saturation, amount) }

    nonisolated public func brightness(_ amount: Double) -> EmptyVisualEffect { adding(.brightness, amount) }

    nonisolated public func contrast(_ amount: Double) -> EmptyVisualEffect { adding(.contrast, amount) }

    nonisolated public func grayscale(_ amount: Double) -> EmptyVisualEffect { adding(.saturation, 1 - amount) }

    nonisolated public func hueRotation(_ angle: Angle) -> EmptyVisualEffect { adding(.hueRotation, angle.degrees) }

    nonisolated private func adding(_ kind: _ColorEffect.Kind, _ amount: Double) -> EmptyVisualEffect {
        var copy = self
        copy._recordedColorEffects.append(_ColorEffect(kind: kind, amount: amount))
        return copy
    }
}

public enum ScrollTransitionPhase: Equatable, Hashable, Sendable {
    case topLeading
    case identity
    case bottomTrailing

    nonisolated public var isIdentity: Bool {
        self == .identity
    }

    nonisolated public var value: Double {
        switch self {
        case .topLeading: return -1.0
        case .identity: return 0.0
        case .bottomTrailing: return 1.0
        }
    }
}

public struct ScrollTransitionConfiguration: Sendable {
    public let name: String

    nonisolated public init(_ name: String) {
        self.name = name
    }

    nonisolated public static let interactive = ScrollTransitionConfiguration("interactive")
    nonisolated public static let animated = ScrollTransitionConfiguration("animated")
    nonisolated public static let identity = ScrollTransitionConfiguration("identity")

    nonisolated public static func interactive(timingCurve: UnitCurve) -> ScrollTransitionConfiguration {
        _ = timingCurve
        return .interactive
    }

    nonisolated public static func animated(_ animation: Animation = .default) -> ScrollTransitionConfiguration {
        _ = animation
        return .animated
    }

    nonisolated public func animation(_ animation: Animation) -> ScrollTransitionConfiguration {
        _ = animation
        return self
    }

    nonisolated public func threshold(_ threshold: Threshold) -> ScrollTransitionConfiguration {
        _ = threshold
        return self
    }

    public struct Threshold: Sendable {
        nonisolated public static let visible = Threshold()
        nonisolated public static let hidden = Threshold()
        nonisolated public static let centered = Threshold()
        nonisolated public static func visible(_ amount: Double) -> Threshold {
            _ = amount
            return Threshold()
        }
    }
}

public protocol ScrollTargetBehavior: Sendable {}

public struct PagingScrollTargetBehavior: ScrollTargetBehavior, Sendable {
    nonisolated public init() {}
}

public struct ViewAlignedScrollTargetBehavior: ScrollTargetBehavior, Sendable {
    public enum LimitBehavior: Sendable {
        case automatic
        case always
        case alwaysByOne
        case alwaysByFew
        case never
    }

    public let limitBehavior: LimitBehavior

    nonisolated public init(limitBehavior: LimitBehavior = .automatic) {
        self.limitBehavior = limitBehavior
    }
}

public extension ScrollTargetBehavior where Self == PagingScrollTargetBehavior {
    nonisolated static var paging: PagingScrollTargetBehavior { PagingScrollTargetBehavior() }
}

public extension ScrollTargetBehavior where Self == ViewAlignedScrollTargetBehavior {
    nonisolated static var viewAligned: ViewAlignedScrollTargetBehavior { ViewAlignedScrollTargetBehavior() }

    nonisolated static func viewAligned(
        limitBehavior: ViewAlignedScrollTargetBehavior.LimitBehavior
    ) -> ViewAlignedScrollTargetBehavior {
        ViewAlignedScrollTargetBehavior(limitBehavior: limitBehavior)
    }
}

public struct _VisualEffectModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let evaluate: @Sendable (GeometryProxy) -> any VisualEffect
    /// For `.scrollTransition`: the effect at a phase, and the axis if it isn't the scroll view's.
    var scrollEffect: (@Sendable (ScrollTransitionPhase) -> any VisualEffect)?
    var scrollAxis: Axis?

    /// Fades between the effects with how much of the view is hidden.
    private func effect(in container: _ScrollContainer?, _ proxy: GeometryProxy) -> any VisualEffect {
        guard let scrollEffect else { return evaluate(proxy) }
        container?.use()
        let frame = proxy.frame(in: .named(_ScrollContainer.space))
        guard let container, let size = container.size, proxy.source?.isComplete == true else { return scrollEffect(.identity) }
        let isHorizontal = scrollAxis.map { $0 == .horizontal } ?? container.isHorizontal
        let hidden = _ScrollContainer.hiddenPart(of: frame, in: size, isHorizontal: isHorizontal)
        guard hidden != 0 else { return scrollEffect(.identity) }
        return EmptyVisualEffect(from: scrollEffect(.identity), to: scrollEffect(hidden < 0 ? .topLeading : .bottomTrailing), part: abs(hidden))
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        // A host around the view reports its size and place, which the effect doesn't change.
        let source = node.positionSource ?? PositionSource()
        node.positionSource = source
        source.spaces = environment.coordinateSpaces
        source.onChange = { [weak node] in node?.markDirty() }
        source.onFirstUse = { [weak node] in node?.markDirty() }
        source.isBuilding = true
        let resolved = effect(in: environment.scrollContainer, GeometryProxy(size: node.laidOutSize ?? environment.viewportSize, source: source))
        source.isBuilding = false

        var props = WidgetProperties()
        props.gestureKind = "geometry"
        modifiers.applying(to: &props, environment: environment)
        if source.isUsed { props.positionSources = (props.positionSources ?? []) + [source] }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            geometryChanged: { [weak node] size in
                guard let node, node.laidOutSize != size else { return }
                node.laidOutSize = size
                node.markDirty()
            }
        )

        var effects = ModifierContext()
        effects.opacity = resolved._recordedOpacity
        effects.scaleX = resolved._recordedScaleX
        effects.scaleY = resolved._recordedScaleY
        effects.offsetX = resolved._recordedOffsetX
        effects.offsetY = resolved._recordedOffsetY
        effects.blurRadius = resolved._recordedBlurRadius
        effects.rotationDegrees = resolved._recordedRotationDegrees
        effects.rotationX = resolved._recordedRotationX
        effects.rotationY = resolved._recordedRotationY
        if !resolved._recordedColorEffects.isEmpty { effects.colorEffects = resolved._recordedColorEffects }

        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: effects,
            parent: node
        )
        reconciler.attachChildren([child], to: node)

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

public extension View {
    /// Shows this view where `mask` is opaque.
    nonisolated func mask<Mask: View>(alignment: Alignment = .center, @ViewBuilder _ mask: () -> Mask) -> some View {
        #if os(Windows)
        _ = mask
        _hasNoEffectYet()
        return self
        #else
        let layer = ZStack(alignment: alignment, content: mask).foregroundStyle(Color.black)
        return ZStack(alignment: .center, sizedBy: "first", isMask: true) {
            self
            layer.allowsHitTesting(false).accessibilityHidden(true)
        }
        #endif
    }

    @_disfavoredOverload
    nonisolated func mask<Mask: View>(_ mask: Mask) -> some View { self.mask { mask } }

    nonisolated func visualEffect(
        _ effect: @escaping @Sendable (EmptyVisualEffect, GeometryProxy) -> some VisualEffect
    ) -> _VisualEffectModifierView<Self> {
        _VisualEffectModifierView(content: self) { proxy in
            effect(EmptyVisualEffect(), proxy)
        }
    }

    /// The effect grows as the view leaves the visible part of the `ScrollView` around it, whatever
    /// the configuration, except `.identity`.
    nonisolated func scrollTransition(
        _ configuration: ScrollTransitionConfiguration = .interactive,
        axis: Axis? = nil,
        transition: @escaping @Sendable (EmptyVisualEffect, ScrollTransitionPhase) -> some VisualEffect
    ) -> _VisualEffectModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        var view = _VisualEffectModifierView(content: self) { _ in transition(EmptyVisualEffect(), .identity) }
        if configuration.name != "identity" { view.scrollEffect = { transition(EmptyVisualEffect(), $0) } }
        view.scrollAxis = axis
        return view
    }

    /// The views directly in this stack are where a `.viewAligned` scroll view stops.
    /// They are also what `.scrollPosition` tells of.
    nonisolated func scrollTargetLayout(isEnabled: Bool = true) -> some View {
        ModifierView(content: transformEnvironment(\.scrollTargets) { $0.forRows = isEnabled ? $0.forLayout : nil }) {
            $0.isScrollTargetLayout = isEnabled
        }
    }

    /// Where scroll views stop. Of behaviors of an app's own, nothing shows.
    nonisolated func scrollTargetBehavior(_ behavior: some ScrollTargetBehavior) -> ModifierView<Self> {
        let snap: String? = if behavior is PagingScrollTargetBehavior { "paging" } else if behavior is ViewAlignedScrollTargetBehavior { "aligned" } else { nil }
        #if os(Windows)
        _hasNoEffectYet()
        #else
        if snap == nil { _hasNoEffectYet() }
        #endif
        return ModifierView(content: self) { $0.scrollSnap = .some(snap) }
    }

    nonisolated func scrollClipDisabled(_ disabled: Bool = true) -> Self {
        _ = disabled
        _hasNoEffectYet()
        return self
    }
}

// MARK: - Transition / SymbolEffectTransition

public protocol Transition: Sendable {
    var transitionName: String { get }
}

public extension Transition {
    var transitionName: String { String(describing: Self.self) }
}

public struct IdentityTransition: Transition {
    nonisolated public init() {}
    public var transitionName: String { "identity" }
}

public struct OpacityTransition: Transition {
    nonisolated public init() {}
    public var transitionName: String { "opacity" }
}

public struct SlideTransition: Transition {
    nonisolated public init() {}
    public var transitionName: String { "slide" }
}

public struct MoveTransition: Transition {
    public let edge: Edge
    nonisolated public init(edge: Edge) { self.edge = edge }
    public var transitionName: String { "move(\(edge))" }
}

/// Comes in from one edge and leaves at the other, fading.
public struct PushTransition: Transition {
    public let edge: Edge
    nonisolated public init(edge: Edge) { self.edge = edge }
    public var transitionName: String {
        let other: Edge = switch edge {
        case .top: .bottom
        case .bottom: .top
        case .leading: .trailing
        case .trailing: .leading
        }
        return "asymmetric(move(\(edge))+opacity,move(\(other))+opacity)"
    }
}

public struct OffsetTransition: Transition {
    public let offset: CGSize
    nonisolated public init(_ offset: CGSize) { self.offset = offset }
    public var transitionName: String { "offset(\(offset.width),\(offset.height))" }
}

public struct ScaleTransition: Transition {
    public let scale: Double
    public let anchor: UnitPoint
    nonisolated public init(_ scale: Double, anchor: UnitPoint = .center) {
        self.scale = scale
        self.anchor = anchor
    }
    public var transitionName: String { "scale(\(scale),\(anchor.x),\(anchor.y))" }
}

/// Fades and blurs while it grows or shrinks a little.
public struct BlurReplaceTransition: Transition {
    public struct Configuration: Equatable, Sendable {
        let name: String
        /// Leaves smaller, and comes in growing.
        nonisolated public static let downUp = Configuration(name: "downUp")
        /// Leaves larger, and comes in growing.
        nonisolated public static let upUp = Configuration(name: "upUp")
    }

    public let configuration: Configuration
    nonisolated public init(configuration: Configuration) { self.configuration = configuration }
    public var transitionName: String { "blurReplace(\(configuration.name))" }
}

public struct AsymmetricTransition<Insertion: Transition, Removal: Transition>: Transition {
    public let insertion: Insertion
    public let removal: Removal
    nonisolated public init(insertion: Insertion, removal: Removal) {
        self.insertion = insertion
        self.removal = removal
    }
    public var transitionName: String { "asymmetric(\(insertion.transitionName),\(removal.transitionName))" }
}

/// Two transitions at once.
public struct _CombinedTransition<First: Transition, Second: Transition>: Transition {
    let first: First
    let second: Second
    public var transitionName: String { "\(first.transitionName)+\(second.transitionName)" }
}

public extension Transition {
    nonisolated func combined<T: Transition>(with other: T) -> some Transition { _CombinedTransition(first: self, second: other) }
}

public extension Transition where Self == IdentityTransition {
    nonisolated static var identity: IdentityTransition { IdentityTransition() }
}

public extension Transition where Self == OpacityTransition {
    nonisolated static var opacity: OpacityTransition { OpacityTransition() }
}

public extension Transition where Self == SlideTransition {
    nonisolated static var slide: SlideTransition { SlideTransition() }
}

public extension Transition where Self == MoveTransition {
    nonisolated static func move(edge: Edge) -> MoveTransition { MoveTransition(edge: edge) }
}

public extension Transition where Self == PushTransition {
    nonisolated static func push(from edge: Edge) -> PushTransition { PushTransition(edge: edge) }
}

public extension Transition where Self == OffsetTransition {
    nonisolated static func offset(_ offset: CGSize) -> OffsetTransition { OffsetTransition(offset) }
    nonisolated static func offset(x: CGFloat = 0, y: CGFloat = 0) -> OffsetTransition { OffsetTransition(CGSize(width: x, height: y)) }
}

public extension Transition where Self == ScaleTransition {
    nonisolated static var scale: ScaleTransition { ScaleTransition(0) }
    nonisolated static func scale(_ scale: Double, anchor: UnitPoint = .center) -> ScaleTransition { ScaleTransition(scale, anchor: anchor) }
}

public extension Transition where Self == BlurReplaceTransition {
    nonisolated static var blurReplace: BlurReplaceTransition { BlurReplaceTransition(configuration: .downUp) }
    nonisolated static func blurReplace(_ configuration: BlurReplaceTransition.Configuration) -> BlurReplaceTransition {
        BlurReplaceTransition(configuration: configuration)
    }
}

public extension View {
    func transition<T: Transition>(_ transition: T) -> ModifierView<Self> { self.transition(AnyTransition(transition)) }
}

public struct TransitionSymbolEffect: Equatable, Hashable, Sendable {
    public let name: String
    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let appear = TransitionSymbolEffect("appear")
    nonisolated public static let disappear = TransitionSymbolEffect("disappear")
    nonisolated public static let drawOn = TransitionSymbolEffect("drawOn")
    nonisolated public static let drawOff = TransitionSymbolEffect("drawOff")
    nonisolated public static let automatic = TransitionSymbolEffect("automatic")
}

public struct SymbolEffectTransition: Transition, Equatable, Hashable, Sendable {
    public let effect: TransitionSymbolEffect
    public var transitionName: String { "symbolEffect(\(effect.name))" }

    nonisolated public init(_ effect: TransitionSymbolEffect) {
        self.effect = effect
    }
}

public extension Transition where Self == SymbolEffectTransition {
    nonisolated static var symbolEffect: SymbolEffectTransition {
        SymbolEffectTransition(.automatic)
    }

    nonisolated static func symbolEffect(_ effect: TransitionSymbolEffect) -> SymbolEffectTransition {
        SymbolEffectTransition(effect)
    }
}

public extension AnyTransition {
    nonisolated init<T: Transition>(_ transition: T) {
        self.init(name: transition.transitionName)
    }

    nonisolated static func push(from edge: Edge) -> AnyTransition { AnyTransition(PushTransition(edge: edge)) }
    nonisolated static var blurReplace: AnyTransition { AnyTransition(BlurReplaceTransition(configuration: .downUp)) }
}

// MARK: - ToolbarSpacer, toolbarVisibility, PickerStyle structs & LocalizedStringResource Label/Picker/Button

public enum ToolbarSpacerSizing: Equatable, Hashable, Sendable {
    case fixed
    case flexible
}

/// SwiftUI iOS 26 toolbar spacer separating grouped toolbar controls.
public struct ToolbarSpacer: View, ToolbarContent {
    public let sizing: ToolbarSpacerSizing
    public let placement: ToolbarItemPlacement

    nonisolated public init(
        _ sizing: ToolbarSpacerSizing = .flexible,
        placement: ToolbarItemPlacement = .automatic
    ) {
        self.sizing = sizing
        self.placement = placement
    }

    public var body: some View {
        if sizing == .flexible {
            Spacer()
        } else {
            EmptyView()
        }
    }
}

public extension View {
    nonisolated func toolbarVisibility(
        _ visibility: Visibility,
        for bars: ToolbarPlacement...
    ) -> ModifierView<Self> {
        _toolbarVisibility(visibility, for: bars)
    }
}

public extension Label where Title == Text, Icon == Image {
    @_disfavoredOverload
    nonisolated init(_ title: LocalizedStringResource, systemImage: String) {
        self.init(String(localized: title), systemImage: systemImage)
    }

    @_disfavoredOverload
    nonisolated init(_ title: LocalizedStringResource, image: String) {
        self.init(title: { Text(String(localized: title)) }, icon: { Image(image) })
    }
}

public extension Picker {
    @_disfavoredOverload
    nonisolated init(
        _ title: LocalizedStringResource,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(String(localized: title), selection: selection, content: content)
    }
}

public extension Button where LabelView == Text {
    @_disfavoredOverload
    nonisolated init(
        _ title: LocalizedStringResource,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(String(localized: title), role: role, action: action)
    }
}

public extension Button where LabelView == TepCore.Label<Text, Image> {
    @_disfavoredOverload
    nonisolated init(
        _ title: LocalizedStringResource,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(String(localized: title), systemImage: systemImage, role: role, action: action)
    }
}

// MARK: - Search Environment Keys (\.isSearching, \.dismissSearch)

private struct IsSearchingEnvironmentKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

public struct DismissSearchAction: Sendable {
    private let action: @MainActor @Sendable () -> Void

    nonisolated public init(_ action: @escaping @MainActor @Sendable () -> Void = {}) {
        self.action = action
    }

    @MainActor
    public func callAsFunction() {
        action()
    }
}

private struct DismissSearchEnvironmentKey: EnvironmentKey {
    static let defaultValue = DismissSearchAction()
}

public extension EnvironmentValues {
    var isSearching: Bool {
        get { self[IsSearchingEnvironmentKey.self] }
        set { self[IsSearchingEnvironmentKey.self] = newValue }
    }

    var dismissSearch: DismissSearchAction {
        get { self[DismissSearchEnvironmentKey.self] }
        set { self[DismissSearchEnvironmentKey.self] = newValue }
    }
}

// MARK: - Spring, PhaseAnimator & KeyframeAnimator (SwiftUI iOS 17+)

@MainActor
private final class _PhaseAnimatorState {
    var phaseIndex: Int = 0
    var lastTriggerKey: String?
    var hasScheduledCycle: Bool = false
}

public struct PhaseAnimator<Phase: Equatable, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let phases: [Phase]
    private let triggerKey: String?
    nonisolated(unsafe) private let contentBuilder: (Phase) -> Content
    nonisolated(unsafe) private let animationBuilder: (Phase) -> Animation?

    nonisolated public init<C: Sequence>(
        _ phases: C,
        @ViewBuilder content: @escaping (Phase) -> Content,
        animation: @escaping (Phase) -> Animation? = { _ in .default }
    ) where C.Element == Phase {
        self.phases = Array(phases)
        self.triggerKey = nil
        self.contentBuilder = content
        self.animationBuilder = animation
    }

    nonisolated public init<C: Sequence>(
        _ phases: C,
        trigger: some Equatable,
        @ViewBuilder content: @escaping (Phase) -> Content,
        animation: @escaping (Phase) -> Animation? = { _ in .default }
    ) where C.Element == Phase {
        self.phases = Array(phases)
        self.triggerKey = String(describing: trigger)
        self.contentBuilder = content
        self.animationBuilder = animation
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let state: _PhaseAnimatorState
        if let existing = node.stateBackings[92] as? _PhaseAnimatorState {
            state = existing
        } else {
            let created = _PhaseAnimatorState()
            created.lastTriggerKey = triggerKey
            node.stateBackings[92] = created
            state = created
        }

        let phaseCount = phases.count
        if phaseCount > 1 {
            /// How long the animation into each phase takes.
            let waits = phases.map { phase -> UInt64 in
                UInt64(min(max(animationBuilder(phase)?.logicalDuration ?? 0, 0.016), 86_400) * 1_000_000_000)
            }
            if let triggerKey {
                if state.lastTriggerKey != triggerKey {
                    state.lastTriggerKey = triggerKey
                    state.phaseIndex = 1 % phaseCount
                    node.activeTask?.cancel()
                    node.activeTask = Task { @MainActor [weak node, weak reconciler, weak state] in
                        for step in 2...phaseCount {
                            try? await Task.sleep(nanoseconds: waits[step - 1])
                            guard !Task.isCancelled, let node, let reconciler, let state else { return }
                            state.phaseIndex = step % phaseCount
                            node.markDirty()
                            reconciler.flushIfNeeded()
                        }
                    }
                }
            } else if !state.hasScheduledCycle {
                state.hasScheduledCycle = true
                node.activeTask?.cancel()
                node.activeTask = Task { @MainActor [weak node, weak reconciler, weak state] in
                    // The first phase is only where it starts.
                    var wait: UInt64 = 16_000_000
                    while !Task.isCancelled {
                        try? await Task.sleep(nanoseconds: wait)
                        guard !Task.isCancelled, let node, let reconciler, let state else { return }
                        wait = waits[(state.phaseIndex + 1) % phaseCount]
                        state.phaseIndex = (state.phaseIndex + 1) % phaseCount
                        node.markDirty()
                        reconciler.flushIfNeeded()
                    }
                }
            }
        }

        let renderedView: AnyView
        if !phases.isEmpty {
            let currentPhase = phases[state.phaseIndex % phases.count]
            renderedView = AnyView(contentBuilder(currentPhase).animation(animationBuilder(currentPhase)))
        } else {
            renderedView = AnyView(EmptyView())
        }

        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: renderedView,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])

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
    }
}

public protocol KeyframeTrackContent<Value> {
    associatedtype Value
    nonisolated func _add(to segments: inout [_KeyframeSegment<Value>])
}

public struct LinearKeyframe<Value>: KeyframeTrackContent {
    public let to: Value
    public let duration: TimeInterval
    public let timingCurve: UnitCurve

    nonisolated public init(
        _ to: Value,
        duration: TimeInterval,
        timingCurve: UnitCurve = .linear
    ) {
        self.to = to
        self.duration = duration
        self.timingCurve = timingCurve
    }

    nonisolated public func _add(to segments: inout [_KeyframeSegment<Value>]) {
        segments.append(.init(to: to, duration: duration, motion: .curve(timingCurve)))
    }
}

public struct SpringKeyframe<Value>: KeyframeTrackContent {
    public let to: Value
    public let duration: TimeInterval?
    public let spring: Spring
    public let startVelocity: Value?

    nonisolated public init(
        _ to: Value,
        duration: TimeInterval? = nil,
        spring: Spring = .smooth,
        startVelocity: Value? = nil
    ) {
        self.to = to
        self.duration = duration
        self.spring = spring
        self.startVelocity = startVelocity
    }

    nonisolated public func _add(to segments: inout [_KeyframeSegment<Value>]) {
        segments.append(.init(to: to, duration: duration ?? spring.settlingDuration, motion: .spring(spring)))
    }
}

public struct CubicKeyframe<Value>: KeyframeTrackContent {
    public let to: Value
    public let duration: TimeInterval
    public let startVelocity: Value?
    public let endVelocity: Value?

    nonisolated public init(
        _ to: Value,
        duration: TimeInterval,
        startVelocity: Value? = nil,
        endVelocity: Value? = nil
    ) {
        self.to = to
        self.duration = duration
        self.startVelocity = startVelocity
        self.endVelocity = endVelocity
    }

    nonisolated public func _add(to segments: inout [_KeyframeSegment<Value>]) {
        segments.append(.init(to: to, duration: duration, motion: .cubic(startVelocity, endVelocity)))
    }
}

public struct MoveKeyframe<Value>: KeyframeTrackContent {
    public let to: Value

    nonisolated public init(_ to: Value) {
        self.to = to
    }

    nonisolated public func _add(to segments: inout [_KeyframeSegment<Value>]) {
        segments.append(.init(to: to, duration: 0, motion: .curve(.linear)))
    }
}

public struct _CombinedKeyframeTrackContent<First: KeyframeTrackContent, Second: KeyframeTrackContent>: KeyframeTrackContent where First.Value == Second.Value {
    public typealias Value = First.Value
    public let first: First
    public let second: Second

    nonisolated public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }

    nonisolated public func _add(to segments: inout [_KeyframeSegment<Value>]) {
        first._add(to: &segments)
        second._add(to: &segments)
    }
}

public struct _OptionalKeyframeTrackContent<Wrapped: KeyframeTrackContent, Value>: KeyframeTrackContent where Wrapped.Value == Value {
    public let wrapped: Wrapped?

    nonisolated public init(_ wrapped: Wrapped?) {
        self.wrapped = wrapped
    }

    nonisolated public func _add(to segments: inout [_KeyframeSegment<Value>]) { wrapped?._add(to: &segments) }
}

public enum _ConditionalKeyframeTrackContent<First: KeyframeTrackContent, Second: KeyframeTrackContent>: KeyframeTrackContent where First.Value == Second.Value {
    public typealias Value = First.Value
    case first(First)
    case second(Second)

    nonisolated public func _add(to segments: inout [_KeyframeSegment<Value>]) {
        switch self {
        case .first(let content): content._add(to: &segments)
        case .second(let content): content._add(to: &segments)
        }
    }
}

@resultBuilder
public struct KeyframeTrackContentBuilder<Value> {
    nonisolated public static func buildExpression<K: KeyframeTrackContent>(
        _ expression: K
    ) -> K where K.Value == Value {
        expression
    }

    nonisolated public static func buildPartialBlock<K: KeyframeTrackContent>(
        first: K
    ) -> K where K.Value == Value {
        first
    }

    nonisolated public static func buildPartialBlock<K0: KeyframeTrackContent, K1: KeyframeTrackContent>(
        accumulated: K0,
        next: K1
    ) -> _CombinedKeyframeTrackContent<K0, K1> where K0.Value == Value, K1.Value == Value {
        _CombinedKeyframeTrackContent(accumulated, next)
    }

    nonisolated public static func buildOptional<K: KeyframeTrackContent>(
        _ content: K?
    ) -> _OptionalKeyframeTrackContent<K, Value> where K.Value == Value {
        _OptionalKeyframeTrackContent(content)
    }

    nonisolated public static func buildEither<First: KeyframeTrackContent, Second: KeyframeTrackContent>(
        first: First
    ) -> _ConditionalKeyframeTrackContent<First, Second> where First.Value == Value, Second.Value == Value {
        .first(first)
    }

    nonisolated public static func buildEither<First: KeyframeTrackContent, Second: KeyframeTrackContent>(
        second: Second
    ) -> _ConditionalKeyframeTrackContent<First, Second> where First.Value == Value, Second.Value == Value {
        .second(second)
    }
}

public protocol Keyframes {
    associatedtype Value
    nonisolated var _duration: Double { get }
    /// Changes `value` from what it is at the start to what it is at `time`.
    nonisolated func _apply(at time: Double, to value: inout Value)
}

public struct KeyframeTrack<Root, TrackValue, Content: KeyframeTrackContent>: Keyframes where Content.Value == TrackValue {
    public typealias Value = Root

    public let keyPath: WritableKeyPath<Root, TrackValue>?
    public let content: Content

    nonisolated public init(
        _ keyPath: WritableKeyPath<Root, TrackValue>,
        @KeyframeTrackContentBuilder<TrackValue> content: () -> Content
    ) {
        self.keyPath = keyPath
        self.content = content()
    }

    nonisolated public init(
        @KeyframeTrackContentBuilder<Root> content: () -> Content
    ) where TrackValue == Root {
        self.keyPath = nil
        self.content = content()
    }

    nonisolated private var segments: [_KeyframeSegment<TrackValue>] {
        var result: [_KeyframeSegment<TrackValue>] = []
        content._add(to: &result)
        return result
    }

    nonisolated public var _duration: Double { segments.reduce(0) { $0 + $1.duration } }

    nonisolated public func _apply(at time: Double, to value: inout Root) {
        if let keyPath {
            value[keyPath: keyPath] = _KeyframeSegment.value(of: segments, from: value[keyPath: keyPath], at: time)
        } else if let whole = value as? TrackValue,
                  let result = _KeyframeSegment.value(of: segments, from: whole, at: time) as? Root {
            value = result
        }
    }
}

public struct _CombinedKeyframes<First: Keyframes, Second: Keyframes>: Keyframes where First.Value == Second.Value {
    public typealias Value = First.Value
    public let first: First
    public let second: Second

    nonisolated public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }

    nonisolated public var _duration: Double { max(first._duration, second._duration) }

    nonisolated public func _apply(at time: Double, to value: inout Value) {
        first._apply(at: time, to: &value)
        second._apply(at: time, to: &value)
    }
}

@resultBuilder
public struct KeyframesBuilder<Value> {
    /// Keyframes without a track are for the whole value.
    nonisolated public static func buildExpression<K: KeyframeTrackContent>(
        _ expression: K
    ) -> K where K.Value == Value {
        expression
    }

    nonisolated public static func buildPartialBlock<K: KeyframeTrackContent>(
        first: K
    ) -> K where K.Value == Value {
        first
    }

    nonisolated public static func buildPartialBlock<K0: KeyframeTrackContent, K1: KeyframeTrackContent>(
        accumulated: K0,
        next: K1
    ) -> _CombinedKeyframeTrackContent<K0, K1> where K0.Value == Value, K1.Value == Value {
        _CombinedKeyframeTrackContent(accumulated, next)
    }

    nonisolated public static func buildFinalResult<K: KeyframeTrackContent>(
        _ component: K
    ) -> KeyframeTrack<Value, Value, K> where K.Value == Value {
        KeyframeTrack { component }
    }

    nonisolated public static func buildFinalResult<K: Keyframes>(_ component: K) -> K where K.Value == Value {
        component
    }

    nonisolated public static func buildExpression<K: Keyframes>(
        _ expression: K
    ) -> K where K.Value == Value {
        expression
    }

    nonisolated public static func buildPartialBlock<K: Keyframes>(
        first: K
    ) -> K where K.Value == Value {
        first
    }

    nonisolated public static func buildPartialBlock<K0: Keyframes, K1: Keyframes>(
        accumulated: K0,
        next: K1
    ) -> _CombinedKeyframes<K0, K1> where K0.Value == Value, K1.Value == Value {
        _CombinedKeyframes(accumulated, next)
    }
}

@MainActor
private final class _KeyframeAnimatorState {
    var lastTriggerKey: String?
    /// When this round started. Nil while nothing moves.
    var start: Double?
    var isDone = false
}

public struct KeyframeAnimator<Value, KeyframePath: Keyframes, Content: View>: _BuiltinView where KeyframePath.Value == Value {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let initialValue: Value
    nonisolated public let repeating: Bool
    private let triggerKey: String?
    nonisolated(unsafe) private let contentBuilder: (Value) -> Content
    nonisolated(unsafe) private let keyframesBuilder: (Value) -> KeyframePath

    nonisolated public init(
        initialValue: Value,
        repeating: Bool = true,
        @ViewBuilder content: @escaping (Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> KeyframePath
    ) {
        self.initialValue = initialValue
        self.repeating = repeating
        self.triggerKey = nil
        self.contentBuilder = content
        self.keyframesBuilder = keyframes
    }

    nonisolated public init(
        initialValue: Value,
        trigger: some Equatable,
        @ViewBuilder content: @escaping (Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> KeyframePath
    ) {
        self.initialValue = initialValue
        self.repeating = false
        self.triggerKey = String(describing: trigger)
        self.contentBuilder = content
        self.keyframesBuilder = keyframes
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let state: _KeyframeAnimatorState
        if let existing = node.stateBackings[93] as? _KeyframeAnimatorState {
            state = existing
        } else {
            let created = _KeyframeAnimatorState()
            created.lastTriggerKey = triggerKey
            node.stateBackings[93] = created
            state = created
        }

        let animator = reconciler.animator
        if let triggerKey {
            if state.lastTriggerKey != triggerKey {
                state.lastTriggerKey = triggerKey
                state.start = animator.time
            }
        } else if state.start == nil, !state.isDone {
            state.start = animator.time
        }

        var value = initialValue
        if let start = state.start {
            let keyframes = keyframesBuilder(initialValue)
            let duration = keyframes._duration
            var time = animator.time - start
            if triggerKey == nil, repeating, duration > 0 {
                time = time.truncatingRemainder(dividingBy: duration)
            } else if time >= duration {
                // It stays at its last keyframes.
                time = duration
                if triggerKey == nil { state.isDone = true }
            }
            keyframes._apply(at: time, to: &value)
            if time < duration { animator.requestFrame(for: node) }
        }

        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: contentBuilder(value),
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])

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
    }
}

public extension View {
    func phaseAnimator<Phase: Equatable, Content: View>(
        _ phases: some Sequence<Phase>,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phase) -> Content,
        animation: @escaping (Phase) -> Animation? = { _ in .default }
    ) -> PhaseAnimator<Phase, Content> {
        let placeholder = PlaceholderContentView<Self>(self)
        return PhaseAnimator(phases, content: { phase in
            content(placeholder, phase)
        }, animation: animation)
    }

    func phaseAnimator<Phase: Equatable, Content: View>(
        _ phases: some Sequence<Phase>,
        trigger: some Equatable,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phase) -> Content,
        animation: @escaping (Phase) -> Animation? = { _ in .default }
    ) -> PhaseAnimator<Phase, Content> {
        let placeholder = PlaceholderContentView<Self>(self)
        return PhaseAnimator(phases, trigger: trigger, content: { phase in
            content(placeholder, phase)
        }, animation: animation)
    }

    func keyframeAnimator<Value, Content: View, Tracks: Keyframes>(
        initialValue: Value,
        repeating: Bool = true,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> Tracks
    ) -> KeyframeAnimator<Value, Tracks, Content> where Tracks.Value == Value {
        let placeholder = PlaceholderContentView<Self>(self)
        return KeyframeAnimator(
            initialValue: initialValue,
            repeating: repeating,
            content: { value in content(placeholder, value) },
            keyframes: keyframes
        )
    }

    func keyframeAnimator<Value, Content: View, Tracks: Keyframes>(
        initialValue: Value,
        trigger: some Equatable,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> Tracks
    ) -> KeyframeAnimator<Value, Tracks, Content> where Tracks.Value == Value {
        let placeholder = PlaceholderContentView<Self>(self)
        return KeyframeAnimator(
            initialValue: initialValue,
            trigger: trigger,
            content: { value in content(placeholder, value) },
            keyframes: keyframes
        )
    }
}

// MARK: - Search & Presentation Behaviors, UnevenRoundedRectangle, AngularGradient, ControlGroup & Actions

public struct SearchPresentationToolbarBehavior: Equatable, Hashable, Sendable {
    public let rawValue: String

    nonisolated public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    nonisolated public static let automatic = SearchPresentationToolbarBehavior("automatic")
    nonisolated public static let avoidHidingContent = SearchPresentationToolbarBehavior("avoidHidingContent")
}

public struct PresentationBackgroundInteraction: Equatable, Hashable, Sendable {
    public let rawValue: String
    public let detent: PresentationDetent?

    nonisolated public init(_ rawValue: String, detent: PresentationDetent? = nil) {
        self.rawValue = rawValue
        self.detent = detent
    }

    nonisolated public static let automatic = PresentationBackgroundInteraction("automatic")
    nonisolated public static let enabled = PresentationBackgroundInteraction("enabled")
    nonisolated public static let disabled = PresentationBackgroundInteraction("disabled")

    nonisolated public static func enabled(upThrough detent: PresentationDetent) -> PresentationBackgroundInteraction {
        PresentationBackgroundInteraction("enabledUpThrough", detent: detent)
    }
}

public struct PresentationAdaptation: Equatable, Hashable, Sendable {
    public let rawValue: String

    nonisolated public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    nonisolated public static let automatic = PresentationAdaptation("automatic")
    nonisolated public static let none = PresentationAdaptation("none")
    nonisolated public static let popover = PresentationAdaptation("popover")
    nonisolated public static let sheet = PresentationAdaptation("sheet")
    nonisolated public static let fullScreenCover = PresentationAdaptation("fullScreenCover")
}

public extension DynamicProperty {
    mutating func update() {}
}

public extension View {
    nonisolated func searchPresentationToolbarBehavior(
        _ behavior: SearchPresentationToolbarBehavior
    ) -> Self {
        _ = behavior
        return self
    }

    nonisolated func presentationBackgroundInteraction(
        _ interaction: PresentationBackgroundInteraction
    ) -> Self {
        _ = interaction
        _hasNoEffectYet()
        return self
    }

    nonisolated func presentationCompactAdaptation(
        _ adaptation: PresentationAdaptation
    ) -> Self {
        _ = adaptation
        return self
    }

    nonisolated func presentationCompactAdaptation(
        horizontal horizontalAdaptation: PresentationAdaptation,
        vertical verticalAdaptation: PresentationAdaptation
    ) -> Self {
        _ = (horizontalAdaptation, verticalAdaptation)
        return self
    }
}

public struct RectangleCornerRadii: Equatable, Hashable, Sendable {
    public var topLeading: CGFloat
    public var bottomLeading: CGFloat
    public var bottomTrailing: CGFloat
    public var topTrailing: CGFloat

    nonisolated public init(
        topLeading: CGFloat = 0,
        bottomLeading: CGFloat = 0,
        bottomTrailing: CGFloat = 0,
        topTrailing: CGFloat = 0
    ) {
        self.topLeading = topLeading
        self.bottomLeading = bottomLeading
        self.bottomTrailing = bottomTrailing
        self.topTrailing = topTrailing
    }
}

public struct UnevenRoundedRectangle: Shape, InsettableShape, _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let cornerRadii: RectangleCornerRadii
    nonisolated public let style: RoundedCornerStyle

    nonisolated public var shapeKind: String { "roundedRectangle" }
    nonisolated public var shapeCornerRadius: Double? {
        Double(max(cornerRadii.topLeading, cornerRadii.bottomLeading, cornerRadii.bottomTrailing, cornerRadii.topTrailing))
    }

    nonisolated public init(
        cornerRadii: RectangleCornerRadii,
        style: RoundedCornerStyle = .continuous
    ) {
        self.cornerRadii = cornerRadii
        self.style = style
    }

    nonisolated public init(
        topLeadingRadius: CGFloat = 0,
        bottomLeadingRadius: CGFloat = 0,
        bottomTrailingRadius: CGFloat = 0,
        topTrailingRadius: CGFloat = 0,
        style: RoundedCornerStyle = .continuous
    ) {
        self.cornerRadii = RectangleCornerRadii(
            topLeading: topLeadingRadius,
            bottomLeading: bottomLeadingRadius,
            bottomTrailing: bottomTrailingRadius,
            topTrailing: topTrailingRadius
        )
        self.style = style
    }

    nonisolated public func inset(by amount: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            cornerRadii: RectangleCornerRadii(
                topLeading: max(0, cornerRadii.topLeading - amount),
                bottomLeading: max(0, cornerRadii.bottomLeading - amount),
                bottomTrailing: max(0, cornerRadii.bottomTrailing - amount),
                topTrailing: max(0, cornerRadii.topTrailing - amount)
            ),
            style: style
        )
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        let limit = min(rect.width, rect.height) / 2
        func radius(_ value: CGFloat) -> CGFloat { min(max(value, 0), limit) }
        let corners: [(x: CGFloat, y: CGFloat, radius: CGFloat)] = [
            (rect.maxX, rect.minY, radius(cornerRadii.topTrailing)), (rect.maxX, rect.maxY, radius(cornerRadii.bottomTrailing)),
            (rect.minX, rect.maxY, radius(cornerRadii.bottomLeading)), (rect.minX, rect.minY, radius(cornerRadii.topLeading)),
        ]
        var path = Path()
        for (i, corner) in corners.enumerated() {
            let center = CGPoint(
                x: corner.x + (corner.x == rect.minX ? corner.radius : -corner.radius),
                y: corner.y + (corner.y == rect.minY ? corner.radius : -corner.radius)
            )
            let start = Angle(degrees: Double(i - 1) * 90)
            path.addArc(center: center, radius: corner.radius, startAngle: start, endAngle: start + .degrees(90), clockwise: false)
        }
        path.closeSubpath()
        return path
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        _CustomShapeView(shape: self)._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }
}

public struct AngularGradient: _BuiltinView, ShapeStyle, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let gradient: Gradient
    nonisolated public let center: UnitPoint
    nonisolated public let startAngle: Angle
    nonisolated public let endAngle: Angle

    nonisolated public var resolvedColorValue: ColorValue? {
        gradient.stops.first?.color
    }

    nonisolated public init(
        gradient: Gradient,
        center: UnitPoint = .center,
        startAngle: Angle = .zero,
        endAngle: Angle = .degrees(360)
    ) {
        self.gradient = gradient
        self.center = center
        self.startAngle = startAngle
        self.endAngle = endAngle
    }

    nonisolated public init(
        gradient: Gradient,
        center: UnitPoint,
        angle: Angle = .zero
    ) {
        self.gradient = gradient
        self.center = center
        self.startAngle = angle
        self.endAngle = Angle(degrees: angle.degrees + 360)
    }

    nonisolated public init(
        colors: [Color],
        center: UnitPoint = .center,
        startAngle: Angle = .zero,
        endAngle: Angle = .degrees(360)
    ) {
        self.gradient = Gradient(colors: colors)
        self.center = center
        self.startAngle = startAngle
        self.endAngle = endAngle
    }

    nonisolated public init(
        colors: [Color],
        center: UnitPoint,
        angle: Angle = .zero
    ) {
        self.gradient = Gradient(colors: colors)
        self.center = center
        self.startAngle = angle
        self.endAngle = Angle(degrees: angle.degrees + 360)
    }

    nonisolated public init(
        stops: [GradientStop],
        center: UnitPoint = .center,
        startAngle: Angle = .zero,
        endAngle: Angle = .degrees(360)
    ) {
        self.gradient = Gradient(stops: stops)
        self.center = center
        self.startAngle = startAngle
        self.endAngle = endAngle
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let w = modifiers.frame?.width ?? modifiers.frame?.idealWidth ?? 200
        let h = modifiers.frame?.height ?? modifiers.frame?.idealHeight ?? 200
        let cx = w * center.x
        let cy = h * center.y
        let radius = hypot(max(cx, w - cx), max(cy, h - cy)) + 2.0
        let stops = gradient.stops.isEmpty
            ? [GradientStop(color: ColorValue.primary, location: 0), GradientStop(color: ColorValue.primary, location: 1)]
            : gradient.stops
        let slices = 48
        let startRad = startAngle.radians
        let sweepRad = endAngle.radians - startAngle.radians
        var cmds: [CanvasDrawCommand] = []
        cmds.reserveCapacity(slices)
        for i in 0..<slices {
            let t0 = Double(i) / Double(slices)
            let t1 = Double(i + 1) / Double(slices)
            let mid = (t0 + t1) * 0.5
            let color = Self.interpolateColor(stops: stops, at: mid)
            let a0 = startRad + sweepRad * t0
            let a1 = startRad + sweepRad * t1 + 0.01
            var path = Path()
            path.move(to: LayoutPoint(x: cx, y: cy))
            path.addLine(to: LayoutPoint(x: cx + cos(a0) * radius, y: cy + sin(a0) * radius))
            path.addLine(to: LayoutPoint(x: cx + cos(a1) * radius, y: cy + sin(a1) * radius))
            path.closeSubpath()
            cmds.append(.fill(path: path.elements, color: color))
        }
        var props = WidgetProperties()
        props.gradientStops = stops
        props.gradientStart = center
        props.canvasCommands = cmds
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .canvas, properties: props)
        )
    }

    nonisolated private static func interpolateColor(stops: [GradientStop], at t: Double) -> ColorValue {
        guard let first = stops.first else { return .primary }
        guard stops.count > 1 else { return first.color }
        let clamped = max(0.0, min(1.0, t))
        for i in 0..<(stops.count - 1) {
            let a = stops[i]
            let b = stops[i + 1]
            if clamped <= b.location || i == stops.count - 2 {
                let span = max(0.0001, b.location - a.location)
                let f = max(0.0, min(1.0, (clamped - a.location) / span))
                let r = a.color.red + (b.color.red - a.color.red) * f
                let g = a.color.green + (b.color.green - a.color.green) * f
                let bl = a.color.blue + (b.color.blue - a.color.blue) * f
                let al = a.color.opacity + (b.color.opacity - a.color.opacity) * f
                return ColorValue(semantic: .custom, red: r, green: g, blue: bl, opacity: al)
            }
        }
        return stops.last?.color ?? first.color
    }
}

public protocol ControlGroupStyle: Sendable {}

public struct AutomaticControlGroupStyle: ControlGroupStyle, Sendable {
    nonisolated public init() {}
}

public struct NavigationControlGroupStyle: ControlGroupStyle, Sendable {
    nonisolated public init() {}
}

public struct MenuControlGroupStyle: ControlGroupStyle, Sendable {
    nonisolated public init() {}
}

public struct CompactMenuControlGroupStyle: ControlGroupStyle, Sendable {
    nonisolated public init() {}
}

public struct PaletteControlGroupStyle: ControlGroupStyle, Sendable {
    nonisolated public init() {}
}

public extension ControlGroupStyle where Self == AutomaticControlGroupStyle {
    nonisolated static var automatic: AutomaticControlGroupStyle { AutomaticControlGroupStyle() }
}

public extension ControlGroupStyle where Self == NavigationControlGroupStyle {
    nonisolated static var navigation: NavigationControlGroupStyle { NavigationControlGroupStyle() }
}

public extension ControlGroupStyle where Self == MenuControlGroupStyle {
    nonisolated static var menu: MenuControlGroupStyle { MenuControlGroupStyle() }
}

public extension ControlGroupStyle where Self == CompactMenuControlGroupStyle {
    nonisolated static var compactMenu: CompactMenuControlGroupStyle { CompactMenuControlGroupStyle() }
}

public extension ControlGroupStyle where Self == PaletteControlGroupStyle {
    nonisolated static var palette: PaletteControlGroupStyle { PaletteControlGroupStyle() }
}

public struct ControlGroup<Content: View>: View {
    nonisolated(unsafe) public let content: Content

    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    nonisolated public init<Label: View>(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        _ = label
        self.content = content()
    }

    nonisolated public init<S: StringProtocol>(
        _ title: S,
        @ViewBuilder content: () -> Content
    ) {
        _ = title
        self.content = content()
    }

    nonisolated public init<S: StringProtocol>(
        _ title: S,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) {
        _ = (title, systemImage)
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: 8) {
            content
        }
    }
}

public extension View {
    nonisolated func controlGroupStyle<S: ControlGroupStyle>(_ style: S) -> Self {
        _ = style
        _hasNoEffectYet()
        return self
    }
}

// MARK: - DismissWindowAction & RefreshAction Environment Keys

public struct DismissWindowAction: Sendable {
    private let handler: @MainActor @Sendable (_ id: String?, _ value: AnyHashable?) -> Void

    nonisolated public init(
        _ handler: @escaping @MainActor @Sendable (_ id: String?, _ value: AnyHashable?) -> Void = { _, _ in }
    ) {
        self.handler = handler
    }

    @MainActor
    public func callAsFunction() {
        handler(nil, nil)
    }

    @MainActor
    public func callAsFunction(id: String) {
        handler(id, nil)
    }

    @MainActor
    public func callAsFunction<D: Hashable>(value: D) {
        handler(nil, AnyHashable(value))
    }

    @MainActor
    public func callAsFunction<D: Hashable>(id: String, value: D) {
        handler(id, AnyHashable(value))
    }
}

public struct RefreshAction: Sendable {
    private let handler: @Sendable () async -> Void

    nonisolated public init(_ handler: @escaping @Sendable () async -> Void = {}) {
        self.handler = handler
    }

    public func callAsFunction() async {
        await handler()
    }
}

private struct DismissWindowEnvironmentKey: EnvironmentKey {
    static let defaultValue = DismissWindowAction()
}

private struct RefreshEnvironmentKey: EnvironmentKey {
    static let defaultValue: RefreshAction? = nil
}

public extension EnvironmentValues {
    var dismissWindow: DismissWindowAction {
        get { self[DismissWindowEnvironmentKey.self] }
        set { self[DismissWindowEnvironmentKey.self] = newValue }
    }

    var refresh: RefreshAction? {
        get { self[RefreshEnvironmentKey.self] }
        set { self[RefreshEnvironmentKey.self] = newValue }
    }
}

// MARK: - BlendMode & ImageRenderer (strata-bxr)

public enum BlendMode: String, Equatable, Hashable, Sendable, CaseIterable {
    case normal
    case multiply
    case screen
    case overlay
    case darken
    case lighten
    case colorDodge
    case colorBurn
    case softLight
    case hardLight
    case difference
    case exclusion
    case hue
    case saturation
    case color
    case luminosity
    case sourceAtop
    case destinationOver
    case destinationOut
    case plusDarker
    case plusLighter
}

public enum ColorRenderingMode: String, Equatable, Hashable, Sendable {
    case nonLinear
    case linear
    case extendedLinear
}

public extension View {
    /// Mixes the view's colors with what is behind it. On Android; version 9 only knows multiply, screen,
    /// overlay, darken, lighten and plusLighter.
    nonisolated func blendMode(_ blendMode: BlendMode) -> ModifierView<Self> {
        #if !os(Android)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.blendMode = blendMode == .normal ? nil : blendMode.rawValue }
    }
}

// MARK: - Pass 10 Drop-In Parity: Accessibility Env Keys, AccessibilityActionKind, SymbolEffect, fontDesign, Transferable & UndoManager

public enum ColorSchemeContrast: String, Equatable, Hashable, Sendable, CaseIterable {
    case standard
    case increased
}

private struct ColorSchemeContrastKey: EnvironmentKey {
    static let defaultValue: ColorSchemeContrast = .standard
}

private struct AccessibilityVoiceOverEnabledKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct AccessibilityDifferentiateWithoutColorKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct AccessibilityReduceTransparencyKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct AccessibilityInvertColorsKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct AccessibilityShowButtonShapesKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct AccessibilitySwitchControlEnabledKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct AccessibilityEnabledKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct UndoManagerEnvironmentKey: EnvironmentKey {
    static let defaultValue: UndoManager? = nil
}

public extension EnvironmentValues {
    var colorSchemeContrast: ColorSchemeContrast {
        get { self[ColorSchemeContrastKey.self] }
        set { self[ColorSchemeContrastKey.self] = newValue }
    }

    var accessibilityVoiceOverEnabled: Bool {
        get { self[AccessibilityVoiceOverEnabledKey.self] }
        set { self[AccessibilityVoiceOverEnabledKey.self] = newValue }
    }

    var accessibilityDifferentiateWithoutColor: Bool {
        get { self[AccessibilityDifferentiateWithoutColorKey.self] }
        set { self[AccessibilityDifferentiateWithoutColorKey.self] = newValue }
    }

    var accessibilityReduceTransparency: Bool {
        get { self[AccessibilityReduceTransparencyKey.self] }
        set { self[AccessibilityReduceTransparencyKey.self] = newValue }
    }

    var accessibilityInvertColors: Bool {
        get { self[AccessibilityInvertColorsKey.self] }
        set { self[AccessibilityInvertColorsKey.self] = newValue }
    }

    var accessibilityShowButtonShapes: Bool {
        get { self[AccessibilityShowButtonShapesKey.self] }
        set { self[AccessibilityShowButtonShapesKey.self] = newValue }
    }

    var accessibilitySwitchControlEnabled: Bool {
        get { self[AccessibilitySwitchControlEnabledKey.self] }
        set { self[AccessibilitySwitchControlEnabledKey.self] = newValue }
    }

    var accessibilityEnabled: Bool {
        get { self[AccessibilityEnabledKey.self] }
        set { self[AccessibilityEnabledKey.self] = newValue }
    }

    var undoManager: UndoManager? {
        get { self[UndoManagerEnvironmentKey.self] }
        set { self[UndoManagerEnvironmentKey.self] = newValue }
    }
}

public struct AccessibilityActionKind: Equatable, Hashable, Sendable {
    public let name: String

    nonisolated public init(named name: String) {
        self.name = name
    }

    nonisolated public init(named name: Text) {
        self.name = name.content
    }

    nonisolated public static let `default` = AccessibilityActionKind(named: "default")
    nonisolated public static let escape = AccessibilityActionKind(named: "escape")
    nonisolated public static let magicTap = AccessibilityActionKind(named: "magicTap")
}

public struct SymbolEffectOptions: Equatable, Hashable, Sendable {
    public let name: String

    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let `default` = SymbolEffectOptions("default")
    nonisolated public static let repeating = SymbolEffectOptions("repeating")
    nonisolated public static let nonRepeating = SymbolEffectOptions("nonRepeating")

    nonisolated public static func `repeat`(_ count: Int) -> SymbolEffectOptions {
        SymbolEffectOptions("repeat(\(count))")
    }

    nonisolated public static func speed(_ speed: Double) -> SymbolEffectOptions {
        SymbolEffectOptions("speed(\(speed))")
    }

    nonisolated public var repeating: SymbolEffectOptions { .repeating }
    nonisolated public var nonRepeating: SymbolEffectOptions { .nonRepeating }
    nonisolated public func speed(_ speed: Double) -> SymbolEffectOptions { .speed(speed) }
    nonisolated public func `repeat`(_ count: Int) -> SymbolEffectOptions { .repeat(count) }
}

public struct SymbolEffectDescriptor: Equatable, Hashable, Sendable {
    public let name: String

    nonisolated public init(_ name: String) { self.name = name }

    nonisolated public static let bounce = SymbolEffectDescriptor("bounce")
    nonisolated public static let pulse = SymbolEffectDescriptor("pulse")
    nonisolated public static let variableColor = SymbolEffectDescriptor("variableColor")
    nonisolated public static let scale = SymbolEffectDescriptor("scale")
    nonisolated public static let appear = SymbolEffectDescriptor("appear")
    nonisolated public static let disappear = SymbolEffectDescriptor("disappear")
    nonisolated public static let wiggle = SymbolEffectDescriptor("wiggle")
    nonisolated public static let breathe = SymbolEffectDescriptor("breathe")
    nonisolated public static let rotate = SymbolEffectDescriptor("rotate")

    nonisolated public var up: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).up") }
    nonisolated public var down: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).down") }
    nonisolated public var wholeSymbol: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).wholeSymbol") }
    nonisolated public var byLayer: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).byLayer") }
    nonisolated public var iterative: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).iterative") }
    nonisolated public var cumulative: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).cumulative") }
    nonisolated public var reversing: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).reversing") }
    nonisolated public var nonReversing: SymbolEffectDescriptor { SymbolEffectDescriptor("\(name).nonReversing") }
}

public extension View {
    nonisolated func accessibilityAction(
        _ actionKind: AccessibilityActionKind = .default,
        _ handler: @escaping @MainActor @Sendable () -> Void
    ) -> ModifierView<Self> {
        let kind = AccessibilityActionEntry.Kind(rawValue: actionKind.name)
        return _accessibilityAction(kind ?? .named, name: kind == nil ? actionKind.name : "") { _ in handler() }
    }

    nonisolated func symbolEffect<U: Equatable>(
        _ effect: SymbolEffectDescriptor,
        options: SymbolEffectOptions = .default,
        value: U
    ) -> Self {
        _ = (effect, options, value)
        _hasNoEffectYet()
        return self
    }

    nonisolated func symbolEffect(
        _ effect: SymbolEffectDescriptor,
        options: SymbolEffectOptions = .default,
        isActive: Bool = true
    ) -> Self {
        _ = (effect, options, isActive)
        _hasNoEffectYet()
        return self
    }

    nonisolated func fontDesign(_ design: Font.Design?) -> ModifierView<Self> {
        ModifierView(content: self) {
            if let design {
                var current = $0.font ?? .body
                current.design = design
                $0.font = current
            }
        }
    }
}
