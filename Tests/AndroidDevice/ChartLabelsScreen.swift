import Charts
import SwiftUI

/// A legend and titles made of views, and a plot with a style.
struct ChartLabelsScreen: View {
    private struct Day { let name: String, count: Int }
    private static let days = [Day(name: "A", count: 3), Day(name: "B", count: 5)]

    private var bars: some View {
        Chart(Self.days, id: \.name) { day in
            BarMark(x: .value("Day", day.name), y: .value("Count", day.count)).foregroundStyle(by: .value("Day", day.name))
        }
        .chartForegroundStyleScale(["A": Color.blue, "B": Color.blue])
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("chart labels")
            bars
                .chartXAxisLabel("Weekday", position: .bottom, alignment: .center)
                .chartYAxisLabel("Visits", position: .leading)
                .chartLegend(position: .top, alignment: .trailing) { Text("Our legend") }
                .frame(width: 300, height: 220)
            bars
                .chartLegend(.hidden)
                .chartPlotStyle { $0.frame(height: 100).background(Color.red) }
                .frame(width: 300, height: 200)
                .accessibilityElement(children: .ignore).accessibilityLabel("styled")
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }
}
