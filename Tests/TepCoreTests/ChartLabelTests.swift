#if !((os(macOS) || os(iOS)) && canImport(Charts))
import Foundation
import Testing
@testable import TepCharts
@testable import TepCore

// The places are those measured on macOS.
@MainActor
@Suite("Legends and titles beside a chart")
struct ChartLabelTests {
    private struct Day { let name: String, count: Int }
    private static let days = [Day(name: "A", count: 3), Day(name: "B", count: 5)]

    private func bars(grouped: Bool = true) -> some View {
        Chart(Self.days, id: \.name) { day in
            let mark = BarMark(x: .value("Day", day.name), y: .value("Count", day.count))
            if grouped { mark.foregroundStyle(by: .value("Day", day.name)) } else { mark }
        }
    }

    /// The texts, the canvas ("chart") and what holds them, from the outside in and from the start on.
    private func shape(_ view: some View) -> String {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        func shape(_ handle: WidgetHandle) -> [String] {
            guard let widget = backend.widgets[handle] else { return [] }
            let inside = widget.children.flatMap(shape)
            switch widget.descriptor.kind {
            case .text: return [widget.descriptor.properties.text ?? ""]
            case .canvas: return ["chart"]
            case .vStack: return ["V(\(inside.joined(separator: " ")))"]
            case .hStack: return ["H(\(inside.joined(separator: " ")))"]
            default: return inside
            }
        }
        return backend.rootHandle.map { shape($0).joined(separator: " ") } ?? ""
    }

    @Test("They are beside the chart, where they are told to be")
    func places() {
        #expect(shape(bars()) == "chart")
        #expect(shape(bars().chartLegend { Text("L") }) == "V(chart L)")
        #expect(shape(bars().chartLegend(position: .top) { Text("L") }) == "V(L chart)")
        #expect(shape(bars().chartLegend(position: .trailing) { Text("L") }) == "H(chart L)")
        #expect(shape(bars().chartXAxisLabel("X")) == "V(chart X)" && shape(bars().chartYAxisLabel("Y")) == "V(Y chart)")
        #expect(shape(bars().chartXAxisLabel("X", position: .topTrailing)) == "V(X chart)")
        #expect(shape(bars().chartYAxisLabel("Y", position: .leading)) == "H(Y chart)")
        #expect(shape(bars().chartXAxisLabel { Text("X") }.chartLegend { Text("L") }) == "V(V(chart X) L)")
        #expect(shape(VStack { bars() }.chartXAxisLabel("X")) == "V(V(chart X))", "for the charts in a view")
    }

    @Test("A legend needs groups, the innermost label of a place counts, and a legend can be hidden")
    func legends() {
        #expect(shape(bars(grouped: false).chartLegend { Text("L") }) == "chart")
        let two = shape(bars().chartLegend { Text("K") }.chartLegend { Text("L") })
        #expect(two == "V(chart K)")
        #expect(shape(VStack { bars().chartXAxisLabel("X") }.chartXAxisLabel("Z")) == "V(V(chart X))")
        #expect(shape(bars().chartXAxisLabel("X").chartXAxisLabel("T", position: .top)) == "V(T V(chart X))")
        #expect(shape(bars().chartLegend { Text("L") }.chartLegend(.hidden)) == "chart")
    }

    @Test("A plot's style stands behind the chart, and gives it a size")
    func plotStyle() {
        #expect(shape(bars().chartPlotStyle { $0.background { Text("behind") } }) == "behind chart")
        #expect(shape(bars().chartXAxisStyle { $0.overlay { Text("axis") } }) == "axis chart")
        #expect(shape(bars().chartPlotStyle { $0.overlay { Text("1") } }.chartXAxisLabel("X")) == "V(1 chart X)")
    }

    @Test("A title at the side is turned")
    func turned() {
        func degrees(_ view: some View) -> Double? {
            let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
            defer { reconciler.unmount() }
            return backend.widgets.values.compactMap(\.descriptor.properties.rotationDegrees).first { $0 != 0 }
        }
        #expect(degrees(bars().chartYAxisLabel("Y", position: .leading)) == -90)
        #expect(degrees(bars().chartYAxisLabel("Y", position: .trailing)) == 90)
        #expect(degrees(bars().chartYAxisLabel("Y")) == nil && degrees(bars().chartLegend(position: .leading) { Text("L") }) == nil)
    }
}
#endif
