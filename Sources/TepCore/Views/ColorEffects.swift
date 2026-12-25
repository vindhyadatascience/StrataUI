// Effects on the colors of a view and all that is in it: `.grayscale`, `.brightness` and the like.

import Foundation

public struct _ColorEffect: Equatable, Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case saturation, brightness, contrast, invert, hueRotation, multiply, luminanceToAlpha
    }

    public let kind: Kind
    /// Degrees for `hueRotation`.
    public let amount: Double
    /// Red, green, blue and opacity, for `multiply`.
    public var factors: [Double] = []

    init(kind: Kind, amount: Double = 1, factors: [Double] = []) {
        self.kind = kind
        self.amount = amount
        self.factors = factors
    }

    /// Four rows for red, green, blue and opacity: the parts of the old ones, then what is added, from 0 to 1.
    public var matrix: [Double] {
        let red = 0.2126, green = 0.7152, blue = 0.0722
        switch kind {
        case .saturation:
            let gray = 1 - amount
            return [
                red * gray + amount, green * gray, blue * gray, 0, 0,
                red * gray, green * gray + amount, blue * gray, 0, 0,
                red * gray, green * gray, blue * gray + amount, 0, 0,
                0, 0, 0, 1, 0,
            ]
        case .brightness: return Self.each(times: 1, plus: amount)
        case .contrast: return Self.each(times: amount, plus: (1 - amount) / 2)
        case .invert: return Self.each(times: -1, plus: 1)
        case .multiply:
            return (0..<20).map { $0 % 6 == 0 && $0 / 6 < factors.count ? factors[$0 / 6] : 0 }
        case .luminanceToAlpha:
            return [Double](repeating: 0, count: 15) + [red, green, blue, 0, 0]
        case .hueRotation:
            let c = cos(amount * .pi / 180), s = sin(amount * .pi / 180)
            return [
                red + c * (1 - red) - s * red, green - c * green - s * green, blue - c * blue + s * (1 - blue), 0, 0,
                red - c * red + s * 0.143, green + c * (1 - green) + s * 0.140, blue - c * blue - s * 0.283, 0, 0,
                red - c * red - s * (1 - red), green - c * green + s * green, blue + c * (1 - blue) + s * blue, 0, 0,
                0, 0, 0, 1, 0,
            ]
        }
    }

    private static func each(times factor: Double, plus: Double) -> [Double] {
        [factor, 0, 0, 0, plus, 0, factor, 0, 0, plus, 0, 0, factor, 0, plus, 0, 0, 0, 1, 0]
    }

    /// One matrix for several effects, the first of which comes first.
    public static func matrix(of effects: [_ColorEffect]) -> [Double] {
        effects.map(\.matrix).reduce(each(times: 1, plus: 0)) { before, next in
            (0..<20).map { index in
                let row = index / 5 * 5, column = index % 5
                let sum = (0..<4).reduce(0) { $0 + next[row + $1] * before[$1 * 5 + column] }
                return column == 4 ? sum + next[row + 4] : sum
            }
        }
    }
}

public extension View {
    nonisolated private func colorEffect(_ kind: _ColorEffect.Kind, _ amount: Double) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.colorEffects = [_ColorEffect(kind: kind, amount: amount)] }
    }

    nonisolated func grayscale(_ amount: Double) -> ModifierView<Self> { colorEffect(.saturation, 1 - min(max(amount, 0), 1)) }
    nonisolated func brightness(_ amount: Double) -> ModifierView<Self> { colorEffect(.brightness, amount) }
    nonisolated func contrast(_ amount: Double) -> ModifierView<Self> { colorEffect(.contrast, amount) }
    nonisolated func saturation(_ amount: Double) -> ModifierView<Self> { colorEffect(.saturation, amount) }
    nonisolated func colorInvert() -> ModifierView<Self> { colorEffect(.invert, 1) }
    nonisolated func hueRotation(_ angle: Angle) -> ModifierView<Self> { colorEffect(.hueRotation, angle.degrees) }
}

// MARK: - Redaction

public extension EnvironmentValues {
    /// Why views show placeholders instead of what they hold.
    var redactionReasons: RedactionReasons {
        get { inheritedStyles.redactionReasons }
        set { inheritedStyles.redactionReasons = newValue }
    }

    var symbolVariants: SymbolVariants {
        get { inheritedStyles.symbolVariants ?? .none }
        set { inheritedStyles.symbolVariants = newValue }
    }

    var imageScale: Image.Scale {
        get { inheritedStyles.imageScale ?? .medium }
        set { inheritedStyles.imageScale = newValue }
    }
}

public extension View {
    nonisolated func redacted(reason: RedactionReasons) -> some View {
        transformEnvironment(\.redactionReasons) { $0.formUnion(reason) }
    }

    nonisolated func unredacted() -> some View { transformEnvironment(\.redactionReasons) { $0 = [] } }

    /// Hidden by `.redacted(reason: .privacy)`.
    nonisolated func privacySensitive(_ sensitive: Bool = true) -> some View {
        transformEnvironment(\.inheritedStyles.isPrivacySensitive) { $0 = sensitive }
    }

    // MARK: Symbols

    nonisolated func symbolVariant(_ variant: SymbolVariants) -> some View {
        transformEnvironment(\.symbolVariants) { $0 = $0 == .none ? variant : variant == .none ? .none : SymbolVariants(name: "\($0.name).\(variant.name)") }
    }

    nonisolated func imageScale(_ scale: Image.Scale) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.imageScale) { $0 = scale }
    }

    // MARK: Margins

    /// Room around the content of the scroll views in this view.
    nonisolated func contentMargins(
        _ edges: Edge.Set = .all, _ insets: EdgeInsets, for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        transformEnvironment(\.inheritedStyles.contentMargins) { margins in
            guard placement != .scrollIndicators else { return }
            var all = margins ?? EdgeInsets()
            if edges.contains(.top) { all.top = insets.top }
            if edges.contains(.leading) { all.leading = insets.leading }
            if edges.contains(.bottom) { all.bottom = insets.bottom }
            if edges.contains(.trailing) { all.trailing = insets.trailing }
            margins = all
        }
    }

    nonisolated func contentMargins(_ edges: Edge.Set = .all, _ length: CGFloat?, for placement: ContentMarginPlacement = .automatic) -> some View {
        let length = length ?? 16
        return contentMargins(edges, EdgeInsets(top: length, leading: length, bottom: length, trailing: length), for: placement)
    }

    nonisolated func contentMargins(_ length: CGFloat, for placement: ContentMarginPlacement = .automatic) -> some View {
        contentMargins(.all, length, for: placement)
    }

    // MARK: Grid cells

    nonisolated private func gridCell(_ change: @escaping @MainActor (inout ModifierContext) -> Void) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self, transform: change)
    }

    /// The alignment of the whole column this view is in.
    nonisolated func gridColumnAlignment(_ guide: HorizontalAlignment) -> ModifierView<Self> { gridCell { $0.gridColumnAlignment = guide } }
    nonisolated func gridCellColumns(_ count: Int) -> ModifierView<Self> { gridCell { $0.gridCellColumns = max(count, 1) } }
    nonisolated func gridCellAnchor(_ anchor: UnitPoint) -> ModifierView<Self> { gridCell { $0.gridCellAnchor = anchor } }
    /// The view gets the room there is in these directions, and doesn't ask for more.
    nonisolated func gridCellUnsizedAxes(_ axes: Axis.Set) -> ModifierView<Self> { gridCell { $0.gridCellUnsizedAxes = axes } }
}

extension SymbolVariants {
    /// The name of a symbol in this form: "bell" with `.slash.fill` is "bell.slash.fill".
    func applied(to symbol: String) -> String {
        let wanted = name.split(separator: ".").map(String.init).filter { $0 != "none" }
        var parts = symbol.split(separator: ".").map(String.init)
        guard !wanted.isEmpty, !parts.isEmpty else { return symbol }
        let isFilled = parts.last == "fill" || wanted.contains("fill")
        if parts.last == "fill" { parts.removeLast() }
        let shape = wanted.last { ["circle", "square", "rectangle"].contains($0) }
        for part in [shape, wanted.contains("slash") ? "slash" : nil].compactMap({ $0 }) where !parts.contains(part) { parts.append(part) }
        return (parts + (isFilled ? ["fill"] : [])).joined(separator: ".")
    }
}

extension _InheritedStyles {
    var isRedacted: Bool {
        redactionReasons.contains(.placeholder) || (redactionReasons.contains(.privacy) && isPrivacySensitive)
    }

    /// Symbols in their variant and size, and bars in place of what is redacted.
    func applyToContent(of descriptor: inout WidgetDescriptor) {
        if let symbolVariants, let symbol = descriptor.properties.systemImage {
            descriptor.properties.systemImage = symbolVariants.applied(to: symbol)
        }
        if let buttonBorderShape, descriptor.kind == .button { descriptor.properties.buttonBorderShape = buttonBorderShape }
        if let imageScale, descriptor.kind == .image, descriptor.properties.systemImage != nil {
            descriptor.properties.imageScale = switch imageScale {
            case .small: 0.79
            case .medium: 1
            case .large: 1.28
            }
        }
        guard isRedacted else { return }
        let bar = ColorValue.rgba(red: 0.5, green: 0.5, blue: 0.5, opacity: 0.3)
        descriptor.properties.foregroundPaint = nil
        switch descriptor.kind {
        case .text:
            descriptor.properties.textRuns = nil
            descriptor.properties.foregroundColor = .clear
            descriptor.properties.backgroundColor = bar
            descriptor.properties.cornerRadius = 4
        case .image:
            if descriptor.properties.systemImage != nil {
                descriptor.properties.foregroundColor = bar
            } else {
                descriptor.properties.opacity = 0.2 * (descriptor.properties.opacity ?? 1)
                descriptor.properties.colorEffects = [_ColorEffect(kind: .saturation, amount: 0)]
            }
        default: break
        }
    }
}
