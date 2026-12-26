// Legends made of views, and axis titles with a place of their own.

#if !((os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(Charts))
import Foundation
import TepCore

/// A view beside a chart, which gets the rest of the room.
struct ChartLabel {
    enum Kind { case legend, xTitle, yTitle }

    var kind: Kind
    var position: AnnotationPosition
    var alignment: Alignment?
    var spacing: CGFloat?
    var content: AnyView

    /// Measured on macOS: a legend and the title of the x axis are below. The y axis is at the leading edge here, and so
    /// is its title.
    private var place: AnnotationPosition { position == .automatic ? (kind == .yTitle ? .top : .bottom) : position }
    var isAbove: Bool { [.top, .topLeading, .topTrailing].contains(place) }
    var isBelow: Bool { [.bottom, .bottomLeading, .bottomTrailing].contains(place) }
    var isLeading: Bool { place == .leading }
    var isTrailing: Bool { place == .trailing }
    var isOver: Bool { place == .overlay }

    var horizontal: HorizontalAlignment {
        switch place {
        case .topTrailing, .bottomTrailing: .trailing
        case .topLeading, .bottomLeading: .leading
        default: alignment?.horizontal ?? .leading
        }
    }

    var vertical: VerticalAlignment { alignment?.vertical ?? (kind == .legend ? .top : .center) }

    /// Of a chart's labels from the inside out, those that show: the innermost legend, and of the titles the innermost at
    /// each place. The legend is outside of the titles.
    static func shown(_ labels: [ChartLabel]) -> [ChartLabel] {
        var titles: [ChartLabel] = []
        for label in labels where label.kind != .legend {
            if !titles.contains(where: { $0.kind == label.kind && $0.place == label.place }) { titles.append(label) }
        }
        return titles + labels.filter { $0.kind == .legend }.prefix(1)
    }

    /// Titles beside a chart are read along it.
    var turn: Double { kind == .legend ? 0 : isLeading ? -90 : isTrailing ? 90 : 0 }

    @MainActor
    static func title(
        _ kind: Kind, _ position: AnnotationPosition, _ alignment: Alignment?, _ spacing: CGFloat?, _ content: some View
    ) -> ChartLabel {
        ChartLabel(
            kind: kind, position: position, alignment: alignment, spacing: spacing,
            content: AnyView(content.font(.caption).foregroundStyle(Color.secondary)))
    }
}

/// A title that is read along the side of a chart: as wide as it is high.
private struct TurnedLabel<Content: View>: View {
    let degrees: Double
    let content: Content
    @State private var size: CGSize?

    var body: some View {
        content.fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .rotationEffect(.degrees(degrees))
            .frame(width: size?.height, height: size?.width)
    }
}

/// A chart with the views beside it, from the inside out.
struct LabeledChart: View {
    let chart: AnyView
    let labels: [ChartLabel]

    var body: some View {
        if let label = labels.last {
            let inside = AnyView(LabeledChart(chart: chart, labels: labels.dropLast()))
            if label.isOver {
                inside.overlay(alignment: label.alignment ?? .center) { view(label) }
            } else if label.isAbove || label.isBelow {
                VStack(alignment: .leading, spacing: label.spacing ?? 8) {
                    if label.isAbove { row(label) }
                    inside
                    if label.isBelow { row(label) }
                }
            } else {
                HStack(spacing: label.spacing ?? 8) {
                    if label.isLeading { column(label) }
                    inside
                    if label.isTrailing { column(label) }
                }
            }
        } else {
            chart
        }
    }

    /// What the app said about its charts isn't for one in a label.
    private func view(_ label: ChartLabel) -> some View { label.content.environment(\.chartEdits, ChartEdits()) }

    private func row(_ label: ChartLabel) -> some View {
        view(label).frame(maxWidth: .infinity, alignment: Alignment(horizontal: label.horizontal, vertical: .center))
    }

    private func column(_ label: ChartLabel) -> some View {
        Group {
            if label.turn == 0 { view(label) } else { TurnedLabel(degrees: label.turn, content: view(label)) }
        }
        .frame(maxHeight: .infinity, alignment: Alignment(horizontal: .center, vertical: label.vertical))
    }
}

extension Chart {
    private func labeled(_ label: ChartLabel) -> Chart<Content> {
        var copy = self
        copy.own.labels.append(label)
        return copy
    }

    /// Shown if the chart has groups, as its own legend.
    public func chartLegend<V: View>(
        position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil, @ViewBuilder content: () -> V
    ) -> Chart<Content> {
        labeled(ChartLabel(kind: .legend, position: position, alignment: alignment, spacing: spacing, content: AnyView(content())))
    }

    public func chartXAxisLabel<V: View>(
        position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil, @ViewBuilder content: () -> V
    ) -> Chart<Content> {
        labeled(.title(.xTitle, position, alignment, spacing, content()))
    }

    public func chartYAxisLabel<V: View>(
        position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil, @ViewBuilder content: () -> V
    ) -> Chart<Content> {
        labeled(.title(.yTitle, position, alignment, spacing, content()))
    }

    public func chartXAxisLabel(
        _ labelKey: TepCore.LocalizedStringKey, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> Chart<Content> {
        chartXAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(labelKey) }
    }

    public func chartYAxisLabel(
        _ labelKey: TepCore.LocalizedStringKey, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> Chart<Content> {
        chartYAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(labelKey) }
    }

    @_disfavoredOverload
    public func chartXAxisLabel<S: StringProtocol>(
        _ label: S, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> Chart<Content> {
        chartXAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(verbatim: String(label)) }
    }

    @_disfavoredOverload
    public func chartYAxisLabel<S: StringProtocol>(
        _ label: S, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> Chart<Content> {
        chartYAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(verbatim: String(label)) }
    }
}

/// The same for the charts in any view.
extension View {
    private func labeledCharts(_ label: ChartLabel) -> EnvironmentModifierView<Self> {
        nonisolated(unsafe) let label = label
        return transformEnvironment(\.chartEdits) { $0.labels.append(label) }
    }

    public func chartLegend<V: View>(
        position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil, @ViewBuilder content: () -> V
    ) -> EnvironmentModifierView<Self> {
        labeledCharts(ChartLabel(kind: .legend, position: position, alignment: alignment, spacing: spacing, content: AnyView(content())))
    }

    public func chartXAxisLabel<V: View>(
        position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil, @ViewBuilder content: () -> V
    ) -> EnvironmentModifierView<Self> {
        labeledCharts(.title(.xTitle, position, alignment, spacing, content()))
    }

    public func chartYAxisLabel<V: View>(
        position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil, @ViewBuilder content: () -> V
    ) -> EnvironmentModifierView<Self> {
        labeledCharts(.title(.yTitle, position, alignment, spacing, content()))
    }

    public func chartXAxisLabel(
        _ labelKey: TepCore.LocalizedStringKey, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> EnvironmentModifierView<Self> {
        chartXAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(labelKey) }
    }

    public func chartYAxisLabel(
        _ labelKey: TepCore.LocalizedStringKey, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> EnvironmentModifierView<Self> {
        chartYAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(labelKey) }
    }

    @_disfavoredOverload
    public func chartXAxisLabel<S: StringProtocol>(
        _ label: S, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> EnvironmentModifierView<Self> {
        chartXAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(verbatim: String(label)) }
    }

    @_disfavoredOverload
    public func chartYAxisLabel<S: StringProtocol>(
        _ label: S, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil
    ) -> EnvironmentModifierView<Self> {
        chartYAxisLabel(position: position, alignment: alignment, spacing: spacing) { Text(verbatim: String(label)) }
    }
}
#endif
