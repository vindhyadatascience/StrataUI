import Foundation
import Testing
import TepCore
import TepCharts
import TepCoreGraphics
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#else
import TepUniformTypeIdentifiers
#endif

@Suite("TepCharts & Pass 12 Real-World Parity")
struct TepChartsAndParityTests {

    @Test("TepChartRenderer draws BarMark, LineMark, AreaMark, PointMark, and RuleMark into GraphicsContext")
    @MainActor
    func cartesianChartMarksEmitVectorCommands() {
        let entries: [TepChartMarkEntry] = [
            TepChartMarkEntry(kind: .area, x: .categorical("Q1"), y: .numeric(10), series: "Baseline"),
            TepChartMarkEntry(kind: .area, x: .categorical("Q2"), y: .numeric(25), series: "Baseline"),
            TepChartMarkEntry(kind: .area, x: .categorical("Q3"), y: .numeric(18), series: "Baseline"),
            TepChartMarkEntry(kind: .bar, x: .categorical("Q1"), y: .numeric(12), foregroundGroup: "Revenue"),
            TepChartMarkEntry(kind: .bar, x: .categorical("Q2"), y: .numeric(28), foregroundGroup: "Revenue"),
            TepChartMarkEntry(kind: .bar, x: .categorical("Q3"), y: .numeric(22), foregroundGroup: "Revenue"),
            TepChartMarkEntry(kind: .line, x: .categorical("Q1"), y: .numeric(14), series: "Target"),
            TepChartMarkEntry(kind: .line, x: .categorical("Q2"), y: .numeric(24), series: "Target"),
            TepChartMarkEntry(kind: .line, x: .categorical("Q3"), y: .numeric(26), series: "Target"),
            TepChartMarkEntry(kind: .point, x: .categorical("Q2"), y: .numeric(28), foregroundGroup: "Peak"),
            TepChartMarkEntry(kind: .rule, y: .numeric(20), annotationText: "Goal"),
        ]
        var ctx = GraphicsContext()
        var cfg = TepChartConfiguration()
        cfg.showLegend = true
        TepChartRenderer.render(entries: entries, configuration: cfg, into: &ctx, size: CGSize(width: 420, height: 240))

        let fills = ctx.commands.filter { if case .fill = $0 { return true }; return false }
        let strokes = ctx.commands.filter { if case .stroke = $0 { return true }; return false }
        let texts = ctx.commands.filter { if case .drawText = $0 { return true }; return false }
        #expect(fills.count >= 5)    // area + 3 bars + point + legend swatches
        #expect(strokes.count >= 6)  // gridlines + axis + line series + rule mark
        #expect(texts.count >= 4)    // axis labels + legend + rule annotation
    }

    @Test("TepChartRenderer draws SectorMark pie and donut charts")
    @MainActor
    func sectorChartRendersPieAndDonut() {
        let entries: [TepChartMarkEntry] = [
            TepChartMarkEntry(kind: .sector, angle: 40, innerRadiusRatio: 0.45, angularInset: 2, foregroundGroup: "Alpha"),
            TepChartMarkEntry(kind: .sector, angle: 35, innerRadiusRatio: 0.45, angularInset: 2, foregroundGroup: "Beta"),
            TepChartMarkEntry(kind: .sector, angle: 25, innerRadiusRatio: 0.45, angularInset: 2, foregroundGroup: "Gamma"),
        ]
        var ctx = GraphicsContext()
        TepChartRenderer.render(entries: entries, into: &ctx, size: CGSize(width: 300, height: 300))

        let fills = ctx.commands.filter { if case .fill = $0 { return true }; return false }
        #expect(fills.count >= 6) // 3 donut wedges + 3 legend swatches
    }

    @Test("TepChartCanvasView reconciles into a native Canvas widget")
    @MainActor
    func chartCanvasViewReconciles() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        let view = TepChartCanvasView(
            entries: [
                TepChartMarkEntry(kind: .bar, x: .categorical("A"), y: .numeric(10)),
                TepChartMarkEntry(kind: .bar, x: .categorical("B"), y: .numeric(20)),
            ]
        )
        reconciler.mount(view)
        let canvas = backend.widgets.values.first { $0.descriptor.kind == .canvas }
        #expect(canvas != nil)
        #expect((canvas?.descriptor.properties.canvasCommands?.count ?? 0) > 0)
    }

    @Test("Pass 12 gestures, @GestureState, Slider overloads, ProposedViewSize.zero & modifiers")
    @MainActor
    func pass12ParityChecks() {
        // ProposedViewSize.replacingUnspecifiedDimensions(by: .zero) resolves unambiguously to CGSize
        let resolved: CGSize = TepCore.ProposedViewSize.unspecified.replacingUnspecifiedDimensions(by: .zero)
        #expect(resolved == .zero)

        // @GestureState + DragGesture.updating
        let dragState = TepCore.GestureState(wrappedValue: CGSize.zero)
        let gesture = TepCore.DragGesture(minimumDistance: 4)
            .updating(dragState) { value, state, _ in
                state = value.translation
            }
        gesture._applyUpdate(TepCore.DragGesture.Value(location: CGPoint(x: 20, y: 15), startLocation: .zero))
        #expect(dragState.wrappedValue == CGSize(width: 20, height: 15))
        gesture._resetState()
        #expect(dragState.wrappedValue == .zero)

        // Composite gestures
        let combo = TepCore.LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: TepCore.DragGesture())
            .simultaneously(with: TepCore.SpatialTapGesture(count: 2))
            .exclusively(before: TepCore.RotateGesture())
        _ = combo

        // Slider with Float binding + onEditingChanged + labels
        var floatVal: Float = 0.25
        var editingEvents: [Bool] = []
        let slider = TepCore.Slider(
            value: TepCore.Binding(get: { floatVal }, set: { floatVal = $0 }),
            in: 0...1,
            step: 0.25,
            label: { TepCore.Text("Volume") },
            minimumValueLabel: { TepCore.Text("0") },
            maximumValueLabel: { TepCore.Text("1") },
            onEditingChanged: { editingEvents.append($0) }
        )
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            slider
                .listSectionSpacing(.compact)
                .coordinateSpace(name: "board")
                .accessibilityAdjustableAction { _ in }
                .statusBarHidden(false)
                .persistentSystemOverlays(.automatic)
                .hoverEffect(.highlight)
                .pointerStyle(.link)
                .scrollBounceBehavior(.basedOnSize)
                .containerBackground(.thinMaterial, for: .window)
                .allowsTightening(true)
                .windowToolbarStyle(.unified)
                .onDrag { NSItemProvider() }
                .onDrop(of: [.plainText], isTargeted: nil) { _ in true }
        )
        let sliderHandle = backend.widgets.first { $0.value.descriptor.kind == .slider }?.key
        #expect(sliderHandle != nil)
        if let h = sliderHandle {
            backend.setDoubleValue(h, value: 0.75)
        }
        #expect(abs(floatVal - 0.75) < 0.001)
        #expect(editingEvents == [true, false])

        // EnvironmentValues.appearsActive defaults to true
        let env = TepCore.EnvironmentValues()
        #expect(env.appearsActive == true)
    }

    @Test("TepCoreGraphics CGColor and bitmap CGContext render pixels into CGImage")
    func coreGraphicsBitmapContextRendersImage() {
        let cs = TepCoreGraphics.CGColorSpaceCreateDeviceRGB()
        let ctx = TepCoreGraphics.CGContext(
            data: nil,
            width: 8,
            height: 8,
            bitsPerComponent: 8,
            bytesPerRow: 32,
            space: cs,
            bitmapInfo: TepCoreGraphics.CGImageAlphaInfo.last.rawValue
        )
        #expect(ctx != nil)
        let red = TepCoreGraphics.CGColor(red: 1.0, green: 0.0, blue: 0.0, alpha: 1.0)
        ctx?.setFillColor(red)
        ctx?.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        let img = ctx?.makeImage()
        #expect(img?.width == 8)
        #expect(img?.height == 8)
        if let bytes = img?.rgbaData {
            // Pixel (1, 1) should be opaque red
            let off = (1 * 8 + 1) * 4
            #expect(bytes[off] == 255)
            #expect(bytes[off + 1] == 0)
            #expect(bytes[off + 2] == 0)
            #expect(bytes[off + 3] == 255)
            // Pixel (6, 6) should be transparent
            let off2 = (6 * 8 + 6) * 4
            #expect(bytes[off2 + 3] == 0)
        }
    }

    #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
    @Test("Chart nested ForEach+if with Date unit X-axis formats date ticks and vertex dots")
    @MainActor
    func chartNestedForEachDateAxisAndVertexDots() {
        struct Series: Identifiable {
            let id: String
            let points: [(id: Int, date: Date, value: Int)]
        }
        let d1 = Date(timeIntervalSince1970: 1_760_000_000)
        let d2 = Date(timeIntervalSince1970: 1_762_592_000)
        let series = [
            Series(id: "Civic", points: [(1, d1, 39400), (2, d2, 42150)]),
            Series(id: "Empty", points: []),
        ]
        let chart = Chart {
            TepCharts.ForEach(series) { s in
                if !s.points.isEmpty {
                    TepCharts.ForEach(s.points, id: \.id) { pt in
                        LineMark(
                            x: .value("Date", pt.date, unit: .day),
                            y: .value("Odometer", pt.value)
                        )
                    }
                    .foregroundStyle(by: .value("Vehicle", s.id))
                    .symbol(by: .value("Vehicle", s.id))
                    .interpolationMethod(.monotone)
                }
            }
        }
        #expect(chart.entries.count == 2)

        var ctx = TepCore.GraphicsContext()
        TepChartRenderer.render(
            entries: chart.entries,
            configuration: chart.configuration,
            into: &ctx,
            size: CGSize(width: 500, height: 200)
        )
        let drawnTexts = ctx.commands.compactMap { cmd -> String? in
            if case .drawText(let text, _, _, _) = cmd { return text }
            return nil
        }
        // Date ticks must be formatted dates, never raw 1.76e9 epoch seconds
        #expect(!drawnTexts.contains { $0.contains("1760000") || $0.contains("1762592") })
        // Vertex dots for series LineMarks should emit ellipse fill commands
        let hasEllipseFill = ctx.commands.contains { cmd in
            if case .fill(let elems, _) = cmd {
                return elems.contains { if case .ellipse = $0 { return true }; return false }
            }
            return false
        }
        #expect(hasEllipseFill)
    }
    #endif

    @Test("Real-world SwiftUI adoption parity APIs: TextField(value:format:), DatePicker, Resources, dynamicTypeSize, Link custom label, UIPasteboard, Symbols")
    @MainActor
    func realWorldAdoptionParityAPIs() {
        var mileage: Int = 42150
        var optionalMileage: Int? = 12480
        var notes = "Oil change"
        var selectedDate = Date(timeIntervalSince1970: 1_760_000_000)
        var showAlert = false
        let fmt = DateFormatter()
        fmt.dateStyle = .short
        fmt.timeStyle = .none

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            TepCore.NavigationStack {
                TepCore.VStack {
                    TepCore.Text(selectedDate, formatter: fmt)
                    TepCore.TextField("Mileage", value: Binding(get: { mileage }, set: { mileage = $0 }), format: .number)
                    TepCore.TextField("Optional", value: Binding(get: { optionalMileage }, set: { optionalMileage = $0 }), format: .number)
                    TepCore.TextField(text: Binding(get: { notes }, set: { notes = $0 }), prompt: TepCore.Text("Notes"), axis: .vertical) {
                        TepCore.Text("Notes")
                    }
                    TepCore.DatePicker(selection: Binding(get: { selectedDate }, set: { selectedDate = $0 }), displayedComponents: .date) {
                        TepCore.Text("Service Date")
                    }
                    TepCore.Link(destination: URL(string: "https://example.com")!) {
                        TepCore.Label("GitHub Repo", systemImage: "doc.badge.plus")
                    }
                    TepCore.Color(ColorResource(name: "AccentColor", bundle: .main))
                    TepCore.Image(ImageResource(name: "github-logo", bundle: .main))
                }
                .pickerStyle(.wheel)
                .dynamicTypeSize(.medium ... .xxxLarge)
                .accessibilityShowsLargeContentViewer { TepCore.Text("Large") }
                .navigationTitle(TepCore.Text("Dashboard"))
                .alert(TepCore.Text("Error"), isPresented: Binding(get: { showAlert }, set: { showAlert = $0 })) {
                    TepCore.Button("OK") { showAlert = false }
                } message: {
                    TepCore.Text("Failed")
                }
            }
        )

        // Custom-label Link leaves title nil and attaches child node
        let linkHandle = backend.widgets.first { $0.value.descriptor.kind == .link }?.key
        #expect(linkHandle != nil)
        #expect(backend.widgets[linkHandle!]?.descriptor.properties.title == nil)
        #expect(!(backend.widgets[linkHandle!]?.children.isEmpty ?? true))

        // TextField(value:format:) parses edits back into Int and Int? bindings
        let fields = backend.widgets.filter { $0.value.descriptor.kind == .textField }
        #expect(fields.count >= 3)
        if let mileageField = fields.first(where: { $0.value.descriptor.properties.placeholder == "Mileage" })?.key {
            backend.enterText(mileageField, text: "50000")
            #expect(mileage == 50000)
        }
        if let optField = fields.first(where: { $0.value.descriptor.properties.placeholder == "Optional" })?.key {
            backend.enterText(optField, text: "")
            #expect(optionalMileage == nil)
        }

        // PickerStyleDescriptor.wheel
        #expect(WheelPickerStyle().pickerStyleDescriptor == .wheel)

        // UIPasteboard setValue/value & setData/data
        UIPasteboard.general.setValue("v1.2.3", forPasteboardType: "public.plain-text")
        #expect(UIPasteboard.general.value(forPasteboardType: "public.plain-text") as? String == "v1.2.3")
        let payload = Data([0x41, 0x42])
        UIPasteboard.general.setData(payload, forPasteboardType: "public.data")
        #expect(UIPasteboard.general.data(forPasteboardType: "public.data") == payload)

        // Newly added SF Symbols resolve cleanly without image-missing-symbolic
        for sf in ["gauge", "gauge.with.needle", "list.dash.header.rectangle", "apps.iphone", "person.3.fill"] {
            let sym = SemanticSymbol.lookup(sf)
            #expect(sym.freedesktopIconName != "image-missing-symbolic")
            #expect(sym.materialIconName != "help_outline")
        }
    }

    @Test("Labels of plotted values are keys if they are literals")
    func plottedLabels() {
        let grouped = TepCore.LocalizedStringKey("\(1234) files").stringValue, variable = "5% off"
        #expect(grouped != "1234 files")
        #expect(TepPlottableValue.value("\(1234) files", 1).label == grouped)
        #expect(TepPlottableValue.value(variable, 1).label == variable)
        #expect(TepPlottableValue.value("\(1234) files", Date(), unit: .day).label == grouped)
    }
}
