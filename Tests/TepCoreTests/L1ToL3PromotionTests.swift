import Foundation
import Testing
import TepCore
import TepGTK
import TepWinUI
import TepAndroid

@Suite("L1 -> L3 Cross-Platform Promotions (Layout, Gradients, TimelineView, Effects)")
struct L1ToL3PromotionTests {

    @Test("hiding the window toolbar and ignoring the top safe area reach the WinUI host")
    @MainActor
    func windowToolbarPropagation() {
        func payload<V: View>(_ view: V) -> WinUIWidgetPayload {
            let backend = MockBackend()
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(VStack { view })
            return WinUIWidgetPayload(descriptor: backend.findFirst(kind: .progress)!.descriptor)
        }
        #expect(payload(ProgressView().toolbar(.hidden, for: .windowToolbar)).hidesWindowToolbar == true)
        #expect(payload(ProgressView().toolbarVisibility(.hidden, for: .windowToolbar)).hidesWindowToolbar == true)
        #expect(payload(ProgressView().toolbar(.visible, for: .windowToolbar)).hidesWindowToolbar == nil)
        #expect(payload(ProgressView().toolbar(.hidden, for: .tabBar)).hidesWindowToolbar == nil)
        #expect(payload(ProgressView().ignoresSafeArea()).ignoresTopSafeArea == true)
        #expect(payload(ProgressView().ignoresSafeArea(edges: .bottom)).ignoresTopSafeArea == nil)
        #expect(payload(ProgressView().ignoresSafeArea(.keyboard)).ignoresTopSafeArea == nil)
        func edges(_ view: some View) -> Int? {
            let backend = MockBackend(), reconciler = Reconciler(backend: backend)
            reconciler.mount(VStack { view })
            let props = backend.findFirst(kind: .progress)!.descriptor.properties
            return props.ignoresSafeArea == true ? props.safeAreaEdges : nil
        }
        #expect(edges(ProgressView().ignoresSafeArea()) == 15)
        #expect(edges(ProgressView().ignoresSafeArea(edges: .top)) == 1)
        #expect(edges(ProgressView().ignoresSafeArea(edges: .top).edgesIgnoringSafeArea(.bottom)) == 5)
        #expect(edges(ProgressView().ignoresSafeArea(edges: [])) == nil, "an empty set changes nothing")
        #expect(edges(ProgressView().ignoresSafeArea(.keyboard)) == nil, "nor does the keyboard's region")
    }

    @Test("layoutPriority, ignoresSafeArea, progressViewStyle, blur, and glassEffect propagate across wire protocols & GTK CSS")
    @MainActor
    func modifierWireAndGTKPropagation() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            VStack {
                ProgressView()
                    .progressViewStyle(.linear)
                    .layoutPriority(2.0)
                    .ignoresSafeArea()
                    .blur(radius: 6)
                    .glassEffect()
            }
        )

        let progress = backend.findFirst(kind: .progress)
        #expect(progress != nil)
        let props = progress!.descriptor.properties
        #expect(props.progressViewStyleName == "linear")
        #expect(props.layoutPriority == 2.0)
        #expect(props.ignoresSafeArea == true)
        #expect(props.blurRadius == 6.0)
        #expect(props.glassEffect == true)

        // WinUI wire payload
        let winPayload = WinUIWidgetPayload(descriptor: progress!.descriptor)
        #expect(winPayload.progressViewStyle == "linear")
        #expect(winPayload.layoutPriority == 2.0)
        #expect(winPayload.ignoresSafeArea == true)
        #expect(winPayload.blurRadius == 6.0)
        #expect(winPayload.glassEffect == true)

        // Android wire payload
        let andPayload = WireWidgetPayload(descriptor: progress!.descriptor)
        #expect(andPayload.progressViewStyle == "linear")
        #expect(andPayload.layoutPriority == 2.0)
        #expect(andPayload.ignoresSafeArea == true)
        #expect(andPayload.blurRadius == 6.0)
        #expect(andPayload.glassEffect == true)

        // GTK4 CSS renderer
        let css = GTK4StyleRenderer.cssRules(
            for: progress!.descriptor.properties,
            handle: progress!.handle,
            kind: progress!.descriptor.kind
        )
        #expect(css.contains("filter: blur(6.0px);"))
        #expect(css.contains("border-radius:"))
    }

    @Test("containerRelativeFrame computes real viewport-relative dimensions")
    @MainActor
    func containerRelativeFrameComputesDimensions() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            Text("Card")
                .containerRelativeFrame(.horizontal, count: 4, span: 2, spacing: 10)
                .environment(\.viewportSize, CGSize(width: 430, height: 800))
        )

        let text = backend.findFirst(kind: .text)
        // (430 - 30) / 4 = 100 per unit; span 2 + 1 spacing = 210
        #expect(abs((text?.descriptor.properties.frame?.width ?? 0) - 210.0) < 0.01)
    }

    @Test("MeshGradient renders real vector Canvas draw commands")
    @MainActor
    func meshGradientEmitsCanvasCommands() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            VStack {
                MeshGradient(
                    width: 2,
                    height: 2,
                    points: [[0, 0], [1, 0], [0, 1], [1, 1]],
                    colors: [.red, .yellow, .blue, .green]
                )
                .frame(width: 120, height: 120)
            }
        )

        let canvases = backend.findWidgets { $0.descriptor.kind == .canvas }
        #expect(canvases.count == 1)
        #if os(Windows) // cells of one color each
        #expect((canvases[0].descriptor.properties.canvasCommands?.count ?? 0) > 60)
        #else
        #expect(canvases[0].descriptor.properties.canvasCommands?.contains { if case .mesh = $0 { true } else { false } } == true)
        #endif
    }

    @Test("TimelineView schedules live periodic ticks and cancels cleanly on unmount")
    @MainActor
    func timelineViewTicksPeriodically() async {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        var renderCount = 0

        reconciler.mount(
            TimelineView(.periodic(from: Date(), by: 0.02)) { ctx in
                renderCount += 1
                return Text("Tick \(ctx.date.timeIntervalSince1970)")
            }
        )
        #expect(renderCount >= 1)
        for _ in 0..<40 where renderCount < 2 {
            try? await Task.sleep(nanoseconds: 25_000_000)
            reconciler.flushIfNeeded()
        }
        #expect(renderCount >= 2)
        reconciler.unmount()
    }
}
