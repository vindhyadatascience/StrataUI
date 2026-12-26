import Foundation
import Testing
@testable import TepCore

@MainActor
private final class Stage {
    let backend = MockBackend(autoFlush: true)
    let reconciler: Reconciler
    var time = 100.0

    init(_ view: some View) {
        reconciler = Reconciler(backend: backend)
        reconciler.animator.isAutomatic = false
        reconciler.animator.clock = { [unowned self] in self.time }
        reconciler.mount(view)
    }

    func wait(_ seconds: Double) {
        time += seconds
        reconciler.animator.showFrame()
    }

    func tap(_ title: String) {
        guard let button = backend.findWidgets(where: { $0.descriptor.kind == .button && $0.descriptor.properties.title == title }).first else {
            Issue.record("no button \(title)")
            return
        }
        backend.tap(button.handle)
        reconciler.flushIfNeeded()
    }

    func text(_ text: String) -> WidgetProperties? {
        backend.findWidgets(where: { $0.descriptor.kind == .text && $0.descriptor.properties.text == text }).first?.descriptor.properties
    }
}

private func near(_ a: Double?, _ b: Double, _ tolerance: Double = 0.01) -> Bool { a.map { abs($0 - b) < tolerance } ?? false }

/// Turns in from one side and out to the other.
private struct Turning: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.rotationEffect(.degrees(90 * phase.value)).opacity(phase.isIdentity ? 1 : 0)
    }
}

/// Made of one with a name.
private struct Dropping: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        MoveTransition(edge: .top).apply(content: content.rotationEffect(.degrees(phase.isIdentity ? 0 : 40)), phase: phase)
    }
}

private struct Tilt: ViewModifier {
    var degrees: Double
    func body(content: Content) -> some View { content.rotationEffect(.degrees(degrees)) }
}

private struct Comes: View {
    let transition: AnyTransition
    @State var isShown = false
    var body: some View {
        VStack {
            Button("toggle") { TepCore.withAnimation(.linear(duration: 1)) { isShown.toggle() } }
            if isShown { Text("it").transition(transition) }
        }
    }
}

private struct Shake: GeometryEffect {
    var shakes: Double
    var animatableData: Double {
        get { shakes }
        set { shakes = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * shakes, y: size.height))
    }
}

private struct Shaken: View {
    @State private var shakes = 0.0
    var body: some View {
        VStack {
            Button("shake") { TepCore.withAnimation(.linear(duration: 1)) { shakes += 1 } }
            Text("it").modifier(Shake(shakes: shakes))
        }
    }
}

/// Waits for half of the time, then jumps halfway, and counts its frames.
private struct Steps: CustomAnimation {
    struct Count: AnimationStateKey { static let defaultValue = 0 }
    var length: Double
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        guard time < length else { return nil }
        context.state[Count.self] += 1
        return time < length / 2 ? .zero : value.scaled(by: 0.5)
    }
}

/// Takes four seconds, and says that it is faster than it is.
private struct Even: CustomAnimation {
    var merges: Bool
    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        time < 4 ? value.scaled(by: time / 4) : nil
    }
    func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: AnimationContext<V>) -> V? { value.scaled(by: 7) }
    func shouldMerge<V: VectorArithmetic>(
        previous: Animation, value: V, time: TimeInterval, context: inout AnimationContext<V>
    ) -> Bool { merges }
}

private struct Grows: View {
    let animation: Animation
    @State private var width = 100.0
    var body: some View {
        VStack {
            Button("grow") { TepCore.withAnimation(animation) { width += 100 } }
            Text("it").frame(width: width)
        }
    }
}

private extension VectorArithmetic {
    func scaled(by rhs: Double) -> Self {
        var result = self
        result.scale(by: rhs)
        return result
    }
}

private struct Fades: View {
    let animation: Animation
    @State private var isFaded = false
    var body: some View {
        VStack {
            Button("fade") { TepCore.withAnimation(animation) { isFaded.toggle() } }
            Text("it").opacity(isFaded ? 0 : 1)
        }
    }
}

@Suite("An app's own transitions and animations")
@MainActor
struct OwnTransitionTests {
    @Test("An app's own transition shows its phases, coming in and leaving")
    func phases() {
        let stage = Stage(Comes(transition: AnyTransition(Turning())))
        stage.tap("toggle")
        #expect(near(stage.text("it")?.rotationDegrees, -90) && near(stage.text("it")?.opacity, 0))
        stage.wait(0.5)
        #expect(near(stage.text("it")?.rotationDegrees, -45) && near(stage.text("it")?.opacity, 0.5))
        stage.wait(0.6)
        #expect(near(stage.text("it")?.rotationDegrees, 0) && near(stage.text("it")?.opacity, 1))

        stage.tap("toggle")
        stage.wait(0.5)
        #expect(near(stage.text("it")?.rotationDegrees, 45) && near(stage.text("it")?.opacity, 0.5))
        #expect(stage.text("it")?.allowsHitTesting == false)
        stage.wait(0.6)
        #expect(stage.text("it") == nil)
    }

    @Test("What is there from the start doesn't come in, and without an animation nothing does")
    func still() {
        let stage = Stage(VStack { Text("it").transition(Turning()) })
        #expect(near(stage.text("it")?.rotationDegrees, 0) && near(stage.text("it")?.opacity, 1))
        #expect(!stage.reconciler.animator.isRunning)
    }

    @Test("A view that is back before it has left goes on from how it looked")
    func returning() {
        let stage = Stage(Comes(transition: AnyTransition(Turning())))
        stage.tap("toggle")
        stage.wait(1.1)
        stage.tap("toggle")
        stage.wait(0.3)
        #expect(near(stage.text("it")?.rotationDegrees, 27))
        stage.tap("toggle")
        #expect(near(stage.text("it")?.rotationDegrees, 27) && near(stage.text("it")?.opacity, 0.7))
        stage.wait(0.5)
        #expect(near(stage.text("it")?.rotationDegrees, 13.5) && near(stage.text("it")?.opacity, 0.85))
        stage.wait(0.6)
        #expect(near(stage.text("it")?.rotationDegrees, 0) && near(stage.text("it")?.opacity, 1))
        #expect(stage.text("it")?.allowsHitTesting != false && !stage.reconciler.animator.isRunning)
    }

    @Test("An app's own animation can go on with the one it interrupts, and tells its speed")
    func merging() {
        let stage = Stage(Grows(animation: Animation(Even(merges: true))))
        stage.tap("grow")
        stage.wait(1)
        #expect(near(stage.text("it")?.frame?.width, 125))
        stage.tap("grow")
        // From the start to the new end, as if that had always been the end.
        #expect(near(stage.text("it")?.frame?.width, 150))
        stage.wait(1)
        #expect(near(stage.text("it")?.frame?.width, 200))
        stage.wait(2.1)
        #expect(near(stage.text("it")?.frame?.width, 300) && !stage.reconciler.animator.isRunning)

        let other = Stage(Grows(animation: Animation(Even(merges: false))))
        other.tap("grow")
        other.wait(1)
        other.tap("grow")
        #expect(near(other.text("it")?.frame?.width, 125))
        #expect(near(Animation(Even(merges: true)).speed(at: 1, speed: 0), 7))
    }

    @Test("A transition of an app can be made of others, and combined with them")
    func made() {
        var stage = Stage(Comes(transition: AnyTransition(Dropping())))
        stage.tap("toggle")
        #expect(near(stage.text("it")?.shiftY, -1) && near(stage.text("it")?.rotationDegrees, 40))
        stage.wait(0.5)
        #expect(near(stage.text("it")?.shiftY, -0.5) && near(stage.text("it")?.rotationDegrees, 20))

        stage = Stage(Comes(transition: AnyTransition(Turning()).combined(with: .slide)))
        stage.tap("toggle")
        stage.wait(0.5)
        #expect(near(stage.text("it")?.shiftX, -0.5) && near(stage.text("it")?.rotationDegrees, -45))
    }

    @Test("Coming in one way and leaving another, the view stays the same")
    func asymmetric() {
        let stage = Stage(Comes(transition: AnyTransition(AsymmetricTransition(insertion: Turning(), removal: .move(edge: .bottom)))))
        stage.tap("toggle")
        stage.wait(1.1)
        let handle = stage.backend.findWidgets { $0.descriptor.properties.text == "it" }.first?.handle
        #expect(near(stage.text("it")?.opacity, 1))
        stage.tap("toggle")
        stage.wait(0.5)
        #expect(near(stage.text("it")?.shiftY, 0.5) && near(stage.text("it")?.opacity, 1) && near(stage.text("it")?.rotationDegrees, 0))
        #expect(stage.backend.findWidgets { $0.descriptor.properties.text == "it" }.first?.handle == handle)
    }

    @Test("modifier(active:identity:) goes from one state of a modifier to the other")
    func modifier() {
        let stage = Stage(Comes(transition: .modifier(active: Tilt(degrees: 60), identity: Tilt(degrees: 0)).animation(.linear(duration: 2))))
        stage.tap("toggle")
        #expect(near(stage.text("it")?.rotationDegrees, 60))
        stage.wait(1)
        #expect(near(stage.text("it")?.rotationDegrees, 30))
    }

    @Test("Hosts that show transitions themselves fade an app's own")
    func hosts() {
        let backend = MockBackend(autoFlush: true)
        backend.showsTransitionFrames = false
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { Text("it").transition(Turning()) })
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties.transitionName) == ["opacity"])
    }

    @Test("A geometry effect moves its view with its animatable data and size")
    func geometry() throws {
        let stage = Stage(Shaken())
        // It is on the widget that tells the size.
        func box() -> MockBackend.WidgetRecord? { stage.backend.findWidgets { $0.descriptor.properties.offsetX != nil }.first }
        #expect(near(box()?.descriptor.properties.offsetX, 0))
        stage.tap("shake")
        stage.wait(0.5)
        #expect(near(box()?.descriptor.properties.offsetX, 5))
        stage.wait(0.6)
        #expect(near(box()?.descriptor.properties.offsetX, 10))
        #expect(!stage.reconciler.animator.isRunning)
        stage.backend.layOut(try #require(box()?.handle), size: CGSize(width: 40, height: 30))
        stage.reconciler.flushIfNeeded()
        #expect(near(box()?.descriptor.properties.offsetY, 30))
    }

    @Test("A projection has a way back, and its affine part turns the view")
    func projection() {
        let turned = ProjectionTransform(CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 5, ty: 6))
        let same = turned.concatenating(turned.inverted())
        #expect(near(same.m11, 1) && near(same.m12, 0) && near(same.m31, 0) && near(same.m33, 1))
        #expect(ProjectionTransform().isIdentity && !turned.isIdentity)
        var flat = ProjectionTransform()
        flat.m11 = 0
        let had = flat
        #expect(!flat.invert() && flat == had)

        let stage = Stage(VStack { Text("it").projectionEffect(turned) })
        #expect(near(stage.text("it")?.rotationDegrees, 90) && near(stage.text("it")?.offsetX, 5))
        #expect(stage.text("it")?.projection == nil)
    }

    #if !os(Windows)
    @Test("Shear and perspective reach the host as a matrix, and are animated")
    func shear() {
        struct Leans: View {
            @State var isLeaning = false
            var body: some View {
                VStack {
                    Button("lean") { TepCore.withAnimation(.linear(duration: 1)) { isLeaning = true } }
                    Text("it").transformEffect(CGAffineTransform(a: 1, b: 0, c: isLeaning ? 1 : 0.5, d: 1, tx: 0, ty: 0))
                }
            }
        }
        let stage = Stage(Leans())
        #expect(near(stage.text("it")?.projection.map { Double($0.m21) }, 0.5) && stage.text("it")?.rotationDegrees == nil)
        stage.tap("lean")
        stage.wait(0.5)
        #expect(near(stage.text("it")?.projection.map { Double($0.m21) }, 0.75))
        stage.wait(0.6)
        #expect(near(stage.text("it")?.projection.map { Double($0.m21) }, 1))

        var far = ProjectionTransform()
        far.m13 = 0.01
        let other = Stage(VStack { Text("it").projectionEffect(far) })
        #expect(other.text("it")?.projection == far)
    }
    #endif

    @Test("An app's own animation is asked for each frame, with what it kept")
    func custom() {
        let stage = Stage(Fades(animation: Animation(Steps(length: 1))))
        stage.tap("fade")
        stage.wait(0.25)
        #expect(near(stage.text("it")?.opacity, 1))
        stage.wait(0.5)
        #expect(near(stage.text("it")?.opacity, 0.5))
        stage.wait(0.5)
        #expect(near(stage.text("it")?.opacity, 0) && !stage.reconciler.animator.isRunning)

        #expect(Animation(Steps(length: 1)) == Animation(Steps(length: 1)) && Animation(Steps(length: 1)) != Animation(Steps(length: 2)))
        #expect(near(Animation(Steps(length: 1)).duration, 1, 0.02))
        #expect(near(Animation(Steps(length: 1)).delay(1).progress(at: 1.75), 0.5))
        var context = AnimationContext<Double>()
        _ = Steps(length: 1).animate(value: 1.0, time: 0, context: &context)
        _ = Steps(length: 1).animate(value: 1.0, time: 0.1, context: &context)
        #expect(context.state[Steps.Count.self] == 2)
    }

    @Test("A keyframe timeline gives the value at any time")
    func keyframes() {
        let timeline = KeyframeTimeline(initialValue: CGPoint.zero) {
            KeyframeTrack(\.x) { LinearKeyframe(10, duration: 1); LinearKeyframe(0, duration: 1) }
            KeyframeTrack(\.y) { LinearKeyframe(4, duration: 1) }
        }
        #expect(timeline.duration == 2)
        #expect(near(timeline.value(time: 0.5).x, 5) && near(timeline.value(time: 0.5).y, 2))
        #expect(near(timeline.value(progress: 0.75).x, 5) && near(timeline.value(progress: 0.75).y, 4))
        #expect(near(timeline.value(time: 9).x, 0))
    }

    @Test("Several animatable values are one")
    func values() {
        var values = AnimatableValues(1.0, CGFloat(2), AnimatablePair(3.0, 4.0))
        values.scale(by: 2)
        #expect(values == AnimatableValues(2.0, CGFloat(4), AnimatablePair(6.0, 8.0)))
        #expect((values - values) == .zero && values.magnitudeSquared == 4 + 16 + 36 + 64)
        // Swift 6.4 never finishes compiling this for a variable.
        let same = values
        #expect(same.value.1 == 4)
    }

    @Test("A schedule of an app's own dates, the periodic one and that of the minutes give the date before now")
    func schedules() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_030)
        let explicit = _TimelineDates(.explicit([now - 5, now - 1, now + 3, now + 4]), from: now)
        #expect(explicit.current == now - 1 && explicit.next == now + 3)
        explicit.advance(to: now + 10)
        #expect(explicit.current == now + 4 && explicit.next == nil)

        let periodic = _TimelineDates(.periodic(from: now - 25, by: 10), from: now)
        #expect(periodic.current == now - 5 && periodic.next == now + 5)
        periodic.advance(to: now + 100_000)
        #expect(periodic.current == now + 99_995)

        let minutes = _TimelineDates(.everyMinute, from: now)
        #expect(minutes.current.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60) == 0)
        #expect(minutes.next! > now && minutes.next! <= now + 60)
    }

    @Test("A timeline view with a schedule of its own shows the date of each entry")
    func timeline() async throws {
        let start = Date()
        // A busy machine can take a while to the first look.
        let dates = [start - 1, start + 1, start + 1.05]
        let stage = Stage(TimelineView(.explicit(dates)) { Text("\(dates.firstIndex(of: $0.date) ?? -1)") })
        #expect(stage.text("0") != nil)
        for _ in 0..<100 where stage.text("2") == nil {
            try await Task.sleep(nanoseconds: 20_000_000)
            stage.reconciler.flushIfNeeded()
        }
        #expect(stage.text("2") != nil)
    }
}
