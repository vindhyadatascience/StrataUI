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
}
#endif
