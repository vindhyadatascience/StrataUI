// What a gesture makes of touches. The hosts tell of a finger that goes down, moves and leaves, and
// of two that pinch and turn; whether that is a tap, a long press, a drag or several of them is
// found here, the same for every host. A gesture alone on a view uses the host's own tap or long
// press, which also work with a keyboard and a screen reader.

import Foundation

/// What changed about a gesture.
enum _GesturePhase<Value> {
    /// It may still come to something.
    case possible
    case changed(Value)
    case ended(Value)
    case failed

    func map<T>(_ transform: (Value) -> T) -> _GesturePhase<T> {
        switch self {
        case .possible: .possible
        case .changed(let value): .changed(transform(value))
        case .ended(let value): .ended(transform(value))
        case .failed: .failed
        }
    }

    var state: _GestureState {
        switch self {
        case .possible, .changed: .undecided
        case .ended: .ended
        case .failed: .failed
        }
    }
}

enum _GestureState { case idle, undecided, ended, failed }

struct _GestureInput {
    enum Kind { case down, move, up, cancel, pinch, tap, longPress, time }
    var kind: Kind
    var event: GestureEvent
    /// Where the view is in a space.
    var origin: @MainActor (CoordinateSpace) -> CGPoint

    var distance: Double { hypot(event.x - event.startX, event.y - event.startY) }

    @MainActor func point(_ x: Double, _ y: Double, in space: CoordinateSpace) -> CGPoint {
        let origin = origin(space)
        return CGPoint(x: x + origin.x, y: y + origin.y)
    }
}

/// What a gesture is made of, for the host.
struct _GestureLeaf {
    enum Kind: Equatable { case tap, longPress, drag, pinch }
    var kind: Kind
    /// How many taps, how long to press, or how far to drag.
    var amount = 0.0
    var space = CoordinateSpace.local
    /// How long to press before this one can begin.
    var waits = 0.0
    /// Whether the drag goes on as one of the window.
    var movesWindow = false
}

/// What a gesture knows from one touch to the next. It stays when the view is evaluated again.
@MainActor
final class _GestureMemory {
    let session: _GestureSession
    private var parts: [Int: _GestureMemory] = [:]
    var state = _GestureState.idle
    var count = 0
    var time = 0.0
    var value: Any?
    var held: Any?
    var isDropped = false

    init(_ session: _GestureSession) { self.session = session }

    func part(_ index: Int) -> _GestureMemory {
        if let part = parts[index] { return part }
        let part = _GestureMemory(session)
        parts[index] = part
        return part
    }
}

/// The touches on one view.
@MainActor
final class _GestureSession {
    private(set) lazy var memory = _GestureMemory(self)
    var now: () -> Double = Uptime.now
    /// Takes the gesture as it was last evaluated.
    var send: ((_GestureInput) -> _GestureState?)?
    /// To do when all have been told, so that nobody finds a state that was reset already.
    var afterwards: [@MainActor () -> Void] = []
    private var isDown = false
    private var isPinching = false
    private var hasChanged = false
    /// Where the view was at the start in each space. The hosts add the finger's movement to the
    /// start, so a view that moves along does not change what the gesture reads.
    private var origins: [CoordinateSpace: CGPoint] = [:]
    private var last = GestureEvent(kind: .drag, phase: .changed)
    private var deadlines: [Double] = []
    private var timer: Task<Void, Never>?

    deinit { timer?.cancel() }

    var isWaiting: Bool { !deadlines.isEmpty }

    /// Asks for an input of kind `time` then.
    func wake(at time: Double) { deadlines.append(time) }

    func takes(_ event: GestureEvent, spaces: [CoordinateSpace], source: PositionSource) {
        guard event.kind != .scrollWheel, event.kind != .drop else { return }
        let isPinch = event.kind == .magnification
        let isFirst = isPinch ? !isPinching : !isDown
        if isFirst {
            hasChanged = false
            origins = Dictionary(spaces.map { ($0, source.origin(in: $0)) }, uniquingKeysWith: { a, _ in a })
        }
        // One that was quick may end before the host told of a movement.
        if event.phase == .changed || (event.phase == .ended && !hasChanged) {
            var change = event
            change.phase = .changed
            if isPinch { isPinching = true } else { isDown = true }
            give(isPinch ? .pinch : isFirst ? .down : .move, change)
        }
        guard event.phase != .changed else { return }
        if isPinch { isPinching = false } else { isDown = false }
        give(isPinch ? .pinch : event.phase == .ended ? .up : .cancel, event)
    }

    /// The host's own tap or long press.
    func takes(_ kind: _GestureInput.Kind, at point: CGPoint, source: PositionSource) {
        let event = GestureEvent(kind: .drag, phase: .ended, startX: point.x, startY: point.y, x: point.x, y: point.y)
        finish(send?(_GestureInput(kind: kind, event: event, origin: source.origin(in:))))
    }

    private func give(_ kind: _GestureInput.Kind, _ event: GestureEvent) {
        last = event
        finish(send?(_GestureInput(kind: kind, event: event, origin: { [origins] in origins[$0] ?? .zero })))
    }

    private func finish(_ state: _GestureState??) {
        if state == .some(.undecided) { hasChanged = true }
        let actions = afterwards
        afterwards = []
        for action in actions { action() }
        timer?.cancel()
        guard let next = deadlines.min() else { return }
        let delay = UInt64(max(next - now(), 0) * 1_000_000_000)
        timer = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self else { return }
            // Never too early, whatever the clocks say.
            self.deadlines.removeAll { $0 <= max(self.now(), next) }
            self.give(.time, self.last)
        }
    }
}

/// A gesture that isn't made by its `body`.
@MainActor
protocol _Recognizer<Value>: Gesture {
    /// Nil if nothing changed about it.
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>?
    var leaves: [_GestureLeaf] { get }
}

extension Gesture {
    @MainActor func recognize(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        if let own = self as? any _Recognizer<Value> { return own.update(input, memory) }
        guard Body.self != Never.self, let gesture = body as? any Gesture<Value> else { return nil }
        return gesture.recognize(input, memory)
    }

    @MainActor var allLeaves: [_GestureLeaf] {
        if let own = self as? any _Recognizer { return own.leaves }
        return Body.self == Never.self ? [] : body.allLeaves
    }
}

// MARK: - One gesture

extension DragGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .drag, amount: Double(minimumDistance), space: coordinateSpace)] }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let event = input.event
        func value() -> Value {
            Value(
                location: input.point(event.x, event.y, in: coordinateSpace),
                startLocation: input.point(event.startX, event.startY, in: coordinateSpace),
                button: event.button, pointerKind: event.pointerKind
            )
        }
        switch input.kind {
        case .down, .move:
            if input.kind == .down { memory.state = .idle }
            let isNew = memory.state == .idle
            memory.state = .undecided
            if memory.count == 0 || isNew { memory.count = input.distance >= Double(minimumDistance) ? 1 : 0 }
            return memory.count == 1 ? .changed(value()) : isNew ? .possible : nil
        case .up, .cancel:
            let hadBegun = memory.state == .undecided && memory.count == 1
            memory.state = .idle
            return hadBegun && input.kind == .up ? .ended(value()) : .failed
        default: return nil
        }
    }
}

/// Counts taps.
@MainActor
private func taps(_ count: Int, _ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Void>? {
    /// Between two taps.
    let pause = 0.35
    let now = memory.session.now()
    func fail() -> _GesturePhase<Void>? {
        guard memory.state != .idle else { return nil }
        memory.state = .idle
        memory.count = 0
        return .failed
    }
    switch input.kind {
    case .tap: return .ended(())
    case .down:
        if memory.count > 0, now - memory.time > pause { memory.count = 0 }
        memory.state = .undecided
        memory.time = .infinity
        return .possible
    case .move: return input.distance > 10 ? fail() : nil
    case .up:
        guard memory.state == .undecided else { return nil }
        memory.count += 1
        guard memory.count < count else {
            memory.state = .idle
            memory.count = 0
            return .ended(())
        }
        memory.time = now
        memory.session.wake(at: now + pause)
        return nil
    case .time: return now - memory.time >= pause - 0.001 ? fail() : nil
    case .cancel: return fail()
    case .pinch, .longPress: return nil
    }
}

extension TapGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .tap, amount: Double(count))] }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Void>? { taps(count, input, memory) }
}

extension SpatialTapGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .tap, amount: Double(count), space: coordinateSpace)] }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        taps(count, input, memory)?.map { Value(location: input.point(input.event.x, input.event.y, in: coordinateSpace)) }
    }
}

extension LongPressGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .longPress, amount: minimumDuration)] }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Bool>? {
        let now = memory.session.now()
        switch input.kind {
        case .longPress: return .ended(true)
        case .tap, .pinch: return nil
        case .down:
            memory.state = .undecided
            memory.time = now
            memory.session.wake(at: now + max(minimumDuration, 0))
            return .changed(true)
        case .move, .up, .cancel, .time:
            guard memory.state == .undecided else { return nil }
            let isOver = now - memory.time >= minimumDuration - 0.001
            if input.kind == .cancel || (!isOver && (input.kind == .up || input.distance > Double(maximumDistance))) {
                memory.state = .idle
                return .failed
            }
            guard isOver else { return nil }
            memory.state = .idle
            return .ended(true)
        }
    }
}

/// Two fingers: `amount` is how far they went, and `value` what that means, with its speed.
@MainActor
private func pinch<Value>(
    _ input: _GestureInput, _ memory: _GestureMemory, amount: Double, atLeast least: Double, _ value: (_ speed: Double) -> Value
) -> _GesturePhase<Value>? {
    guard input.kind == .pinch else { return nil }
    let now = memory.session.now()
    if input.event.phase == .changed {
        let isNew = memory.state == .idle
        if isNew { (memory.state, memory.count, memory.time, memory.value) = (.undecided, 0, now, amount) }
        if memory.count == 0, abs(amount) < least { return isNew ? .possible : nil }
        memory.count = 1
        var speed = memory.held as? Double ?? 0
        if now > memory.time { speed = (amount - (memory.value as? Double ?? amount)) / (now - memory.time) }
        (memory.time, memory.value, memory.held) = (now, amount, speed)
        return .changed(value(speed))
    }
    let hadBegun = memory.state == .undecided && memory.count == 1
    let speed = memory.held as? Double ?? 0
    (memory.state, memory.held) = (.idle, nil)
    return hadBegun && input.event.phase == .ended ? .ended(value(speed)) : .failed
}

extension MagnifyGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .pinch)] }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let event = input.event
        return pinch(input, memory, amount: event.scale - 1, atLeast: Double(minimumScaleDelta)) {
            Value(magnification: event.scale, velocity: $0, startLocation: CGPoint(x: event.startX, y: event.startY))
        }
    }
}

extension MagnificationGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .pinch)] }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<CGFloat>? {
        pinch(input, memory, amount: input.event.scale - 1, atLeast: Double(minimumScaleDelta)) { _ in CGFloat(input.event.scale) }
    }
}

extension RotateGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .pinch)] }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let event = input.event
        return pinch(input, memory, amount: event.rotation, atLeast: abs(minimumAngleDelta.degrees)) {
            Value(rotation: .degrees(event.rotation), velocity: .degrees($0), startLocation: CGPoint(x: event.startX, y: event.startY))
        }
    }
}

/// The older `RotateGesture`: its value is the angle.
public struct RotationGesture: Gesture, Equatable, Sendable {
    public typealias Value = Angle
    public typealias Body = Never
    public var minimumAngleDelta: Angle
    nonisolated public init(minimumAngleDelta: Angle = .degrees(1)) { self.minimumAngleDelta = minimumAngleDelta }
}

extension RotationGesture: _Recognizer {
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .pinch)] }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Angle>? {
        pinch(input, memory, amount: input.event.rotation, atLeast: abs(minimumAngleDelta.degrees)) { _ in Angle.degrees(input.event.rotation) }
    }
}

// MARK: - Around another

extension GestureCallbackWrapper: _Recognizer {
    var leaves: [_GestureLeaf] { base.allLeaves }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let phase = base.recognize(input, memory)
        switch phase {
        case .changed(let value): onChangedHandler?(value)
        case .ended(let value): onEndedHandler?(value)
        default: break
        }
        return phase
    }
}

extension GestureStateGesture: _Recognizer {
    var leaves: [_GestureLeaf] { base.allLeaves }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let phase = base.recognize(input, memory.part(0))
        switch phase {
        case .changed(let value):
            memory.state = .undecided
            _applyUpdate(value)
        case .ended, .failed:
            guard memory.state == .undecided else { break }
            memory.state = .idle
            // `onEnded` around this one can still read the state.
            memory.session.afterwards.append { _resetState() }
        default: break
        }
        return phase
    }
}

/// `Gesture.map`.
public struct _MapGesture<Content: Gesture, Value>: Gesture {
    public typealias Body = Never
    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let transform: (Content.Value) -> Value
}

extension _MapGesture: _Recognizer {
    var leaves: [_GestureLeaf] { content.allLeaves }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        content.recognize(input, memory)?.map(transform)
    }
}

public extension Gesture {
    /// The gesture with something else made of its value.
    nonisolated func map<T>(_ body: @escaping (Value) -> T) -> _MapGesture<Self, T> { _MapGesture(content: self, transform: body) }
}

/// A gesture of any type with this value.
public struct AnyGesture<Value>: Gesture {
    public typealias Body = Never
    nonisolated(unsafe) let base: any Gesture<Value>
    nonisolated public init<T: Gesture>(_ gesture: T) where T.Value == Value { base = gesture }
}

extension AnyGesture: _Recognizer {
    var leaves: [_GestureLeaf] { base.allLeaves }
    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? { base.recognize(input, memory) }
}

// MARK: - Of two

extension SimultaneousGesture: _Recognizer {
    var leaves: [_GestureLeaf] { first.allLeaves + second.allLeaves }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let one = memory.part(0), two = memory.part(1)
        let a = first.recognize(input, one.part(0)), b = second.recognize(input, two.part(0))
        guard a != nil || b != nil else { return nil }
        var value = memory.value as? Value ?? Value()
        var hasNews = false
        if let a {
            one.state = a.state
            if case .changed(let new) = a { (value.first, hasNews) = (new, true) }
            if case .ended(let new) = a { (value.first, hasNews) = (new, true) }
        }
        if let b {
            two.state = b.state
            if case .changed(let new) = b { (value.second, hasNews) = (new, true) }
            if case .ended(let new) = b { (value.second, hasNews) = (new, true) }
        }
        memory.value = value
        let states = [one.state, two.state]
        if states.contains(.undecided) { return hasNews ? .changed(value) : .possible }
        // It is over when neither can come to anything more.
        (one.state, two.state, memory.value) = (.idle, .idle, nil)
        return states.contains(.ended) ? .ended(value) : .failed
    }
}

extension SequenceGesture: _Recognizer {
    var leaves: [_GestureLeaf] {
        let before = first.allLeaves
        let wait = before.lazy.filter { $0.kind == .longPress }.map(\.amount).max() ?? 0
        return before + second.allLeaves.map {
            var leaf = $0
            leaf.waits += wait
            return leaf
        }
    }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        if let done = memory.value as? First.Value {
            switch second.recognize(input, memory.part(1)) {
            case nil, .possible?: return nil
            case .changed(let value)?: return .changed(.second(done, value))
            case .ended(let value)?:
                memory.value = nil
                return .ended(.second(done, value))
            case .failed?:
                memory.value = nil
                return .failed
            }
        }
        switch first.recognize(input, memory.part(0)) {
        case nil: return nil
        case .possible?: return .possible
        case .changed(let value)?: return .changed(.first(value))
        case .ended(let value)?:
            memory.value = value
            return .changed(.second(value, nil))
        case .failed?: return .failed
        }
    }
}

/// A finger that is held and then moves. Unlike a drag after a long press, this tells where the finger is
/// as soon as it was held long enough.
package struct _HoldGesture: Gesture, _Recognizer {
    package typealias Body = Never
    package typealias Value = DragGesture.Value
    nonisolated(unsafe) private let parts: SequenceGesture<LongPressGesture, DragGesture>

    nonisolated package init(minimumDuration: Double) {
        parts = SequenceGesture(LongPressGesture(minimumDuration: minimumDuration), DragGesture(minimumDistance: 0))
    }

    var leaves: [_GestureLeaf] { parts.leaves }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<DragGesture.Value>? {
        let phase = parts.update(input, memory), wasHeld = memory.count == 1
        let place = DragGesture.Value(
            location: input.point(input.event.x, input.event.y, in: .local),
            startLocation: input.point(input.event.startX, input.event.startY, in: .local),
            button: input.event.button, pointerKind: input.event.pointerKind
        )
        switch phase {
        case nil: return nil
        case .possible?, .changed(.first)?: return .possible
        case .changed(.second(_, let drag))?:
            memory.count = 1
            return .changed(drag ?? place)
        case .ended?, .failed?:
            memory.count = 0
            // Also without a movement, and when something else takes the touch.
            return wasHeld ? .ended(place) : .failed
        }
    }
}

extension ExclusiveGesture: _Recognizer {
    var leaves: [_GestureLeaf] { first.allLeaves + second.allLeaves }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        let one = memory.part(0), two = memory.part(1)
        let a = first.recognize(input, one)
        var b = second.recognize(input, two)
        if let new = b, memory.isDropped {
            // The first one had this touch.
            if new.state != .undecided { memory.isDropped = false }
            b = nil
        }
        let wasWaiting = memory.state == .undecided
        if let a { memory.state = a.state }
        if let b {
            // A tap that is over waits for whether it was the first of two.
            if case .ended? = memory.held as? _GesturePhase<Second.Value>, b.state != .ended {} else { memory.held = b }
        }
        switch a {
        case .changed(let value)?: return .changed(.first(value))
        case .ended(let value)?:
            memory.isDropped = (memory.held as? _GesturePhase<Second.Value>)?.state == .undecided
            (memory.held, memory.state) = (nil, .idle)
            return .ended(.first(value))
        default: break
        }
        if memory.state == .undecided { return a == nil ? nil : .possible }
        guard let next = wasWaiting ? memory.held as? _GesturePhase<Second.Value> : b else { return a == nil ? nil : .failed }
        if next.state != .undecided { (memory.held, memory.state) = (nil, .idle) }
        return next.map { .second($0) }
    }
}
