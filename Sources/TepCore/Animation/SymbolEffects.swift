import Foundation

// Symbol effects move, turn, scale and fade the whole symbol: the icons of the other systems have no layers. Times and
// amounts are those measured of SwiftUI on macOS 27.3.

public struct SymbolEffectOptions: Hashable, Sendable {
    public struct RepeatBehavior: Hashable, Sendable {
        fileprivate enum Kind: Hashable { case continuous, periodic }
        fileprivate var kind: Kind
        fileprivate var count: Int?
        fileprivate var delay = 0.0

        nonisolated public static var periodic: Self { periodic() }
        nonisolated public static func periodic(_ count: Int? = nil, delay: Double? = nil) -> Self {
            Self(kind: .periodic, count: count, delay: delay ?? 0)
        }
        nonisolated public static var continuous: Self { Self(kind: .continuous) }
    }

    var speed = 1.0
    /// Nil for what the effect does by itself.
    fileprivate var behavior: RepeatBehavior?

    nonisolated public static var `default`: Self { Self() }
    nonisolated public static func speed(_ speed: Double) -> Self { Self().speed(speed) }
    nonisolated public static func `repeat`(_ count: Int?) -> Self { Self().repeat(count) }
    nonisolated public static func `repeat`(_ behavior: RepeatBehavior) -> Self { Self().with { $0.behavior = behavior } }
    nonisolated public static var repeating: Self { Self().repeating }
    nonisolated public static var nonRepeating: Self { Self().nonRepeating }

    nonisolated public func speed(_ speed: Double) -> Self { with { $0.speed = speed } }
    nonisolated public func `repeat`(_ count: Int?) -> Self { with { $0.behavior = count.map { .periodic($0) } ?? .continuous } }
    nonisolated public func `repeat`(_ behavior: RepeatBehavior) -> Self { with { $0.behavior = behavior } }
    nonisolated public var repeating: Self { `repeat`(.continuous) }
    nonisolated public var nonRepeating: Self { `repeat`(.periodic(1)) }

    nonisolated private func with(_ change: (inout Self) -> Void) -> Self {
        var copy = self
        change(&copy)
        return copy
    }
}

public struct SymbolEffectDescriptor: Hashable, Sendable {
    enum Kind: Hashable { case bounce, pulse, variableColor, scale, appear, disappear, wiggle, breathe, rotate, drawOn, drawOff }
    enum Direction: Hashable { case up, down, left, right, forward, backward, clockwise, counterClockwise, angle(Double) }
    var kind: Kind
    var direction: Direction?
    /// A symbol that breathes fades too, unless it is plain.
    var isPlain = false

    nonisolated public static let bounce = Self(kind: .bounce)
    nonisolated public static let pulse = Self(kind: .pulse)
    nonisolated public static let variableColor = Self(kind: .variableColor)
    nonisolated public static let scale = Self(kind: .scale)
    nonisolated public static let appear = Self(kind: .appear)
    nonisolated public static let disappear = Self(kind: .disappear)
    nonisolated public static let wiggle = Self(kind: .wiggle)
    nonisolated public static let breathe = Self(kind: .breathe)
    nonisolated public static let rotate = Self(kind: .rotate)
    nonisolated public static let drawOn = Self(kind: .drawOn)
    nonisolated public static let drawOff = Self(kind: .drawOff)

    nonisolated public var up: Self { toward(.up) }
    nonisolated public var down: Self { toward(.down) }
    nonisolated public var left: Self { toward(.left) }
    nonisolated public var right: Self { toward(.right) }
    nonisolated public var forward: Self { toward(.forward) }
    nonisolated public var backward: Self { toward(.backward) }
    nonisolated public var clockwise: Self { toward(.clockwise) }
    nonisolated public var counterClockwise: Self { toward(.counterClockwise) }
    nonisolated public func custom(angle: Double) -> Self { toward(.angle(angle)) }
    nonisolated public func custom(angle: Angle) -> Self { toward(.angle(angle.degrees)) }
    nonisolated public var plain: Self { var copy = self; copy.isPlain = true; return copy }
    nonisolated public var pulse: Self { var copy = self; copy.isPlain = false; return copy }

    // How the layers of a symbol take part, which is all at once here.
    nonisolated public var wholeSymbol: Self { self }
    nonisolated public var byLayer: Self { self }
    nonisolated public var individually: Self { self }
    nonisolated public var iterative: Self { self }
    nonisolated public var cumulative: Self { self }
    nonisolated public var reversing: Self { self }
    nonisolated public var nonReversing: Self { self }
    nonisolated public var reversed: Self { self }
    nonisolated public var nonReversed: Self { self }
    nonisolated public var hideInactiveLayers: Self { self }
    nonisolated public var dimInactiveLayers: Self { self }

    nonisolated private func toward(_ direction: Direction) -> Self {
        var copy = self
        copy.direction = direction
        return copy
    }
}

/// How a symbol looks at one moment of its effects.
struct _SymbolLook: Equatable {
    var scale = 1.0
    var opacity = 1.0
    /// Clockwise, in degrees.
    var angle = 0.0
    /// In parts of the font's size.
    var x = 0.0, y = 0.0

    mutating func add(_ other: Self, _ amount: Double = 1) {
        scale *= 1 + (other.scale - 1) * amount
        opacity *= 1 + (other.opacity - 1) * amount
        angle += other.angle * amount
        x += other.x * amount
        y += other.y * amount
    }
}

extension SymbolEffectDescriptor {
    /// Effects that stay as they are while they are active, instead of moving.
    var isState: Bool {
        switch kind {
        case .scale, .appear, .disappear, .drawOn, .drawOff: true
        default: false
        }
    }

    /// What an active state looks like.
    var state: _SymbolLook {
        switch (kind, direction) {
        case (.scale, .up): _SymbolLook(scale: 1.26)
        case (.scale, .down): _SymbolLook(scale: 0.52)
        // SwiftUI doesn't change it without a direction.
        case (.scale, _): _SymbolLook()
        // Each of them hides the symbol while it is active, also those that sound as if they showed it.
        default: _SymbolLook(scale: 0.85, opacity: 0)
        }
    }

    /// How long one round takes, in seconds.
    var duration: Double {
        switch kind {
        case .bounce: 0.72
        case .wiggle: 0.95
        case .rotate, .pulse: 2
        case .breathe: 3
        case .variableColor: 1.1
        default: 0
        }
    }

    /// One round, which starts and ends with the symbol at rest.
    func round(at time: Double) -> _SymbolLook {
        guard time > 0, time < duration else { return _SymbolLook() }
        switch kind {
        case .bounce:
            let up = Self.value(at: time, [
                (0, 0), (0.04, 0.01), (0.16, 0.18), (0.22, 0.25), (0.26, 0.24), (0.34, 0.08), (0.43, -0.09), (0.47, -0.08),
                (0.52, -0.065), (0.6, -0.02), (0.69, 0),
            ])
            return _SymbolLook(scale: 1 + (direction == .down ? -up : up))
        case .wiggle:
            return time < 0.07 ? _SymbolLook() : wiggled(sin((time - 0.07) / 0.36 * 2 * .pi) * (1 - time / duration), by: 0.07, 12)
        case .rotate:
            let turned = Self.value(at: time, [
                (0, 0), (0.04, 6), (0.16, 36), (0.25, 68), (0.52, 174), (0.69, 232), (0.87, 276), (1.05, 306), (1.32, 335),
                (1.59, 352), (1.93, 360),
            ])
            return _SymbolLook(angle: turned * turning)
        default:
            return moving(at: time)
        }
    }

    /// While it is active, until it isn't.
    func moving(at time: Double) -> _SymbolLook {
        let wave = (1 - cos(time / max(duration, 0.01) * 2 * .pi)) / 2
        switch kind {
        case .bounce:
            return _SymbolLook(scale: 1 + 0.05 * sin(time / 0.44 * 2 * .pi) * (direction == .down ? -1 : 1))
        case .wiggle:
            return wiggled(sin(time / 0.36 * 2 * .pi), by: 0.025, 4)
        case .rotate:
            return _SymbolLook(angle: (time < 1 ? 85 * time * time : 85 + 180 * (time - 1)) * turning)
        case .pulse:
            return _SymbolLook(opacity: 1 - 0.75 * wave)
        case .breathe:
            return _SymbolLook(scale: 1 + 0.2 * wave, opacity: isPlain ? 1 : 1 - 0.75 * wave)
        case .variableColor:
            return _SymbolLook(opacity: 0.65 + 0.35 * min(max(1.6 * cos(time / duration * 2 * .pi), -1), 1))
        default:
            return _SymbolLook()
        }
    }

    private var turning: Double { direction == .counterClockwise ? -1 : 1 }

    private func wiggled(_ amount: Double, by way: Double, _ degrees: Double) -> _SymbolLook {
        switch direction {
        case .clockwise: _SymbolLook(angle: amount * degrees)
        case .counterClockwise: _SymbolLook(angle: -amount * degrees)
        case .up: _SymbolLook(y: -amount * way)
        case .down: _SymbolLook(y: amount * way)
        case .left, .backward: _SymbolLook(x: -amount * way)
        case .angle(let angle): _SymbolLook(x: cos(angle * .pi / 180) * amount * way, y: sin(angle * .pi / 180) * amount * way)
        default: _SymbolLook(x: amount * way)
        }
    }

    private static func value(at time: Double, _ points: [(time: Double, value: Double)]) -> Double {
        guard let next = points.firstIndex(where: { $0.time >= time }) else { return points.last?.value ?? 0 }
        guard next > 0 else { return points[0].value }
        let (a, b) = (points[next - 1], points[next])
        return a.value + (b.value - a.value) * (time - a.time) / (b.time - a.time)
    }
}

/// A `.symbolEffect` around a symbol.
struct _SymbolEffectUse: Equatable {
    enum Trigger {
        case value(any Equatable)
        case active(Bool)
    }
    let effect: SymbolEffectDescriptor
    let options: SymbolEffectOptions
    let trigger: Trigger

    static func == (a: Self, b: Self) -> Bool {
        guard a.effect == b.effect, a.options == b.options else { return false }
        switch (a.trigger, b.trigger) {
        case (.active(let a), .active(let b)): return a == b
        case (.value(let a), .value(let b)): return isSame(a, b)
        default: return false
        }
    }

    static func isSame<A: Equatable>(_ a: A, _ b: any Equatable) -> Bool { (b as? A) == a }
}

/// Where one effect of one symbol is.
@MainActor
final class _SymbolEffectProgress {
    private var last: _SymbolEffectUse
    /// When it began to move, and when it was told to stop.
    private var start: Double?, stop: Double?
    /// How much of a state shows, and where it was when that last changed.
    private var level: (from: Double, to: Double, since: Double)

    init(_ use: _SymbolEffectUse, at time: Double) {
        last = use
        var isActive = false
        if case .active(true) = use.trigger { isActive = true }
        level = (isActive ? 1 : 0, isActive ? 1 : 0, 0)
        if isActive, !use.effect.isState { start = time }
    }

    private static let change = 0.2, end = 0.3

    private func shownLevel(at time: Double) -> Double {
        let progress = min(max((time - level.since) / Self.change, 0), 1)
        return level.from + (level.to - level.from) * progress * (2 - progress)
    }

    func update(_ use: _SymbolEffectUse, at time: Double, isStill: Bool) {
        defer { last = use }
        switch (last.trigger, use.trigger) {
        case (.value(let old), .value(let new)):
            if !_SymbolEffectUse.isSame(old, new) { (start, stop) = (time, nil) }
        case (.active(let old), .active(let new)) where old != new:
            if use.effect.isState {
                level = (isStill ? (new ? 1 : 0) : shownLevel(at: time), new ? 1 : 0, time)
            } else if new {
                (start, stop) = (time, nil)
            } else {
                stop = time
            }
        default: break
        }
    }

    /// Adds the effect, and answers whether the next frame differs.
    func add(to look: inout _SymbolLook, at time: Double, isStill: Bool) -> Bool {
        let effect = last.effect
        if effect.isState {
            look.add(effect.state, shownLevel(at: time))
            return time - level.since < Self.change && level.from != level.to
        }
        guard let start, !isStill else { return false }
        let speed = max(last.options.speed, 0.01), behavior = last.options.behavior
        var isRound = true
        if case .active = last.trigger { isRound = false }
        if behavior?.kind == .periodic { isRound = true }

        guard isRound else {
            let now = effect.moving(at: (time - start) * speed)
            guard let stop else {
                look.add(now)
                return true
            }
            // It doesn't jump back, and a turning one goes on to where it is upright.
            let left = 1 - (time - stop) / Self.end
            guard left > 0 else {
                self.start = nil
                return false
            }
            var ending = effect.moving(at: (stop - start) * speed)
            ending.angle = effect.kind == .rotate ? ending.angle.truncatingRemainder(dividingBy: 360) : ending.angle
            if effect.kind == .rotate, abs(ending.angle) > 180 { ending.angle -= ending.angle > 0 ? 360 : -360 }
            look.add(ending, left)
            return true
        }

        let length = effect.duration / speed + (behavior?.delay ?? 0)
        let round = ((time - start) / length).rounded(.down)
        // Once, unless it should repeat. One that is told to stop ends its round.
        var count = Double.infinity
        if let behavior { count = behavior.count.map(Double.init) ?? .infinity } else { count = 1 }
        if let stop { count = min(count, ((stop - start) / length).rounded(.up)) }
        guard round < count else {
            self.start = nil
            return false
        }
        look.add(effect.round(at: (time - start - round * length) * speed))
        return true
    }
}

@MainActor
final class _SymbolEffectState {
    static let slot = 97
    var effects: [_SymbolEffectProgress] = []
    /// The latest symbol, and the one that it replaces from `replacedAt` on.
    var image: Image?, replaced: Image?
    var replacedAt = 0.0

    /// The symbol to show, with its look while it replaces another, and whether that goes on.
    func shown(_ new: Image, _ transition: ContentTransition?, at time: Double, isStill: Bool) -> (Image, _SymbolLook, moves: Bool) {
        defer { image = new }
        if let image, image.source != new.source, transition != nil, !isStill { (replaced, replacedAt) = (image, time) }
        guard let transition, let old = replaced else { return (new, _SymbolLook(), false) }
        let now = (time - replacedAt) * max(transition.speed, 0.01), half = 0.24
        let leaving = min(now / half, 1), isOff = transition.name.contains("offUp"), isUp = transition.name.contains("upUp")
        if leaving < 1, !isOff {
            let look = isUp ? _SymbolLook(scale: 1 + 0.25 * leaving, opacity: 1 - 0.7 * leaving * leaving)
                : _SymbolLook(scale: 1 - 0.45 * leaving * leaving)
            return (old, look, true)
        }
        let coming = min((now - (isOff ? 0 : half)) / half, 1), eased = coming * (2 - coming)
        guard coming < 1 else {
            replaced = nil
            return (new, _SymbolLook(), false)
        }
        if isOff { return (new, _SymbolLook(scale: 0.67 + 0.33 * eased, opacity: coming), true) }
        return (new, isUp ? _SymbolLook(scale: 0.6 + 0.4 * eased, opacity: 0.3 + 0.7 * coming) : _SymbolLook(scale: 0.5 + 0.5 * eased), true)
    }
}

private struct _SymbolEffectsKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue: [_SymbolEffectUse] = []
}

private struct _SymbolReplacementKey: EnvironmentKey {
    static let defaultValue: ContentTransition? = nil
}

extension EnvironmentValues {
    var symbolReplacement: ContentTransition? {
        get { self[_SymbolReplacementKey.self] }
        set { self[_SymbolReplacementKey.self] = newValue }
    }

    var symbolEffects: [_SymbolEffectUse] {
        get { self[_SymbolEffectsKey.self] }
        set { self[_SymbolEffectsKey.self] = newValue }
    }
}

extension Image {
    /// Shows the symbol as its effects have it at this moment, and asks for the next one.
    @MainActor func _reconcileWithEffects(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let uses = environment.symbolEffects, time = reconciler.animator.time
        let state = node.stateBackings[_SymbolEffectState.slot] as? _SymbolEffectState ?? _SymbolEffectState()
        node.stateBackings[_SymbolEffectState.slot] = state
        let isStill = environment.accessibilityReduceMotion
        if state.effects.count != uses.count {
            state.effects = uses.map { _SymbolEffectProgress($0, at: time) }
        } else {
            for (progress, use) in zip(state.effects, uses) { progress.update(use, at: time, isStill: isStill) }
        }
        var (image, look, moves) = state.shown(self, environment.symbolReplacement, at: time, isStill: isStill)
        for progress in state.effects where progress.add(to: &look, at: time, isStill: isStill) { moves = true }
        if moves { reconciler.animator.requestFrame(for: node) }

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
        var inner = environment
        inner.symbolEffects = []
        inner.symbolReplacement = nil
        var styled = WidgetProperties()
        modifiers.applying(to: &styled, environment: environment)
        let em = (styled.font ?? .body).pointSize
        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: image.scaleEffect(look.scale).rotationEffect(.degrees(look.angle)).offset(x: look.x * em, y: look.y * em).opacity(look.opacity),
            existing: node.childrenByIdentity[childID], identity: childID, environment: inner, modifiers: modifiers, parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
    }
}

public extension View {
    /// Runs the effect of the symbols inside each time `value` changes.
    nonisolated func symbolEffect<U: Equatable>(
        _ effect: SymbolEffectDescriptor, options: SymbolEffectOptions = .default, value: U
    ) -> some View {
        nonisolated(unsafe) let use = _SymbolEffectUse(effect: effect, options: options, trigger: .value(value))
        return transformEnvironment(\.symbolEffects) { $0.append(use) }
    }

    /// Runs the effect of the symbols inside while `isActive`.
    nonisolated func symbolEffect(
        _ effect: SymbolEffectDescriptor, options: SymbolEffectOptions = .default, isActive: Bool = true
    ) -> some View {
        nonisolated(unsafe) let use = _SymbolEffectUse(effect: effect, options: options, trigger: .active(isActive))
        return transformEnvironment(\.symbolEffects) { $0.append(use) }
    }

    /// Leaves out the effects that views around this one give its symbols.
    nonisolated func symbolEffectsRemoved(_ isEnabled: Bool = true) -> some View {
        transformEnvironment(\.symbolEffects) { if isEnabled { $0 = [] } }
    }
}
