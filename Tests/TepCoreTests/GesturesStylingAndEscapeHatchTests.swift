import Foundation
import TepCore
import Testing

@Suite("Gestures, Drag-and-Drop, Styling, Accessibility, Clipboard, Gauge & Native Representable")
@MainActor
struct GesturesStylingAndEscapeHatchTests {
    // MARK: - Gestures, Hover, KeyPress, Drag & Drop

    private struct InteractiveSurfaceView: View {
        @State private var taps = 0
        @State private var longPresses = 0
        @State private var isHovering = false
        @State private var lastKey = "none"
        @State private var dropped: [String] = []

        var body: some View {
            VStack {
                Text("T:\(taps) LP:\(longPresses) H:\(isHovering) K:\(lastKey) D:\(dropped.joined(separator: "+"))")

                Text("Interactive Card")
                    .draggable("card-payload-1")
                    .onTapGesture(count: 2) {
                        taps += 1
                    }
                    .onLongPressGesture(minimumDuration: 0.4) {
                        longPresses += 1
                    }
                    .onHover { hovering in
                        isHovering = hovering
                    }
                    .onKeyPress(.return) {
                        lastKey = "return"
                        return .handled
                    }
                    .dropDestination(for: String.self) { items, _ in
                        dropped = items
                        return true
                    }
            }
        }
    }

    @Test("onTapGesture, onLongPressGesture, onHover, onKeyPress, draggable, and dropDestination work end-to-end")
    func gesturesEventsAndDragDrop() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(InteractiveSurfaceView())

        // Draggable payload preserved on widget descriptor
        let cardText = backend.findWidgets(where: { $0.descriptor.properties.text == "Interactive Card" }).first!
        #expect(cardText.descriptor.properties.dragPayload == "card-payload-1")

        let groups = backend.findWidgets(where: { $0.descriptor.kind == .group })
        // Dispatch tap, longPress, hover, keyPress, and drop across the nested gesture wrappers
        for widget in groups {
            backend.tap(widget.handle)
            backend.longPress(widget.handle)
            backend.setHover(widget.handle, isHovering: true)
            _ = backend.sendKeyPress(widget.handle, event: KeyPressEvent(key: .return))
            if widget.descriptor.properties.acceptsDrop == true {
                let accepted = backend.deliverDrop(widget.handle, items: ["fileA.csv", "fileB.csv"])
                #expect(accepted == true)
            }
        }
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: {
            $0.descriptor.properties.text == "T:1 LP:1 H:true K:return D:fileA.csv+fileB.csv"
        }).count == 1)
    }

    // MARK: - Geometry

    private struct GeometryProbeView: View {
        @State private var width = 0.0
        @State private var changes: [String] = []

        var body: some View {
            VStack {
                Text("W:\(Int(width)) C:\(changes.joined(separator: ","))")
            }
            .onGeometryChange(for: Double.self, of: { $0.size.width }) { width = $0 }
            .onGeometryChange(for: Bool.self, of: { $0.size.height > 300 }) { old, new in
                changes.append("\(old)>\(new)")
            }
        }
    }

    @Test("onGeometryChange reports the host's laid-out size, only when the value changes")
    func geometryChangeReportsLaidOutSize() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(GeometryProbeView())

        let hosts = backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "geometry" })
        #expect(hosts.count == 2)
        for size in [CGSize(width: 420, height: 200), CGSize(width: 420, height: 200), CGSize(width: 640, height: 480)] {
            for host in hosts { backend.layOut(host.handle, size: size) }
            reconciler.flushIfNeeded()
        }

        // The width tracks each new size; the threshold reports its first value, then one flip.
        #expect(backend.findWidgets(where: {
            $0.descriptor.properties.text == "W:640 C:false>false,false>true"
        }).count == 1)
    }

    // MARK: - Value-keyed animation

    private struct ValueAnimatedView: View {
        @State private var page = 0
        @State private var unrelated = 0

        var body: some View {
            VStack {
                Text("page \(page) \(unrelated)")
                    .animation(.easeInOut, value: page)
                Button("Next") { page += 1 }
                Button("Touch") { unrelated += 1 }
            }
        }
    }

    @Test("animation(_:value:) animates only the update in which the value changed")
    func valueAnimationAppliesOnlyWhenValueChanges() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ValueAnimatedView())

        func label() -> WidgetProperties? {
            backend.findWidgets(where: { ($0.descriptor.properties.text ?? "").hasPrefix("page ") }).first?.descriptor.properties
        }
        func tap(_ title: String) {
            let button = backend.findWidgets(where: { $0.descriptor.properties.title == title }).first!
            backend.tap(button.handle)
            reconciler.flushIfNeeded()
        }

        #expect(label()?.animationName == nil)
        tap("Next")
        #expect(label()?.text == "page 1 0")
        #expect(label()?.animationName == "easeInOut")
        tap("Touch")
        #expect(label()?.text == "page 1 1")
        #expect(label()?.animationName == nil)
    }

    // MARK: - Gradients, Shape.stroke, Border, Shadow, Animation, Full Accessibility

    @Test("Gradients, Shape.stroke, border, shadow, withAnimation, and full accessibility populate descriptors")
    func stylingGradientsAndAccessibility() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        var activeAnimDuringBlock: Animation?
        withAnimation(.spring) {
            activeAnimDuringBlock = TepAnimationContext.shared.currentAnimation
        }
        #expect(activeAnimDuringBlock == .spring)
        #expect(TepAnimationContext.shared.currentAnimation == nil)

        reconciler.mount(
            VStack {
                LinearGradient(colors: [.red, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [.white, .black], center: .center, startRadius: 4, endRadius: 80)
                Circle()
                    .stroke(.green, lineWidth: 3)
                    .border(.orange, width: 2)
                    .shadow(color: .black, radius: 6, x: 1, y: 2)
                    .animation(.easeInOut)
                    .transition(.opacity)
                    .accessibilityLabel("Status Ring")
                    .accessibilityHint("Indicates build health")
                    .accessibilityValue("Healthy")
                    .accessibilityHidden(false)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("status.ring")
            }
        )

        let linear = backend.findWidgets(where: { $0.descriptor.kind == .linearGradient }).first
        #expect(linear?.descriptor.properties.gradientStops?.count == 2)
        #expect(linear?.descriptor.properties.gradientStart == .topLeading)
        #expect(linear?.descriptor.properties.gradientEnd == .bottomTrailing)

        let radial = backend.findWidgets(where: { $0.descriptor.kind == .radialGradient }).first
        #expect(radial?.descriptor.properties.gradientStops?.count == 2)
        #expect(radial?.descriptor.properties.rangeUpper == 80)

        let shape = backend.findWidgets(where: { $0.descriptor.kind == .shape }).first!
        #expect(shape.descriptor.properties.strokeColor == ColorValue.green)
        #expect(shape.descriptor.properties.strokeWidth == 3)
        #expect(shape.descriptor.properties.borderColor == ColorValue.orange)
        #expect(shape.descriptor.properties.borderWidth == 2)
        #expect(shape.descriptor.properties.shadowRadius == 6)
        #expect(shape.descriptor.properties.shadowX == 1)
        #expect(shape.descriptor.properties.shadowY == 2)
        #expect(shape.descriptor.properties.animationName == nil, "nothing is animated as it appears for the first time")
        #expect(shape.descriptor.properties.transitionName == "opacity")
        #expect(shape.descriptor.properties.accessibilityLabel == "Status Ring")
        #expect(shape.descriptor.properties.accessibilityHint == "Indicates build health")
        #expect(shape.descriptor.properties.accessibilityValue == "Healthy")
        #expect(shape.descriptor.properties.accessibilityHidden == false)
        #expect(shape.descriptor.properties.allowsHitTesting == false)
        #expect(shape.descriptor.properties.accessibilityIdentifier == "status.ring")
    }

    // MARK: - Clipboard, PasteButton, Gauge, ShareLink, and TepNativeViewRepresentable

    @MainActor
    private final class MockShareHandler: ShareHandler {
        var sharedItems: [[String]] = []
        func share(_ items: [String]) {
            sharedItems.append(items)
        }
    }

    @MainActor
    private final class CustomNativeWidget {
        var lastValue: Int = 0
        var updateCount: Int = 0
        var dismantled: Bool = false
    }

    private struct CustomPlotRepresentable: TepNativeViewRepresentable {
        let value: Int
        let onCreated: @MainActor (CustomNativeWidget) -> Void

        var nativeViewTypeName: String { "CustomPlotView" }
        var nativeViewData: [String: String] { ["value": String(value)] }

        func nativeViewSent(_ message: String, context: TepNativeViewContext<Void>) {
            Self.received.append("\(value) \(message)")
        }

        static var received: [String] = []

        func makeNativeView(context: TepNativeViewContext<Void>) -> CustomNativeWidget {
            let widget = CustomNativeWidget()
            onCreated(widget)
            return widget
        }

        func updateNativeView(_ nativeView: CustomNativeWidget, context: TepNativeViewContext<Void>) {
            nativeView.lastValue = value
            nativeView.updateCount += 1
        }

        static func dismantleNativeView(_ nativeView: CustomNativeWidget, coordinator: Void) {
            nativeView.dismantled = true
        }
    }

    @Test("PasteButton, TepClipboard, Gauge, ShareLink, and TepNativeViewRepresentable work end-to-end")
    func systemControlsAndNativeRepresentable() {
        let clipboard = InMemoryClipboard(initial: "pasted-sequence")
        let shareHandler = MockShareHandler()
        var pastedResult = ""
        var createdNative: CustomNativeWidget?

        var env = EnvironmentValues()
        env.clipboard = clipboard
        env.shareHandler = shareHandler

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend, environment: env)

        reconciler.mount(
            VStack {
                Gauge(value: 75, in: 0...100) {
                    Text("CPU Usage")
                }
                PasteButton(payloadType: String.self) { items in
                    pastedResult = items.first ?? ""
                }
                ShareLink("Export Link", item: URL(string: "https://example.com/report")!)
                CustomPlotRepresentable(value: 10) { createdNative = $0 }
            }
        )

        // Gauge
        let gauge = backend.findWidgets(where: { $0.descriptor.kind == .gauge }).first!
        #expect(gauge.descriptor.properties.accessibilityLabel == "CPU Usage")
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "CPU Usage" }).count == 1)
        #expect(gauge.descriptor.properties.doubleValue == 0.75)
        #expect(gauge.descriptor.properties.rangeUpper == 1)

        // PasteButton reads from EnvironmentValues.clipboard
        let pasteBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Paste" }).first!
        backend.tap(pasteBtn.handle)
        #expect(pastedResult == "pasted-sequence")

        // ShareLink invokes EnvironmentValues.shareHandler
        let shareBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Export Link" }).first!
        backend.tap(shareBtn.handle)
        #expect(shareHandler.sharedItems == [["https://example.com/report"]])

        // TepNativeViewRepresentable lifecycle: make -> update -> dismantle on unmount
        let nativeHost = backend.findWidgets(where: { $0.descriptor.kind == .nativeHost }).first
        #expect(nativeHost?.descriptor.properties.nativeViewType == "CustomPlotView")
        #expect(nativeHost?.descriptor.properties.nativeViewData == ["value": "10"])
        CustomPlotRepresentable.received = []
        if let nativeHost { backend.enterText(nativeHost.handle, text: "tapped") }
        #expect(CustomPlotRepresentable.received == ["10 tapped"])
        #expect(createdNative?.lastValue == 10)
        #expect(createdNative?.updateCount == 1)
        #expect(createdNative?.dismantled == false)

        reconciler.update(
            VStack {
                Gauge(value: 75, in: 0...100) { Text("CPU Usage") }
                PasteButton(payloadType: String.self) { _ in }
                ShareLink("Export Link", item: URL(string: "https://example.com/report")!)
                CustomPlotRepresentable(value: 25) { _ in }
            }
        )
        #expect(createdNative?.lastValue == 25)
        #expect(createdNative?.updateCount == 2)

        reconciler.unmount()
        #expect(createdNative?.dismantled == true)
    }
}
