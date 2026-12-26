// Two views side by side, one below the other, or one over the other, and the fold of a display between them.
// Sizes as measured with SwiftUI on macOS 27.3.

import Foundation

// MARK: ArrangementView

/// Lays out two views by the size classes, the shape of the space, and the fold of the display.
public struct ArrangementView<Primary: View, Secondary: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let primary: Primary
    nonisolated(unsafe) let secondary: Secondary

    nonisolated public init(@ViewBuilder primary: () -> Primary, @ViewBuilder secondary: () -> Secondary) {
        (self.primary, self.secondary) = (primary(), secondary())
    }

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        let configuration = ArrangementViewStyleConfiguration(primary: _StyleContent(primary), secondary: _StyleContent(secondary))
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: configuration) { return }
        reconciler.releaseWidget(of: node)
        let id = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: _Arrangement(configuration: configuration, axes: [.horizontal, .vertical], isOverlay: false),
            existing: node.childrenByIdentity[id], identity: id, environment: environment, modifiers: modifiers, parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
    }
}

extension ArrangementView where Primary == ArrangementViewStyleConfiguration.Primary, Secondary == ArrangementViewStyleConfiguration.Secondary {
    nonisolated public init(_ configuration: ArrangementViewStyleConfiguration) {
        (primary, secondary) = (configuration.primary, configuration.secondary)
    }
}

public struct ArrangementViewStyleConfiguration {
    public typealias Primary = _StyleContent
    public typealias Secondary = _StyleContent
    public let primary: Primary
    public let secondary: Secondary
}

@MainActor @preconcurrency
public protocol ArrangementViewStyle {
    associatedtype Body: View
    typealias Configuration = ArrangementViewStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct AutomaticArrangementViewStyle: ArrangementViewStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _Arrangement(configuration: configuration, axes: [.horizontal, .vertical], isOverlay: false)
    }
}

/// The views next to each other, or one below the other. Without room for both there is only the primary view.
public struct SplitArrangementViewStyle: ArrangementViewStyle {
    var axes: Axis.Set = [.horizontal, .vertical]

    nonisolated public init() {}

    nonisolated public func axes(_ axes: Axis.Set) -> SplitArrangementViewStyle {
        var style = self
        style.axes = axes
        return style
    }

    public func makeBody(configuration: Configuration) -> some View {
        _Arrangement(configuration: configuration, axes: axes, isOverlay: false)
    }
}

/// The primary view over the secondary one, and on a folded display each on its own side of the fold.
public struct OverlayArrangementViewStyle: ArrangementViewStyle {
    var axes: Axis.Set = [.horizontal, .vertical]

    nonisolated public init() {}

    nonisolated public func axes(_ axes: Axis.Set) -> OverlayArrangementViewStyle {
        var style = self
        style.axes = axes
        return style
    }

    public func makeBody(configuration: Configuration) -> some View {
        _Arrangement(configuration: configuration, axes: axes, isOverlay: true)
    }
}

extension ArrangementViewStyle where Self == AutomaticArrangementViewStyle {
    nonisolated public static var automatic: AutomaticArrangementViewStyle { AutomaticArrangementViewStyle() }
}

extension ArrangementViewStyle where Self == SplitArrangementViewStyle {
    nonisolated public static var split: SplitArrangementViewStyle { SplitArrangementViewStyle() }
}

extension ArrangementViewStyle where Self == OverlayArrangementViewStyle {
    nonisolated public static var overlay: OverlayArrangementViewStyle { OverlayArrangementViewStyle() }
}

extension View {
    nonisolated public func arrangementViewStyle<S: ArrangementViewStyle>(_ style: S) -> some View {
        controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: Sizes

/// How long a view wants to be in a split. The innermost modifier counts.
struct _SplitWish: Equatable, Sendable {
    struct Length: Equatable, Sendable {
        var min: CGFloat?
        var ideal: CGFloat?
        var max: CGFloat?
        /// Whether the numbers are parts of the whole.
        var isRatio = false
        /// As long as the view is by itself.
        var isFixed = false

        /// Nil without any number.
        init?(min: CGFloat?, ideal: CGFloat?, max: CGFloat?, isRatio: Bool) {
            if min == nil, ideal == nil, max == nil { return nil }
            (self.min, self.ideal, self.max, self.isRatio) = (min, ideal, max, isRatio)
        }

        static let fixed: Length = {
            var length = Length(min: nil, ideal: 0, max: nil, isRatio: false)!
            (length.ideal, length.isFixed) = (nil, true)
            return length
        }()

        func points(of whole: CGFloat, measured: CGFloat?) -> CGFloat {
            let unit = isRatio ? whole : 1
            var result = isFixed ? measured ?? whole / 2 : ideal.map { $0 * unit } ?? whole / 2
            if let max { result = Swift.min(result, max * unit) }
            if let min { result = Swift.max(result, min * unit) }
            return Swift.min(Swift.max(result, 0), whole)
        }
    }

    var horizontal: Length?
    var vertical: Length?

    subscript(axis: Axis) -> Length? { axis == .horizontal ? horizontal : vertical }

    /// What the secondary view wants goes before what the primary one wants. The other gets the rest.
    static func lengths(
        of whole: CGFloat, primary: Length?, secondary: Length?, measuredPrimary: CGFloat? = nil, measuredSecondary: CGFloat? = nil
    ) -> (primary: CGFloat, secondary: CGFloat) {
        if let secondary {
            let length = secondary.points(of: whole, measured: measuredSecondary)
            return (whole - length, length)
        }
        let length = primary?.points(of: whole, measured: measuredPrimary) ?? whole / 2
        return (length, whole - length)
    }

    /// The direction of a split, or nil if there is only room for one view.
    static func axis(
        in size: CGSize, axes: Axis.Set, horizontalSizeClass: UserInterfaceSizeClass?, verticalSizeClass: UserInterfaceSizeClass?
    ) -> Axis? {
        let isWide = size.width > size.height
        let axis: Axis
        switch (horizontalSizeClass == .compact, verticalSizeClass == .compact) {
        case (true, true): return nil
        case (true, false): axis = .vertical
        case (false, true): axis = .horizontal
        case (false, false): axis = isWide ? .horizontal : .vertical
        }
        return axes.contains(axis == .horizontal ? .horizontal : .vertical) ? axis : nil
    }
}

private struct SplitWishKey: PreferenceKey {
    static let defaultValue = _SplitWish()

    static func reduce(value: inout _SplitWish, nextValue: () -> _SplitWish) {
        let next = nextValue()
        value.horizontal = value.horizontal ?? next.horizontal
        value.vertical = value.vertical ?? next.vertical
    }
}

extension View {
    private nonisolated func wishes(_ horizontal: _SplitWish.Length?, _ vertical: _SplitWish.Length?) -> some View {
        transformPreference(SplitWishKey.self) {
            $0.horizontal = $0.horizontal ?? horizontal
            $0.vertical = $0.vertical ?? vertical
        }
    }

    /// The part of a split `ArrangementView` that this view gets, from 0 to 1.
    nonisolated public func splitArrangementLayoutRatio(_ ratio: CGFloat?) -> some View {
        let length = _SplitWish.Length(min: nil, ideal: ratio, max: nil, isRatio: true)
        return wishes(length, length)
    }

    nonisolated public func splitArrangementLayoutRatio(
        minHorizontal: CGFloat? = nil, idealHorizontal: CGFloat? = nil, maxHorizontal: CGFloat? = nil,
        minVertical: CGFloat? = nil, idealVertical: CGFloat? = nil, maxVertical: CGFloat? = nil
    ) -> some View {
        wishes(
            _SplitWish.Length(min: minHorizontal, ideal: idealHorizontal, max: maxHorizontal, isRatio: true),
            _SplitWish.Length(min: minVertical, ideal: idealVertical, max: maxVertical, isRatio: true)
        )
    }

    nonisolated public func splitArrangementLayoutSize(
        minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil,
        minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil
    ) -> some View {
        wishes(
            _SplitWish.Length(min: minWidth, ideal: idealWidth, max: maxWidth, isRatio: false),
            _SplitWish.Length(min: minHeight, ideal: idealHeight, max: maxHeight, isRatio: false)
        )
    }

    /// As wide, or in a vertical split as high, as the view is by itself.
    nonisolated public func splitArrangementFixedLayoutSize(horizontal: Bool = true, vertical: Bool = true) -> some View {
        wishes(horizontal ? .fixed : nil, vertical ? .fixed : nil)
    }
}

// MARK: Layout

struct _Arrangement: View {
    let configuration: ArrangementViewStyleConfiguration
    let axes: Axis.Set
    let isOverlay: Bool

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.foldingFeature) private var fold
    @State private var primaryWish: _SplitWish
    @State private var secondaryWish: _SplitWish
    @State private var primarySize: CGSize?
    @State private var secondarySize: CGSize?

    init(configuration: ArrangementViewStyleConfiguration, axes: Axis.Set, isOverlay: Bool) {
        (self.configuration, self.axes, self.isOverlay) = (configuration, axes, isOverlay)
        _primaryWish = State(initialValue: _SplitWish())
        _secondaryWish = State(initialValue: _SplitWish())
        _primarySize = State(initialValue: nil)
        _secondarySize = State(initialValue: nil)
    }

    private struct Places {
        var primary: CGRect
        var secondary: CGRect?
        var axis: Axis?
    }

    private func places(in proxy: GeometryProxy) -> Places {
        let whole = CGRect(origin: .zero, size: proxy.size)
        // Asked for only while there is a fold, as a host that is asked for positions tells of each change.
        if fold.posture != .flat, let division = proxy.reservedRegions(kind: .division).first {
            let axis: Axis = fold.posture == .book ? .horizontal : .vertical
            if axes.contains(axis == .horizontal ? .horizontal : .vertical) {
                let first = axis == .horizontal
                    ? CGRect(x: 0, y: 0, width: max(0, division.frame.minX), height: whole.height)
                    : CGRect(x: 0, y: 0, width: whole.width, height: max(0, division.frame.minY))
                let second = axis == .horizontal
                    ? CGRect(x: division.frame.maxX, y: 0, width: max(0, whole.width - division.frame.maxX), height: whole.height)
                    : CGRect(x: 0, y: division.frame.maxY, width: whole.width, height: max(0, whole.height - division.frame.maxY))
                return isOverlay ? Places(primary: second, secondary: first, axis: axis) : Places(primary: first, secondary: second, axis: axis)
            }
        }
        if isOverlay { return Places(primary: whole, secondary: whole, axis: nil) }
        guard let axis = _SplitWish.axis(
            in: proxy.size, axes: axes, horizontalSizeClass: horizontalSizeClass, verticalSizeClass: verticalSizeClass
        ) else { return Places(primary: whole, secondary: nil, axis: nil) }
        let isRow = axis == .horizontal
        let lengths = _SplitWish.lengths(
            of: isRow ? whole.width : whole.height, primary: primaryWish[axis], secondary: secondaryWish[axis],
            measuredPrimary: isRow ? primarySize?.width : primarySize?.height,
            measuredSecondary: isRow ? secondarySize?.width : secondarySize?.height
        )
        let (first, second) = whole.divided(atDistance: lengths.primary, from: isRow ? .minXEdge : .minYEdge)
        return Places(primary: first, secondary: lengths.secondary > 0 ? second : nil, axis: axis)
    }

    var body: some View {
        GeometryReader { proxy in
            let places = places(in: proxy)
            ZStack(alignment: .topLeading) {
                // The first is behind, and the primary view is over the other.
                if let place = places.secondary {
                    part(configuration.secondary, in: place, axis: places.axis, wish: $secondaryWish, size: $secondarySize)
                }
                part(configuration.primary, in: places.primary, axis: places.axis, wish: $primaryWish, size: $primarySize)
            }
        }
    }

    private func part(_ view: _StyleContent, in place: CGRect, axis: Axis?, wish: Binding<_SplitWish>, size: Binding<CGSize?>) -> some View {
        let isFixed = axis.map { wish.wrappedValue[$0]?.isFixed == true } ?? false
        return view
            .onPreferenceChange(SplitWishKey.self) { wish.wrappedValue = $0 }
            // Not for an arrangement around this one.
            .transformPreference(SplitWishKey.self) { $0 = _SplitWish() }
            .fixedSize(horizontal: isFixed && axis == .horizontal, vertical: isFixed && axis == .vertical)
            .onGeometryChange(for: CGSize?.self) { isFixed ? $0.size : nil } action: { size.wrappedValue = $0 }
            .frame(width: place.width, height: place.height, alignment: .topLeading)
            .padding(.leading, place.minX)
            .padding(.top, place.minY)
    }
}

// MARK: Reserved regions

/// A part of a view that the device takes: here the fold of a display that is partly open.
public struct ReservedRegion: Equatable, Hashable, Identifiable, Sendable {
    public struct ID: Hashable, Sendable, CustomStringConvertible {
        let name: String
        public var description: String { name }
    }

    public struct Kind: Hashable, Sendable, CustomStringConvertible {
        let name: String
        /// Something covers the content, such as a camera. Hosts keep a window's content clear of those, so there are none.
        public static let occlusion = Kind(name: "occlusion")
        /// Content is best on either side, such as at a fold.
        public static let division = Kind(name: "division")
        public var description: String { name }
    }

    public struct QueryOptions: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let includeInactive = QueryOptions(rawValue: 1)
    }

    public let id: ID
    public let kind: Kind
    /// In the view's own space, with the margins.
    public let frame: CGRect
    public let margins: EdgeInsets
    public let isActive: Bool
}

extension GeometryProxy {
    /// The regions that this view overlaps. On Android the fold of a display that is partly open is one, everywhere
    /// else there are none.
    public func reservedRegions(
        kind: ReservedRegion.Kind, options: ReservedRegion.QueryOptions = [], layoutDirectionBehavior: LayoutDirectionBehavior = .mirrors
    ) -> [ReservedRegion] {
        guard kind == .division, let source, source.fold.posture != .flat else { return [] }
        let origin = frame(in: .global).origin
        let (start, end) = (CGFloat(source.fold.hingeStart), CGFloat(source.fold.hingeEnd))
        var place = source.fold.posture == .book
            ? CGRect(x: start - origin.x, y: 0, width: end - start, height: size.height)
            : CGRect(x: 0, y: start - origin.y, width: size.width, height: end - start)
        guard place.maxX >= 0, place.maxY >= 0, place.minX <= size.width, place.minY <= size.height else { return [] }
        if case .mirrors(in: source.layoutDirection) = layoutDirectionBehavior { place.origin.x = size.width - place.maxX }
        return [ReservedRegion(id: .init(name: "fold"), kind: .division, frame: place, margins: EdgeInsets(), isActive: true)]
    }
}

// MARK: Hinge

public struct DeviceHinge: Hashable, Sendable {
    public struct Status: Hashable, Sendable {
        let name: String
        public static let closed = Status(name: "closed")
        public static let partiallyOpen = Status(name: "partiallyOpen")
        public static let fullyOpen = Status(name: "fullyOpen")
    }

    public var status: Status
    public var angle: Angle

    init(degrees: Double) {
        angle = .degrees(degrees)
        status = degrees < 10 ? .closed : degrees > 170 ? .fullyOpen : .partiallyOpen
    }
}

public struct DeviceHingeContext: Equatable, Sendable {
    /// Nil without one.
    public var hinge: DeviceHinge?
}

/// What the host tells of the device's hinge, for the views that ask.
@MainActor
package enum _Hinge {
    @MainActor final class Listener {
        var last = DeviceHingeContext()
        var isEnabled = false
        var action: (DeviceHingeContext, DeviceHingeContext) -> Void = { _, _ in }

        func update() {
            let next = isEnabled ? _Hinge.context : DeviceHingeContext()
            guard next != last else { return }
            let old = last
            last = next
            action(old, next)
        }
    }

    private(set) static var context = DeviceHingeContext()
    static var listeners: [ObjectIdentifier: Listener] = [:]

    /// From 0, closed, to 180. Nil if there is no hinge.
    package static func isAt(degrees: Double?) {
        context.hinge = degrees.map { DeviceHinge(degrees: $0) }
        for listener in Array(listeners.values) { listener.update() }
    }
}

private struct HingeModifier: ViewModifier {
    let isEnabled: Bool
    let action: (DeviceHingeContext, DeviceHingeContext) -> Void
    @State private var listener: _Hinge.Listener

    init(isEnabled: Bool, action: @escaping (DeviceHingeContext, DeviceHingeContext) -> Void) {
        (self.isEnabled, self.action) = (isEnabled, action)
        _listener = State(initialValue: _Hinge.Listener())
    }

    func body(content: Content) -> some View {
        listener.action = action
        return content
            .onAppear {
                listener.isEnabled = isEnabled
                _Hinge.listeners[ObjectIdentifier(listener)] = listener
                listener.update()
            }
            .onDisappear { _Hinge.listeners[ObjectIdentifier(listener)] = nil }
            .onChange(of: isEnabled) {
                listener.isEnabled = isEnabled
                listener.update()
            }
    }
}

extension View {
    /// For apps that use the hinge as input. To lay views out around a fold, use `ArrangementView` or
    /// `GeometryProxy.reservedRegions(kind:)`. Runs on Android devices that measure the angle, and never without a hinge.
    public func onHingeChange(
        isEnabled: Bool = true, _ action: @escaping (_ oldContext: DeviceHingeContext, _ newContext: DeviceHingeContext) -> Void
    ) -> some View {
        modifier(HingeModifier(isEnabled: isEnabled, action: action))
    }
}

// MARK: GridLayout

/// `Grid` as a layout, for `AnyLayout`.
public struct GridLayout: Layout, Sendable {
    public var alignment: Alignment
    public var horizontalSpacing: CGFloat?
    public var verticalSpacing: CGFloat?

    nonisolated public init(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil) {
        (self.alignment, self.horizontalSpacing, self.verticalSpacing) = (alignment, horizontalSpacing, verticalSpacing)
    }

    // The hosts lay out a grid. These are for a layout of the app's that asks this one, which sees rows as one view each.
    private var rows: VStackLayout { VStackLayout(alignment: alignment.horizontal, spacing: verticalSpacing) }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        rows.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        rows.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
    }
}
