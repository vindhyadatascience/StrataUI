import Foundation

// Pass 11 SwiftUI L0->L3 completeness:
// - Live upward PreferenceKey bubbling (.preference, .onPreferenceChange,
//   .backgroundPreferenceValue, .overlayPreferenceValue)
// - DocumentGroup + FileDocumentConfiguration + ReferenceFileDocument
// - MenuBarExtra + MenuBarExtraStyle
// - OutlineGroup (recursive DisclosureGroup tree)
// - MultiDatePicker (interactive Set<DateComponents> picker)
// - RenameButton + RenameAction + View.renameAction(_:)

// MARK: - Live Upward PreferenceKey Engine

@MainActor
private func _reducePreferences<K: PreferenceKey>(
    for key: K.Type,
    in node: ViewNode,
    into accumulated: inout K.Value
) {
    let keyID = ObjectIdentifier(key)
    if let localValue = node.preferences[keyID] as? K.Value {
        K.reduce(value: &accumulated) { localValue }
    }
    if let change = node.preferenceChanges[keyID] as? @MainActor (inout K.Value) -> Void {
        var inner = K.defaultValue
        for child in node.children { _reducePreferences(for: key, in: child, into: &inner) }
        change(&inner)
        K.reduce(value: &accumulated) { inner }
        return
    }
    for child in node.children {
        _reducePreferences(for: key, in: child, into: &accumulated)
    }
}

public struct PreferenceValueModifierView<Content: View, Key: PreferenceKey>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) public let value: Key.Value

    nonisolated public init(content: Content, value: Key.Value) {
        self.content = content
        self.value = value
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        node.preferences[ObjectIdentifier(Key.self)] = value
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct OnPreferenceChangeModifierView<Content: View, Key: PreferenceKey>: _BuiltinView where Key.Value: Equatable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    public let action: @MainActor (Key.Value) -> Void

    nonisolated public init(content: Content, action: @escaping @MainActor (Key.Value) -> Void) {
        self.content = content
        self.action = action
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])

        let action = action
        let check: @MainActor () -> Void = { [weak node] in
            guard let node, let content = node.children.first else { return }
            var reduced = Key.defaultValue
            _reducePreferences(for: Key.self, in: content, into: &reduced)
            let previous = node.previousObservedValue as? Key.Value
            if previous != reduced {
                node.previousObservedValue = reduced
                action(reduced)
            }
        }
        node.preferencesMayHaveChanged = check
        check()
    }
}

public struct BackgroundPreferenceValueModifierView<Content: View, Key: PreferenceKey, Background: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    public let transform: @MainActor (Key.Value) -> Background
    var alignment = Alignment.center

    nonisolated public init(content: Content, transform: @escaping @MainActor (Key.Value) -> Background) {
        self.content = content
        self.transform = transform
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.alignment = alignment
        props.stackSizedBy = "last"
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .zStack, properties: props))

        let contentID = node.identity.appending(.slot(1))
        let contentNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[contentID],
            identity: contentID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        let transform = transform
        let show: @MainActor (ViewNode, ViewNode) -> Void = { [weak reconciler] node, contentNode in
            guard let reconciler else { return }
            var reduced = Key.defaultValue
            _reducePreferences(for: Key.self, in: contentNode, into: &reduced)
            let bgID = node.identity.appending(.slot(0))
            let bgNode = reconciler.reconcile(
                view: reconciler.tracked(node) { transform(reduced) },
                existing: node.childrenByIdentity[bgID],
                identity: bgID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([bgNode, contentNode], to: node)
        }
        show(node, contentNode)
        node.preferencesMayHaveChanged = { [weak node] in
            guard let node, let content = node.childrenByIdentity[contentID] else { return }
            show(node, content)
        }
    }
}

public struct OverlayPreferenceValueModifierView<Content: View, Key: PreferenceKey, Overlay: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    public let transform: @MainActor (Key.Value) -> Overlay
    var alignment = Alignment.center

    nonisolated public init(content: Content, transform: @escaping @MainActor (Key.Value) -> Overlay) {
        self.content = content
        self.transform = transform
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.alignment = alignment
        props.stackSizedBy = "first"
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .zStack, properties: props))

        let contentID = node.identity.appending(.slot(0))
        let contentNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[contentID],
            identity: contentID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        let transform = transform
        let show: @MainActor (ViewNode, ViewNode) -> Void = { [weak reconciler] node, contentNode in
            guard let reconciler else { return }
            var reduced = Key.defaultValue
            _reducePreferences(for: Key.self, in: contentNode, into: &reduced)
            let overlayID = node.identity.appending(.slot(1))
            let overlayNode = reconciler.reconcile(
                view: reconciler.tracked(node) { transform(reduced) },
                existing: node.childrenByIdentity[overlayID],
                identity: overlayID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([contentNode, overlayNode], to: node)
        }
        show(node, contentNode)
        node.preferencesMayHaveChanged = { [weak node] in
            guard let node, let content = node.childrenByIdentity[contentID] else { return }
            show(node, content)
        }
    }
}

// MARK: - MenuBarExtra

public protocol MenuBarExtraStyle: Sendable {}

public struct PullDownMenuBarExtraStyle: MenuBarExtraStyle, Sendable {
    nonisolated public init() {}
}

public struct WindowMenuBarExtraStyle: MenuBarExtraStyle, Sendable {
    nonisolated public init() {}
}

public extension MenuBarExtraStyle where Self == PullDownMenuBarExtraStyle {
    static var menu: PullDownMenuBarExtraStyle { PullDownMenuBarExtraStyle() }
}

public extension MenuBarExtraStyle where Self == WindowMenuBarExtraStyle {
    static var window: WindowMenuBarExtraStyle { WindowMenuBarExtraStyle() }
}

public struct MenuBarExtra<Label: View, Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError("MenuBarExtra is a primitive scene") }

    public let title: String
    public let systemImage: String?
    nonisolated(unsafe) public let label: Label
    nonisolated(unsafe) public let content: Content
    /// Whether it is shown.
    var isInserted: Binding<Bool>?

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) where Label == TepCore.Label<Text, Image> {
        self.title = title
        self.systemImage = systemImage
        self.label = TepCore.Label(title, systemImage: systemImage)
        self.content = content()
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        image: String,
        @ViewBuilder content: () -> Content
    ) where Label == TepCore.Label<Text, Image> {
        self.title = title
        self.systemImage = image
        self.label = TepCore.Label(title, systemImage: image)
        self.content = content()
    }

    nonisolated public init(
        isInserted: Binding<Bool>? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.isInserted = isInserted
        self.title = "MenuBarExtra"
        self.systemImage = nil
        self.label = label()
        self.content = content()
    }

    nonisolated public func menuBarExtraStyle<S: MenuBarExtraStyle>(_ style: S) -> Self {
        _ = style
        return self
    }
}

extension MenuBarExtra: _SceneContentProvider, _SceneTitleProvider {
    func _extractPrimarySceneView() -> AnyView? {
        AnyView(content)
    }

    func _extractPrimarySceneTitle() -> String? {
        title.isEmpty ? nil : title
    }

    func _collectScenes(into collected: inout _CollectedScenes) {
        guard isInserted?.wrappedValue != false else { return }
        let menuTitle = title.isEmpty ? "MenuBarExtra" : title
        let menuView = AnyView(content)
        let entries = _extractEntries(from: content)
        let items = entries.compactMap { entry -> MenuCommandItem? in
            guard !entry.title.isEmpty else { return nil }
            return MenuCommandItem(title: entry.title)
        }
        collected.primaryCommandMenus.append(
            CommandMenuDescriptor(
                title: menuTitle,
                items: items,
                placement: nil,
                content: menuView
            )
        )
        let sceneID = "menubar-extra-\(menuTitle)"
        collected.auxiliaryByID[sceneID] = _AuxiliarySceneRegistration(
            id: sceneID,
            title: menuTitle,
            kind: "menuBarExtra",
            defaultWidth: 320,
            defaultHeight: 280,
            makeView: { menuView }
        )
        collected.offer(rank: 0) { menuView }
    }
}

// MARK: - OutlineGroup (Recursive Native DisclosureGroup Tree)

public struct OutlineGroup<Data, ID: Hashable, Leaf: View>: View {
    nonisolated(unsafe) private let roots: [Any]
    nonisolated(unsafe) private let getChildren: (Any) -> [Any]?
    nonisolated(unsafe) private let getID: (Any) -> ID
    private let makeLeaf: @MainActor (Any) -> Leaf

    nonisolated public init<Element: Identifiable>(
        _ data: Data,
        children: KeyPath<Element, Data?>,
        @ViewBuilder content: @escaping @MainActor (Element) -> Leaf
    ) where Data: RandomAccessCollection, Data.Element == Element, ID == Element.ID {
        self.roots = Array(data)
        self.getChildren = { item in
            guard let el = item as? Element, let sub = el[keyPath: children], !sub.isEmpty else { return nil }
            return Array(sub)
        }
        self.getID = { ($0 as! Element).id }
        self.makeLeaf = { content($0 as! Element) }
    }

    nonisolated public init<Element>(
        _ data: Data,
        id: KeyPath<Element, ID>,
        children: KeyPath<Element, Data?>,
        @ViewBuilder content: @escaping @MainActor (Element) -> Leaf
    ) where Data: RandomAccessCollection, Data.Element == Element {
        self.roots = Array(data)
        self.getChildren = { item in
            guard let el = item as? Element, let sub = el[keyPath: children], !sub.isEmpty else { return nil }
            return Array(sub)
        }
        self.getID = { ($0 as! Element)[keyPath: id] }
        self.makeLeaf = { content($0 as! Element) }
    }

    nonisolated public init<Element: Identifiable>(
        _ root: Element,
        children: KeyPath<Element, Data?>,
        @ViewBuilder content: @escaping @MainActor (Element) -> Leaf
    ) where Data: RandomAccessCollection, Data.Element == Element, ID == Element.ID {
        self.roots = [root]
        self.getChildren = { item in
            guard let el = item as? Element, let sub = el[keyPath: children], !sub.isEmpty else { return nil }
            return Array(sub)
        }
        self.getID = { ($0 as! Element).id }
        self.makeLeaf = { content($0 as! Element) }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(roots.indices, id: \.self) { idx in
                _OutlineNodeView(
                    item: roots[idx],
                    getChildren: getChildren,
                    makeLeaf: makeLeaf
                )
            }
        }
    }
}

private struct _OutlineNodeView<Leaf: View>: View {
    let item: Any
    let getChildren: (Any) -> [Any]?
    let makeLeaf: @MainActor (Any) -> Leaf

    var body: some View {
        if let children = getChildren(item), !children.isEmpty {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(children.indices, id: \.self) { idx in
                        _OutlineNodeView(
                            item: children[idx],
                            getChildren: getChildren,
                            makeLeaf: makeLeaf
                        )
                    }
                }
                .padding(.leading, 12)
            } label: {
                makeLeaf(item)
            }
        } else {
            makeLeaf(item)
        }
    }
}

// MARK: - MultiDatePicker

public struct MultiDatePicker<Label: View>: View {
    public let title: String
    private let selection: Binding<Set<DateComponents>>
    private let bounds: ClosedRange<Date>?
    nonisolated(unsafe) private let label: Label
    @State private var month: Date?
    @Environment(\.calendar) private var calendar

    @_disfavoredOverload
    public init(
        _ title: String,
        selection: Binding<Set<DateComponents>>,
        in bounds: ClosedRange<Date>? = nil
    ) where Label == Text {
        self.title = title
        self.selection = selection
        self.bounds = bounds
        self.label = Text(title)
    }

    public init(
        selection: Binding<Set<DateComponents>>,
        in bounds: ClosedRange<Date>? = nil,
        @ViewBuilder label: () -> Label
    ) {
        self.title = "Dates"
        self.selection = selection
        self.bounds = bounds
        self.label = label()
    }

    /// The month that is shown: one with a chosen day, at first.
    private var shownMonth: Date {
        let first = month ?? selection.wrappedValue.compactMap { calendar.date(from: $0) }.min() ?? bounds?.lowerBound ?? Date()
        return calendar.dateInterval(of: .month, for: first)?.start ?? first
    }

    public var body: some View {
        let start = shownMonth
        let days = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        let blanks = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let names = calendar.veryShortStandaloneWeekdaySymbols
        VStack(alignment: .leading, spacing: 8) {
            label
            HStack {
                monthButton("Previous Month", "chevron.left", by: -1, from: start)
                Text(start.formatted(.dateTime.month(.wide).year())).fontWeight(.semibold).frame(maxWidth: .infinity)
                monthButton("Next Month", "chevron.right", by: 1, from: start)
            }
            Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        Text(names[(column + calendar.firstWeekday - 1) % 7])
                            .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    }
                }
                ForEach(0..<(blanks + days + 6) / 7, id: \.self) { week in
                    GridRow {
                        ForEach(0..<7, id: \.self) { column in
                            let day = week * 7 + column - blanks
                            if day >= 0, day < days, let date = calendar.date(byAdding: .day, value: day, to: start) {
                                dayButton(date, number: day + 1)
                            } else {
                                Text("").frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
    }

    private func monthButton(_ name: String, _ image: String, by change: Int, from start: Date) -> some View {
        Button { month = calendar.date(byAdding: .month, value: change, to: start) } label: { Image(systemName: image) }
            .buttonStyle(.borderless)
            .accessibilityLabel(name)
    }

    private func dayButton(_ date: Date, number: Int) -> some View {
        let wanted: Set<Calendar.Component> = [.calendar, .era, .year, .month, .day]
        // Apps make their components with fewer or more fields than these.
        func current() -> DateComponents? {
            selection.wrappedValue.first { calendar.date(from: $0).map { calendar.isDate($0, inSameDayAs: date) } == true }
        }
        let chosen = current()
        return Text(verbatim: "\(number)")
            .foregroundStyle(chosen == nil ? Color.primary : Color.white)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(chosen == nil ? Color.clear : Color.accentColor, in: Capsule())
            .onTapGesture {
                if let chosen = current() {
                    selection.wrappedValue.remove(chosen)
                } else {
                    selection.wrappedValue.insert(calendar.dateComponents(wanted, from: date))
                }
            }
            .disabled(bounds.map { !isIn($0, date) } ?? false)
            .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
            .accessibilityAddTraits(chosen == nil ? .isButton : [.isButton, .isSelected])
    }

    private func isIn(_ bounds: ClosedRange<Date>, _ date: Date) -> Bool {
        calendar.startOfDay(for: bounds.lowerBound) <= date && date <= bounds.upperBound
    }
}

// MARK: - RenameButton & RenameAction

@MainActor
public struct RenameAction: Sendable {
    private let handler: @MainActor @Sendable () -> Void

    nonisolated public init(_ handler: @escaping @MainActor @Sendable () -> Void) {
        self.handler = handler
    }

    public func callAsFunction() {
        handler()
    }
}

private struct RenameActionEnvironmentKey: EnvironmentKey {
    static let defaultValue: RenameAction? = nil
}

public extension EnvironmentValues {
    var rename: RenameAction? {
        get { self[RenameActionEnvironmentKey.self] }
        set { self[RenameActionEnvironmentKey.self] = newValue }
    }
}

public extension View {
    func renameAction(_ action: @escaping @MainActor @Sendable () -> Void) -> EnvironmentModifierView<Self> {
        environment(\.rename, RenameAction(action))
    }

    func renameAction(_ isFocused: FocusState<Bool>.Binding) -> EnvironmentModifierView<Self> {
        environment(\.rename, RenameAction {
            isFocused.wrappedValue = true
        })
    }
}

public struct RenameButton: View {
    @Environment(\.rename) private var rename

    public init() {}

    public var body: some View {
        Button("Rename", systemImage: "pencil") {
            rename?()
        }
        .disabled(rename == nil)
    }
}
