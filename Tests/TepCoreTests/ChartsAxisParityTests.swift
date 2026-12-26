// On Apple platforms, TepCharts is Apple's Charts.
#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
import Foundation
import Testing
import TepCore
@testable import TepCharts

@Suite("Chart axes and legends")
struct ChartsAxisParityTests {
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

    @MainActor
    private func texts(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .canvas }.flatMap { $0.descriptor.properties.canvasCommands ?? [] }.compactMap {
            if case .drawText(let text, _, _, _, _, _) = $0 { text } else { nil }
        }
    }

    @MainActor
    @Test("AxisMarks decide what is drawn, and modifiers outside of another modifier reach the chart")
    func axisMarksAreDrawn() {
        struct Screen: View {
            var body: some View {
                Chart {
                    BarMark(x: .value("Fruit", "Apple"), y: .value("Count", 40)).annotation { Text(verbatim: "forty") }
                    BarMark(x: .value("Fruit", "Pear"), y: .value("Count", 20))
                }
                .frame(width: 300, height: 200)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 25, 50]) { value in
                        AxisGridLine()
                        AxisValueLabel { if let count = value.as(Int.self) { Text(verbatim: "\(count) pcs") } }
                    }
                }
                .chartYScale(domain: 0...50)
                .chartXAxisLabel("Fruits")
            }
        }
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Screen())
        let drawn = texts(backend)
        for text in ["0 pcs", "25 pcs", "50 pcs", "forty", "Apple", "Pear"] { #expect(drawn.contains(text), "\(text) in \(drawn)") }
        #expect(!drawn.contains("40"))
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Fruits" }, "the title is a view")
    }

    @MainActor
    @Test("A proxy turns places into values and back")
    func proxy() {
        let layout = TepChartRenderer.layout(
            entries: Chart { BarMark(x: .value("Fruit", "Apple"), y: .value("Count", 40)); BarMark(x: .value("Fruit", "Pear"), y: .value("Count", 20)) }.entries,
            configuration: TepChartConfiguration(), size: CGSize(width: 300, height: 200)
        )
        let proxy = ChartProxy(layout, in: CGRect(x: 5, y: 5, width: 300, height: 200))
        #expect(proxy.value(atX: proxy.plotSize.width * 0.75, as: String.self) == "Pear")
        #expect(proxy.value(atX: -1, as: String.self) == nil)
        let place = proxy.position(for: (x: "Apple", y: 20.0))
        #expect(place?.x == proxy.plotSize.width / 4)
        #expect(place.flatMap { proxy.value(atY: $0.y, as: Double.self) }.map { abs($0 - 20) < 0.01 } == true)
    }
}
#endif
