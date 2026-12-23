import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore
@testable import TepGTK

@MainActor
private final class DummyNativeHandle {
    var updates = 0
}

private struct ProbeNativeRepresentable: TepNativeViewRepresentable {
    typealias NativeViewHandle = DummyNativeHandle

    let propsJSON: String
    let onEvent: @MainActor (String, String?) -> Void

    var nativeViewTypeName: String { "ProbeCanvasSurface" }
    var nativeViewProps: String? { propsJSON }

    func makeNativeView(context: TepNativeViewContext<Void>) -> DummyNativeHandle {
        DummyNativeHandle()
    }

    func updateNativeView(_ nativeView: DummyNativeHandle, context: TepNativeViewContext<Void>) {
        nativeView.updates += 1
    }

    func handleNativeEvent(_ name: String, payload: String?, context: TepNativeViewContext<Void>) {
        onEvent(name, payload)
    }
}

@Suite("Desktop & Cross-Platform Parity Foundation")
@MainActor
struct DesktopParityFoundationTests {

    @Test("TepNativeViewRepresentable propagates props, mounts native handle, and receives events")
    func nativeViewPropsAndEventsRoundTrip() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        var received: [(String, String?)] = []

        reconciler.mount(
            ProbeNativeRepresentable(propsJSON: "{\"mode\":\"interactive\"}") { name, payload in
                received.append((name, payload))
            }
        )

        let host = backend.findFirst(kind: .nativeHost)
        #expect(host != nil)
        #expect(host?.descriptor.properties.nativeViewType == "ProbeCanvasSurface")
        #expect(host?.descriptor.properties.nativeViewProps == "{\"mode\":\"interactive\"}")
        if let handle = host?.handle {
            #expect(backend.nativeViews[handle] is DummyNativeHandle)
            backend.sendNativeEvent(handle, name: "pointerCommit", payload: "{\"id\":7}")
            #expect(received.count == 1)
            #expect(received[0].0 == "pointerCommit")
            #expect(received[0].1 == "{\"id\":7}")
        }
    }

    @Test("onSecondaryDrag and onScrollWheel deliver structured pointer events")
    func secondaryDragAndScrollWheelModifiers() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        var dragValues: [DragGesture.Value] = []
        var wheelDeltas: [CGSize] = []

        reconciler.mount(
            Text("Surface")
                .onSecondaryDrag(minimumDistance: 2, onEnded: { value in
                    dragValues.append(value)
                })
                .onScrollWheel { delta in
                    wheelDeltas.append(delta)
                }
        )

        let secondaryNode = backend.findWidgets { $0.descriptor.properties.gestureKind == "secondaryDrag" }.first
        let wheelNode = backend.findWidgets { $0.descriptor.properties.gestureKind == "scrollWheel" }.first
        #expect(secondaryNode != nil)
        #expect(wheelNode != nil)

        if let h = secondaryNode?.handle {
            backend.sendGestureEvent(
                h,
                event: GestureEvent(
                    kind: .drag,
                    phase: .ended,
                    startX: 10,
                    startY: 20,
                    x: 90,
                    y: 120,
                    button: .secondary,
                    pointerKind: .mouse
                )
            )
        }
        if let h = wheelNode?.handle {
            backend.sendGestureEvent(
                h,
                event: GestureEvent(kind: .scrollWheel, phase: .changed, pointerKind: .mouse, deltaX: 0, deltaY: -1.5)
            )
        }

        #expect(dragValues.count == 1)
        #expect(dragValues[0].button == .secondary)
        #expect(dragValues[0].pointerKind == .mouse)
        #expect(dragValues[0].translation == CGSize(width: 80, height: 100))
        #expect(wheelDeltas == [CGSize(width: 0, height: -1.5)])
    }

    @Test("Reconciler propagates foldingFeature environment updates and ComposeBackend wire decodes them")
    func foldingFeatureAndAndroidWireProtocol() throws {
        struct FoldObserverView: View {
            @Environment(\.foldingFeature) var fold
            var body: some View {
                Text("\(fold.posture.rawValue):\(Int(fold.hingeStart))-\(Int(fold.hingeEnd))")
            }
        }

        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        backend.onFoldingFeatureChanged = { [weak reconciler] feature in
            reconciler?.setFoldingFeature(feature)
        }
        reconciler.mount(FoldObserverView())
        _ = try backend.drainEncodedBatchJSON()

        let foldEventJSON = #"{"type":"foldingFeature","handle":0,"textValue":"book","startX":420.0,"x":432.0}"#
        try backend.applyInboundEventJSON(Data(foldEventJSON.utf8))
        reconciler.flushIfNeeded()

        backend.openWindow(sceneID: "secondary", payload: "item-42")
        backend.setFullscreen(true)
        let batchData = try backend.drainEncodedBatchJSON()
        let batchString = String(decoding: batchData, as: UTF8.self)
        #expect(batchString.contains("book:420-432"))
        #expect(batchString.contains("\"op\":\"openWindow\""))
        #expect(batchString.contains("item-42"))
        #expect(batchString.contains("\"op\":\"setFullscreen\""))
    }
}
