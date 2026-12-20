import Foundation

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

// MARK: - Non-Apple String(localized:) Polyfill

#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
public extension String {
    struct LocalizationValue: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Equatable, Hashable, Sendable {
        public let key: String

        nonisolated public init(_ key: String) {
            self.key = key
        }

        nonisolated public init(stringLiteral value: String) {
            self.key = value
        }

        public struct StringInterpolation: StringInterpolationProtocol {
            fileprivate var storage = ""

            nonisolated public init(literalCapacity: Int, interpolationCount: Int) {
                storage.reserveCapacity(literalCapacity + interpolationCount * 8)
            }

            nonisolated public mutating func appendLiteral(_ literal: String) {
                storage.append(literal)
            }

            nonisolated public mutating func appendInterpolation(_ value: String) {
                storage.append(value)
            }

            nonisolated public mutating func appendInterpolation<T>(_ value: T) {
                storage.append(String(describing: value))
            }
        }

        nonisolated public init(stringInterpolation: StringInterpolation) {
            self.key = stringInterpolation.storage
        }
    }

    nonisolated init(
        localized keyAndValue: String.LocalizationValue,
        table: String? = nil,
        bundle: Bundle? = nil,
        locale: Locale = .current,
        comment: StaticString? = nil
    ) {
        _ = (table, bundle, locale, comment)
        self = keyAndValue.key
    }

    nonisolated init(
        localized key: StaticString,
        defaultValue: String.LocalizationValue,
        table: String? = nil,
        bundle: Bundle? = nil,
        locale: Locale = .current,
        comment: StaticString? = nil
    ) {
        _ = (key, table, bundle, locale, comment)
        self = defaultValue.key
    }
}
#endif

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
    nonisolated func edgesIgnoringSafeArea(_ edges: Edge.Set) -> Self {
        _ = edges
        return self
    }

    /// Classic SwiftUI alias for `.preferredColorScheme(_:)`.
    nonisolated func colorScheme(_ colorScheme: ColorScheme) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env.colorScheme = colorScheme
        }
    }

    /// Classic 1-argument SwiftUI `.animation(_:)` modifier.
    nonisolated func animation(_ animation: Animation?) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.animationName = animation?.name
        }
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

public extension ForEach {
    /// Constant integer range `ForEach(0..<n) { index in ... }` without requiring `id: \.self`.
    nonisolated init(
        _ data: Range<Int>,
        @ViewBuilder content: @escaping @MainActor (Int) -> Content
    ) where Data == Range<Int>, ID == Int {
        self.init(data, id: \.self, content: content)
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
        _ = amount
        return self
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

    public struct ID: Hashable, Sendable {
        public let rawValue: Int
        nonisolated public init(_ rawValue: Int) { self.rawValue = rawValue }
    }

    public let id: ID
    public let containerValues: ContainerValues
    private let content: AnyView

    @MainActor
    init<V: View>(id: Int, view: V, containerValues: ContainerValues = ContainerValues()) {
        self.id = ID(id)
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
        for (index, subview) in elements.enumerated() {
            let childIdentity = node.identity.appending(.slot(index))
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
        public let rawValue: Int
        nonisolated public init(_ rawValue: Int) { self.rawValue = rawValue }
    }

    public let id: ID
    public let header: SubviewsCollection
    public let content: SubviewsCollection
    public let footer: SubviewsCollection
    public let containerValues: ContainerValues

    nonisolated public init(
        id: Int,
        header: SubviewsCollection = SubviewsCollection(),
        content: SubviewsCollection = SubviewsCollection(),
        footer: SubviewsCollection = SubviewsCollection(),
        containerValues: ContainerValues = ContainerValues()
    ) {
        self.id = ID(id)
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

@MainActor
private protocol _SubviewContainerExtractable {
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout Int,
        inheritedValues: ContainerValues
    )
}

@MainActor
private protocol _SectionContainerExtractable {
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
        inheritedValues: ContainerValues
    )
}

@MainActor
private func _collectSubviews<V: View>(
    from view: V,
    into result: inout [Subview],
    nextID: inout Int,
    inheritedValues: ContainerValues
) {
    if let extractable = view as? _SubviewContainerExtractable {
        extractable._extractSubviews(into: &result, nextID: &nextID, inheritedValues: inheritedValues)
        return
    }
    if view is EmptyView {
        return
    }
    let id = nextID
    nextID += 1
    result.append(Subview(id: id, view: view, containerValues: inheritedValues))
}

@MainActor
private func _collectSections<V: View>(
    from view: V,
    into result: inout [SectionConfiguration],
    pendingContent: inout [Subview],
    nextSectionID: inout Int,
    nextSubviewID: inout Int,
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
    var nextID = 0
    _collectSubviews(from: view, into: &result, nextID: &nextID, inheritedValues: ContainerValues())
    return SubviewsCollection(result)
}

@MainActor
func _extractSectionCollection<V: View>(from view: V) -> SectionCollection {
    var sections: [SectionConfiguration] = []
    var pending: [Subview] = []
    var nextSectionID = 0
    var nextSubviewID = 0
    _collectSections(
        from: view,
        into: &sections,
        pendingContent: &pending,
        nextSectionID: &nextSectionID,
        nextSubviewID: &nextSubviewID,
        inheritedValues: ContainerValues()
    )
    if !pending.isEmpty {
        sections.append(SectionConfiguration(id: nextSectionID, content: SubviewsCollection(pending)))
    }
    return SectionCollection(sections)
}

extension TupleView: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout Int,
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
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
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
        nextID: inout Int,
        inheritedValues: ContainerValues
    ) {
        _collectSubviews(from: content, into: &result, nextID: &nextID, inheritedValues: inheritedValues)
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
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
        nextID: inout Int,
        inheritedValues: ContainerValues
    ) {
        if let content {
            _collectSubviews(from: content, into: &result, nextID: &nextID, inheritedValues: inheritedValues)
        }
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
        inheritedValues: ContainerValues
    ) {
        if let content {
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
}

extension ConditionalView: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout Int,
        inheritedValues: ContainerValues
    ) {
        switch self {
        case .first(let content):
            _collectSubviews(from: content, into: &result, nextID: &nextID, inheritedValues: inheritedValues)
        case .second(let content):
            _collectSubviews(from: content, into: &result, nextID: &nextID, inheritedValues: inheritedValues)
        }
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
        inheritedValues: ContainerValues
    ) {
        switch self {
        case .first(let content):
            _collectSections(
                from: content,
                into: &result,
                pendingContent: &pendingContent,
                nextSectionID: &nextSectionID,
                nextSubviewID: &nextSubviewID,
                inheritedValues: inheritedValues
            )
        case .second(let content):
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
}

extension ForEach: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout Int,
        inheritedValues: ContainerValues
    ) {
        for element in data {
            _collectSubviews(from: content(element), into: &result, nextID: &nextID, inheritedValues: inheritedValues)
        }
    }

    @MainActor
    func _extractSections(
        into result: inout [SectionConfiguration],
        pendingContent: inout [Subview],
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
        inheritedValues: ContainerValues
    ) {
        for element in data {
            _collectSections(
                from: content(element),
                into: &result,
                pendingContent: &pendingContent,
                nextSectionID: &nextSectionID,
                nextSubviewID: &nextSubviewID,
                inheritedValues: inheritedValues
            )
        }
    }
}

extension ContainerValueModifierView: _SubviewContainerExtractable, _SectionContainerExtractable {
    @MainActor
    func _extractSubviews(
        into result: inout [Subview],
        nextID: inout Int,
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
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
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
        nextSectionID: inout Int,
        nextSubviewID: inout Int,
        inheritedValues: ContainerValues
    ) {
        if !pendingContent.isEmpty {
            result.append(SectionConfiguration(id: nextSectionID, content: SubviewsCollection(pendingContent)))
            nextSectionID += 1
            pendingContent.removeAll()
        }

        var headerSubviews: [Subview] = []
        if let headerView {
            _collectSubviews(from: headerView, into: &headerSubviews, nextID: &nextSubviewID, inheritedValues: inheritedValues)
        } else if let header, !header.isEmpty {
            let id = nextSubviewID
            nextSubviewID += 1
            headerSubviews.append(Subview(id: id, view: Text(header), containerValues: inheritedValues))
        }

        var bodySubviews: [Subview] = []
        _collectSubviews(from: content, into: &bodySubviews, nextID: &nextSubviewID, inheritedValues: inheritedValues)

        var footerSubviews: [Subview] = []
        if let footerView {
            _collectSubviews(from: footerView, into: &footerSubviews, nextID: &nextSubviewID, inheritedValues: inheritedValues)
        }

        let sectionID = nextSectionID
        nextSectionID += 1
        result.append(
            SectionConfiguration(
                id: sectionID,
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
    @MainActor
    public struct Binding {
        let get: @MainActor () -> Value
        let set: @MainActor (Value) -> Void

        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }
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
    nonisolated func accessibilityLabeledPair<ID: Hashable>(
        role: AccessibilityLabeledPairRole,
        id: ID,
        in namespace: Namespace.ID
    ) -> Self {
        _ = (role, id, namespace)
        return self
    }

    nonisolated func accessibilityRepresentation<V: View>(
        @ViewBuilder representation: () -> V
    ) -> Self {
        _ = representation
        return self
    }

    nonisolated func accessibilityChildren<V: View>(
        @ViewBuilder children: () -> V
    ) -> Self {
        _ = children
        return self
    }

    nonisolated func accessibilityLinkedGroup<ID: Hashable>(
        id: ID,
        in namespace: Namespace.ID
    ) -> Self {
        _ = (id, namespace)
        return self
    }

    nonisolated func accessibilityCustomContent(
        _ label: String,
        _ value: String,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (label, value, importance)
        return self
    }

    nonisolated func accessibilityCustomContent(
        _ label: Text,
        _ value: Text,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (label, value, importance)
        return self
    }

    nonisolated func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey,
        _ value: String,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (key, value, importance)
        return self
    }

    nonisolated func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey,
        _ value: Text?,
        importance: AXCustomContent.Importance = .default
    ) -> Self {
        _ = (key, value, importance)
        return self
    }

    nonisolated func accessibilityIgnoresInvertColors(_ active: Bool = true) -> Self {
        _ = active
        return self
    }

    func accessibilityFocused(_ condition: AccessibilityFocusState<Bool>.Binding) -> Self {
        _ = condition
        return self
    }

    func accessibilityFocused<Value: Hashable>(
        _ binding: AccessibilityFocusState<Value>.Binding,
        equals value: Value
    ) -> Self {
        _ = (binding, value)
        return self
    }

    nonisolated func accessibilityRotor<EntryModel: Identifiable>(
        _ label: String,
        entries: [EntryModel],
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        _ = (label, entries, entryLabel)
        return self
    }

    nonisolated func accessibilityRotor<EntryModel, ID: Hashable>(
        _ label: String,
        entries: [EntryModel],
        entryID: KeyPath<EntryModel, ID>,
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        _ = (label, entries, entryID, entryLabel)
        return self
    }

    nonisolated func accessibilityRotor<EntryModel: Identifiable>(
        _ label: Text,
        entries: [EntryModel],
        entryLabel: KeyPath<EntryModel, String>
    ) -> Self {
        _ = (label, entries, entryLabel)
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

    nonisolated func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> Self {
        _ = level
        return self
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

public extension Text {
    nonisolated init(_ attributedContent: AttributedString) {
        self.init(String(attributedContent.characters))
    }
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

    nonisolated func toolbar(removing defaultItemKind: ToolbarDefaultItemKind?) -> Self {
        _ = defaultItemKind
        return self
    }

    nonisolated func toolbarRole(_ role: ToolbarRole) -> Self {
        _ = role
        return self
    }

    nonisolated func containerRelativeFrame(
        _ axes: Axis.Set,
        alignment: Alignment = .center
    ) -> Self {
        _ = (axes, alignment)
        return self
    }

    nonisolated func containerRelativeFrame(
        _ axes: Axis.Set,
        count: Int,
        span: Int = 1,
        spacing: CGFloat,
        alignment: Alignment = .center
    ) -> Self {
        _ = (axes, count, span, spacing, alignment)
        return self
    }

    nonisolated func containerRelativeFrame(
        _ axes: Axis.Set,
        alignment: Alignment = .center,
        _ length: @escaping (CGFloat, Axis) -> CGFloat
    ) -> Self {
        _ = (axes, alignment, length)
        return self
    }

    nonisolated func matchedTransitionSource(
        id: some Hashable,
        in namespace: Namespace.ID
    ) -> Self {
        _ = (id, namespace)
        return self
    }

    nonisolated func matchedTransitionSource(
        id: some Hashable,
        in namespace: Namespace.ID,
        configuration: (MatchedTransitionSourceConfiguration) -> MatchedTransitionSourceConfiguration
    ) -> Self {
        _ = (id, namespace, configuration)
        return self
    }

    nonisolated func navigationTransition(_ style: NavigationTransition) -> Self {
        _ = style
        return self
    }
}
