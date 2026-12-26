// SwiftUI-compatible .tag(...), .tabItem { ... }, interactive TabView(selection:),
// and @ViewBuilder Picker with automatic option/tag extraction.

// MARK: - Label & Option Extraction Protocols

@MainActor
struct _ExtractedLabel {
    var title: String
    var systemImage: String?
}

@MainActor
protocol _LabelDescriptorProvider {
    nonisolated func _extractLabel() -> _ExtractedLabel
}

extension Text: _LabelDescriptorProvider {
    nonisolated func _extractLabel() -> _ExtractedLabel {
        _ExtractedLabel(title: content, systemImage: nil)
    }
}

extension Label: _LabelDescriptorProvider {
    nonisolated func _extractLabel() -> _ExtractedLabel {
        _ExtractedLabel(title: title, systemImage: systemImage.isEmpty ? nil : systemImage)
    }
}

extension Button: _LabelDescriptorProvider {
    nonisolated func _extractLabel() -> _ExtractedLabel {
        _ExtractedLabel(title: title ?? "", systemImage: systemImage)
    }
}

extension TupleView: _LabelDescriptorProvider {
    nonisolated func _extractLabel() -> _ExtractedLabel {
        var title = ""
        var systemImage: String?
        for child in repeat each value {
            if let provider = child as? any _LabelDescriptorProvider {
                let extracted = provider._extractLabel()
                if title.isEmpty && !extracted.title.isEmpty {
                    title = extracted.title
                }
                if systemImage == nil, let icon = extracted.systemImage {
                    systemImage = icon
                }
            }
        }
        return _ExtractedLabel(title: title, systemImage: systemImage)
    }
}

extension ModifierView: _LabelDescriptorProvider {
    nonisolated func _extractLabel() -> _ExtractedLabel {
        if let provider = content as? any _LabelDescriptorProvider {
            return provider._extractLabel()
        }
        return _ExtractedLabel(title: "", systemImage: nil)
    }
}

extension EnvironmentModifierView: _LabelDescriptorProvider {
    nonisolated func _extractLabel() -> _ExtractedLabel {
        if let provider = content as? any _LabelDescriptorProvider {
            return provider._extractLabel()
        }
        return _ExtractedLabel(title: "", systemImage: nil)
    }
}

extension OptionalView: _LabelDescriptorProvider {
    func _extractLabel() -> _ExtractedLabel {
        if let content, let provider = content as? any _LabelDescriptorProvider {
            return provider._extractLabel()
        }
        return _ExtractedLabel(title: "", systemImage: nil)
    }
}

@MainActor
struct _SelectionEntry {
    var title: String
    var systemImage: String?
    var badgeText: String?
    var tag: AnyHashable?
    var hasTabItem: Bool
    var buildView: @MainActor () -> AnyView
    var traits = _TabTraits()
    var isSearchTab = false
    var section: _TabSectionPart?
    /// Among all tabs, also those that aren't shown.
    var position = 0
    /// What the entry does, if it is a button that can be used.
    var accessibilityActions: [AccessibilityActionEntry] = []
    /// What is in a `Section`, which is one entry here: its rows, one after another.
    var sectionEntries: (@MainActor () -> [_SelectionEntry])?

    /// The entry itself, or for a `Section` those in it, as a `Picker` offers them.
    @MainActor var options: [_SelectionEntry] {
        guard let sectionEntries else { return [self] }
        return sectionEntries().flatMap { $0.options }
    }
}

@MainActor
protocol _SectionEntryProvider {
    func _collectSectionEntries() -> [_SelectionEntry]
}

extension Section: _SectionEntryProvider {
    func _collectSectionEntries() -> [_SelectionEntry] { _extractEntries(from: content) }
}

@MainActor
protocol _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry]
}

@MainActor
func _extractEntries<V: View>(from view: V) -> [_SelectionEntry] {
    if let provider = view as? any _SelectionEntryProvider {
        return provider._collectSelectionEntries()
    }
    // A type of the app's that is made of tabs.
    if let tabs = view as? any TabContent { return _extractEntries(from: tabs.body) }
    let label: _ExtractedLabel = if let labelProvider = view as? any _LabelDescriptorProvider {
        labelProvider._extractLabel()
    } else {
        _ExtractedLabel(title: "", systemImage: nil)
    }
    var entry = _SelectionEntry(
        title: label.title,
        systemImage: label.systemImage,
        tag: nil,
        hasTabItem: false,
        buildView: { AnyView(view) }
    )
    if let action = (view as? any _AccessibilityActionProvider)?._accessibilityEntry { entry.accessibilityActions = [action] }
    if let section = view as? any _SectionEntryProvider {
        entry.sectionEntries = { section._collectSectionEntries() }
    }
    return [entry]
}

// MARK: - TaggedView (.tag) & TabItemView (.tabItem)

public struct TaggedView<Content: View, TagValue: Hashable>: _BuiltinView, _SelectionEntryProvider, _LabelDescriptorProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) public let tagValue: TagValue

    nonisolated func _extractLabel() -> _ExtractedLabel {
        if let provider = content as? any _LabelDescriptorProvider {
            return provider._extractLabel()
        }
        return _ExtractedLabel(title: String(describing: tagValue), systemImage: nil)
    }

    func _collectSelectionEntries() -> [_SelectionEntry] {
        var entries = _extractEntries(from: content)
        let boxed = AnyHashable(tagValue)
        for index in entries.indices {
            if entries[index].tag == nil {
                entries[index].tag = boxed
            }
            if entries[index].title.isEmpty {
                entries[index].title = String(describing: tagValue)
            }
        }
        return entries
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        // One of the rows that can be selected together: the host's list handles its clicks.
        if let index = environment.listOfTags?.index(of: AnyHashable(tagValue)) {
            var rowModifiers = modifiers
            rowModifiers.listRowIndex = index
            rowModifiers.listRowIsSelected = environment.listSelection?.isSelected(AnyHashable(tagValue)) ?? false
            var rowEnvironment = environment
            rowEnvironment.listOfTags = nil
            rowEnvironment.listOfRows = nil
            rowEnvironment.listSelection = nil
            let childID = node.identity.appending(.slot(0))
            let childNode: ViewNode
            if let menu = environment.rowMenu?(AnyHashable(tagValue)) {
                rowEnvironment.rowMenu = nil
                childNode = reconciler.reconcile(
                    view: menu.around(content), existing: node.childrenByIdentity[childID], identity: childID,
                    environment: rowEnvironment, modifiers: rowModifiers, parent: node
                )
            } else {
                childNode = reconciler.reconcile(
                    view: content, existing: node.childrenByIdentity[childID], identity: childID,
                    environment: rowEnvironment, modifiers: rowModifiers, parent: node
                )
            }
            reconciler.replaceChildren(of: node, with: [childNode])
            return
        }
        if let menu = environment.rowMenu?(AnyHashable(tagValue)) {
            var rowEnvironment = environment
            rowEnvironment.rowMenu = nil
            menu.around(self)._reconcile(into: node, reconciler: reconciler, environment: rowEnvironment, modifiers: modifiers)
            return
        }
        // A tagged row of a List(selection:) selects its tag when clicked and shows whether it is
        // selected, as in SwiftUI: it becomes a selectable row (the same widget as a
        // NavigationLink(value:) row), so hosts draw and handle both alike.
        if let list = environment.listSelection {
            var props = WidgetProperties()
            modifiers.applying(to: &props, environment: environment)
            nonisolated(unsafe) let value = AnyHashable(tagValue) // only used on the main actor
            props.isSelected = list.isSelected(value)
            let action: (@MainActor () -> Void)? = (props.isDisabled ?? false) ? nil : { @MainActor in _ = list.select(value) }
            _ = reconciler.upsertWidget(
                on: node,
                descriptor: WidgetDescriptor(kind: .navigationLink, properties: props),
                action: action
            )
            var rowEnvironment = environment
            rowEnvironment.listSelection = nil
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: content,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: rowEnvironment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
            return
        }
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

public struct TabItemView<Content: View, LabelContent: View>: _BuiltinView, _SelectionEntryProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let content: Content
    public let labelContent: LabelContent

    func _collectSelectionEntries() -> [_SelectionEntry] {
        let extractedLabel: _ExtractedLabel = if let provider = labelContent as? any _LabelDescriptorProvider {
            provider._extractLabel()
        } else {
            _ExtractedLabel(title: "", systemImage: nil)
        }

        // Preserve any inner `.tag(...)` applied before `.tabItem { ... }`.
        var innerTag: AnyHashable?
        if let provider = content as? any _SelectionEntryProvider {
            innerTag = provider._collectSelectionEntries().first?.tag
        }

        let capturedContent = content
        return [
            _SelectionEntry(
                title: extractedLabel.title,
                systemImage: extractedLabel.systemImage,
                tag: innerTag,
                hasTabItem: true,
                buildView: { AnyView(capturedContent) }
            )
        ]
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
    }
}

public extension View {
    func tag<V: Hashable>(_ tag: V) -> TaggedView<Self, V> {
        TaggedView(content: self, tagValue: tag)
    }

    func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> TabItemView<Self, V> {
        TabItemView(content: self, labelContent: label())
    }
}

// MARK: - Structural Provider Conformances

extension EmptyView: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] { [] }
}

extension TupleView: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] {
        var result: [_SelectionEntry] = []
        for child in repeat each value {
            result.append(contentsOf: _extractEntries(from: child))
        }
        return result
    }
}

extension Group: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] {
        _extractEntries(from: content)
    }
}

extension OptionalView: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] {
        guard let content else { return [] }
        return _extractEntries(from: content)
    }
}

extension ConditionalView: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] {
        switch self {
        case .first(let content):
            return _extractEntries(from: content)
        case .second(let content):
            return _extractEntries(from: content)
        }
    }
}

extension ModifierView: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] {
        let modTransform = transform
        var probe = ModifierContext()
        modTransform(&probe)
        let probedBadge = probe.badgeText
        return _extractEntries(from: content).map { entry in
            var updated = entry
            if let probedBadge {
                updated.badgeText = probedBadge
            }
            if probe.isDisabled == true { updated.accessibilityActions = [] }
            let innerBuild = entry.buildView
            updated.buildView = {
                AnyView(ModifierView<AnyView>(content: innerBuild(), transform: modTransform))
            }
            return updated
        }
    }
}

extension EnvironmentModifierView: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] {
        let envTransform = transform
        var probe = EnvironmentValues()
        envTransform(&probe)
        let isEnabled = probe.isEnabled
        return _extractEntries(from: content).map { entry in
            var updated = entry
            if !isEnabled { updated.accessibilityActions = [] }
            let innerBuild = entry.buildView
            updated.buildView = {
                AnyView(EnvironmentModifierView<AnyView>(content: innerBuild(), transform: envTransform))
            }
            return updated
        }
    }
}

extension ForEach: _SelectionEntryProvider {
    func _collectSelectionEntries() -> [_SelectionEntry] {
        var result: [_SelectionEntry] = []
        result.reserveCapacity(data.count)
        for element in data {
            let itemView = content(element)
            var entries = _extractEntries(from: itemView)
            let implicitTag = AnyHashable(idProvider(element))
            for index in entries.indices {
                if entries[index].tag == nil {
                    entries[index].tag = implicitTag
                }
            }
            result.append(contentsOf: entries)
        }
        return result
    }
}

// MARK: - Interactive TabView

/// A `ViewBuilder` in which a `Tab`'s value has the type of the selection, so that it can be written
/// `.home`. Views with a `.tag` are taken too.
@resultBuilder
public enum TabContentBuilder<TabValue: Hashable> {
    public static func buildExpression<Content: View, LabelView: View>(
        _ tab: Tab<TabValue, Content, LabelView>
    ) -> Tab<TabValue, Content, LabelView> { tab }

    /// A section or a type of the app's own, whose tabs have values of this type too.
    public static func buildExpression<Content: TabContent>(_ content: Content) -> Content where Content.TabValue == TabValue { content }

    @_disfavoredOverload
    public static func buildExpression<Content: View>(_ content: Content) -> Content { content }

    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<Content: View>(_ content: Content) -> Content { content }

    public static func buildBlock<each Content: View>(_ content: repeat each Content) -> TupleView<repeat each Content> {
        TupleView(repeat each content)
    }

    public static func buildOptional<Content: View>(_ content: Content?) -> OptionalView<Content> { OptionalView(content) }

    public static func buildEither<TrueContent: View, FalseContent: View>(
        first content: TrueContent
    ) -> ConditionalView<TrueContent, FalseContent> { .first(content) }

    public static func buildEither<TrueContent: View, FalseContent: View>(
        second content: FalseContent
    ) -> ConditionalView<TrueContent, FalseContent> { .second(content) }

    public static func buildLimitedAvailability<Content: View>(_ content: Content) -> Content { content }

    public static func buildFinalResult<Content: View>(_ content: Content) -> _TabGroup<TabValue, Content> { _TabGroup(content) }
}

public struct TabView<SelectionValue: Hashable, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let selection: Binding<SelectionValue>?
    nonisolated(unsafe) public let content: Content

    nonisolated public init(
        selection: Binding<SelectionValue>?,
        @TabContentBuilder<SelectionValue> content: () -> Content
    ) {
        self.selection = selection
        self.content = content()
    }

    nonisolated public init(@ViewBuilder content: () -> Content) where SelectionValue == Int {
        self.selection = nil
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var entries = _extractEntries(from: content)
        for index in entries.indices { entries[index].position = index }
        let isPages = (modifiers.tabViewStyleName.flatMap { $0 == "automatic" ? nil : $0 } ?? environment.defaultTabViewStyle) == "page"
        let usesTabbedSelection = selection != nil || isPages || entries.contains(where: \.hasTabItem)

        guard usesTabbedSelection, !entries.isEmpty else {
            node.presentedChildren = nil
            var props = WidgetProperties()
            modifiers.applying(to: &props, environment: environment)
            if props.tabViewStyleName == nil || props.tabViewStyleName == "automatic" {
                if let envDefault = environment.defaultTabViewStyle, envDefault != "automatic" {
                    props.tabViewStyleName = envDefault
                }
            }
            _ = reconciler.upsertWidget(
                on: node,
                descriptor: WidgetDescriptor(kind: .tabView, properties: props)
            )
            let childIdentity = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: content,
                existing: node.childrenByIdentity[childIdentity],
                identity: childIdentity,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
            return
        }

        var props = WidgetProperties()
        modifiers.applying(to: &props, environment: environment)
        if props.tabViewStyleName == nil || props.tabViewStyleName == "automatic" {
            if let envDefault = environment.defaultTabViewStyle, envDefault != "automatic" {
                props.tabViewStyleName = envDefault
            }
        }
        // Only where there surely is no sidebar do tabs that belong in one go away.
        if !isPages, props.tabViewStyleName != "tabBarOnly" {
            switch environment.tabDetails.defaultPlacement {
            case .tabBar: props.tabViewStyleName = "tabBarOnly"
            case .sidebar: props.prefersTabSidebar = true
            default: break
            }
        }
        props.tabBarMinimizes = isPages ? nil : environment.tabDetails.minimizes
        let isTabBar = props.tabViewStyleName == "tabBarOnly" || environment.horizontalSizeClass == .compact
        let customization = environment.tabViewCustomization?.wrappedValue
        let all = isPages || isTabBar ? entries : _TabEditing.ordered(entries, customization)
        let shown = all.filter { $0.traits.isVisible(in: isTabBar ? .tabBar : .sidebar, customization: customization) }
        entries = shown.isEmpty ? all : shown
        if isPages {
            // A single page has no dot unless the app says so.
            if props.pageDots != "always", entries.count < 2 { props.pageDots = "never" }
            if props.pageDots != "never" { props.pageDots = environment.pageDotsHaveBackground ? "background" : "always" }
        }

        // Unmanaged tab index storage when `selection:` is nil
        let internalIndexBacking: StateBacking<Int>
        if let existing = node.stateBackings[0] as? StateBacking<Int> {
            internalIndexBacking = existing
        } else {
            let created = StateBacking<Int>(initialValue: 0)
            created.onDidSet = { [weak node] in
                node?.markDirty()
            }
            node.stateBackings[0] = created
            internalIndexBacking = created
        }

        let activeIndex: Int
        if let selection {
            let target = AnyHashable(selection.wrappedValue)
            activeIndex = entries.firstIndex(where: { $0.tag == target }) ?? 0
        } else {
            // Kept as the place among all tabs, so the same one stays when others are hidden or moved.
            activeIndex = entries.firstIndex { $0.position == internalIndexBacking.value } ?? 0
        }

        props.options = entries.enumerated().map { idx, entry in
            entry.title.isEmpty ? "Tab \(idx + 1)" : entry.title
        }
        props.tabIcons = entries.map { $0.systemImage ?? "" }
        let extractedBadges = entries.map { $0.badgeText ?? "" }
        if extractedBadges.contains(where: { !$0.isEmpty }) {
            props.tabBadges = extractedBadges
        }
        props.selectedIndex = activeIndex
        let parts = isPages || isTabBar ? [] : _sidebarParts(
            of: entries, all: all, environment.tabDetails, environment.tabViewCustomization, properties: &props
        )
        if !parts.isEmpty { props.tabParts = parts.map(\.name) }

        let selectionBinding = selection
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .tabView, properties: props),
            selectionChanged: { newIndex in
                guard newIndex >= 0 && newIndex < entries.count else { return }
                if let selectionBinding {
                    if let typedTag = entries[newIndex].tag?.base as? SelectionValue {
                        selectionBinding.wrappedValue = typedTag
                    }
                } else {
                    internalIndexBacking.set(entries[newIndex].position)
                }
            }
        )

        // Tabs are built when first shown and then stay mounted, so each keeps its state (its
        // navigation path, what was typed) while another one shows.
        let tabIDs = entries.map { entry in
            let key = entry.tag.map { "tab-\($0.hashValue)-\(entry.position)" } ?? "tab-\(entry.position)"
            return node.identity.appending(.explicit(AnyHashableSendable(key)))
        }
        let selectedEntry = entries[activeIndex]
        let activeID = tabIDs[activeIndex]
        if let shown = node.presentedChildren?.first, shown.identity != activeID {
            _NavigationPages.cover(shown)
            if let returning = node.childrenByIdentity[activeID] { _NavigationPages.uncover(returning) }
        }
        var pageEnvironment = environment
        let accessory = environment.tabAccessory
        pageEnvironment.tabAccessory = nil
        pageEnvironment.tabDetails = _TabDetails()
        pageEnvironment.tabBarPlacement = isPages ? .pageIndicator : _tabBarPlacement(isTabBar: isTabBar)
        pageEnvironment.isTabViewSidebarAvailable = !isPages && !isTabBar
        let searching = node.stateBackings[110] as? StateBacking<_SearchTabVisits> ?? StateBacking(initialValue: _SearchTabVisits())
        node.stateBackings[110] = searching
        pageEnvironment.searchActivation = searching.value.show(
            tab: activeIndex, activates: selectedEntry.isSearchTab && environment.tabDetails.searchActivation == .searchTabSelection
        )
        let activeNode = reconciler.reconcile(
            view: reconciler.tracked(node) { () -> AnyView in
                let page = selectedEntry.buildView()
                return accessory.map { AnyView(_TabPage(page: page, accessory: $0)) } ?? page
            },
            existing: node.childrenByIdentity[activeID],
            identity: activeID,
            environment: pageEnvironment,
            modifiers: ModifierContext(),
            parent: node
        )
        var partEnvironment = environment
        partEnvironment.tabAccessory = nil
        partEnvironment.tabDetails = _TabDetails()
        partEnvironment.tabBarPlacement = .sidebar
        let partNodes = parts.map { part in
            let id = node.identity.appending(.explicit(AnyHashableSendable("part-\(part.name)")))
            return reconciler.reconcile(
                view: part.view, existing: node.childrenByIdentity[id], identity: id,
                environment: partEnvironment, modifiers: ModifierContext(), parent: node
            )
        }
        let others = node.children.filter { $0.identity != activeID && tabIDs.contains($0.identity) }
        node.presentedChildren = [activeNode] + partNodes
        reconciler.attachChildren(others + [activeNode] + partNodes, to: node)
    }
}

// MARK: - Interactive @ViewBuilder Picker

public struct Picker<SelectionValue: Hashable, Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    nonisolated(unsafe) private let explicitOptions: [(label: String, value: SelectionValue)]?
    nonisolated(unsafe) private let content: Content?
    private let selection: Binding<SelectionValue>
    /// The values of several things, which it sets all.
    private var several: [Binding<SelectionValue>]?

    nonisolated init(_ title: String, several: [Binding<SelectionValue>], content: Content) {
        self.title = title
        self.explicitOptions = nil
        self.content = content
        // Never read if there are none.
        self.selection = several.first ?? Binding(get: { fatalError("a picker of nothing") }, set: { _ in })
        self.several = several
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.explicitOptions = nil
        self.content = content()
        self.selection = selection
    }

    nonisolated public init<LabelView: View>(
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> LabelView
    ) {
        let labelView = label()
        if let provider = labelView as? any _LabelDescriptorProvider {
            self.title = provider._extractLabel().title
        } else {
            self.title = ""
        }
        self.explicitOptions = nil
        self.content = content()
        self.selection = selection
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        selection: Binding<SelectionValue>,
        options: [(label: String, value: SelectionValue)]
    ) where Content == EmptyView {
        self.title = title
        self.explicitOptions = options
        self.content = nil
        self.selection = selection
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let resolvedOptions: [(label: String, value: SelectionValue)]
        if let explicitOptions {
            resolvedOptions = explicitOptions
        } else if let content {
            let entries = _extractEntries(from: content).flatMap { $0.options }
            resolvedOptions = entries.compactMap { entry in
                if let typed = entry.tag?.base as? SelectionValue {
                    let label = entry.title.isEmpty ? String(describing: typed) : entry.title
                    return (label: label, value: typed)
                }
                if SelectionValue.self == String.self, let labelAsValue = entry.title as? SelectionValue {
                    return (label: entry.title, value: labelAsValue)
                }
                return nil
            }
        } else {
            resolvedOptions = []
        }

        var props = WidgetProperties()
        props.title = title
        props.options = resolvedOptions.map(\.label)
        let values = (several ?? [selection]).map(\.wrappedValue)
        if let first = values.first, values.allSatisfy({ $0 == first }) {
            props.selectedIndex = resolvedOptions.firstIndex(where: { $0.value == first })
        }
        modifiers.applying(to: &props, environment: environment)

        let bindings = several ?? [selection]
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .picker, properties: props),
            selectionChanged: { idx in
                if idx >= 0 && idx < resolvedOptions.count {
                    for binding in bindings { binding.wrappedValue = resolvedOptions[idx].value }
                }
            }
        )
    }
}

// MARK: - SwiftUI iOS 18 Tab, TabRole & TabSection

public struct TabRole: Equatable, Hashable, Sendable {
    public let rawValue: String
    nonisolated public init(_ rawValue: String) { self.rawValue = rawValue }

    nonisolated public static let search = TabRole("search")
}

/// SwiftUI iOS 18 declarative tab content (`Tab("Home", systemImage: "house") { ... }`,
/// `Tab("Home", systemImage: "house", value: AppTab.home) { ... }`, `Tab(role: .search) { ... }`).
/// Conforms to `_SelectionEntryProvider` so `TabView` renders it directly as a native tab
/// across Android Compose Material 3, WinUI 3, and GTK4/libadwaita.
public struct Tab<Value: Hashable, Content: View, LabelView: View>: _BuiltinView, _SelectionEntryProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let systemImage: String?
    public let role: TabRole?
    nonisolated(unsafe) public let value: Value?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) public let customLabel: LabelView?
    public let badgeText: String?
    nonisolated var traits = _TabTraits()

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        systemImage: String,
        value: Value,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where LabelView == DefaultTabLabel {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.value = value
        self.content = content()
        self.customLabel = nil
        self.badgeText = nil
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        systemImage: String,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where Value == Never, LabelView == DefaultTabLabel {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.value = nil
        self.content = content()
        self.customLabel = nil
        self.badgeText = nil
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        image: String,
        value: Value,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where LabelView == DefaultTabLabel {
        self.title = title
        self.systemImage = image
        self.role = role
        self.value = value
        self.content = content()
        self.customLabel = nil
        self.badgeText = nil
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        image: String,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where Value == Never, LabelView == DefaultTabLabel {
        self.title = title
        self.systemImage = image
        self.role = role
        self.value = nil
        self.content = content()
        self.customLabel = nil
        self.badgeText = nil
    }

    nonisolated public init(
        value: Value,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> LabelView
    ) {
        let builtLabel = label()
        let extracted: _ExtractedLabel = if let provider = builtLabel as? any _LabelDescriptorProvider {
            provider._extractLabel()
        } else {
            _ExtractedLabel(title: role == .search ? "Search" : "", systemImage: role == .search ? "magnifyingglass" : nil)
        }
        self.title = extracted.title
        self.systemImage = extracted.systemImage
        self.role = role
        self.value = value
        self.content = content()
        self.customLabel = builtLabel
        self.badgeText = nil
    }

    nonisolated public init(
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> LabelView
    ) where Value == Never {
        let builtLabel = label()
        let extracted: _ExtractedLabel = if let provider = builtLabel as? any _LabelDescriptorProvider {
            provider._extractLabel()
        } else {
            _ExtractedLabel(title: role == .search ? "Search" : "", systemImage: role == .search ? "magnifyingglass" : nil)
        }
        self.title = extracted.title
        self.systemImage = extracted.systemImage
        self.role = role
        self.value = nil
        self.content = content()
        self.customLabel = builtLabel
        self.badgeText = nil
    }

    nonisolated public init(
        value: Value,
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where LabelView == DefaultTabLabel {
        self.title = role == .search ? "Search" : role?.rawValue.capitalized ?? ""
        self.systemImage = role == .search ? "magnifyingglass" : nil
        self.role = role
        self.value = value
        self.content = content()
        self.customLabel = nil
        self.badgeText = nil
    }

    nonisolated public init(
        role: TabRole? = nil,
        @ViewBuilder content: () -> Content
    ) where Value == Never, LabelView == DefaultTabLabel {
        self.title = role == .search ? "Search" : role?.rawValue.capitalized ?? ""
        self.systemImage = role == .search ? "magnifyingglass" : nil
        self.role = role
        self.value = nil
        self.content = content()
        self.customLabel = nil
        self.badgeText = nil
    }

    nonisolated private init(
        title: String,
        systemImage: String?,
        role: TabRole?,
        value: Value?,
        content: Content,
        customLabel: LabelView?,
        badgeText: String?
    ) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.value = value
        self.content = content
        self.customLabel = customLabel
        self.badgeText = badgeText
    }

    @_disfavoredOverload
    nonisolated public func badge(_ label: String?) -> Tab<Value, Content, LabelView> {
        var tab = Tab(
            title: title,
            systemImage: systemImage,
            role: role,
            value: value,
            content: content,
            customLabel: customLabel,
            badgeText: label
        )
        tab.traits = traits
        return tab
    }

    nonisolated public func badge(_ count: Int) -> Tab<Value, Content, LabelView> {
        badge(count > 0 ? "\(count)" : nil)
    }

    nonisolated public func badge(_ label: Text?) -> Tab<Value, Content, LabelView> {
        badge(label?.content)
    }

    func _collectSelectionEntries() -> [_SelectionEntry] {
        let boxedTag: AnyHashable? = if let value { AnyHashable(value) } else { nil }
        let builtContent = content
        return [
            _SelectionEntry(
                title: title,
                systemImage: systemImage,
                badgeText: badgeText,
                tag: boxedTag,
                hasTabItem: true,
                buildView: { AnyView(builtContent) },
                traits: traits,
                isSearchTab: role == .search
            )
        ]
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
    }
}

public struct TabSection<Header: View, Content: View, Footer: View, SelectionValue: Hashable>: _BuiltinView, _SelectionEntryProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String?
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) var actions: AnyView?
    nonisolated var traits = _TabTraits()

    nonisolated private init(title: String?, content: Content) {
        self.title = title
        self.content = content
    }

    func _collectSelectionEntries() -> [_SelectionEntry] {
        let section = _TabSectionPart(title: title ?? "", actions: actions, customizationID: traits.customizationID, isFixed: traits.isFixedInSidebar)
        return _extractEntries(from: content).map { entry in
            var entry = entry
            entry.traits = traits.applied(to: entry.traits)
            entry.section = section
            return entry
        }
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
    }
}

extension TabSection where Content: TabContent, SelectionValue == Content.TabValue {
    nonisolated public init(
        @TabContentBuilder<SelectionValue> content: () -> Content, @ViewBuilder header: () -> Header
    ) where Footer == EmptyView {
        let header = header() as? any _LabelDescriptorProvider
        self.init(title: header?._extractLabel().title, content: content())
    }

    nonisolated public init(@TabContentBuilder<SelectionValue> content: () -> Content) where Header == EmptyView, Footer == EmptyView {
        self.init(title: nil, content: content())
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, @TabContentBuilder<SelectionValue> content: () -> Content)
    where Header == Text, Footer == EmptyView {
        self.init(title: String(title), content: content())
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, @TabContentBuilder<SelectionValue> content: () -> Content)
    where Header == Text, Footer == EmptyView {
        self.init(title: Text(titleKey).content, content: content())
    }

    @_disfavoredOverload
    nonisolated public init(_ titleResource: LocalizedStringResource, @TabContentBuilder<SelectionValue> content: () -> Content)
    where Header == Text, Footer == EmptyView {
        self.init(title: String(localized: titleResource), content: content())
    }
}

extension TabSection: TabContent where Content: TabContent, SelectionValue == Content.TabValue {
    public typealias TabValue = SelectionValue
}

/// The section tabs are in, the same object for all of them.
@MainActor
final class _TabSectionPart {
    let title: String
    let actions: AnyView?
    let customizationID: String?
    /// People can't change the order of its tabs.
    let isFixed: Bool

    init(title: String, actions: AnyView?, customizationID: String?, isFixed: Bool) {
        self.title = title
        self.actions = actions
        self.customizationID = customizationID
        self.isFixed = isFixed
    }
}
