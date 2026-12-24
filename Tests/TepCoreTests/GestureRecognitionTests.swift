import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

@Suite("What touches are recognized as") @MainActor
struct GestureRecognitionTests {
    final class Log: @unchecked Sendable {
        var values: [String] = []
        func add(_ value: String) { values.append(value) }
        func take() -> [String] {
            defer { values = [] }
            return values
        }
    }

    /// A view with a gesture, and a clock that only moves when told to.
    @MainActor private final class Touch {
        let backend = MockBackend(autoFlush: true)
        let reconciler: Reconciler
        var time = 10.0

        init<V: View>(_ view: V) {
            reconciler = Reconciler(backend: backend)
            reconciler.animator.clock = { [unowned self] in self.time }
            reconciler.mount(view)
        }

        func host(_ kind: String) -> MockBackend.WidgetRecord? {
            backend.findWidgets { $0.descriptor.properties.gestureKind == kind }.first
        }

        private func send(_ phase: GestureEvent.Phase, _ x: Double) {
            guard let host = host("drag") else { Issue.record("no drag host"); return }
            backend.sendGestureEvent(host.handle, event: GestureEvent(kind: .drag, phase: phase, x: x))
        }
        func down() { send(.changed, 0) }
        func move(_ x: Double) { send(.changed, x) }
        func up(_ x: Double = 0) { send(.ended, x) }
        func cancel() { send(.cancelled, 0) }
        func pinch(_ phase: GestureEvent.Phase, scale: Double = 1, rotation: Double = 0) {
            guard let host = host("magnification") else { Issue.record("no pinch host"); return }
            backend.sendGestureEvent(host.handle, event: GestureEvent(kind: .magnification, phase: phase, startX: 7, startY: 8, scale: scale, rotation: rotation))
        }
        /// Lets the timers of the gestures fire.
        func wait(_ seconds: Double) async throws {
            time += seconds
            func session(in node: ViewNode?) -> _GestureSession? {
                node?.gestures ?? node?.children.lazy.compactMap { session(in: $0) }.first
            }
            let session = session(in: reconciler.rootNode)
            #expect(session?.isWaiting == true)
            // The other tests can keep the main thread busy.
            for _ in 0..<500 where session?.isWaiting == true { try await Task.sleep(nanoseconds: 10_000_000) }
        }
    }

    @Test("Two fingers turn a view, from the least angle on")
    func rotation() {
        let log = Log()
        let touch = Touch(Text("A").gesture(
            RotateGesture(minimumAngleDelta: .degrees(5))
                .onChanged { log.add("c\(Int($0.rotation.degrees)) \(Int($0.velocity.degrees)) \(Int($0.startLocation.x))") }
                .onEnded { log.add("e\(Int($0.rotation.degrees))") }
        ))
        touch.pinch(.changed, rotation: 2)
        #expect(log.take() == [])
        touch.time += 0.5
        touch.pinch(.changed, rotation: 12)
        touch.pinch(.ended, rotation: 12)
        #expect(log.take() == ["c12 20 7", "e12"])
        touch.pinch(.changed, scale: 2)
        touch.pinch(.ended, scale: 2)
        #expect(log.take() == [])

        let old = Touch(Text("A").gesture(RotationGesture().onEnded { log.add("\(Int($0.degrees.rounded()))") }))
        old.pinch(.ended, rotation: -30)
        #expect(log.take() == ["-30"])
    }

    @Test("Pinching and turning at once gives both values")
    func pinchAndTurn() {
        let log = Log()
        func text(_ value: SimultaneousGesture<MagnifyGesture, RotateGesture>.Value) -> String {
            "\(value.first.map { "\($0.magnification)" } ?? "-") \(value.second.map { "\(Int($0.rotation.degrees))" } ?? "-")"
        }
        let touch = Touch(Text("A").gesture(
            MagnifyGesture().simultaneously(with: RotateGesture()).onChanged { log.add(text($0)) }.onEnded { log.add("end " + text($0)) }
        ))
        #expect(touch.host("drag") == nil)
        touch.pinch(.changed, scale: 1.5)
        touch.pinch(.changed, scale: 2, rotation: 20)
        touch.pinch(.ended, scale: 2, rotation: 20)
        #expect(log.take() == ["1.5 -", "2.0 20", "end 2.0 20"])
        touch.pinch(.changed, scale: 3)
        touch.pinch(.ended, scale: 3)
        #expect(log.take() == ["3.0 -", "end 3.0 -"], "nothing is left of the one before")
    }

    private struct Pressed: View {
        enum Phase: String { case idle, pressing, dragging }
        @GestureState private var phase = Phase.idle
        let log: Log
        var body: some View {
            Text(phase.rawValue).gesture(
                LongPressGesture(minimumDuration: 0.1).sequenced(before: DragGesture())
                    .updating($phase) { value, state, _ in
                        switch value {
                        case .first(true): state = .pressing
                        case .second(true, let drag): state = drag == nil ? .pressing : .dragging
                        default: state = .idle
                        }
                    }
                    .onEnded { value in
                        guard case .second(true, let drag?) = value else { log.add("?"); return }
                        log.add("moved \(Int(drag.translation.width))")
                    }
            )
        }
    }

    @Test("A drag after a long press begins when the press was long enough")
    func pressThenDrag() async throws {
        let log = Log()
        let touch = Touch(Pressed(log: log))
        func label() -> String? {
            touch.reconciler.flushIfNeeded()
            return touch.backend.findFirst(kind: .text)?.descriptor.properties.text
        }
        #expect(touch.host("drag")?.descriptor.properties.doubleValue == -0.1, "a scroll view has the touch for so long")
        touch.down()
        #expect(label() == "pressing")
        try await touch.wait(0.1)
        touch.move(30)
        #expect(label() == "dragging")
        touch.up(40)
        #expect(label() == "idle" && log.take() == ["moved 40"])

        touch.down()
        touch.move(30)
        #expect(label() == "idle", "moved too early")
        try await touch.wait(0.1)
        touch.up(30)
        #expect(label() == "idle" && log.take() == [])

        touch.down()
        try await touch.wait(0.1)
        touch.up()
        #expect(label() == "idle" && log.take() == [], "not dragged")

        touch.down()
        touch.cancel()
        #expect(label() == "idle" && log.take() == [])
    }

    @Test("Of two taps and one, the first has precedence")
    func doubleOrSingle() async throws {
        let log = Log()
        let touch = Touch(Text("A").gesture(
            TapGesture(count: 2).onEnded { log.add("double") }
                .exclusively(before: TapGesture().onEnded { log.add("tapped") })
                .onEnded { value in if case .first = value { log.add("first") } else { log.add("second") } }
        ))
        touch.down(); touch.up()
        touch.time += 0.1
        touch.down(); touch.up()
        #expect(log.take().filter { $0 != "tapped" } == ["double", "first"])
        touch.time += 1
        touch.down(); touch.up()
        #expect(!log.take().contains("second"), "it may be the first of two")
        try await touch.wait(0.35)
        #expect(log.take() == ["second"])
    }

    @Test("A tap and a drag at once: one of them comes to something")
    func tapOrDrag() {
        let log = Log()
        let touch = Touch(Text("A").gesture(
            TapGesture().onEnded { log.add("tap") }.simultaneously(with: DragGesture().onEnded { log.add("drag \(Int($0.translation.width))") })
        ))
        touch.down(); touch.up()
        #expect(log.take() == ["tap"])
        touch.down(); touch.move(20); touch.up(20)
        #expect(log.take() == ["drag 20"])
    }

    private struct Fling: Gesture {
        let log: Log
        var body: some Gesture<Int> { DragGesture(minimumDistance: 5).map { Int($0.translation.width) }.onEnded { log.add("own \($0)") } }
    }

    @Test("A gesture of an app's own, map and AnyGesture")
    func ownGesture() {
        let log = Log()
        let touch = Touch(Text("A").gesture(AnyGesture(Fling(log: log)).onChanged { log.add("c\($0)") }))
        #expect(touch.host("drag")?.descriptor.properties.doubleValue == 5)
        touch.down(); touch.move(9); touch.up(9)
        #expect(log.take() == ["c9", "own 9"])
    }

    @Test("A mask turns off the gesture, or those of the views inside, and the views stay")
    func masks() throws {
        struct Card: View {
            let mask: GestureMask
            let log: Log
            var body: some View {
                Button("Inside") { log.add("inside") }.gesture(TapGesture().onEnded { log.add("card") }, including: mask)
            }
        }
        struct Screen: View {
            @State private var step = 0
            let log: Log
            var body: some View {
                VStack {
                    Card(mask: [.all, .gesture, .subviews, .none][step], log: log)
                    Button("Next") { step += 1 }
                }
            }
        }
        let log = Log(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Screen(log: log))
        defer { reconciler.unmount() }
        func button(_ title: String) throws -> MockBackend.WidgetRecord {
            try #require(backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title == title }.first)
        }
        let inside = try button("Inside").handle
        var seen: [String] = []
        for step in 0..<4 {
            let card = try #require(backend.findWidgets { $0.children == [inside] }.first)
            backend.tap(card.handle)
            seen.append("\(card.descriptor.properties.gestureKind ?? "none") \(log.take()) \(try button("Inside").descriptor.properties.allowsHitTesting ?? true)")
            if step < 3 { backend.tap(try button("Next").handle); reconciler.flushIfNeeded() }
        }
        #if os(Windows) // It keeps the kind, and has no handler.
        #expect(seen == [#"tap ["card"] true"#, #"tap ["card"] false"#, "tap [] true", "tap [] false"])
        #else
        #expect(seen == [#"tap ["card"] true"#, #"tap ["card"] false"#, "none [] true", "none [] false"])
        #endif
    }

    @Test("The host is told which gestures go before those inside")
    func priority() {
        func isFirst(_ view: some View) -> [Bool?] {
            let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
            defer { reconciler.unmount() }
            return backend.findWidgets { $0.descriptor.properties.gestureKind != nil }.map(\.descriptor.properties.gestureGoesFirst)
        }
        #expect(isFirst(Text("A").highPriorityGesture(TapGesture())) == [true])
        #if !os(Windows)
        #expect(isFirst(Text("A").highPriorityGesture(TapGesture(), isEnabled: false)) == [])
        #endif
        #expect(isFirst(Text("A").simultaneousGesture(TapGesture())) == [nil])
        #expect(isFirst(Text("A").gesture(DragGesture())) == [nil])
    }

    @Test("A long press alone is the host's own, but not one of another length")
    func hostsOwn() async throws {
        let log = Log()
        let usual = Touch(Text("A").gesture(LongPressGesture().onEnded { _ in log.add("long") }))
        let host = try #require(usual.host("longPress"))
        usual.backend.longPress(host.handle)
        #expect(log.take() == ["long"])

        let short = Touch(Text("A").gesture(LongPressGesture(minimumDuration: 0.1).onEnded { _ in log.add("short") }))
        short.down()
        try await short.wait(0.1)
        #expect(log.take() == ["short"])
        short.up()
        #expect(log.take() == [])
    }

    @Test("Where the host tells of movement only, each kind has its own widget")
    func withoutTouchDown() throws {
        let leaves = LongPressGesture().sequenced(before: DragGesture(minimumDistance: 4)).allLeaves
        #expect(_GestureHost.hosts(for: leaves, reportsTouchDown: false).map(\.kind) == ["longPress", "drag"])
        #expect(_GestureHost.hosts(for: leaves, reportsTouchDown: true).map(\.kind) == ["drag"])
        let all = DragGesture().simultaneously(with: MagnifyGesture()).allLeaves
        #expect(_GestureHost.hosts(for: all, reportsTouchDown: true).map(\.kind) == ["drag", "magnification"])
    }

    @Test("Android sends the angle with a pinch")
    func androidAngle() throws {
        let log = Log()
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Text("A").gesture(RotateGesture().onEnded { log.add("\(Int($0.rotation.degrees)) \(Int($0.startLocation.y))") }))
        let host = try #require(backend.currentRoot)
        let event = #"{"type":"magnification","handle":\#(host.rawValue),"textValue":"ended","scale":1,"rotation":45,"startX":1,"startY":2}"#
        try backend.applyInboundEventJSON(Data(event.utf8))
        #expect(log.take() == ["45 2"])
    }
}
