import Foundation

// Modern SwiftUI controls, adaptive grids, programmatic scroll proxy, and .onSubmit.

// MARK: - DatePicker

public struct DatePickerComponents: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }

    public static let date = DatePickerComponents(rawValue: 1 << 0)
    public static let hourAndMinute = DatePickerComponents(rawValue: 1 << 1)
}

public struct DatePicker: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let selection: Binding<Date>
    public let range: ClosedRange<Date>?
    public let lowerBound: Date?
    public let upperBound: Date?
    public let displayedComponents: DatePickerComponents

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        selection: Binding<Date>,
        in range: ClosedRange<Date>? = nil,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.title = title
        self.selection = selection
        self.range = range
        self.lowerBound = range?.lowerBound
        self.upperBound = range?.upperBound
        self.displayedComponents = displayedComponents
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        selection: Binding<Date>,
        in range: PartialRangeFrom<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.title = title
        self.selection = selection
        self.range = nil
        self.lowerBound = range.lowerBound
        self.upperBound = nil
        self.displayedComponents = displayedComponents
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        selection: Binding<Date>,
        in range: PartialRangeThrough<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.title = title
        self.selection = selection
        self.range = nil
        self.lowerBound = nil
        self.upperBound = range.upperBound
        self.displayedComponents = displayedComponents
    }

    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        in range: ClosedRange<Date>? = nil,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(
            titleKey.stringValue,
            selection: selection,
            in: range,
            displayedComponents: displayedComponents
        )
    }

    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        in range: PartialRangeFrom<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(
            titleKey.stringValue,
            selection: selection,
            in: range,
            displayedComponents: displayedComponents
        )
    }

    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        in range: PartialRangeThrough<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(
            titleKey.stringValue,
            selection: selection,
            in: range,
            displayedComponents: displayedComponents
        )
    }

    nonisolated public init<Label: View>(
        selection: Binding<Date>,
        in range: ClosedRange<Date>? = nil,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
        @ViewBuilder label: () -> Label
    ) {
        let built = label()
        let extracted: String
        if let textLabel = built as? Text {
            extracted = textLabel.content
        } else {
            extracted = ""
        }
        self.init(
            extracted,
            selection: selection,
            in: range,
            displayedComponents: displayedComponents
        )
    }

    nonisolated public init<Label: View>(
        selection: Binding<Date>,
        in range: PartialRangeFrom<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
        @ViewBuilder label: () -> Label
    ) {
        let built = label()
        let extracted = (built as? Text)?.content ?? ""
        self.init(
            extracted,
            selection: selection,
            in: range,
            displayedComponents: displayedComponents
        )
    }

    nonisolated public init<Label: View>(
        selection: Binding<Date>,
        in range: PartialRangeThrough<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
        @ViewBuilder label: () -> Label
    ) {
        let built = label()
        let extracted = (built as? Text)?.content ?? ""
        self.init(
            extracted,
            selection: selection,
            in: range,
            displayedComponents: displayedComponents
        )
    }

    nonisolated public init(_ configuration: DatePickerStyleConfiguration) {
        let range: ClosedRange<Date>? = configuration.minimumDate == nil && configuration.maximumDate == nil
            ? nil : (configuration.minimumDate ?? .distantPast)...(configuration.maximumDate ?? .distantFuture)
        self.init(configuration.title, selection: configuration.$selection, in: range, displayedComponents: configuration.displayedComponents)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: DatePickerStyleConfiguration(
            label: _StyleContent(Text(verbatim: title)), selection: selection, minimumDate: range?.lowerBound, maximumDate: range?.upperBound,
            displayedComponents: displayedComponents, title: title
        )) { return }
        var props = WidgetProperties()
        props.title = title
        props.doubleValue = selection.wrappedValue.timeIntervalSince1970
        props.rangeLower = lowerBound?.timeIntervalSince1970
        props.rangeUpper = upperBound?.timeIntervalSince1970

        var componentNames: [String] = []
        if displayedComponents.contains(.date) { componentNames.append("date") }
        if displayedComponents.contains(.hourAndMinute) { componentNames.append("hourAndMinute") }
        props.options = componentNames

        modifiers.applying(to: &props, environment: environment)

        let binding = selection
        let minBound = lowerBound
        let maxBound = upperBound
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .datePicker, properties: props),
            doubleChanged: { timestamp in
                var nextDate = Date(timeIntervalSince1970: timestamp)
                if let minBound, nextDate < minBound { nextDate = minBound }
                if let maxBound, nextDate > maxBound { nextDate = maxBound }
                binding.wrappedValue = nextDate
            }
        )
    }
}

// MARK: - ColorPicker

public struct ColorPicker: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    private let selection: Binding<Color>
    public let supportsOpacity: Bool

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        selection: Binding<Color>,
        supportsOpacity: Bool = true
    ) {
        self.title = title
        self.selection = selection
        self.supportsOpacity = supportsOpacity
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.color = selection.wrappedValue.value
        props.isOn = supportsOpacity
        modifiers.applying(to: &props, environment: environment)

        let binding = selection
        let allowOpacity = supportsOpacity
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .colorPicker, properties: props),
            textChanged: { hex in
                if var parsed = ColorValue.fromHex(hex) {
                    if !allowOpacity {
                        parsed.opacity = 1.0
                    }
                    binding.wrappedValue = Color(parsed)
                }
            }
        )
    }
}

// MARK: - GridItem, LazyVGrid & LazyHGrid

extension GridItem {
    /// How a backend sizes this column (row): "fixed:80", "flexible:10:inf", "adaptive:80:inf".
    var wireSpec: String {
        func n(_ v: Double) -> String { v.isFinite ? String(v) : "inf" }
        let track: String
        switch size {
        case .fixed(let v): track = "fixed:\(n(v))"
        case .flexible(let lo, let hi): track = "flexible:\(n(lo)):\(n(hi))"
        case .adaptive(let lo, let hi): track = "adaptive:\(n(lo)):\(n(hi))"
        }
        // The cells' alignment in this track's slots, e.g. "flexible:10:inf@leading,top".
        guard let alignment else { return track }
        let horizontal: String = switch alignment.horizontal.kind {
        case .leading, .listRowSeparatorLeading: "leading"
        case .trailing, .listRowSeparatorTrailing: "trailing"
        case .center: "center"
        }
        let vertical: String = switch alignment.vertical.kind {
        case .top, .firstTextBaseline: "top"
        case .bottom, .lastTextBaseline: "bottom"
        case .center: "center"
        }
        return "\(track)@\(horizontal),\(vertical)"
    }
}

public struct GridItem: Equatable, Hashable, Sendable {
    public enum Size: Equatable, Hashable, Sendable {
        case fixed(Double)
        case flexible(minimum: Double = 10, maximum: Double = .infinity)
        case adaptive(minimum: Double, maximum: Double = .infinity)
    }

    public var size: Size
    public var spacing: Double?
    public var alignment: Alignment?

    nonisolated public init(
        _ size: Size = .flexible(),
        spacing: Double? = nil,
        alignment: Alignment? = nil
    ) {
        self.size = size
        self.spacing = spacing
        self.alignment = alignment
    }
}

public struct LazyVGrid<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let columns: [GridItem]
    public let alignment: HorizontalAlignment
    public let spacing: Double?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) var pinnedViews: PinnedScrollableViews = []

    nonisolated public init(
        columns: [GridItem],
        alignment: HorizontalAlignment = .center,
        spacing: Double? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.columns = columns
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.horizontalAlignment = alignment
        props.spacing = spacing ?? 8
        props.gridColumnCount = max(1, columns.count)
        props.gridColumnSpecs = columns.map(\.wireSpec)
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .lazyVGrid, properties: props)
        )
        node.pinnedViews = pinnedViews
        node.sectionGrid = SectionGrid(
            tracks: columns, spacing: spacing, horizontal: alignment, isVertical: true, viewportWidth: environment.viewportWidth
        )
        var childEnv = environment
        if columns.count > 1 {
            let colSpacing = spacing ?? 8
            let availW = Double(modifiers.widthInFrame ?? modifiers.maxWidthInFrame ?? environment.viewportWidth)
            if availW.isFinite && availW > 0 {
                let perCol = max(1, (availW - colSpacing * Double(columns.count - 1)) / Double(columns.count))
                childEnv.viewportWidth = CGFloat(perCol)
            }
        }
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: childEnv,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct LazyHGrid<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let rows: [GridItem]
    public let alignment: VerticalAlignment
    public let spacing: Double?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) var pinnedViews: PinnedScrollableViews = []

    nonisolated public init(
        rows: [GridItem],
        alignment: VerticalAlignment = .center,
        spacing: Double? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.rows = rows
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.verticalAlignment = alignment
        props.spacing = spacing ?? 8
        props.gridColumnCount = max(1, rows.count)
        props.gridColumnSpecs = rows.map(\.wireSpec)
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .lazyHGrid, properties: props)
        )
        node.pinnedViews = pinnedViews
        node.sectionGrid = SectionGrid(
            tracks: rows, spacing: spacing, vertical: alignment, isVertical: false, viewportWidth: environment.viewportWidth
        )
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

// MARK: - ScrollViewReader & ScrollViewProxy

@MainActor
public final class ScrollRequestRecord {
    public var targetID: AnyHashable?
    public var anchor: UnitPoint?
    public var scrollCount: Int = 0

    nonisolated public init() {}
}

@MainActor
public struct ScrollViewProxy {
    public let record: ScrollRequestRecord
    private let onScroll: (@MainActor (AnyHashable, UnitPoint?) -> Void)?

    nonisolated public init(
        record: ScrollRequestRecord = ScrollRequestRecord(),
        onScroll: (@MainActor (AnyHashable, UnitPoint?) -> Void)? = nil
    ) {
        self.record = record
        self.onScroll = onScroll
    }

    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {
        let boxed = AnyHashable(id)
        record.targetID = boxed
        record.anchor = anchor
        record.scrollCount += 1
        onScroll?(boxed, anchor)
    }
}

public struct ScrollViewReader<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let content: @MainActor (ScrollViewProxy) -> Content

    nonisolated public init(@ViewBuilder content: @escaping @MainActor (ScrollViewProxy) -> Content) {
        self.content = content
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let record: ScrollRequestRecord
        if let existing = node.stateBackings[0] as? ScrollRequestRecord {
            record = existing
        } else {
            let created = ScrollRequestRecord()
            node.stateBackings[0] = created
            record = created
        }

        let proxy = ScrollViewProxy(record: record) { [weak reconciler, weak node] id, anchor in
            guard let node else { return }
            reconciler?.scroll(to: .id(AnyHashableSendable(id)), anchor: anchor, in: node)
        }
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: reconciler.tracked(node) { content(proxy) },
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

// MARK: - Interactive .onSubmit

public extension View {
    func onSubmit(_ action: @escaping @MainActor () -> Void) -> some View {
        onSubmit(of: .text, action)
    }
}
