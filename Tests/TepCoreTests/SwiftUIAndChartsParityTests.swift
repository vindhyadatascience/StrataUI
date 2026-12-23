import Foundation
import Testing
@testable import TepCore
import TepCharts
@testable import TepOSLog

@Suite("SwiftUI, Transferable, OSLog, and Charts API Parity")
struct SwiftUIAndChartsParityTests {

    @MainActor
    @Test("GraphicsContext draw, fill, and stroke work on non-mutating let copies")
    func graphicsContextNonMutatingDraw() {
        let context = GraphicsContext()
        context.fill(Path(CGRect(x: 0, y: 0, width: 20, height: 20)), with: .color(.blue))
        context.stroke(Path(CGRect(x: 2, y: 2, width: 16, height: 16)), with: .color(.white), lineWidth: 2)
        context.draw(Text("A"), at: CGPoint(x: 10, y: 10), anchor: .center)

        var layered = context
        layered.opacity = 0.5
        let styled = Text("B").font(.system(size: 11, weight: .semibold)).foregroundColor(.red)
        layered.draw(styled, at: CGPoint(x: 5, y: 5), anchor: .bottomTrailing)

        #expect(context.commands.count == 4)
        #expect(layered.commands.count == 4)
        if case .drawText(let text, _, let color, let fontSize, let anchor, let isBold) = context.commands.last {
            #expect(text == "B")
            #expect(fontSize == 11)
            #expect(anchor == LayoutPoint(x: 1, y: 1))
            #expect(isBold == true)
            #expect(abs(color.opacity - 0.5) < 0.01)
        } else {
            Issue.record("Expected anchored drawText command")
        }
    }

    @MainActor
    @Test("lineLimit accepts closed, partial-from, and partial-through ranges")
    func lineLimitRangeOverloads() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        let view = VStack {
            Text("a").lineLimit(2...5)
            Text("b").lineLimit(3...)
            Text("c").lineLimit(...4)
        }
        reconciler.mount(view)

        let texts = backend.findWidgets(where: { $0.descriptor.kind == .text })
        let limitsByText = Dictionary(uniqueKeysWithValues: texts.compactMap { widget -> (String, Int?)? in
            guard let t = widget.descriptor.properties.text else { return nil }
            return (t, widget.descriptor.properties.lineLimit)
        })
        #expect(limitsByText["a"] == .some(5))
        #expect(limitsByText["b"] == .some(nil))
        #expect(limitsByText["c"] == .some(4))
    }

    @MainActor
    @Test("gesture isEnabled false suppresses gesture dispatch")
    func gestureIsEnabled() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        var firedDisabled = false
        var firedEnabled = false

        let view = VStack {
            Text("off")
                .simultaneousGesture(TapGesture().onEnded { firedDisabled = true }, isEnabled: false)
            Text("on")
                .simultaneousGesture(TapGesture().onEnded { firedEnabled = true }, isEnabled: true)
        }
        reconciler.mount(view)

        for handle in backend.widgets.keys {
            backend.tap(handle)
        }
        #expect(!firedDisabled)
        #expect(firedEnabled)
    }

    @MainActor
    @Test("Tab and View accept optional Text badges, Text accepts Image, ShareLink accepts String, and ContentTransition accepts numericText(value:)")
    func viewAndControlOverloads() {
        let badge: Text? = Text("3")
        let tab = Tab("Inbox", systemImage: "tray", value: 0) {
            VStack {
                Text("Hello ") + Text(Image(systemName: "star.fill"))
                ShareLink(item: "Plain text payload")
                Text("42")
                    .contentTransition(.numericText(value: 42.0))
                    .accessibilityActions {
                        Button("Reset") {}
                    }
            }
            .badge(badge)
        }
        .badge(badge)

        #expect(tab.badgeText == "3")
    }

    @MainActor
    @Test("DatePicker clamps selection against partial ranges")
    func datePickerPartialRanges() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        let anchor = Date(timeIntervalSince1970: 1_700_000_000)
        var earlier = anchor
        var later = anchor

        let view = VStack {
            DatePicker("From", selection: Binding(get: { earlier }, set: { earlier = $0 }), in: ...anchor, displayedComponents: .date)
            DatePicker("Through", selection: Binding(get: { later }, set: { later = $0 }), in: anchor..., displayedComponents: .date)
        }
        reconciler.mount(view)

        let pickers = backend.findWidgets(where: { $0.descriptor.kind == .datePicker })
        #expect(pickers.count == 2)
        let fromWidget = pickers.first { $0.descriptor.properties.title == "From" }
        let throughWidget = pickers.first { $0.descriptor.properties.title == "Through" }
        #expect(fromWidget?.descriptor.properties.rangeUpper == anchor.timeIntervalSince1970)
        #expect(fromWidget?.descriptor.properties.rangeLower == nil)
        #expect(throughWidget?.descriptor.properties.rangeLower == anchor.timeIntervalSince1970)
        #expect(throughWidget?.descriptor.properties.rangeUpper == nil)
    }

    #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
    struct SampleDocument: Transferable, Sendable {
        let title: String
        let body: String

        static var transferRepresentation: some TransferRepresentation {
            DataRepresentation(exportedContentType: .plainText) { item in
                Data(item.body.utf8)
            }
            .suggestedFileName { item in
                "\(item.title).txt"
            }
        }
    }

    @Test("DataRepresentation supports suggestedFileName closure and preserves Item type inference")
    func transferableSuggestedFileName() {
        let rep = SampleDocument.transferRepresentation
        let wrapped = rep as? _SuggestedFileNameTransferRepresentation<DataRepresentation<SampleDocument>>
        #expect(wrapped?.suggestedFileName(for: SampleDocument(title: "notes", body: "hi")) == "notes.txt")
    }
    #endif

    @MainActor
    @Test("TepCharts supports AxisMarks with automatic desiredCount, overflowResolution, chartLegend(position:spacing:), and ChartProxy.plotFrame")
    func chartsSurfaceParity() {
        let chart = Chart {
            RuleMark(x: .value("Index", 1))
                .annotation(
                    position: .top,
                    overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                ) {
                    Text("Marker")
                }
        }
        .chartYScale(domain: 0...100)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text("\(Int(v))")
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated).year(.twoDigits))
                    .font(.caption)
            }
        }
        .chartLegend(position: .bottom, spacing: 4)

        let proxy = ChartProxy(plotSize: CGSize(width: 200, height: 100), xDomain: 0...10)
        #expect(proxy.plotFrame != nil)
        let midpoint: Int? = proxy.value(atX: 100)
        #expect(midpoint == 5)
        #expect(chart.configuration.showLegend == true)
    }

    @Test("TepOSLog supports variadic os_log overload with log, type, and privacy qualifiers")
    func variadicOSLog() {
        let formatted = _formatOSLogMessage("value=%{public}@ count=%d secret=%{private}@", args: ["ok", 7, "hidden"])
        #expect(formatted == "value=ok count=7 secret=<private>")

        let log = TepOSLog.OSLog(subsystem: "dev.tepui.tests", category: "parity")
        TepOSLog.os_log("value=%{public}@ count=%d", log: log, type: .info, "ok", 7)
    }
}
