// More ways to write angles, colors, springs, bindings, fonts and the like.

import Foundation

// MARK: Angles and points

extension Angle: Comparable {
    nonisolated public init() { self.init(radians: 0) }

    nonisolated public static func < (lhs: Angle, rhs: Angle) -> Bool { lhs.radians < rhs.radians }
    nonisolated public static func += (lhs: inout Angle, rhs: Angle) { lhs = lhs + rhs }
    nonisolated public static func -= (lhs: inout Angle, rhs: Angle) { lhs = lhs - rhs }
    nonisolated public static func * (lhs: Angle, rhs: Double) -> Angle { Angle(radians: lhs.radians * rhs) }
    nonisolated public static func * (lhs: Double, rhs: Angle) -> Angle { Angle(radians: lhs * rhs.radians) }
    nonisolated public static func / (lhs: Angle, rhs: Double) -> Angle { Angle(radians: lhs.radians / rhs) }
    nonisolated public static func *= (lhs: inout Angle, rhs: Double) { lhs = lhs * rhs }
    nonisolated public static func /= (lhs: inout Angle, rhs: Double) { lhs = lhs / rhs }
}

extension UnitPoint {
    nonisolated public init() { self.init(x: 0, y: 0) }
}

// MARK: Colors

extension Color {
    nonisolated public init(hue: Double, saturation: Double, brightness: Double, opacity: Double = 1) {
        let sector = (hue - hue.rounded(.down)) * 6
        func part(_ offset: Double) -> Double {
            let k = (offset + sector).truncatingRemainder(dividingBy: 6)
            return brightness - brightness * saturation * max(0, min(k, 4 - k, 1))
        }
        self.init(red: part(5), green: part(3), blue: part(1), opacity: opacity)
    }

    nonisolated public init(_ resolved: Resolved) {
        self.init(red: Double(resolved.red), green: Double(resolved.green), blue: Double(resolved.blue), opacity: Double(resolved.opacity))
    }

    /// The same color in sRGB, which is what hosts draw. What a display with more colors could show is left out.
    nonisolated static func sRGB(_ space: RGBColorSpace, _ red: Double, _ green: Double, _ blue: Double) -> (red: Double, green: Double, blue: Double) {
        func cut(_ value: Double) -> Double { min(max(value, 0), 1) }
        switch space {
        case .sRGB: return (red, green, blue)
        case .sRGBLinear: return (cut(encoded(red)), cut(encoded(green)), cut(encoded(blue)))
        case .displayP3:
            let r = linear(red), g = linear(green), b = linear(blue)
            return (
                cut(encoded(1.2249402 * r - 0.2249402 * g)), cut(encoded(-0.0420570 * r + 1.0420570 * g)),
                cut(encoded(-0.0196376 * r - 0.0786361 * g + 1.0982737 * b))
            )
        }
    }

    nonisolated static func linear(_ value: Double) -> Double {
        let size = abs(value)
        return (value < 0 ? -1 : 1) * (size <= 0.04045 ? size / 12.92 : pow((size + 0.055) / 1.055, 2.4))
    }

    nonisolated static func encoded(_ value: Double) -> Double {
        let size = abs(value)
        return (value < 0 ? -1 : 1) * (size <= 0.0031308 ? size * 12.92 : 1.055 * pow(size, 1 / 2.4) - 0.055)
    }
}

extension Color.Resolved: ShapeStyle, CustomStringConvertible {
    nonisolated public init(colorSpace: Color.RGBColorSpace = .sRGB, red: Float, green: Float, blue: Float, opacity: Float = 1) {
        let color = Color.sRGB(colorSpace, Double(red), Double(green), Double(blue))
        self.init(red: Float(color.red), green: Float(color.green), blue: Float(color.blue), opacity: opacity)
    }

    nonisolated public var linearRed: Float {
        get { Float(Color.linear(Double(red))) }
        set { red = Float(Color.encoded(Double(newValue))) }
    }
    nonisolated public var linearGreen: Float {
        get { Float(Color.linear(Double(green))) }
        set { green = Float(Color.encoded(Double(newValue))) }
    }
    nonisolated public var linearBlue: Float {
        get { Float(Color.linear(Double(blue))) }
        set { blue = Float(Color.encoded(Double(newValue))) }
    }

    nonisolated public var resolvedColorValue: ColorValue? { Color(self).value }

    nonisolated public var description: String {
        "#" + [red, green, blue, opacity].map { part in
            let digits = String(Int((min(max(part, 0), 1) * 255).rounded()), radix: 16, uppercase: true)
            return digits.count < 2 ? "0" + digits : digits
        }.joined()
    }
}

#if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
extension ColorScheme {
    /// Nil for `unspecified`.
    nonisolated public init?(_ style: UIUserInterfaceStyle) {
        switch style {
        case .light: self = .light
        case .dark: self = .dark
        case .unspecified: return nil
        }
    }
}
#endif

// MARK: Springs and curves

extension UnitCurve {
    /// How fast the value changes at a point in time, in units of the whole change for the whole time.
    nonisolated public func velocity(at progress: Double) -> Double {
        let from = min(max(progress, 0), 1 - 1e-4), step = 1e-4
        let start = from > step ? from - step : from
        return (value(at: from + step) - value(at: start)) / (from + step - start)
    }
}

extension Spring {
    nonisolated public init(mass: Double = 1, stiffness: Double, damping: Double, allowOverDamping: Bool = false) {
        let frequency = (max(stiffness, 1e-9) / max(mass, 1e-9)).squareRoot()
        let ratio = damping / (2 * max(mass, 1e-9) * frequency)
        self.init(response: 2 * .pi / frequency, dampingRatio: allowOverDamping ? ratio : min(ratio, 1))
    }

    nonisolated public init(settlingDuration: TimeInterval, dampingRatio: Double, epsilon: Double = 0.001) {
        let ratio = max(dampingRatio, 1e-6), time = max(settlingDuration, 1e-6)
        guard ratio < 1 else {
            // The time grows with the response.
            self.init(response: time / Spring(response: 1, dampingRatio: ratio).settlingDuration, dampingRatio: ratio)
            return
        }
        let decay = -log(epsilon * (1 - ratio * ratio).squareRoot() / ratio) / time
        self.init(response: 2 * .pi * ratio / max(decay, 1e-6), dampingRatio: ratio)
    }

    nonisolated public var mass: Double { 1 }
    nonisolated public var stiffness: Double { (2 * .pi / max(response, 1e-9)) * (2 * .pi / max(response, 1e-9)) }
    nonisolated public var damping: Double { 4 * .pi * dampingRatio / max(response, 1e-9) }

    /// How far a change is after `time`, and where a push of 1 got to, with the speeds of both.
    nonisolated private func state(at time: Double) -> (change: Double, push: Double, changeSpeed: Double, pushSpeed: Double) {
        let time = max(time, 0)
        let change = Animation.springProgress(time, response, dampingRatio)
        let push = Animation.spring(self).push(at: time)?.value ?? 0
        return (change, push, stiffness * push, 1 - change - damping * push)
    }

    nonisolated public func value<V: VectorArithmetic>(target: V, initialVelocity: V = .zero, time: TimeInterval) -> V {
        let state = state(at: time)
        return target.scaled(by: state.change) + initialVelocity.scaled(by: state.push)
    }

    nonisolated public func velocity<V: VectorArithmetic>(target: V, initialVelocity: V = .zero, time: TimeInterval) -> V {
        let state = state(at: time)
        return target.scaled(by: state.changeSpeed) + initialVelocity.scaled(by: state.pushSpeed)
    }

    nonisolated public func update<V: VectorArithmetic>(value: inout V, velocity: inout V, target: V, deltaTime: TimeInterval) {
        let way = target - value, speed = velocity
        velocity = self.velocity(target: way, initialVelocity: speed, time: deltaTime)
        value += self.value(target: way, initialVelocity: speed, time: deltaTime)
    }

    nonisolated public func force<V: VectorArithmetic>(target: V, position: V, velocity: V) -> V {
        (target - position).scaled(by: stiffness) - velocity.scaled(by: damping)
    }

    nonisolated public func value<V: Animatable>(fromValue: V, toValue: V, initialVelocity: V, time: TimeInterval) -> V {
        var result = fromValue
        result.animatableData += value(
            target: toValue.animatableData - fromValue.animatableData, initialVelocity: initialVelocity.animatableData, time: time
        )
        return result
    }

    nonisolated public func velocity<V: Animatable>(fromValue: V, toValue: V, initialVelocity: V, time: TimeInterval) -> V {
        var result = fromValue
        result.animatableData = velocity(
            target: toValue.animatableData - fromValue.animatableData, initialVelocity: initialVelocity.animatableData, time: time
        )
        return result
    }

    /// Until the value stays within `epsilon` of the target.
    nonisolated public func settlingDuration<V: VectorArithmetic>(target: V, initialVelocity: V = .zero, epsilon: Double) -> TimeInterval {
        guard dampingRatio > 0.001 else { return .infinity }
        func isMoving(_ time: Double) -> Bool {
            let state = state(at: time)
            let left = initialVelocity.scaled(by: state.push) - target.scaled(by: 1 - state.change)
            return left.magnitudeSquared > epsilon * epsilon
        }
        let step = max(response, 1e-3) / 60
        var last = 0.0, time = 0.0
        while time - last < 2 * response, time < 1000 * max(response, 1e-3) {
            if isMoving(time) { last = time + step }
            time += step
        }
        return last
    }
}

extension Animation {
    public static func spring(duration: TimeInterval = 0.5, bounce: Double = 0, blendDuration: Double) -> Animation {
        spring(duration: duration, bounce: bounce)
    }

    public static func spring(bounce: Double, blendDuration: Double = 0) -> Animation { spring(duration: 0.5, bounce: bounce) }

    @_disfavoredOverload
    public static func interactiveSpring(duration: TimeInterval = 0.15, extraBounce: Double = 0, blendDuration: TimeInterval = 0.25) -> Animation {
        spring(duration: duration, bounce: 0.14 + extraBounce)
    }

    public static func interpolatingSpring(_ spring: Spring, initialVelocity: Double = 0) -> Animation { .spring(spring) }

    /// When the change counts as done, for what waits for it.
    nonisolated public func logicallyComplete(after duration: TimeInterval) -> Animation {
        var result = self
        result.completesAfter = duration
        return result
    }
}

// MARK: Feedback

extension SensoryFeedback {
    /// How hard the things are that seem to touch.
    public struct Flexibility: Hashable, Sendable {
        let weight: ImpactWeight
        nonisolated public static let rigid = Flexibility(weight: .rigid)
        nonisolated public static let solid = Flexibility(weight: .medium)
        nonisolated public static let soft = Flexibility(weight: .soft)
    }

    nonisolated public static func impact(flexibility: Flexibility, intensity: Double = 1) -> SensoryFeedback {
        .impact(weight: flexibility.weight, intensity: intensity)
    }
}

// MARK: Bindings

extension Binding {
    /// To an optional. Setting it to nil does nothing.
    nonisolated public init<V>(_ base: Binding<V>) where Value == V? {
        self.init(get: { base.wrappedValue }, set: { if let new = $0 { base.wrappedValue = new } })
    }

    /// Nil if there is no value now. While there is none later, the last one is read.
    @MainActor public init?(_ base: Binding<Value?>) {
        guard let first = base.wrappedValue else { return nil }
        nonisolated(unsafe) var last = first
        self.init(get: {
            if let now = base.wrappedValue { last = now }
            return last
        }, set: { last = $0; base.wrappedValue = $0 })
    }

    nonisolated public init<V: Hashable>(_ base: Binding<V>) where Value == AnyHashable {
        self.init(get: { AnyHashable(base.wrappedValue) }, set: { if let new = $0.base as? V { base.wrappedValue = new } })
    }
}

// MARK: Insets of UIKit and AppKit

public struct NSDirectionalEdgeInsets: Hashable, Sendable {
    public var top: CGFloat
    public var leading: CGFloat
    public var bottom: CGFloat
    public var trailing: CGFloat
    nonisolated public static let zero = NSDirectionalEdgeInsets()

    nonisolated public init(top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0) {
        (self.top, self.leading, self.bottom, self.trailing) = (top, leading, bottom, trailing)
    }
}

extension EdgeInsets {
    nonisolated public init(_ insets: NSDirectionalEdgeInsets) {
        self.init(top: insets.top, leading: insets.leading, bottom: insets.bottom, trailing: insets.trailing)
    }
}

// MARK: Fonts

extension Font {
    nonisolated public static var `default`: Font { .system(.body) }

    /// A size that doesn't follow the person's text size. (Hosts let sizes in points follow it.)
    nonisolated public static func custom(_ name: String, fixedSize: CGFloat) -> Font { .custom(name, size: fixedSize) }

    nonisolated public func bold(_ isActive: Bool) -> Font { isActive ? bold() : fontWeight == .bold ? weight(.regular) : self }

    nonisolated public func italic(_ isActive: Bool) -> Font {
        var copy = self
        copy.isItalic = isActive
        return copy
    }

    nonisolated public func monospaced(_ isActive: Bool) -> Font {
        var copy = self
        copy.design = isActive ? .monospaced : design == .monospaced ? .default : design
        return copy
    }

    nonisolated public func pointSize(_ size: CGFloat) -> Font {
        var copy = self
        (copy.style, copy.pointSize) = (nil, Double(size))
        return copy
    }

    nonisolated public func scaled(by factor: CGFloat) -> Font { pointSize(CGFloat(pointSize) * factor) }
}

// MARK: Texts that stay texts

/// What a screen reader is told of a `Text` instead of what it shows.
struct TextAccessibility: Sendable {
    var label: String?
    var heading: AccessibilityHeadingLevel?
}

extension Text {
    /// Nil if it is what is shown.
    nonisolated var spokenLabel: String? {
        if let label = accessibility.label { return label }
        guard case .joined(let parts)? = source, parts.contains(where: { $0.spokenLabel != nil }) else { return nil }
        return parts.map { $0.spokenLabel ?? $0.content }.joined()
    }

    nonisolated private func with(_ change: (inout TextAccessibility) -> Void) -> Text {
        var text = self
        change(&text.accessibility)
        return text
    }

    nonisolated public func accessibilityLabel(_ label: Text) -> Text { with { $0.label = label.content } }
    nonisolated public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> Text { accessibilityLabel(Text(labelKey)) }
    @_disfavoredOverload nonisolated public func accessibilityLabel<S: StringProtocol>(_ label: S) -> Text {
        accessibilityLabel(Text(verbatim: String(label)))
    }
    nonisolated public func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> Text { with { $0.heading = level } }

    public struct Scale: Hashable, Sendable {
        let isSecondary: Bool
        nonisolated public static let `default` = Scale(isSecondary: false)
        nonisolated public static let secondary = Scale(isSecondary: true)
    }

    nonisolated public func textScale(_ scale: Scale, isEnabled: Bool = true) -> Text {
        guard isEnabled else { return self }
        var text = self
        text.style.isSecondaryScale = text.style.isSecondaryScale ?? scale.isSecondary
        return text
    }

    nonisolated public func fontWidth(_ width: Font.Width?) -> Text {
        #if os(Windows)
        if let width, width != .standard { _hasNoEffectYet() }
        #endif
        var text = self
        text.style.width = text.style.width ?? width
        return text
    }

    nonisolated public func typesettingLanguage(_ language: TypesettingLanguage, isEnabled: Bool = true) -> Text { self }
    nonisolated public func typesettingLanguage(_ language: Locale.Language, isEnabled: Bool = true) -> Text { self }
}

private extension VectorArithmetic {
    nonisolated func scaled(by factor: Double) -> Self {
        var copy = self
        copy.scale(by: factor)
        return copy
    }
}
