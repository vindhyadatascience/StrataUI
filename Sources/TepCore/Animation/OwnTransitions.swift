// Transitions that an app makes itself, and what they are made of.

import Foundation

/// Where a view with a transition is.
@frozen public enum TransitionPhase: Equatable, Hashable, Sendable {
    /// About to come in.
    case willAppear
    /// There.
    case identity
    /// Removed, on its way out.
    case didDisappear

    nonisolated public var isIdentity: Bool { self == .identity }
    /// -1 before it comes in, 0 while it is there and 1 when it has left.
    nonisolated public var value: Double {
        switch self {
        case .willAppear: -1
        case .identity: 0
        case .didDisappear: 1
        }
    }
}

public struct TransitionProperties: Sendable {
    nonisolated public var hasMotion: Bool
    nonisolated public init(hasMotion: Bool = true) { self.hasMotion = hasMotion }
}

/// How a view comes and goes: `body` shows it in each phase, and what differs is animated.
@MainActor @preconcurrency
public protocol Transition {
    associatedtype Body: View
    typealias Content = PlaceholderContentView<Self>

    @ViewBuilder func body(content: Content, phase: TransitionPhase) -> Body
    nonisolated static var properties: TransitionProperties { get }
    /// What every host knows it by. Nil for an app's own.
    nonisolated var _name: String? { get }
}

public extension Transition {
    nonisolated static var properties: TransitionProperties { TransitionProperties() }
    nonisolated var _name: String? { nil }

    /// The transition on a view, for others that are made of it.
    func apply<V: View>(content: V, phase: TransitionPhase) -> Body {
        body(content: PlaceholderContentView<Self>(content), phase: phase)
    }
}

/// One that every host knows by its name.
public protocol _NamedTransition: Transition {
    nonisolated var transitionName: String { get }
}

public extension _NamedTransition {
    nonisolated var _name: String? { transitionName }

    /// For use inside of an app's own transition.
    func body(content: PlaceholderContentView<Self>, phase: TransitionPhase) -> _PhasedEffectView<PlaceholderContentView<Self>> {
        _PhasedEffectView(content: content, name: transitionName, phase: phase)
    }
}

/// Shows what a transition with a name does in a phase.
public struct _PhasedEffectView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let name: String
    let phase: TransitionPhase

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        let effect = TransitionEffect(
            name: name, isRemoval: phase == .didDisappear, isRightToLeft: environment.layoutDirection == .rightToLeft)
        let amount = phase.isIdentity ? 0.0 : 1.0
        // The same modifiers in each phase, so that there is something in between.
        ModifierView(content: content) { context in
            if effect.opacity != 1 { context.opacity = 1 - amount * (1 - effect.opacity) }
            if effect.scale != 1 {
                context.scaleX = 1 - amount * (1 - effect.scale)
                context.scaleY = context.scaleX
            }
            if effect.offset != .zero {
                context.offsetX = effect.offset.width * amount
                context.offsetY = effect.offset.height * amount
            }
            if effect.shift != .zero {
                context.shiftX = effect.shift.width * amount
                context.shiftY = effect.shift.height * amount
            }
            if effect.blur > 0 { context.blurRadius = effect.blur * amount }
            if let anchor = effect.anchor { context.transformAnchor = anchor }
        }._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }
}

/// What an `AnyTransition` without a name does.
final class _OwnTransition: Hashable, @unchecked Sendable {
    let apply: @MainActor (AnyView, TransitionPhase) -> AnyView
    init(_ apply: @escaping @MainActor (AnyView, TransitionPhase) -> AnyView) { self.apply = apply }
    static func == (a: _OwnTransition, b: _OwnTransition) -> Bool { a === b }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

extension AnyTransition {
    /// Its name for hosts that show transitions themselves; they fade an app's own.
    static let ownName = "own"

    @MainActor func shown(_ content: AnyView, _ phase: TransitionPhase) -> AnyView {
        own?.apply(content, phase) ?? AnyView(_PhasedEffectView(content: content, name: name, phase: phase))
    }

    nonisolated static func own(
        _ timing: _TransitionTiming? = nil, _ apply: @escaping @MainActor (AnyView, TransitionPhase) -> AnyView
    ) -> AnyTransition {
        var result = AnyTransition(name: ownName, timing: timing)
        result.own = _OwnTransition(apply)
        return result
    }
}

public extension AnyTransition {
    nonisolated init<T: Transition>(_ transition: T) {
        if let name = transition._name {
            self.init(name: name)
        } else {
            nonisolated(unsafe) let transition = transition
            self = .own { AnyView(transition.apply(content: $0, phase: $1)) }
        }
    }

    /// Between two states of a modifier: `active` while the view is out, `identity` when it is there.
    nonisolated static func modifier<E: ViewModifier>(active: E, identity: E) -> AnyTransition {
        nonisolated(unsafe) let (active, identity) = (active, identity)
        return .own { AnyView($0.modifier($1.isIdentity ? identity : active)) }
    }
}

extension AnyTransition {
    /// Both are always there, so that the view stays the same one from coming in to leaving.
    nonisolated static func ownAsymmetric(_ insertion: AnyTransition, _ removal: AnyTransition, _ timing: _TransitionTiming?) -> AnyTransition {
        .own(timing) {
            insertion.shown(removal.shown($0, $1 == .didDisappear ? $1 : .identity), $1 == .willAppear ? $1 : .identity)
        }
    }

    nonisolated static func ownCombined(_ first: AnyTransition, _ second: AnyTransition, _ timing: _TransitionTiming?) -> AnyTransition {
        .own(timing) { second.shown(first.shown($0, $1), $1) }
    }
}

/// `.transition(_:)`.
public struct _TransitionView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let transition: AnyTransition

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        let showsFrames = reconciler.backend.showsTransitionFrames
        let isOwn = transition.own != nil
        let named = ModifierView(content: content) {
            $0.transitionName = isOwn && !showsFrames ? "opacity" : transition.name
            $0.transitionTiming = transition.timing
        }
        guard isOwn, showsFrames, !reconciler.isMeasurementProbe else {
            named._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        var entrance: Animation?
        if node.transitionPhase == nil {
            entrance = reconciler.entranceAnimation(of: node, transition.timing)
            node.transitionPhase = entrance == nil ? .identity : .willAppear
        }
        let identity = node.identity.appending(.slot(0))
        reconciler.releaseWidget(of: node)
        reconciler.replaceChildren(of: node, with: [reconciler.reconcile(
            view: transition.shown(AnyView(named), node.transitionPhase ?? .identity),
            existing: node.childrenByIdentity[identity], identity: identity,
            environment: environment, modifiers: modifiers, parent: node
        )])
        // From how it looks before it is there to how it looks when it is, in the same update.
        guard let entrance else { return }
        if let returning = reconciler.returning(at: node) {
            for widget in node.allWidgets {
                if let look = returning.widgets[widget.identity] { reconciler.animator.resume(widget, from: look) }
            }
        }
        reconciler.change(node, to: .identity, with: entrance)
    }
}

extension ViewNode {
    /// The nodes with an app's own transition that apply when this one is removed: not those of
    /// the views in a stack.
    var ownTransitions: [ViewNode] {
        if transitionPhase != nil { return [self] }
        return widgetHandle == nil || children.count == 1 ? children.flatMap(\.ownTransitions) : []
    }
}

public extension View {
    func transition(_ t: AnyTransition) -> _TransitionView<Self> { _TransitionView(content: self, transition: t) }
    func transition<T: Transition>(_ transition: T) -> _TransitionView<Self> { self.transition(AnyTransition(transition)) }
}

// MARK: - Geometry effects

/// A change to how a view is drawn, as a matrix. The third column is for perspective.
public struct ProjectionTransform: Hashable, Sendable {
    nonisolated public var m11: CGFloat = 1, m12: CGFloat = 0, m13: CGFloat = 0
    nonisolated public var m21: CGFloat = 0, m22: CGFloat = 1, m23: CGFloat = 0
    nonisolated public var m31: CGFloat = 0, m32: CGFloat = 0, m33: CGFloat = 1

    nonisolated public init() {}
    nonisolated public init(_ m: CGAffineTransform) {
        (m11, m12, m21, m22, m31, m32) = (m.a, m.b, m.c, m.d, m.tx, m.ty)
    }

    nonisolated public var isIdentity: Bool { self == ProjectionTransform() }

    /// Row by row.
    nonisolated package var parts: [Double] {
        get { [m11, m12, m13, m21, m22, m23, m31, m32, m33].map(Double.init) }
        set { (m11, m12, m13, m21, m22, m23, m31, m32, m33) = (newValue[0], newValue[1], newValue[2], newValue[3], newValue[4], newValue[5], newValue[6], newValue[7], newValue[8]) }
    }

    nonisolated public var isAffine: Bool { m13 == 0 && m23 == 0 && m33 == 1 }

    nonisolated public func concatenating(_ rhs: ProjectionTransform) -> ProjectionTransform {
        var result = ProjectionTransform()
        result.m11 = m11 * rhs.m11 + m12 * rhs.m21 + m13 * rhs.m31
        result.m12 = m11 * rhs.m12 + m12 * rhs.m22 + m13 * rhs.m32
        result.m13 = m11 * rhs.m13 + m12 * rhs.m23 + m13 * rhs.m33
        result.m21 = m21 * rhs.m11 + m22 * rhs.m21 + m23 * rhs.m31
        result.m22 = m21 * rhs.m12 + m22 * rhs.m22 + m23 * rhs.m32
        result.m23 = m21 * rhs.m13 + m22 * rhs.m23 + m23 * rhs.m33
        result.m31 = m31 * rhs.m11 + m32 * rhs.m21 + m33 * rhs.m31
        result.m32 = m31 * rhs.m12 + m32 * rhs.m22 + m33 * rhs.m32
        result.m33 = m31 * rhs.m13 + m32 * rhs.m23 + m33 * rhs.m33
        return result
    }

    /// False, and nothing changes, if there is no way back.
    @discardableResult
    nonisolated public mutating func invert() -> Bool {
        let a = m22 * m33 - m23 * m32, b = m23 * m31 - m21 * m33, c = m21 * m32 - m22 * m31
        let determinant = m11 * a + m12 * b + m13 * c
        guard abs(determinant) > 1e-12 else { return false }
        var result = ProjectionTransform()
        (result.m11, result.m21, result.m31) = (a / determinant, b / determinant, c / determinant)
        result.m12 = (m13 * m32 - m12 * m33) / determinant
        result.m22 = (m11 * m33 - m13 * m31) / determinant
        result.m32 = (m12 * m31 - m11 * m32) / determinant
        result.m13 = (m12 * m23 - m13 * m22) / determinant
        result.m23 = (m13 * m21 - m11 * m23) / determinant
        result.m33 = (m11 * m22 - m12 * m21) / determinant
        self = result
        return true
    }

    nonisolated public func inverted() -> ProjectionTransform {
        var result = self
        result.invert()
        return result
    }

    /// Without the perspective.
    nonisolated package var affine: CGAffineTransform {
        let scale = abs(m33) > 1e-12 ? m33 : 1
        return CGAffineTransform(a: m11 / scale, b: m12 / scale, c: m21 / scale, d: m22 / scale, tx: m31 / scale, ty: m32 / scale)
    }
}

/// A modifier that draws a view elsewhere, depending on its size, and animates with its `animatableData`.
public protocol GeometryEffect: Animatable, ViewModifier where Body == Never {
    nonisolated func effectValue(size: CGSize) -> ProjectionTransform
}

public extension GeometryEffect {
    func body(content: Content) -> Never { fatalError("The effect draws its view elsewhere, and has no body") }

    /// What is drawn never changes the layout here, so this is the same effect.
    nonisolated func ignoredByLayout() -> _IgnoredByLayoutEffect<Self> { _IgnoredByLayoutEffect(self) }
}

public struct _IgnoredByLayoutEffect<Base: GeometryEffect>: GeometryEffect {
    nonisolated(unsafe) public var base: Base
    nonisolated public init(_ base: Base) { self.base = base }
    nonisolated public func effectValue(size: CGSize) -> ProjectionTransform { base.effectValue(size: size) }
    nonisolated public var animatableData: Base.AnimatableData {
        get { base.animatableData }
        set { base.animatableData = newValue }
    }
}

struct _GeometryEffectView<Content: View, Effect: GeometryEffect>: View, Animatable {
    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) var effect: Effect
    @State private var size = CGSize.zero

    init(content: Content, effect: Effect) { (self.content, self.effect) = (content, effect) }

    nonisolated var animatableData: Effect.AnimatableData {
        get { effect.animatableData }
        set { effect.animatableData = newValue }
    }

    var body: some View {
        content.onGeometryChange(for: CGSize.self, of: { $0.size }) { size = $0 }
            .projectionEffect(effect.effectValue(size: size))
    }
}

extension GeometryEffect {
    /// The effect on `content`, as the only child of `node`.
    func show<Content: View>(
        _ content: Content, on node: ViewNode, _ reconciler: Reconciler, _ environment: EnvironmentValues, _ modifiers: ModifierContext
    ) {
        let identity = node.identity.appending(.slot(0))
        reconciler.replaceChildren(of: node, with: [reconciler.reconcile(
            view: _GeometryEffectView(content: content, effect: self), existing: node.childrenByIdentity[identity], identity: identity,
            environment: environment, modifiers: modifiers, parent: node
        )])
    }
}

public extension View {
    internal func _projected(_ transform: ProjectionTransform) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.projection = transform
            $0.transformAnchor = .topLeading
        }
    }

    /// Draws the view through this matrix. Windows leaves out perspective and shear.
    func projectionEffect(_ transform: ProjectionTransform) -> ModifierView<Self> {
        #if !os(Windows)
        if !transform.isAffine, transform.parts.allSatisfy(\.isFinite) { return _projected(transform) }
        #endif
        let affine = transform.affine
        let isFinite = [affine.a, affine.b, affine.c, affine.d, affine.tx, affine.ty].allSatisfy(\.isFinite)
        return transformEffect(isFinite ? affine : .identity)
    }
}

// MARK: - An app's own animations

public protocol AnimationStateKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

/// What an animation keeps from one frame to the next.
public struct AnimationState<Value: VectorArithmetic> {
    nonisolated(unsafe) var values: [ObjectIdentifier: Any] = [:]
    nonisolated public init() {}

    nonisolated public subscript<K: AnimationStateKey>(key: K.Type) -> K.Value {
        get { values[ObjectIdentifier(key)] as? K.Value ?? K.defaultValue }
        set { values[ObjectIdentifier(key)] = newValue }
    }
}

public struct AnimationContext<Value: VectorArithmetic> {
    nonisolated(unsafe) public var state: AnimationState<Value>
    /// Set this when it looks done, though it still settles.
    nonisolated public var isLogicallyComplete: Bool
    nonisolated public var environment: EnvironmentValues { EnvironmentValues() }

    nonisolated init(state: AnimationState<Value> = AnimationState(), isLogicallyComplete: Bool = false) {
        self.state = state
        self.isLogicallyComplete = isLogicallyComplete
    }

    nonisolated public func withState<T: VectorArithmetic>(_ state: AnimationState<T>) -> AnimationContext<T> {
        AnimationContext<T>(state: state, isLogicallyComplete: isLogicallyComplete)
    }
}

/// An animation that an app computes. A change that interrupts another starts from where that is, unless `shouldMerge`
/// takes over from the other: then `animate` goes on with its time and state, from the same start to the new end.
/// `velocity` is what a spring takes over. `animate` gives the part of `value` that is reached at a time,
/// or nil when it is over.
public protocol CustomAnimation: Hashable, Sendable {
    nonisolated func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V?
    nonisolated func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: AnimationContext<V>) -> V?
    nonisolated func shouldMerge<V: VectorArithmetic>(
        previous: Animation, value: V, time: TimeInterval, context: inout AnimationContext<V>
    ) -> Bool
}

public extension CustomAnimation {
    nonisolated func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: AnimationContext<V>) -> V? { nil }
    nonisolated func shouldMerge<V: VectorArithmetic>(
        previous: Animation, value: V, time: TimeInterval, context: inout AnimationContext<V>
    ) -> Bool { false }
}

/// An app's animation as the curve of an `Animation`. What it keeps belongs to one run of it.
struct _OwnCurve: Hashable, Sendable {
    private final class Run: @unchecked Sendable {
        var state = AnimationState<Double>()
        var durations: [Bool: Double] = [:]
    }

    let base: any CustomAnimation
    private var run = Run()

    init(_ base: any CustomAnimation) { self.base = base }

    var started: _OwnCurve { _OwnCurve(base) }

    /// This going on with what `other` kept, if the app wants that.
    func merged(with other: Animation, at time: Double) -> _OwnCurve? {
        var context = AnimationContext(state: other.own?.run.state ?? AnimationState())
        guard base.shouldMerge(previous: other, value: 1.0, time: time, context: &context) else { return nil }
        let result = started
        result.run.state = context.state
        return result
    }

    /// In changes a second. Nil if the app doesn't say.
    func velocity(at time: Double) -> Double? { base.velocity(value: 1.0, time: time, context: AnimationContext(state: run.state)) }

    /// Without keeping what the app keeps for it.
    func peek(at time: Double) -> Double? {
        var context = AnimationContext(state: run.state)
        return base.animate(value: 1.0, time: time, context: &context)
    }

    static func == (a: Self, b: Self) -> Bool { AnyHashable(a.base) == AnyHashable(b.base) }
    func hash(into hasher: inout Hasher) { hasher.combine(AnyHashable(base)) }

    func progress(at time: Double) -> Double? {
        var context = AnimationContext(state: run.state)
        let value = base.animate(value: 1.0, time: time, context: &context)
        run.state = context.state
        return value
    }

    /// Found by trying, a frame at a time; endless after a minute.
    func duration(settled: Bool) -> Double {
        if let known = run.durations[settled] { return known }
        var context = AnimationContext<Double>()
        let frame = (0..<3600).first {
            base.animate(value: 1.0, time: Double($0) / 60, context: &context) == nil || (!settled && context.isLogicallyComplete)
        }
        let duration = frame.map { Double($0) / 60 } ?? .infinity
        run.durations[settled] = duration
        return duration
    }
}

public extension Animation {
    nonisolated init<A: CustomAnimation>(_ base: A) { self.init(name: "default", curve: .own(_OwnCurve(base))) }

    /// The part of `value` that is reached at `time`; nil when the animation is over.
    nonisolated func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        guard let progress = progress(at: time) else { return nil }
        var result = value
        result.scale(by: progress)
        return result
    }

    nonisolated func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: AnimationContext<V>) -> V? {
        guard progress(at: time) != nil else { return nil }
        var result = value
        result.scale(by: speed(at: time, speed: 0))
        return result
    }
}

// MARK: - Values along keyframes, and of several parts

/// Keyframes without a view: the value at any time.
public struct KeyframeTimeline<Value> {
    nonisolated(unsafe) private let at: (Double) -> Value
    nonisolated public let duration: TimeInterval

    nonisolated public init(initialValue: Value, @KeyframesBuilder<Value> content: () -> some Keyframes<Value>) {
        let keyframes = content()
        duration = keyframes._duration
        at = { time in
            var value = initialValue
            keyframes._apply(at: time, to: &value)
            return value
        }
    }

    nonisolated public func value(time: Double) -> Value { at(min(max(time, 0), duration)) }
    nonisolated public func value(progress: Double) -> Value { value(time: progress * duration) }
}

/// Several animatable values as one, for `animatableData`.
public struct AnimatableValues<each Value: VectorArithmetic>: VectorArithmetic {
    nonisolated(unsafe) public var value: (repeat each Value)

    nonisolated public init(_ value: repeat each Value) { self.value = (repeat each value) }

    nonisolated public static var zero: Self { Self(repeat (each Value).zero) }
    nonisolated public static func + (a: Self, b: Self) -> Self { Self(repeat (each a.value) + (each b.value)) }
    nonisolated public static func - (a: Self, b: Self) -> Self { Self(repeat (each a.value) - (each b.value)) }
    nonisolated public static func == (a: Self, b: Self) -> Bool {
        for (x, y) in repeat (each a.value, each b.value) {
            if x != y { return false }
        }
        return true
    }

    nonisolated public mutating func scale(by rhs: Double) {
        func scaled<V: VectorArithmetic>(_ value: V) -> V {
            var value = value
            value.scale(by: rhs)
            return value
        }
        value = (repeat scaled(each value))
    }

    nonisolated public var magnitudeSquared: Double {
        var sum = 0.0
        for part in repeat each value { sum += part.magnitudeSquared }
        return sum
    }
}

// MARK: - Gestures

public struct GestureInputKinds: OptionSet, Sendable {
    public let rawValue: Int8
    nonisolated public init(rawValue: Int8) { self.rawValue = rawValue }
    nonisolated public static let directTouch = GestureInputKinds(rawValue: 1)
    nonisolated public static let indirectTouch = GestureInputKinds(rawValue: 2)
    nonisolated public static let pencil = GestureInputKinds(rawValue: 4)
    nonisolated public static let pointer = GestureInputKinds(rawValue: 8)
    nonisolated public static let all: GestureInputKinds = [.directTouch, .indirectTouch, .pencil, .pointer]
}

public extension View {
    nonisolated func defersSystemGestures(on edges: Edge.Set) -> Self {
        _hasNoEffectYet()
        return self
    }

    /// Symbol effects do nothing here yet, so there are none to remove.
    nonisolated func symbolEffectsRemoved(_ isEnabled: Bool = true) -> Self { self }

    nonisolated func symbolColorRenderingMode(_ mode: SymbolColorRenderingMode?) -> Self {
        _hasNoEffectYet()
        return self
    }

    nonisolated func symbolVariableValueMode(_ mode: SymbolVariableValueMode?) -> Self {
        _hasNoEffectYet()
        return self
    }
}

public enum SymbolColorRenderingMode: Sendable { case flat, gradient }
public enum SymbolVariableValueMode: Sendable { case color, draw }

// MARK: - Schedules

public enum TimelineScheduleMode: Hashable, Sendable {
    case normal
    /// While less is shown, such as on a dimmed screen. It isn't asked for here.
    case lowFrequency
}

/// Updates at the dates of a sequence.
public struct ExplicitTimelineSchedule<Entries: Sequence>: TimelineSchedule where Entries.Element == Date {
    nonisolated(unsafe) let dates: Entries
    nonisolated public init(_ dates: Entries) { self.dates = dates }
    nonisolated public func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries { dates }
}

public extension TimelineSchedule {
    nonisolated static func explicit<S: Sequence>(_ dates: S) -> ExplicitTimelineSchedule<S>
    where Self == ExplicitTimelineSchedule<S>, S.Element == Date { ExplicitTimelineSchedule(dates) }
}

/// The dates of a schedule, one after the other.
@MainActor
final class _TimelineDates {
    let schedule: any TimelineSchedule
    private(set) var current: Date
    private(set) var next: Date?
    /// What an animation's timeline showed last, and the date in the schedule then.
    var shown: (date: Date, current: Date)?
    private var following: () -> Date?

    init(_ schedule: any TimelineSchedule, from now: Date) {
        self.schedule = schedule
        following = schedule.dates(from: now)
        current = following() ?? now
        next = following()
        advance(to: now)
    }

    /// To the last of them that isn't after `now`.
    func advance(to now: Date) {
        // After a long sleep, not through all that were missed.
        if let next, now.timeIntervalSince(next) > 60 {
            following = schedule.dates(from: now)
            current = following() ?? current
            self.next = following()
        }
        while let date = next, date <= now {
            current = date
            next = following()
        }
    }
}

private extension TimelineSchedule {
    func dates(from start: Date) -> () -> Date? {
        var iterator = entries(from: start, mode: .normal).makeIterator()
        return { iterator.next() }
    }
}
