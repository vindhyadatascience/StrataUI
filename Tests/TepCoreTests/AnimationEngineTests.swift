import Foundation
import Observation
import Testing
@testable import TepCore

/// Renders a view with a clock that only moves when told to.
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

    func text(_ text: String) -> WidgetProperties {
        backend.findWidgets(where: { $0.descriptor.kind == .text && $0.descriptor.properties.text == text }).first?.descriptor.properties ?? .init()
    }
}

@Observable private final class Name { var text = "a" }

private func near(_ a: Double?, _ b: Double, _ tolerance: Double = 0.01) -> Bool { a.map { abs($0 - b) < tolerance } ?? false }

#if TEPUI_PREVIEW_MACROS
@Animatable private struct Slice: Shape {
    var start: Angle
    var end: Angle = .degrees(0)
    var inset = 0.0
    @AnimatableIgnored var isClockwise: Bool
    static var count = 0
    func path(in rect: CGRect) -> Path { Path(CGRect(x: inset, y: start.degrees, width: end.degrees, height: isClockwise ? 1 : 0)) }
}

@Animatable private struct Counter: View {
    var number: Double
    @State private var other = 0
    var body: some View { Text("at \(Int(number.rounded()))") }
}
#endif

private struct Comes: View {
    var transition: AnyTransition
    @State private var shows = true
    var body: some View {
        VStack {
            Button("Switch") { withAnimation(.linear(duration: 1)) { shows.toggle() } }
            if shows { Text("guest").transition(transition) }
            Text("host")
        }
    }
}

@Observable private final class Model { var x = 0.0 }

private struct Bar: Shape {
    var fraction: CGFloat
    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }
    func path(in rect: CGRect) -> Path { Path(CGRect(x: 0, y: 0, width: rect.width * fraction, height: rect.height)) }
}

private struct Odometer: View, Animatable {
    var value: Double
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }
    var body: some View { Text(verbatim: "at \(Int(value.rounded()))") }
}

private struct Shake: AnimatableModifier {
    var amount: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(amount, 0) }
        set { amount = newValue.first }
    }
    func body(content: Content) -> some View { content.offset(x: amount * 2) }
}

private func bounds(_ elements: [Path.Command]) -> CGRect {
    var path = Path()
    path.elements = elements
    return path.boundingRect
}

@Suite("Animation engine", .serialized)
@MainActor
struct AnimationEngineTests {
    @Test("Curves, delay, speed and repeats give the right place at each time")
    func curves() {
        let linear = Animation.linear(duration: 2)
        #expect(linear.progress(at: 0) == 0 && linear.progress(at: 1) == 0.5 && linear.progress(at: 2) == nil)
        #expect(near(Animation.easeInOut(duration: 1).progress(at: 0.5), 0.5))
        #expect(near(Animation.easeIn(duration: 1).progress(at: 0.5), 0.315))
        #expect(near(Animation.easeOut(duration: 1).progress(at: 0.5), 0.685))
        #expect(linear.delay(1).progress(at: 0.9) == 0 && linear.delay(1).progress(at: 2) == 0.5 && linear.delay(1).duration == 3)
        #expect(linear.speed(2).progress(at: 0.5) == 0.5 && linear.speed(2).duration == 1)
        let back = linear.repeatForever()
        #expect(near(back.progress(at: 3), 0.5) && near(back.progress(at: 3.5), 0.25) && near(back.progress(at: 4.5), 0.25))
        #expect(near(linear.repeatForever(autoreverses: false).progress(at: 3.5), 0.75) && back.duration == .infinity)
        #expect(linear.repeatCount(3).progress(at: 5.9) != nil && linear.repeatCount(3).progress(at: 6) == nil)
        // A delay outside of the repeats is only waited for once, one inside of them each time.
        #expect(near(back.delay(1).progress(at: 4), 0.5) && near(linear.delay(1).repeatForever(autoreverses: false).progress(at: 3.5), 0))
        #expect(linear != linear.delay(1))
    }

    @Test("Springs overshoot only if they bounce, and settle")
    func springs() {
        func highest(_ animation: Animation) -> Double { stride(from: 0, to: 3, by: 0.01).compactMap { animation.progress(at: $0) }.max() ?? 0 }
        #expect(highest(.bouncy) > 1.03 && highest(.smooth) <= 1 && highest(.spring(duration: 0.5, bounce: -0.3)) <= 1)
        for animation in [Animation.bouncy, .smooth, .snappy, .spring, .default, .spring(duration: 0.5, bounce: -0.5)] {
            #expect(near(animation.progress(at: animation.duration * 0.999), 1, 0.003) && animation.duration < 5)
        }
        #expect(Animation.spring(duration: 0.4).logicalDuration == 0.4)
    }

    @Test("A spring that is interrupted goes on at its speed")
    func springsKeepTheirSpeed() {
        struct Probe: View {
            @State private var x = 0.0
            var body: some View {
                VStack {
                    Text("a").offset(x: x)
                    Odometer(value: x)
                    Button("There") { withAnimation(.spring(duration: 1)) { x = 100 } }
                    Button("Back") { withAnimation(.spring(duration: 1)) { x = 0 } }
                    Button("Jump") { withAnimation(.linear(duration: 1)) { x = 0 } }
                }
            }
        }
        let stage = Stage(Probe())
        stage.tap("There")
        stage.wait(0.2)
        let there = stage.text("a").offsetX ?? 0
        stage.wait(0.01)
        let next = stage.text("a").offsetX ?? 0
        #expect(next > there + 1)
        stage.tap("Back")
        stage.wait(0.01)
        let turned = stage.text("a").offsetX ?? 0
        #expect(abs((turned - next) - (next - there)) < 0.4, "it goes on for a moment")
        #expect(stage.text("at \(Int(turned.rounded()))").text != nil, "animatableData does the same")
        stage.wait(0.5)
        #expect((stage.text("a").offsetX ?? 0) < turned)
        stage.wait(5)
        #expect(near(stage.text("a").offsetX, 0) && !stage.reconciler.animator.isRunning)

        stage.tap("There")
        stage.wait(0.2)
        let fast = stage.text("a").offsetX ?? 0
        stage.tap("Jump")
        stage.wait(0.1)
        #expect(near(stage.text("a").offsetX, fast * 0.9, 0.1), "curves start anew")
    }

    #if TEPUI_PREVIEW_MACROS
    @Test("@Animatable makes animatableData from the stored variables")
    func animatableMacro() {
        var slice = Slice(start: .degrees(10), end: .degrees(20), inset: 3, isClockwise: true)
        var data = slice.animatableData
        #expect(data.second.second == 3)
        data.scale(by: 2)
        slice.animatableData = data
        #expect(near(slice.start.degrees, 20) && near(slice.end.degrees, 40) && slice.inset == 6 && slice.isClockwise)

        struct Probe: View {
            @State private var number = 0.0
            var body: some View {
                VStack {
                    Counter(number: number)
                    Button("Go") { withAnimation(.linear(duration: 1)) { number = 100 } }
                }
            }
        }
        let stage = Stage(Probe())
        stage.tap("Go")
        stage.wait(0.5)
        #expect(stage.backend.findFirst(kind: .text)?.descriptor.properties.text == "at 50")
    }
    #endif

    @Test("withAnimation moves, turns, scales, fades, colors and resizes, and other changes jump")
    func withAnimationMovesEverything() {
        struct Probe: View {
            @State private var on = false
            var body: some View {
                Text("a").opacity(on ? 0 : 1).offset(x: on ? 100 : 0).rotationEffect(.degrees(on ? 90 : 0))
                Text("b").foregroundColor(on ? .red : .blue).frame(width: on ? 200 : 100, height: 20)
                Text("c").scaleEffect(on ? 3 : 1).padding(on ? 20 : 10)
                Button("animated") { withAnimation(.linear(duration: 1)) { on.toggle() } }
                Button("plain") { on.toggle() }
            }
        }
        let stage = Stage(VStack { Probe() })
        stage.tap("animated")
        #expect(stage.text("a").opacity == 1 && stage.text("b").frame?.width == 100, "it starts from what was shown")
        stage.wait(0.5)
        let a = stage.text("a"), b = stage.text("b"), c = stage.text("c")
        #expect(near(a.opacity, 0.5) && near(a.offsetX, 50) && near(a.rotationDegrees, 45))
        #expect(near(b.frame?.width, 150) && near(b.foregroundColor?.red, (ColorValue.red.red + ColorValue.blue.red) / 2))
        #expect(near(c.scaleX, 2) && near((c.padding?.top).map(Double.init), 15))
        stage.wait(0.6)
        #expect(stage.text("a").opacity == 0 && stage.text("b").foregroundColor == .red && !stage.reconciler.animator.isRunning)
        stage.tap("plain")
        #expect(stage.text("a").opacity == 1 && stage.text("a").offsetX == 0 && !stage.reconciler.animator.isRunning)
    }

    @Test("A change keeps its own animation when a view around it changes too", arguments: ["before", "after"])
    func changesTogether(outer: String) {
        struct Inner: View {
            let name: Name
            @State private var on = false
            @State private var isShown = false
            var body: some View {
                Text("own").offset(x: on ? 100 : 0)
                if isShown { Text("new").transition(.opacity) }
                Button("before") { name.text += "!"; withAnimation(.linear(duration: 1)) { on.toggle(); isShown.toggle() } }
                Button("after") { withAnimation(.linear(duration: 1)) { on.toggle(); isShown.toggle() }; name.text += "!" }
                Button("jump") { withAnimation(.linear(duration: 1)) { name.text += "!" }; withAnimation(nil) { on.toggle() } }
            }
        }
        struct Outer: View {
            let name: Name
            var body: some View {
                Text("outer").offset(x: Double(name.text.count) * 10)
                Inner(name: name)
            }
        }
        let stage = Stage(VStack { Outer(name: Name()) })
        stage.tap(outer)
        #expect(stage.text("outer").offsetX == 20 && near(stage.text("own").offsetX, 0))
        stage.wait(0.5)
        #expect(stage.text("outer").offsetX == 20 && near(stage.text("own").offsetX, 50) && near(stage.text("new").opacity, 0.5))
        stage.wait(0.6)
        #expect(near(stage.text("own").offsetX, 100) && !stage.reconciler.animator.isRunning)
        // The other way round: the outer view moves and the inner one jumps.
        stage.tap("jump")
        #expect(near(stage.text("own").offsetX, 0) && near(stage.text("outer").offsetX, 20))
        stage.wait(0.5)
        #expect(near(stage.text("own").offsetX, 0) && near(stage.text("outer").offsetX, 25))
    }

    @Test("An animation that is interrupted goes on from where it was")
    func interruption() {
        struct Probe: View {
            @State private var on = false
            var body: some View {
                Text("a").offset(x: on ? 100 : 0)
                Button("go") { withAnimation(.linear(duration: 1)) { on.toggle() } }
            }
        }
        let stage = Stage(VStack { Probe() })
        stage.tap("go")
        stage.wait(0.6)
        stage.tap("go")
        #expect(near(stage.text("a").offsetX, 60))
        stage.wait(0.5)
        #expect(near(stage.text("a").offsetX, 30))
    }

    @Test("repeatForever goes on while another property is animated, until its own changes")
    func repeating() {
        struct Probe: View {
            @State private var turns = false
            @State private var fades = false
            var body: some View {
                Text("a").rotationEffect(.degrees(turns ? 360 : 0)).opacity(fades ? 0 : 1)
                    .onAppear { withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) { turns = true } }
                Button("fade") { withAnimation(.linear(duration: 1)) { fades.toggle() } }
                Button("stop") { withAnimation(nil) { turns = false } }
            }
        }
        let stage = Stage(VStack { Probe() })
        stage.wait(10.25)
        #expect(near(stage.text("a").rotationDegrees, 90))
        stage.tap("fade")
        stage.wait(0.5)
        #expect(near(stage.text("a").rotationDegrees, 270) && near(stage.text("a").opacity, 0.5))
        stage.wait(1.5)
        #expect(near(stage.text("a").rotationDegrees, 90) && stage.text("a").opacity == 0)
        stage.tap("stop")
        #expect(stage.text("a").rotationDegrees == 0 && !stage.reconciler.animator.isRunning)
    }

    @Test(".animation(value:) animates everything in it, only when its value changes, and nil doesn't")
    func valueAnimation() {
        struct Probe: View {
            @State private var x = 0.0
            @State private var y = 0.0
            var body: some View {
                VStack {
                    Text("in").offset(x: x)
                    VStack { Text("deep").offset(x: x, y: y) }
                }
                .animation(.linear(duration: 1), value: x)
                Text("out").offset(x: x)
                Text("not").offset(x: x).animation(nil, value: x)
                Text("quiet").offset(x: x).transaction { $0.animation = nil }
                Button("x") { x += 10 }
                Button("y") { y += 10 }
                Button("both") { withAnimation(.linear(duration: 2)) { x += 10 } }
            }
        }
        let stage = Stage(VStack { Probe() })
        stage.tap("x")
        stage.wait(0.5)
        #expect(near(stage.text("in").offsetX, 5) && near(stage.text("deep").offsetX, 5) && stage.text("out").offsetX == 10)
        stage.wait(1)
        stage.tap("y")
        #expect(stage.text("deep").offsetY == 10)
        stage.tap("both")
        stage.wait(0.5)
        #expect(near(stage.text("in").offsetX, 15) && near(stage.text("out").offsetX, 12.5))
        #expect(stage.text("not").offsetX == 20 && stage.text("quiet").offsetX == 20)
    }

    @Test("Changes of observable models, bindings and transactions are animated too")
    func sources() {
        struct Probe: View {
            let model: Model
            @State private var y = 0.0
            @State private var z = 0.0
            var body: some View {
                Text("a").offset(x: model.x, y: y)
                Text("b").offset(x: z)
                Button("model") { withAnimation(.linear(duration: 1)) { model.x = 10 } }
                Button("binding") { $y.animation(.linear(duration: 1)).wrappedValue = 10 }
                Button("transaction") { withTransaction(Transaction(animation: .linear(duration: 1))) { z = 10 } }
                Button("disabled") {
                    var transaction = Transaction(animation: .linear)
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { z = 0 }
                }
            }
        }
        let stage = Stage(VStack { Probe(model: Model()) })
        for button in ["model", "binding", "transaction"] { stage.tap(button) }
        stage.wait(0.5)
        #expect(near(stage.text("a").offsetX, 5) && near(stage.text("a").offsetY, 5) && near(stage.text("b").offsetX, 5))
        stage.tap("disabled")
        #expect(stage.text("b").offsetX == 0)
    }

    @Test("animatableData of shapes, views and modifiers goes through what is in between")
    func animatableData() {
        struct Probe: View {
            @State private var on = false
            var body: some View {
                Bar(fraction: on ? 1 : 0).fill(Color.red).frame(width: 100, height: 10)
                Circle().trim(from: 0, to: on ? 1 : 0.5).stroke(Color.blue, lineWidth: 2).frame(width: 40, height: 40)
                Odometer(value: on ? 100 : 0)
                Text("shaken").modifier(Shake(amount: on ? 10 : 0))
                Button("go") { withAnimation(.linear(duration: 1)) { on.toggle() } }
            }
        }
        let stage = Stage(VStack { Probe() })
        for (kind, size) in [(100.0, CGSize(width: 100, height: 10)), (40, CGSize(width: 40, height: 40))] {
            for host in stage.backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "geometry" && $0.descriptor.properties.frame?.width == kind }) {
                stage.backend.layOut(host.handle, size: size)
            }
        }
        stage.reconciler.flushIfNeeded()
        func drawn(_ color: ColorValue) -> CGRect {
            for canvas in stage.backend.findWidgets(where: { $0.descriptor.kind == .canvas }) {
                for command in canvas.descriptor.properties.canvasCommands ?? [] {
                    switch command {
                    case .fill(let path, let own) where own == color: return bounds(path)
                    case .stroke(let path, let own, _, _, _) where own == color: return bounds(path)
                    default: break
                    }
                }
            }
            return .zero
        }
        #expect(near(Double(drawn(.blue).height), 19, 0.5), "half a ring")
        stage.tap("go")
        #expect(stage.text("at 0").text != nil)
        stage.wait(0.5)
        #expect(near(Double(drawn(.red).width), 50) && drawn(.blue).height > 20)
        #expect(stage.text("at 50").text != nil && near(stage.text("shaken").offsetX, 10))
        stage.wait(0.6)
        #expect(near(Double(drawn(.red).width), 100) && near(Double(drawn(.blue).height), 38, 0.5) && stage.text("at 100").text != nil)
        #expect(!stage.reconciler.animator.isRunning)
    }

    @Test("Keyframe tracks move on their own times")
    func keyframes() {
        struct Values { var x = 0.0; var angle = Angle.zero }
        struct Probe: View {
            @State private var count = 0
            var body: some View {
                Text("a").keyframeAnimator(initialValue: Values(), trigger: count) { content, value in
                    content.offset(x: value.x).rotationEffect(value.angle)
                } keyframes: { _ in
                    KeyframeTrack(\.x) {
                        LinearKeyframe(10, duration: 1)
                        MoveKeyframe(50)
                        LinearKeyframe(100, duration: 1)
                    }
                    KeyframeTrack(\.angle) { CubicKeyframe(.degrees(90), duration: 1) }
                }
                Text("b").keyframeAnimator(initialValue: 0.0, repeating: true) { $0.offset(x: $1) } keyframes: { _ in
                    LinearKeyframe(10, duration: 1)
                }
                Button("go") { count += 1 }
            }
        }
        let stage = Stage(VStack { Probe() })
        stage.wait(0.5)
        #expect(stage.text("a").offsetX == 0 && near(stage.text("b").offsetX, 5))
        stage.tap("go")
        stage.wait(0.5)
        #expect(near(stage.text("a").offsetX, 5) && near(stage.text("a").rotationDegrees, 45))
        stage.wait(1)
        #expect(near(stage.text("a").offsetX, 75) && near(stage.text("a").rotationDegrees, 90) && near(stage.text("b").offsetX, 0))
        stage.wait(1)
        #expect(near(stage.text("a").offsetX, 100))
    }

    /// Moves a text by 100 in a second, on a display whose frames the test shows.
    @MainActor
    private final class DisplayStage {
        struct Mover: View {
            @State private var x = 0.0
            var body: some View {
                Text("a").offset(x: x)
                Button("go") { withAnimation(.linear(duration: 1)) { x = x == 100 ? 0 : 100 } }
            }
        }
        let backend = MockBackend(autoFlush: true)
        var reconciler: Reconciler?
        var time = 100.0
        /// One for each frame, and for each other update.
        var clockReads = 0

        init(patience: Duration = .seconds(600)) {
            backend.hasDisplay = true
            let reconciler = Reconciler(backend: backend)
            reconciler.animator.patience = patience
            reconciler.animator.clock = { [unowned self] in
                clockReads += 1
                return time
            }
            reconciler.mount(VStack { Mover() })
            self.reconciler = reconciler
        }

        var x: Double { backend.findWidgets { $0.descriptor.properties.text == "a" }.first?.descriptor.properties.offsetX ?? -1 }
        func go() throws { backend.tap(try #require(backend.findWidgets { $0.descriptor.kind == .button }.first).handle) }
    }

    @Test("The display's frames are asked for while something moves, and one that comes late does nothing")
    func displayFrames() throws {
        let stage = DisplayStage()
        #expect(stage.backend.frame == nil)
        try stage.go()
        let frame = try #require(stage.backend.frame)
        stage.time += 0.5
        frame()
        #expect(near(stage.x, 50) && stage.backend.frame != nil)
        stage.time += 0.5
        frame()
        #expect(near(stage.x, 100) && stage.backend.frame == nil)
        let reads = stage.clockReads
        frame()
        #expect(stage.clockReads == reads)
        try stage.go()
        stage.time += 0.25
        let next = try #require(stage.backend.frame)
        next()
        #expect(near(stage.x, 75))
    }

    @Test("What moves goes on when the display has no frames, and isn't shown twice when it has")
    func missingFrames() throws {
        let stage = DisplayStage()
        try stage.go()
        let animator = try #require(stage.reconciler).animator
        stage.time += 0.25
        let frame = try #require(stage.backend.frame)
        frame()
        let reads = stage.clockReads
        animator.lookForFrames()
        #expect(near(stage.x, 25) && stage.clockReads == reads)
        stage.time += 0.25
        animator.lookForFrames()
        #expect(near(stage.x, 50) && stage.clockReads == reads + 1)
        stage.time += 0.5
        animator.lookForFrames()
        #expect(near(stage.x, 100) && stage.backend.frame == nil)
    }

    @Test("The display's frames are given up in the background, and when the views go away")
    func noFramesLeft() async throws {
        let stage = DisplayStage(patience: .milliseconds(20))
        try stage.go()
        stage.reconciler?.animator.isPaused = true
        #expect(stage.backend.frame == nil)
        stage.reconciler?.animator.isPaused = false
        #expect(stage.backend.frame != nil)
        stage.reconciler?.unmount()
        #expect(stage.backend.frame == nil)

        let abandoned = DisplayStage(patience: .milliseconds(20))
        try abandoned.go()
        #expect(abandoned.backend.frame != nil)
        abandoned.reconciler = nil
        let clock = ContinuousClock(), limit = clock.now + .seconds(10)
        while abandoned.backend.frame != nil, clock.now < limit { try await Task.sleep(for: .milliseconds(10)) }
        #expect(abandoned.backend.frame == nil)
    }

    @Test("An animation's timeline is shown in each frame of the display, also with reduced motion, until it pauses or goes away", arguments: [nil, 1.0 / 60])
    func timelineFrames(interval: Double?) throws {
        @MainActor final class Count { var shown = 0 }
        struct Probe: View {
            let count: Count, interval: Double?
            @State private var isPaused = false
            @State private var isHere = true
            var body: some View {
                if isHere {
                    TimelineView(.animation(minimumInterval: interval, paused: isPaused)) { _ in
                        count.shown += 1
                        return Text("a")
                    }
                    .transaction { $0.disablesAnimations = true }
                }
                Button("pause") { isPaused.toggle() }
                Button("leave") { isHere = false }
            }
        }
        let backend = MockBackend(autoFlush: true), count = Count()
        backend.hasDisplay = true
        let reconciler = Reconciler(backend: backend)
        reconciler.animator.patience = .seconds(600)
        var time = 0.0
        reconciler.animator.clock = { time }
        reconciler.mount(VStack { Probe(count: count, interval: interval) })
        // It is a clock, which goes on without animations too.
        reconciler.changeEnvironment { $0.accessibilityReduceMotion = true }
        func tap(_ index: Int) { backend.tap(backend.findWidgets { $0.descriptor.kind == .button }[index].handle) }
        func showFrames(_ number: Int, each step: Double = 1.0 / 60) -> Int {
            let before = count.shown
            for _ in 0..<number {
                time += step
                backend.frame?()
            }
            return count.shown - before
        }
        #expect(showFrames(5) == 5)
        // A faster display shows it no more often than it asks for.
        #expect(showFrames(10, each: 1.0 / 120) == (interval == nil ? 10 : 5))
        // The display has none, as for a window that is minimized.
        time += 1
        let before = count.shown
        reconciler.animator.lookForFrames()
        reconciler.animator.lookForFrames()
        #expect(count.shown > before)

        tap(0)
        #expect(showFrames(5) <= 1 && backend.frame == nil)
        tap(0)
        #expect(showFrames(5) == 5)
        tap(1)
        #expect(showFrames(5) == 0 && backend.frame == nil)
    }

    @Test("A timeline's date is the same until its next frame, also when the view around it changes for it", arguments: [nil, 1.0 / 60, 1.0 / 20])
    func timelineDate(interval: Double?) throws {
        @MainActor final class Count { var dates = 0 }
        struct Probe: View {
            let count: Count, interval: Double?
            @State private var ticks = 0
            var body: some View {
                Text(verbatim: "ticks \(ticks)")
                TimelineView(.animation(minimumInterval: interval)) { context in
                    Text("a").onChange(of: context.date) {
                        count.dates += 1
                        // Without an end, this one would never come back.
                        if count.dates < 50 { ticks += 1 }
                    }
                }
                Button("around") { ticks += 1 }
            }
        }
        let backend = MockBackend(autoFlush: true), count = Count()
        backend.hasDisplay = true
        let reconciler = Reconciler(backend: backend)
        reconciler.animator.patience = .seconds(600)
        var time = 0.0
        reconciler.animator.clock = { time }
        reconciler.mount(VStack { Probe(count: count, interval: interval) })
        let button = try #require(backend.findWidgets { $0.descriptor.kind == .button }.first).handle
        for _ in 0..<5 { backend.tap(button) }
        #expect(count.dates == 0)
        guard interval != 1.0 / 20 else { return }
        for number in 1...5 {
            // Changes around it don't put its frame off.
            time += 1.0 / 120
            backend.tap(button)
            time += 1.0 / 120
            backend.frame?()
            #expect(count.dates == number)
        }
    }

    @Test("The clock for movements goes in small steps")
    func fineClock() {
        let start = Uptime.now()
        var next = start
        while next == start { next = Uptime.now() }
        #expect(next > start && next - start < 0.01)
    }

    @Test("Frames come by themselves, and completion runs when the animation is over")
    func realTime() async throws {
        struct Probe: View {
            @State private var x = 0.0
            @State private var done = false
            var body: some View {
                Text("a").offset(x: x)
                Text(verbatim: "done \(done)")
                Button("go") {
                    done = false
                    withAnimation(.linear(duration: 0.3)) { x = x == 100 ? 0 : 100 } completion: { done = true }
                }
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { Probe() })
        let button = try #require(backend.findWidgets { $0.descriptor.kind == .button }.first)
        func x() -> Double { backend.findWidgets { $0.descriptor.properties.text == "a" }.first?.descriptor.properties.offsetX ?? -1 }
        func isDone() -> Bool { !backend.findWidgets { $0.descriptor.properties.text == "done true" }.isEmpty }
        var seen: Set<Double> = [], goal = 0.0
        // Other suites keep the main actor busy, and then few of the frames are seen: more of them come with the way back.
        for _ in 0..<20 where seen.count <= 3 {
            goal = 100 - goal
            backend.tap(button.handle)
            #expect(!isDone())
            for _ in 0..<1000 where !isDone() || x() != goal {
                seen.insert(x())
                try await Task.sleep(nanoseconds: 10_000_000)
            }
            #expect(x() == goal && isDone())
        }
        #expect(seen.count > 3, "\(seen.count) places")
        #expect(!reconciler.animator.isRunning)
    }

    private func shown(_ stage: Stage) -> [String] {
        guard let stack = stage.backend.findWidgets(where: { $0.descriptor.kind == .vStack }).first else { return [] }
        return stack.children.compactMap { stage.backend.widgets[$0]?.descriptor.properties.text }
    }

    @Test("A removed view leaves with its transition, in its place, and is then gone")
    func removal() {
        let stage = Stage(Comes(transition: .asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .scale(scale: 0.5)))))
        #expect(stage.text("guest").opacity == nil, "it was there from the start")
        stage.tap("Switch")
        #expect(shown(stage) == ["guest", "host"])
        #expect(stage.text("guest").collapses == "vertical" && stage.text("guest").allowsHitTesting == false)
        stage.wait(0.5)
        #expect(near(stage.text("guest").shiftX, 0.5) && near(stage.text("guest").scaleX, 0.75))
        stage.wait(0.6)
        #expect(shown(stage) == ["host"])
        #expect(!stage.reconciler.animator.isRunning)

        stage.tap("Switch")
        #expect(stage.text("guest").opacity == 0)
        stage.wait(0.5)
        #expect(near(stage.text("guest").opacity, 0.5))
        stage.wait(0.6)
        #expect(stage.text("guest").opacity == nil && stage.text("guest").shiftX == nil)
    }

    @Test("A view that comes back before it has left starts from where it was")
    func turnsBack() {
        let stage = Stage(Comes(transition: .opacity))
        stage.tap("Switch")
        stage.wait(0.25)
        stage.tap("Switch")
        #expect(shown(stage) == ["guest", "host"])
        #expect(near(stage.text("guest").opacity, 0.75))
        stage.wait(0.5)
        #expect(near(stage.text("guest").opacity, 0.875))
        stage.tap("Switch")
        #expect(near(stage.text("guest").opacity, 0.875))
        stage.reconciler.unmount()
        #expect(stage.backend.widgets.isEmpty && !stage.reconciler.animator.isRunning)
    }

    @Test("A transition can have its own animation, and .identity goes at once")
    func ownAnimation() {
        let slow = Stage(Comes(transition: .opacity.animation(.linear(duration: 4))))
        slow.tap("Switch")
        slow.wait(2)
        #expect(near(slow.text("guest").opacity, 0.5))
        let none = Stage(Comes(transition: .identity))
        none.tap("Switch")
        #expect(shown(none) == ["host"])
    }
}
