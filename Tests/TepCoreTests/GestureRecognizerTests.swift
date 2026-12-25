import Foundation
import Testing
@testable import TepCore

@MainActor
private final class Log {
    var values: [String] = []
    func take() -> [String] {
        defer { values = [] }
        return values
    }
}

private struct Recognizes<Kind: UIGestureRecognizer>: UIGestureRecognizerRepresentable {
    let log: Log
    let make: () -> Kind
    var read: (Kind, Context) -> String = { _, _ in "" }

    final class Coordinator: UIGestureRecognizerDelegate {
        var mayBegin = true
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool { mayBegin }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }
    func makeUIGestureRecognizer(context: Context) -> Kind {
        log.values.append("made")
        let recognizer = make()
        recognizer.delegate = context.coordinator
        return recognizer
    }
    func handleUIGestureRecognizerAction(_ recognizer: Kind, context: Context) {
        log.values.append("\(recognizer.state)\(read(recognizer, context))")
        if recognizer.name == "once" { context.coordinator.mayBegin = false }
    }
}

@Suite("Recognizers of UIKit") @MainActor
struct GestureRecognizerTests {
    @MainActor private final class Stage {
        let backend = MockBackend(autoFlush: true), reconciler: Reconciler
        init(_ view: some View) {
            reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
        }
        func send(_ phase: GestureEvent.Phase, x: Double = 0, y: Double = 0, scale: Double? = nil, rotation: Double? = nil) {
            let kind: GestureEvent.Kind = scale == nil && rotation == nil ? .drag : .magnification
            guard let host = backend.findWidgets(where: { $0.descriptor.properties.gestureKind == kind.rawValue }).first else {
                Issue.record("nothing takes a \(kind)")
                return
            }
            backend.sendGestureEvent(host.handle, event: GestureEvent(
                kind: kind, phase: phase, startX: 10, startY: 20, x: 10 + x, y: 20 + y, scale: scale ?? 1, rotation: rotation ?? 0))
        }
    }

    @Test("A pan begins, changes, ends or is cancelled, and its delegate can refuse it")
    func pan() {
        let log = Log()
        let stage = Stage(Text("a").gesture(Recognizes(log: log, make: { () -> UIPanGestureRecognizer in
            let pan = UIPanGestureRecognizer()
            pan.name = "once"
            return pan
        }, read: { pan, context in
            let moved = pan.translation(in: nil), at = context.converter.localLocation
            defer { if pan.state == .changed { pan.setTranslation(.zero, in: nil) } }
            return " \(Int(moved.x)) at \(Int(at.x)) \(Int(context.converter.localTranslation?.y ?? -1))"
        })))
        stage.send(.changed, x: 5)
        #expect(log.take() == ["made"], "it hasn't moved enough")
        stage.send(.changed, x: 20, y: 3)
        stage.send(.changed, x: 30, y: 3)
        stage.send(.changed, x: 45, y: 3)
        stage.send(.cancelled, x: 45, y: 3)
        #expect(log.take() == ["began 20 at 30 3", "changed 30 at 40 3", "changed 15 at 55 0", "cancelled 0 at 55 0"])
        stage.send(.changed, x: 20)
        stage.send(.ended, x: 20)
        #expect(log.take() == [], "the delegate said no")
        withExtendedLifetime(stage) {}
    }

    @Test("Taps, pinches and rotations")
    func others() {
        let log = Log()
        let tap = Stage(Text("a").gesture(Recognizes(log: log, make: { UITapGestureRecognizer() }, read: { _, _ in "" })))
        #expect(log.take() == ["made"])
        if let host = tap.backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "tap" }).first { tap.backend.tap(host.handle) }
        #expect(log.take() == ["ended"])

        let pinch = Stage(Text("a").gesture(Recognizes(log: log, make: { UIPinchGestureRecognizer() }, read: { recognizer, _ in
            defer { recognizer.scale = 1 }
            return " \(recognizer.scale)"
        })))
        pinch.send(.changed, scale: 2)
        pinch.send(.changed, scale: 3)
        pinch.send(.ended, scale: 3)
        #expect(log.take() == ["made", "began 2.0", "changed 1.5", "ended 1.0"])
        pinch.send(.changed, scale: 2)
        #expect(log.take() == ["began 2.0"], "each pinch starts over")

        let turn = Stage(Text("a").gesture(Recognizes(log: log, make: { UIRotationGestureRecognizer() }, read: { recognizer, _ in
            " \(Int((recognizer.rotation * 180 / .pi).rounded()))"
        })))
        turn.send(.changed, rotation: 30)
        turn.send(.ended, rotation: 45)
        #expect(log.take() == ["made", "began 30", "ended 45"])
    }

    @Test("A long press begins where the finger is held, and a disabled one does nothing")
    func press() async throws {
        let log = Log()
        let stage = Stage(Text("a").gesture(Recognizes(log: log, make: { () -> UILongPressGestureRecognizer in
            let press = UILongPressGestureRecognizer()
            press.minimumPressDuration = 0.05
            return press
        }, read: { press, _ in " \(Int(press.location(in: UIView()).x))" })))
        stage.send(.changed)
        for _ in 0..<1000 where log.values.count < 2 { try await Task.sleep(for: .milliseconds(5)) }
        stage.send(.changed, x: 15)
        stage.send(.ended, x: 15)
        #expect(log.take() == ["made", "began 10", "changed 25", "ended 25"])

        let off = Stage(Text("a").gesture(Recognizes(log: log, make: { () -> UIPanGestureRecognizer in
            let pan = UIPanGestureRecognizer()
            pan.isEnabled = false
            return pan
        })))
        _ = log.take()
        // The host for Windows has a place for the gesture all the same.
        for host in off.backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "drag" }) {
            off.backend.sendGestureEvent(host.handle, event: GestureEvent(kind: .drag, phase: .changed, startX: 0, startY: 0, x: 50, y: 0))
        }
        #expect(log.take() == [])
    }

    #if !canImport(AppKit)
    private struct Panel: NSViewRepresentable {
        let title: String
        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            view.addSubview(NSHostingView(rootView: Text(title)))
            return view
        }
        func updateNSView(_ view: NSView, context: Context) { (view.subviews[0] as? NSHostingView<Text>)?.rootView = Text(title) }
    }
    private struct Controlled: NSViewControllerRepresentable {
        func makeNSViewController(context: Context) -> NSHostingController<Text> { NSHostingController(rootView: Text("controlled")) }
        func updateNSViewController(_ controller: NSHostingController<Text>, context: Context) {}
    }
    private struct Hosts: View {
        @State private var title = "one"
        var body: some View {
            Panel(title: title)
            Controlled()
            Button("Rename") { title = "two" }
        }
    }

    @Test("NSHostingView and NSHostingController show their SwiftUI view inside a representable")
    func hosting() {
        let stage = Stage(Hosts())
        func texts() -> [String] { stage.backend.widgets.values.compactMap(\.descriptor.properties.text) }
        #expect(texts().contains("one") && texts().contains("controlled"))
        if let button = stage.backend.findWidgets(where: { $0.descriptor.kind == .button }).first { stage.backend.tap(button.handle) }
        stage.reconciler.flushIfNeeded()
        #expect(texts().contains("two") && !texts().contains("one"))
    }
    #endif
}
