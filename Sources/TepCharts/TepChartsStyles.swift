// What `chartPlotStyle` and the styles of the axes put around and behind a chart's plot.

#if !((os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(Charts))
import Foundation
import TepCore

/// Stands for a chart's plot in `chartPlotStyle`. Its size is the plot's, and what the style draws is behind the marks.
public struct ChartPlotContent: View {
    let content: AnyView

    public var body: some View { content }
}

/// Stands for the place of an axis in `chartXAxisStyle` and `chartYAxisStyle`: the plot, along which its lines go.
public struct ChartAxisStyleContent: View {
    let content: AnyView

    public var body: some View { content }
}

struct ChartStyles {
    /// From the inside out.
    var plot: [(ChartPlotContent) -> AnyView] = []
    var axes: [(ChartAxisStyleContent) -> AnyView] = []

    var isEmpty: Bool { plot.isEmpty && axes.isEmpty }

    static func + (one: ChartStyles, two: ChartStyles) -> ChartStyles { ChartStyles(plot: one.plot + two.plot, axes: one.axes + two.axes) }

    func plotView(_ inside: some View) -> AnyView { plot.reduce(AnyView(inside)) { $1(ChartPlotContent(content: $0)) } }
}

/// The chart with its styles behind it. A style that gives the plot another size makes the chart as large as that takes,
/// in the middle of its room, as measured on macOS.
struct StyledChart: View {
    let chart: AnyView
    let styles: ChartStyles
    /// Where the plot shows in a chart of a size.
    let viewport: (CGSize) -> CGRect
    /// The size that the styles leave for the plot.
    @State private var plot: CGSize?

    var body: some View {
        GeometryReader { geometry in
            let room = viewport(geometry.size), place = place(room, in: geometry.size)
            ZStack(alignment: .topLeading) {
                styles.plotView(Color.clear.onGeometryChange(for: CGSize.self) { $0.size } action: { plot = $0 })
                    .frame(width: room.width, height: room.height)
                    .padding(.leading, room.minX).padding(.top, room.minY)
                TepCore.ForEach(Array(styles.axes.enumerated()), id: \.offset) { _, style in
                    style(ChartAxisStyleContent(content: AnyView(Color.clear)))
                        .frame(width: room.width, height: room.height, alignment: .topLeading)
                        .padding(.leading, room.minX).padding(.top, room.minY)
                }
                chart.frame(width: place.width, height: place.height).offset(x: place.minX, y: place.minY)
            }
        }
    }

    private func place(_ room: CGRect, in size: CGSize) -> CGRect {
        guard let plot, abs(plot.width - room.width) > 0.5 || abs(plot.height - room.height) > 0.5 else { return CGRect(origin: .zero, size: size) }
        let chart = CGSize(width: size.width + plot.width - room.width, height: size.height + plot.height - room.height)
        let shown = viewport(chart)
        return CGRect(origin: CGPoint(x: room.midX - shown.midX, y: room.midY - shown.midY), size: chart)
    }
}

extension Chart {
    private func styled(_ edit: (inout ChartStyles) -> Void) -> Chart<Content> {
        var copy = self
        edit(&copy.own.styles)
        return copy
    }

    public func chartPlotStyle<V: View>(@ViewBuilder content: @escaping (ChartPlotContent) -> V) -> Chart<Content> {
        styled { $0.plot.append { AnyView(content($0)) } }
    }

    public func chartXAxisStyle<V: View>(@ViewBuilder content: @escaping (ChartAxisStyleContent) -> V) -> Chart<Content> {
        styled { $0.axes.append { AnyView(content($0)) } }
    }

    public func chartYAxisStyle<V: View>(@ViewBuilder content: @escaping (ChartAxisStyleContent) -> V) -> Chart<Content> {
        styled { $0.axes.append { AnyView(content($0)) } }
    }
}

/// The same for the charts in any view.
extension View {
    private func styledCharts(_ edit: @escaping (inout ChartStyles) -> Void) -> EnvironmentModifierView<Self> {
        nonisolated(unsafe) let edit = edit
        // Those further in come later here, and are the first to be put around the plot.
        return transformEnvironment(\.chartEdits) {
            var own = ChartStyles()
            edit(&own)
            $0.styles = own + $0.styles
        }
    }

    public func chartPlotStyle<V: View>(@ViewBuilder content: @escaping (ChartPlotContent) -> V) -> EnvironmentModifierView<Self> {
        styledCharts { $0.plot.append { AnyView(content($0)) } }
    }

    public func chartXAxisStyle<V: View>(@ViewBuilder content: @escaping (ChartAxisStyleContent) -> V) -> EnvironmentModifierView<Self> {
        styledCharts { $0.axes.append { AnyView(content($0)) } }
    }

    public func chartYAxisStyle<V: View>(@ViewBuilder content: @escaping (ChartAxisStyleContent) -> V) -> EnvironmentModifierView<Self> {
        styledCharts { $0.axes.append { AnyView(content($0)) } }
    }
}
#endif
