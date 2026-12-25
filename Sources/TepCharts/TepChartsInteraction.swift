import Foundation

#if !((os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(Charts))
import TepCore

// Charts that scroll, and charts in which the user picks values.

// MARK: - Selection

/// Where a chart's selections go. An axis has a value, a range, or both.
struct ChartSelection {
    var xValue: [(TepChartAxisValue?) -> Void] = []
    var yValue: [(TepChartAxisValue?) -> Void] = []
    var angle: [(TepChartAxisValue?) -> Void] = []
    var xRange: [((TepChartAxisValue, TepChartAxisValue)?) -> Void] = []
    var yRange: [((TepChartAxisValue, TepChartAxisValue)?) -> Void] = []
    /// The app's own gesture in place of the usual ones.
    var gesture: ((ChartProxy, AnyView) -> AnyView)?

    var hasValue: Bool { !(xValue.isEmpty && yValue.isEmpty && angle.isEmpty) }
    var hasRange: Bool { !(xRange.isEmpty && yRange.isEmpty) }
    var isEmpty: Bool { !hasValue && !hasRange && gesture == nil }

    func clearValues() { for select in xValue + yValue + angle { select(nil) } }
    func clearRanges() { for select in xRange + yRange { select(nil) } }

    static func value<P: Plottable>(_ binding: Binding<P?>) -> (TepChartAxisValue?) -> Void {
        { value in
            guard let value else {
                if binding.wrappedValue != nil { binding.wrappedValue = nil }
                return
            }
            let new = value.converted(to: P.self)
            // The pointer moves far more often than a whole number or a name changes.
            guard new?.tepChartAxisValue != binding.wrappedValue?.tepChartAxisValue else { return }
            binding.wrappedValue = new
        }
    }

    static func range<P: Plottable & Comparable>(_ binding: Binding<ClosedRange<P>?>) -> ((TepChartAxisValue, TepChartAxisValue)?) -> Void {
        { ends in
            // As on Apple platforms, there are no ranges of categories.
            guard let ends, ends.0.numericValue != nil, let one = ends.0.converted(to: P.self), let two = ends.1.converted(to: P.self) else {
                if binding.wrappedValue != nil { binding.wrappedValue = nil }
                return
            }
            let new = min(one, two)...max(one, two)
            if new != binding.wrappedValue { binding.wrappedValue = new }
        }
    }
}

public extension View {
    private func selection(_ edit: @escaping (inout ChartSelection) -> Void) -> some View {
        nonisolated(unsafe) let edit = edit
        return transformEnvironment(\.chartEdits) { edit(&$0.selection) }
    }

    /// The value under the pointer, or under a finger that was held on the chart. Nil when there is none.
    func chartXSelection<P: Plottable>(value: Binding<P?>) -> some View {
        selection { $0.xValue.append(ChartSelection.value(value)) }
    }

    func chartYSelection<P: Plottable>(value: Binding<P?>) -> some View {
        selection { $0.yValue.append(ChartSelection.value(value)) }
    }

    /// What was dragged over. A click or a tap takes it back.
    func chartXSelection<P: Plottable & Comparable>(range: Binding<ClosedRange<P>?>) -> some View {
        selection { $0.xRange.append(ChartSelection.range(range)) }
    }

    func chartYSelection<P: Plottable & Comparable>(range: Binding<ClosedRange<P>?>) -> some View {
        selection { $0.yRange.append(ChartSelection.range(range)) }
    }

    /// The sum of the sectors up to the pointer or finger, clockwise from the top.
    func chartAngleSelection<P: Plottable>(value: Binding<P?>) -> some View {
        selection { $0.angle.append(ChartSelection.value(value)) }
    }

    /// A gesture in the plot in place of the usual ones. It selects with the methods of the proxy.
    func chartGesture<G: Gesture>(_ gesture: @escaping (ChartProxy) -> G) -> some View {
        selection { $0.gesture = { proxy, plot in AnyView(plot.gesture(gesture(proxy))) } }
    }
}

/// Lies over the plot and picks values from it.
struct ChartSelectionArea: View {
    let proxy: ChartProxy
    let selection: ChartSelection

    private func pick(_ place: CGPoint) {
        if !selection.xValue.isEmpty { proxy.selectXValue(at: place.x) }
        if !selection.yValue.isEmpty { proxy.selectYValue(at: place.y) }
        if !selection.angle.isEmpty { proxy.selectAngleValue(at: proxy.angle(at: place)) }
    }

    private func pick(from one: CGPoint, to two: CGPoint) {
        if !selection.xRange.isEmpty { proxy.selectXRange(from: one.x, to: two.x) }
        if !selection.yRange.isEmpty { proxy.selectYRange(from: one.y, to: two.y) }
    }

    var body: some View {
        let area = Color.clear.contentShape(Rectangle())
        if let gesture = selection.gesture {
            gesture(proxy, AnyView(area))
        } else {
            #if os(Android)
            // A finger that moves at once scrolls what is around.
            area.gesture(
                _HoldGesture(minimumDuration: 0.2)
                    .onChanged { drag in
                        if selection.hasRange { pick(from: drag.startLocation, to: drag.location) } else { pick(drag.location) }
                    }
                    .onEnded { _ in selection.clearValues() }
            )
            .simultaneousGesture(TapGesture().onEnded { selection.clearRanges() }, isEnabled: selection.hasRange)
            #else
            area
                .onContinuousHover { phase in
                    guard selection.hasValue else { return }
                    if case .active(let place) = phase { pick(place) } else { selection.clearValues() }
                }
                .gesture(DragGesture(minimumDistance: 3).onChanged { pick(from: $0.startLocation, to: $0.location) }, isEnabled: selection.hasRange)
                .simultaneousGesture(TapGesture().onEnded { selection.clearRanges() }, isEnabled: selection.hasRange)
            #endif
        }
    }
}

// MARK: - Scrolling

/// How a chart scrolls.
struct ChartScrolling {
    /// The value at the leading end that the app wants, and what to tell it when the user scrolls.
    struct Position {
        var value: TepChartAxisValue?
        var changed: ((TepChartAxisValue) -> Void)?
    }
    var x = Position()
    var y = Position()
    var behavior: (any ChartScrollTargetBehavior)?

    static func position<P: Plottable>(_ binding: Binding<P>) -> Position {
        Position(value: binding.wrappedValue.tepChartAxisValue) { value in
            guard let new = value.converted(to: P.self), new.tepChartAxisValue != binding.wrappedValue.tepChartAxisValue else { return }
            binding.wrappedValue = new
        }
    }
}

public extension View {
    private func scrolling(_ edit: @escaping (inout ChartScrolling) -> Void) -> some View {
        nonisolated(unsafe) let edit = edit
        return transformEnvironment(\.chartEdits) { edit(&$0.scrolling) }
    }

    private func chartEdit(_ edit: @escaping (inout TepChartConfiguration) -> Void) -> some View {
        nonisolated(unsafe) let edit = edit
        return transformEnvironment(\.chartEdits) { $0.edits.append(edit) }
    }

    func chartScrollableAxes(_ axes: Axis.Set) -> some View {
        chartEdit { ($0.scrollsX, $0.scrollsY) = (axes.contains(.horizontal), axes.contains(.vertical)) }
    }

    /// How much of the x axis shows: a difference of values, seconds of dates, or a number of categories.
    /// Without it a third of the axis shows. No effect on a chart that doesn't scroll.
    func chartXVisibleDomain<P: Plottable & Numeric>(length: P) -> some View {
        chartEdit { $0.xVisible = length.tepChartAxisValue.numericValue }
    }

    func chartYVisibleDomain<P: Plottable & Numeric>(length: P) -> some View {
        chartEdit { $0.yVisible = length.tepChartAxisValue.numericValue }
    }

    func chartScrollPosition(initialX: some Plottable) -> some View {
        let value = initialX.tepChartAxisValue
        return scrolling { $0.x = ChartScrolling.Position(value: value) }
    }

    func chartScrollPosition(initialY: some Plottable) -> some View {
        let value = initialY.tepChartAxisValue
        return scrolling { $0.y = ChartScrolling.Position(value: value) }
    }

    /// The value at the leading end of the part that shows.
    func chartScrollPosition(x: Binding<some Plottable>) -> some View {
        scrolling { $0.x = ChartScrolling.position(x) }
    }

    func chartScrollPosition(y: Binding<some Plottable>) -> some View {
        scrolling { $0.y = ChartScrolling.position(y) }
    }

    func chartScrollTargetBehavior(_ behavior: some ChartScrollTargetBehavior) -> some View {
        scrolling { $0.behavior = behavior }
    }
}

/// The scrolling part of a chart, over the part that stays.
struct ChartScrollArea: View {
    let entries: [TepChartMarkEntry]
    let configuration: TepChartConfiguration
    let layout: TepChartLayout
    let size: CGSize
    let scrolling: ChartScrolling
    let selection: ChartSelection
    /// Told where the plot is scrolled to, where something depends on it.
    let moved: ((CGPoint) -> Void)?

    /// What no view shows.
    private final class Memory {
        /// Where the app has sent the content, until it is there or the time is over.
        var target: (place: CGPoint, until: Date)?
        /// The values at the leading ends, for when the size of the chart changes.
        var x: TepChartAxisValue?
        var y: TepChartAxisValue?
    }
    @State private var memory = Memory()
    @State private var position = ScrollPosition()
    /// The piece at the leading ends.
    @State private var column = 0
    @State private var row = 0

    private static let distance = 2

    /// What scrolls, in places of the whole chart.
    private var content: CGRect {
        let plot = layout.plot, height = Double(size.height) + plot.height - layout.viewport.height
        return switch (layout.scrollsX, layout.scrollsY) {
        case (true, false): CGRect(x: plot.minX, y: 0, width: plot.width, height: height)
        case (false, true): CGRect(x: 0, y: plot.minY, width: layout.width, height: plot.height)
        default: CGRect(x: 0, y: 0, width: layout.width, height: height)
        }
    }

    /// The part of the chart in which it scrolls.
    private var window: CGRect {
        let content = content
        return CGRect(
            x: content.minX, y: content.minY,
            width: layout.scrollsX ? content.width - layout.plot.width + layout.viewport.width : content.width,
            height: layout.scrollsY ? content.height - layout.plot.height + layout.viewport.height : content.height
        )
    }

    /// How far to scroll so that the wanted values are at the leading ends.
    private func offset(x: TepChartAxisValue?, y: TepChartAxisValue?) -> CGPoint {
        let content = content, window = window
        func limit(_ place: Double, _ room: Double) -> Double { min(max(place, 0), max(room, 0)) }
        let left = layout.scrollsX ? x.flatMap(layout.x.leadingPlace).map { $0 - layout.plot.minX } : nil
        // Numbers go up: the value is at the lower end, or for categories at the upper.
        let top = layout.scrollsY ? y.flatMap(layout.y.leadingPlace).map {
            layout.y.isCategorical ? $0 - layout.plot.minY : $0 - layout.plot.minY - layout.viewport.height
        } : nil
        return CGPoint(
            x: limit(left ?? 0, content.width - window.width),
            y: limit(top ?? (layout.scrollsY && !layout.y.isCategorical ? .infinity : 0), content.height - window.height)
        )
    }

    private func scroll(x: TepChartAxisValue?, y: TepChartAxisValue?) {
        let place = offset(x: x, y: y)
        memory.target = (place, Date().addingTimeInterval(1))
        (memory.x, memory.y) = (x, y)
        position.scrollTo(point: place)
        show(place)
    }

    private func show(_ place: CGPoint) {
        let window = window
        let left = Int(max(0, place.x) / max(window.width, 1)), top = Int(max(0, place.y) / max(window.height, 1))
        if left != column { column = left }
        if top != row { row = top }
        moved?(place)
    }

    private func scrolled(to place: CGPoint) {
        show(place)
        if let target = memory.target {
            let isThere = abs(target.place.x - place.x) < 2 && abs(target.place.y - place.y) < 2
            if isThere || Date() > target.until { memory.target = nil }
            // What the app asked for isn't told back to it a bit rounded.
            if isThere || memory.target != nil { return }
        }
        if layout.scrollsX, let x = layout.x.leading(at: layout.plot.minX + place.x) {
            memory.x = x
            scrolling.x.changed?(x)
        }
        let foot = layout.y.isCategorical ? 0 : layout.viewport.height
        if layout.scrollsY, let y = layout.y.leading(at: layout.plot.minY + place.y + foot) {
            memory.y = y
            scrolling.y.changed?(y)
        }
    }

    var body: some View {
        let content = content, window = window
        let columns = pieces(content.width, window.width, column), rows = pieces(content.height, window.height, row)
        let axes: Axis.Set = layout.scrollsX && layout.scrollsY ? [.horizontal, .vertical] : layout.scrollsX ? .horizontal : .vertical
        let plot = layout.plot.offsetBy(dx: -content.minX, dy: -content.minY)
        let proxy = ChartProxy(layout, entries, in: CGRect(origin: .zero, size: size), select: selection)
        ScrollView(axes, showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                Color.clear.frame(width: content.width, height: content.height)
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(width: 1, height: rows.isEmpty ? 0 : Double(rows.lowerBound) * window.height)
                    TepCore.ForEach(Array(rows), id: \.self) { row in
                        HStack(spacing: 0) {
                            Color.clear.frame(width: Double(columns.lowerBound) * window.width, height: 1)
                            TepCore.ForEach(Array(columns), id: \.self) { column in
                                piece(CGRect(
                                    x: content.minX + Double(column) * window.width, y: content.minY + Double(row) * window.height,
                                    width: min(window.width, content.width - Double(column) * window.width),
                                    height: min(window.height, content.height - Double(row) * window.height)
                                ))
                            }
                        }
                    }
                }
                if !selection.isEmpty {
                    ChartSelectionArea(proxy: proxy, selection: selection)
                        .frame(width: plot.width, height: plot.height)
                        .padding(.leading, plot.minX).padding(.top, plot.minY)
                }
            }
            .frame(width: content.width, height: content.height, alignment: .topLeading)
        }
        .scrollPosition($position)
        .scrollTargetBehavior(ChartStops(behavior: scrolling.behavior, proxy: proxy))
        .onScrollGeometryChange(for: CGPoint.self, of: { $0.contentOffset }) { _, place in scrolled(to: place) }
        .onChange(of: content.size, initial: true) { _, _ in
            scroll(x: memory.x ?? scrolling.x.value, y: memory.y ?? scrolling.y.value)
        }
        .onChange(of: [scrolling.x.value, scrolling.y.value]) { _, new in
            // Only what the app has set, not what it was told.
            let x = scrolling.x.changed == nil ? memory.x : new[0], y = scrolling.y.changed == nil ? memory.y : new[1]
            let now = offset(x: memory.x, y: memory.y), then = offset(x: x, y: y)
            // A binding of whole numbers has them rounded.
            guard abs(now.x - then.x) > 1 || abs(now.y - then.y) > 1, !isRounded(x, memory.x), !isRounded(y, memory.y) else { return }
            scroll(x: x, y: y)
        }
        .frame(width: window.width, height: window.height)
        .padding(.leading, window.minX).padding(.top, window.minY)
    }

    /// Whether `value` is `exact` as a whole number.
    private func isRounded(_ value: TepChartAxisValue?, _ exact: TepChartAxisValue?) -> Bool {
        guard case .numeric(let value) = value, case .numeric(let exact) = exact, value != exact else { return false }
        return value == exact.rounded()
    }

    /// The pieces to draw. Where nobody tells how far the user has scrolled, all of them.
    private func pieces(_ length: Double, _ one: Double, _ current: Int) -> Range<Int> {
        let count = max(1, Int((length / max(one, 1) - 0.001).rounded(.up)))
        #if os(Windows)
        return 0..<count
        #else
        let first = min(max(0, current - Self.distance), count - 1)
        return first..<max(first + 1, min(count, current + Self.distance + 2))
        #endif
    }

    private func piece(_ part: CGRect) -> some View {
        TepCore.Canvas { context, size in
            context.clip(to: CGRect(origin: .zero, size: size))
            context.translateBy(x: -part.minX, y: -part.minY)
            TepChartRenderer.draw(
                .scrolling(part), of: layout, entries: entries, configuration: configuration, size: self.size, into: &context)
        }
        .frame(width: part.width, height: part.height)
    }
}

// MARK: - Where scrolling stops

@dynamicMemberLookup
public struct ChartScrollTargetBehaviorContext {
    public let chartProxy: ChartProxy
    let context: ScrollTargetBehaviorContext
    public subscript<T>(dynamicMember keyPath: KeyPath<ScrollTargetBehaviorContext, T>) -> T { context[keyPath: keyPath] }
}

/// Decides where a scrolling chart stops. The target is a place in the plot.
public protocol ChartScrollTargetBehavior: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: ChartScrollTargetBehaviorContext)
}

public extension ChartScrollTargetBehavior {
    /// Only charts can ask this behavior.
    func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext) {}
}

extension PagingScrollTargetBehavior: ChartScrollTargetBehavior {
    public func updateTarget(_ target: inout ScrollTarget, context: ChartScrollTargetBehaviorContext) {
        updateTarget(&target, context: context.context)
    }
}

/// Asks a chart's behavior on behalf of the scroll view in it.
private struct ChartStops: ScrollTargetBehavior {
    let behavior: (any ChartScrollTargetBehavior)?
    let proxy: ChartProxy

    func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext) {
        behavior?.updateTarget(&target, context: ChartScrollTargetBehaviorContext(chartProxy: proxy, context: context))
    }
}

public struct ValueAlignedLimitBehavior: Sendable {
    enum Kind { case automatic, always, never }
    let kind: Kind
    public static var automatic: ValueAlignedLimitBehavior { ValueAlignedLimitBehavior(kind: .automatic) }
    /// At most one page at a time.
    public static var always: ValueAlignedLimitBehavior { ValueAlignedLimitBehavior(kind: .always) }
    public static var never: ValueAlignedLimitBehavior { ValueAlignedLimitBehavior(kind: .never) }
}

/// Values at which a chart may stop.
enum ChartStep: Sendable {
    case unit(Double)
    case dates(DateComponents)
    case page

    func nearest(to value: Double, page: Double) -> Double {
        switch self {
        case .unit(let unit): return unit > 0 ? (value / unit).rounded() * unit : value
        case .page: return page > 0 ? (value / page).rounded() * page : value
        case .dates(let components):
            let date = Date(timeIntervalSince1970: value), calendar = Calendar.current
            let after = calendar.nextDate(after: date.addingTimeInterval(-1), matching: components, matchingPolicy: .nextTime)
            let before = calendar.nextDate(after: date.addingTimeInterval(1), matching: components, matchingPolicy: .nextTime, direction: .backward)
            return [after, before].compactMap { $0?.timeIntervalSince1970 }.min { abs($0 - value) < abs($1 - value) } ?? value
        }
    }
}

public struct MajorValueAlignment<Value: Plottable>: Sendable {
    let step: ChartStep
    public static func unit(_ unit: Value) -> MajorValueAlignment where Value: Numeric {
        MajorValueAlignment(step: .unit(unit.tepChartAxisValue.numericValue ?? 0))
    }
    public static func matching(_ components: DateComponents) -> MajorValueAlignment where Value == Date { MajorValueAlignment(step: .dates(components)) }
    public static var page: MajorValueAlignment { MajorValueAlignment(step: .page) }
}

/// Stops with a round value at the leading end. After a long way it is one of the major values.
public struct ValueAlignedChartScrollTargetBehavior: ChartScrollTargetBehavior {
    struct Steps {
        var minor: ChartStep
        var major: ChartStep?
    }
    var x: Steps?
    var y: Steps?
    var limit = ValueAlignedLimitBehavior.automatic

    public init<T: Plottable & Numeric>(
        unit: T, majorAlignment: MajorValueAlignment<T>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) {
        self.init(xUnit: unit, yUnit: unit, xMajorAlignment: majorAlignment, yMajorAlignment: majorAlignment, limitBehavior: limitBehavior)
    }

    public init(matching components: DateComponents, majorAlignment: MajorValueAlignment<Date>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic) {
        self.init(xMatching: components, yMatching: components, xMajorAlignment: majorAlignment, yMajorAlignment: majorAlignment, limitBehavior: limitBehavior)
    }

    public init<X: Plottable & Numeric, Y: Plottable & Numeric>(
        xUnit: X, yUnit: Y, xMajorAlignment: MajorValueAlignment<X>? = nil, yMajorAlignment: MajorValueAlignment<Y>? = nil,
        limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) {
        x = Steps(minor: .unit(xUnit.tepChartAxisValue.numericValue ?? 0), major: xMajorAlignment?.step)
        y = Steps(minor: .unit(yUnit.tepChartAxisValue.numericValue ?? 0), major: yMajorAlignment?.step)
        limit = limitBehavior
    }

    public init(
        xMatching xComponents: DateComponents, yMatching yComponents: DateComponents, xMajorAlignment: MajorValueAlignment<Date>? = nil,
        yMajorAlignment: MajorValueAlignment<Date>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) {
        x = Steps(minor: .dates(xComponents), major: xMajorAlignment?.step)
        y = Steps(minor: .dates(yComponents), major: yMajorAlignment?.step)
        limit = limitBehavior
    }

    public init<Y: Plottable & Numeric>(
        xMatching xComponents: DateComponents, yUnit: Y, xMajorAlignment: MajorValueAlignment<Date>? = nil,
        yMajorAlignment: MajorValueAlignment<Y>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) {
        x = Steps(minor: .dates(xComponents), major: xMajorAlignment?.step)
        y = Steps(minor: .unit(yUnit.tepChartAxisValue.numericValue ?? 0), major: yMajorAlignment?.step)
        limit = limitBehavior
    }

    public init<X: Plottable & Numeric>(
        xUnit: X, yMatching yComponents: DateComponents, xMajorAlignment: MajorValueAlignment<X>? = nil,
        yMajorAlignment: MajorValueAlignment<Date>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) {
        x = Steps(minor: .unit(xUnit.tepChartAxisValue.numericValue ?? 0), major: xMajorAlignment?.step)
        y = Steps(minor: .dates(yComponents), major: yMajorAlignment?.step)
        limit = limitBehavior
    }

    /// The place to stop at, when the content was at `old` and is now at `place`. `foot` is from there to the end with the value.
    func stop(_ place: Double, from old: Double, page: Double, foot: Double, on scale: TepChartScale, _ steps: Steps?) -> Double {
        guard let steps else { return place }
        let place = limit.kind == .always ? min(max(place, old - page), old + page) : place
        // Categories are all the same.
        if scale.isCategorical {
            let count: Double = if case .unit(let unit) = steps.minor { max(1, unit.rounded()) } else { 1 }
            let band = scale.band * count
            return band > 0 ? (place / band).rounded() * band : place
        }
        guard let value = scale.value(at: place + foot)?.numericValue else { return place }
        let perPoint = scale.length / abs(scale.end - scale.start)
        let step = abs(place - old) > page / 2 ? steps.major ?? steps.minor : steps.minor
        return scale.place(step.nearest(to: value, page: page * perPoint)) - foot
    }

    public func updateTarget(_ target: inout ScrollTarget, context: ChartScrollTargetBehaviorContext) {
        let proxy = context.chartProxy, old = context.originalTarget.rect, page = context.containerSize
        if context.axes.contains(.horizontal) {
            target.rect.origin.x = stop(target.rect.minX, from: old.minX, page: page.width, foot: 0, on: proxy.x, x)
        }
        if context.axes.contains(.vertical) {
            target.rect.origin.y = stop(
                target.rect.minY, from: old.minY, page: page.height, foot: proxy.y.isCategorical ? 0 : page.height, on: proxy.y, y)
        }
    }
}

public extension ChartScrollTargetBehavior where Self == ValueAlignedChartScrollTargetBehavior {
    static func valueAligned<P: Plottable & Numeric>(
        unit: P, majorAlignment: MajorValueAlignment<P>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) -> Self { Self(unit: unit, majorAlignment: majorAlignment, limitBehavior: limitBehavior) }

    static func valueAligned(
        matching components: DateComponents, majorAlignment: MajorValueAlignment<Date>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) -> Self { Self(matching: components, majorAlignment: majorAlignment, limitBehavior: limitBehavior) }

    static func valueAligned<X: Plottable & Numeric, Y: Plottable & Numeric>(
        xUnit: X, yUnit: Y, xMajorAlignment: MajorValueAlignment<X>? = nil, yMajorAlignment: MajorValueAlignment<Y>? = nil,
        limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) -> Self { Self(xUnit: xUnit, yUnit: yUnit, xMajorAlignment: xMajorAlignment, yMajorAlignment: yMajorAlignment, limitBehavior: limitBehavior) }

    static func valueAligned(
        xMatching: DateComponents, yMatching: DateComponents, xMajorAlignment: MajorValueAlignment<Date>? = nil,
        yMajorAlignment: MajorValueAlignment<Date>? = nil, limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) -> Self {
        Self(xMatching: xMatching, yMatching: yMatching, xMajorAlignment: xMajorAlignment, yMajorAlignment: yMajorAlignment, limitBehavior: limitBehavior)
    }

    static func valueAligned<Y: Plottable & Numeric>(
        xMatching: DateComponents, yUnit: Y, xMajorAlignment: MajorValueAlignment<Date>? = nil, yMajorAlignment: MajorValueAlignment<Y>? = nil,
        limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) -> Self { Self(xMatching: xMatching, yUnit: yUnit, xMajorAlignment: xMajorAlignment, yMajorAlignment: yMajorAlignment, limitBehavior: limitBehavior) }

    static func valueAligned<X: Plottable & Numeric>(
        xUnit: X, yMatching: DateComponents, xMajorAlignment: MajorValueAlignment<X>? = nil, yMajorAlignment: MajorValueAlignment<Date>? = nil,
        limitBehavior: ValueAlignedLimitBehavior = .automatic
    ) -> Self { Self(xUnit: xUnit, yMatching: yMatching, xMajorAlignment: xMajorAlignment, yMajorAlignment: yMajorAlignment, limitBehavior: limitBehavior) }
}
#endif
