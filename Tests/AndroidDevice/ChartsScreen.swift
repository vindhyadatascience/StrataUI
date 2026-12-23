import Charts
import SwiftUI

struct ChartsScreen: View {
    private struct Day: Identifiable {
        let id: Int
        let kind: String
        let count: Double
        var date: Date { Calendar.current.date(from: DateComponents(year: 2025, month: 1, day: 1 + id))! }
    }

    private let days = (0..<8).flatMap { day in
        [Day(id: day, kind: "Walks", count: Double(3 + day * 7 % 5)), Day(id: day, kind: "Rides", count: Double(1 + day * 3 % 4))]
    }
    private let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
    @State private var picked = "nothing"

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "picked \(picked)")
            HStack {
                Chart {
                    BarMark(x: .value("Place", "A"), y: .value("Count", 10)).foregroundStyle(red)
                    BarMark(x: .value("Place", "A"), y: .value("Count", 10)).foregroundStyle(blue)
                    BarMark(x: .value("Place", "B"), y: .value("Count", 20)).foregroundStyle(red)
                }
                .chartXAxis(.hidden).chartYAxis(.hidden).named("stacked")
                Chart {
                    BarMark(x: .value("Count", 10), y: .value("Place", "Top")).foregroundStyle(red)
                    BarMark(x: .value("Count", 5), y: .value("Place", "Bottom")).foregroundStyle(blue)
                }
                .chartXAxis(.hidden).chartYAxis(.hidden).named("lying")
            }
            .frame(height: 110)
            Chart {
                BarMark(x: .value("Fruit", "Apple"), y: .value("Count", 40)).annotation { Text(verbatim: "forty").font(.caption).bold() }
                BarMark(x: .value("Fruit", "Pear"), y: .value("Count", 25)).annotation(position: .overlay) { Text(verbatim: "25").foregroundStyle(.white) }
                RuleMark(y: .value("Goal", 30)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(red)
                    .annotation(position: .topTrailing) { Text(verbatim: "Goal").foregroundStyle(.red) }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: [0, 20, 40]) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel { if let count = value.as(Int.self) { Text(verbatim: "\(count) pcs") } }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .onTapGesture { place in
                            let origin = geometry[proxy.plotAreaFrame].origin
                            picked = proxy.value(atX: place.x - origin.x, as: String.self) ?? "nothing"
                        }
                }
            }
            .frame(height: 150).named("fruits")
            Chart(days, id: \.count) { day in
                BarMark(x: .value("Day", day.date, unit: .day), y: .value("Count", day.count))
                    .foregroundStyle(by: .value("Kind", day.kind))
            }
            .chartForegroundStyleScale(["Walks": Color.green, "Rides": Color.orange])
            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
            .frame(height: 150)
            Chart {
                ForEach(days) { day in
                    LineMark(x: .value("Day", day.date), y: .value("Count", day.count))
                        .foregroundStyle(by: .value("Kind", day.kind)).symbol(by: .value("Kind", day.kind))
                        .interpolationMethod(.monotone)
                }
            }
            .chartYAxisLabel("Per day")
            .frame(height: 150)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }
}

private extension View {
    func named(_ name: String) -> some View { accessibilityElement(children: .contain).accessibilityLabel(name) }
}
