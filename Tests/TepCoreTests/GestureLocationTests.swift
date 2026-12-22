import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

@Suite("Gesture locations and distances") @MainActor
struct GestureLocationTests {
    final class Log: @unchecked Sendable { var values: [String] = [] }

    private func mount<V: View>(_ view: V) throws -> (Reconciler, MockBackend, WidgetHandle) {
        let backend = MockBackend(autoFlush: true)
        backend.reportsPositions = true
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        let host = try #require(backend.widgets.first { ["tap", "drag", "hover"].contains($0.value.descriptor.properties.gestureKind) }?.key)
        return (reconciler, backend, host)
    }

    private func drag(_ phase: GestureEvent.Phase, _ x: Double, _ y: Double) -> GestureEvent {
        GestureEvent(kind: .drag, phase: phase, startX: 1, startY: 2, x: 1 + x, y: 2 + y)
    }

    private func text(_ p: CGPoint) -> String { "\(Int(p.x)),\(Int(p.y))" }

    @Test("A tap says where it was, in the space asked for")
    func tapLocation() throws {
        let log = Log()
        let (reconciler, backend, host) = try mount(
            VStack { Text("A").onTapGesture(coordinateSpace: .global) { log.values.append(text($0)) } }
        )
        backend.place(host, at: CGPoint(x: 100, y: 200))
        backend.tap(host, at: CGPoint(x: 3, y: 4))
        #expect(log.values == ["103,204"])
        reconciler.unmount()
        let local = Log()
        let (second, other, tapped) = try mount(Text("A").gesture(SpatialTapGesture(count: 2).onEnded { local.values.append(text($0.location)) }))
        #expect(other.widgets[tapped]?.descriptor.properties.doubleValue == 2)
        other.tap(tapped, at: CGPoint(x: 3, y: 4))
        #expect(local.values == ["3,4"])
        second.unmount()
    }

    @Test("A drag begins at its minimum distance, and a click is not a drag")
    func minimumDistance() throws {
        let log = Log()
        let (reconciler, backend, host) = try mount(Text("A").gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { log.values.append("c\(Int($0.translation.width))") }
                .onEnded { log.values.append("e\(Int($0.translation.width))") }
        ))
        for event in [drag(.changed, 0, 0), drag(.ended, 0, 0), drag(.changed, 6, 0), drag(.changed, 12, 0), drag(.changed, 3, 0), drag(.ended, 3, 0)] {
            backend.sendGestureEvent(host, event: event)
        }
        #expect(log.values == ["c12", "c3", "e3"])
        reconciler.unmount()
    }

    @Test("A minimum distance of zero begins at touch down; a cancelled drag does not end")
    func zeroDistance() throws {
        struct Press: View {
            @GestureState private var isPressed = false
            let log: Log
            var body: some View {
                Text(isPressed ? "down" : "up").gesture(
                    DragGesture(minimumDistance: 0).updating($isPressed) { _, state, _ in state = true }
                        .onEnded { _ in log.values.append("ended") }
                )
            }
        }
        let log = Log()
        let (reconciler, backend, host) = try mount(Press(log: log))
        func label() -> String? {
            reconciler.flushIfNeeded()
            return backend.findFirst(kind: .text)?.descriptor.properties.text
        }
        backend.sendGestureEvent(host, event: drag(.changed, 0, 0))
        #expect(label() == "down")
        backend.sendGestureEvent(host, event: drag(.cancelled, 0, 4))
        #expect(label() == "up" && log.values.isEmpty)
        backend.sendGestureEvent(host, event: drag(.changed, 0, 0))
        backend.sendGestureEvent(host, event: drag(.ended, 0, 0))
        #expect(label() == "up" && log.values == ["ended"])
    }

    @Test("A drag in a named space keeps its origin while the view moves along")
    func dragSpace() throws {
        let log = Log()
        let (reconciler, backend, host) = try mount(VStack {
            Text("A").gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("board")).onChanged {
                    log.values.append("\(text($0.startLocation)) \(text($0.location))")
                }
            )
        }.coordinateSpace(name: "board"))
        let board = try #require(reconciler.rootNode?.collectWidgetHandles().first)
        backend.place(board, at: CGPoint(x: 10, y: 10))
        backend.place(host, at: CGPoint(x: 60, y: 110))
        backend.sendGestureEvent(host, event: drag(.changed, 0, 0))
        backend.place(host, at: CGPoint(x: 65, y: 110))
        backend.sendGestureEvent(host, event: drag(.changed, 5, 0))
        #expect(log.values == ["51,102 51,102", "51,102 56,102"])
    }

    @Test("Android passes on where a click was")
    func androidClick() throws {
        let log = Log()
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Text("A").onTapGesture { log.values.append(text($0)) })
        let host = try #require(backend.currentRoot)
        try backend.applyInboundEventJSON(Data(#"{"type":"click","handle":\#(host.rawValue),"x":7.5,"y":9}"#.utf8))
        #expect(log.values == ["7,9"])
        #expect(backend.eventLocation == nil)
    }

    @Test("Continuous hover says where the pointer is")
    func hover() throws {
        let log = Log()
        let (reconciler, backend, host) = try mount(VStack { Text("A").onContinuousHover(coordinateSpace: .global) { phase in
            if case .active(let p) = phase { log.values.append(text(p)) } else { log.values.append("ended") }
        } })
        backend.place(host, at: CGPoint(x: 10, y: 20))
        backend.setHover(host, isHovering: true, at: CGPoint(x: 1, y: 2))
        backend.setHover(host, isHovering: true, at: CGPoint(x: 3, y: 4))
        backend.setHover(host, isHovering: false)
        #expect(log.values == ["11,22", "13,24", "ended"])
        reconciler.unmount()
    }
}
