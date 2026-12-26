// What toolbars, tab bars and search fields can be told besides what is in them.

import Foundation

// MARK: Search scopes

public struct SearchScopeActivation: Sendable {
    let needsText: Bool
    nonisolated public static let automatic = SearchScopeActivation(needsText: false)
    nonisolated public static let onTextEntry = SearchScopeActivation(needsText: true)
    nonisolated public static let onSearchPresentation = SearchScopeActivation(needsText: false)
}

struct _SearchScopes {
    let picker: AnyView
    let activation: SearchScopeActivation
}

private struct _SearchScopesKey: EnvironmentKey { static var defaultValue: _SearchScopes? { nil } }
private struct _TabAccessoryKey: EnvironmentKey { static var defaultValue: AnyView? { nil } }
private struct _TabBarPlacementKey: EnvironmentKey { static var defaultValue: TabBarPlacement? { nil } }
private struct _TabSidebarKey: EnvironmentKey { static var defaultValue: Bool { false } }
private struct _TabDetailsKey: EnvironmentKey { static var defaultValue: _TabDetails { _TabDetails() } }
private struct _SearchSelectionKey: EnvironmentKey { static var defaultValue: Binding<TextSelection?>? { nil } }
private struct _SearchBehaviorKey: EnvironmentKey { static var defaultValue: SearchToolbarBehavior { .automatic } }
private struct _SearchActivationKey: EnvironmentKey { static var defaultValue: Int? { nil } }
private struct _TitleAlignmentKey: EnvironmentKey { static var defaultValue: ToolbarTitleAlignment { .automatic } }
private struct _LinkIndicatorKey: EnvironmentKey { static var defaultValue: Visibility { .automatic } }

extension EnvironmentValues {
    var searchScopes: _SearchScopes? {
        get { self[_SearchScopesKey.self] }
        set { self[_SearchScopesKey.self] = newValue }
    }

    var tabAccessory: AnyView? {
        get { self[_TabAccessoryKey.self] }
        set { self[_TabAccessoryKey.self] = newValue }
    }

    /// In the accessory of a tab view: hosts always show it in full.
    public var tabViewBottomAccessoryPlacement: TabViewBottomAccessoryPlacement? { tabAccessory == nil ? nil : .expanded }

    public var toolbarTitleAlignment: ToolbarTitleAlignment {
        get { self[_TitleAlignmentKey.self] }
        set { self[_TitleAlignmentKey.self] = newValue }
    }

    public var navigationLinkIndicatorVisibility: Visibility {
        get { self[_LinkIndicatorKey.self] }
        set { self[_LinkIndicatorKey.self] = newValue }
    }

    public var searchSuggestionsPlacement: SearchSuggestionsPlacement { .content }
    public var isTabBarShowingSections: Bool { false }

    /// Where the tab view around this view shows its tabs, or nil outside of one.
    public internal(set) var tabBarPlacement: TabBarPlacement? {
        get { self[_TabBarPlacementKey.self] }
        set { self[_TabBarPlacementKey.self] = newValue }
    }

    public internal(set) var isTabViewSidebarAvailable: Bool {
        get { self[_TabSidebarKey.self] }
        set { self[_TabSidebarKey.self] = newValue }
    }

    var tabDetails: _TabDetails {
        get { self[_TabDetailsKey.self] }
        set { self[_TabDetailsKey.self] = newValue }
    }

    var searchSelection: Binding<TextSelection?>? {
        get { self[_SearchSelectionKey.self] }
        set { self[_SearchSelectionKey.self] = newValue }
    }

    var searchToolbarBehavior: SearchToolbarBehavior {
        get { self[_SearchBehaviorKey.self] }
        set { self[_SearchBehaviorKey.self] = newValue }
    }

    /// In a search tab: another number each time it is chosen, if its field should be used then.
    var searchActivation: Int? {
        get { self[_SearchActivationKey.self] }
        set { self[_SearchActivationKey.self] = newValue }
    }
}

public enum TabViewBottomAccessoryPlacement: Hashable, Sendable { case inline, expanded }

extension View {
    /// Parts of what is searched, to choose from under the field of a `.searchable` inside while it is in use.
    public func searchScopes<V: Hashable, S: View>(_ scope: Binding<V>, @ViewBuilder scopes: () -> S) -> some View {
        searchScopes(scope, activation: .automatic, scopes)
    }

    public func searchScopes<V: Hashable, S: View>(
        _ scope: Binding<V>, activation: SearchScopeActivation, @ViewBuilder _ scopes: () -> S
    ) -> some View {
        let picker = AnyView(Picker("", selection: scope, content: scopes).pickerStyle(.segmented).labelsHidden())
        return transformEnvironment(\.searchScopes) { $0 = _SearchScopes(picker: picker, activation: activation) }
    }

    /// What is selected in the field of a `.searchable` inside.
    public func searchSelection(_ selection: Binding<TextSelection?>) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return environment(\.searchSelection, selection)
    }

    /// Whether the field of a `.searchable` inside is a button until it is used.
    public func searchToolbarBehavior(_ behavior: SearchToolbarBehavior) -> some View {
        #if os(Windows)
        if behavior == .minimize { _hasNoEffectYet() }
        #endif
        return environment(\.searchToolbarBehavior, behavior)
    }
}

public struct SearchSuggestionsPlacement: Equatable, Sendable {
    private let name: String
    nonisolated public static let automatic = SearchSuggestionsPlacement(name: "automatic")
    nonisolated public static let menu = SearchSuggestionsPlacement(name: "menu")
    nonisolated public static let content = SearchSuggestionsPlacement(name: "content")

    public struct Set: OptionSet, Sendable {
        public var rawValue: Int
        nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
        nonisolated public static let menu = Set(rawValue: 1)
        nonisolated public static let content = Set(rawValue: 2)
    }
}

// MARK: Tab views

/// The page of a tab, above what the tab view shows on all of them.
struct _TabPage: View {
    let page: AnyView
    let accessory: AnyView

    var body: some View {
        VStack(spacing: 0) {
            page.frame(maxWidth: .infinity, maxHeight: .infinity)
            accessory.frame(maxWidth: .infinity).padding(.horizontal, 12).padding(.vertical, 6)
        }
    }
}

extension View {
    /// A view between the pages of the tab view inside and its tab bar.
    public func tabViewBottomAccessory<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        tabViewBottomAccessory(isEnabled: true, content: content)
    }

    public func tabViewBottomAccessory<Content: View>(isEnabled: Bool, @ViewBuilder content: () -> Content) -> some View {
        let accessory = isEnabled ? AnyView(content()) : nil
        return transformEnvironment(\.tabAccessory) { $0 = accessory }
    }

    /// Above the tabs, where they are in a sidebar.
    public func tabViewSidebarHeader<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        _sidebarPart("header", AnyView(content()))
    }

    /// Below the tabs, where they are in a sidebar.
    public func tabViewSidebarFooter<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        _sidebarPart("footer", AnyView(content()))
    }

    /// At the lower end of a sidebar of tabs.
    public func tabViewSidebarBottomBar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        _sidebarPart("bottomBar", AnyView(content()))
    }

    /// Items at the top of a sidebar of tabs, above its header.
    public func contentToolbar<Content: View>(for placement: ContentToolbarPlacement, @ViewBuilder content: () -> Content) -> some View {
        _sidebarPart("toolbar", AnyView(HStack(spacing: 8) { content() }))
    }

    /// Whether choosing a tab with the role `.search` moves the focus to the search field in it.
    public func tabViewSearchActivation(_ activation: TabSearchActivation) -> some View {
        transformEnvironment(\.tabDetails) { $0.searchActivation = activation }
    }

    /// Only the tab bar of a phone goes away, as on an iPhone.
    public func tabBarMinimizeBehavior(_ behavior: TabBarMinimizeBehavior) -> some View {
        transformEnvironment(\.tabDetails) { $0.minimizes = behavior.edge }
    }

    /// Whether a tab view that can have a sidebar starts with it. People can't change it, so it also stays so.
    public func defaultAdaptableTabBarPlacement(_ defaultPlacement: AdaptableTabBarPlacement = .automatic) -> some View {
        transformEnvironment(\.tabDetails) { $0.defaultPlacement = defaultPlacement }
    }

    public func defaultTabBarPlacement(_ defaultPlacement: AdaptableTabBarPlacement) -> some View {
        defaultAdaptableTabBarPlacement(defaultPlacement)
    }

    private func _sidebarPart(_ name: String, _ part: AnyView) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.tabDetails) { $0.parts[name] = part }
    }
}

/// What the modifiers around a tab view say about it.
struct _TabDetails {
    var parts: [String: AnyView] = [:]
    var defaultPlacement = AdaptableTabBarPlacement.automatic
    var minimizes: String?
    var searchActivation = TabSearchActivation.automatic
}

/// What a sidebar shows besides its tabs, and in `properties` the titles above them.
@MainActor
func _sidebarParts(
    of entries: [_SelectionEntry], all: [_SelectionEntry], _ details: _TabDetails, _ customization: Binding<TabViewCustomization>?,
    properties: inout WidgetProperties
) -> [(name: String, view: AnyView)] {
    #if os(Windows)
    return []
    #else
    var own = details.parts
    if let customization {
        let groups = _TabEditing.groups(of: all, customization.wrappedValue)
        if !groups.isEmpty {
            let edit = _TabEditingButton(groups: groups, shownCount: entries.count, customization: customization)
            own["bottomBar"] = own["bottomBar"].map { bar in AnyView(VStack(alignment: .leading, spacing: 4) { bar; edit }) } ?? AnyView(edit)
        }
    }
    var parts = ["toolbar", "header", "footer", "bottomBar"].compactMap { name in own[name].map { (name: name, view: $0) } }
    var titles: [String] = [], last: _TabSectionPart?
    for (index, entry) in entries.enumerated() {
        guard entry.section !== last else { titles.append(""); continue }
        last = entry.section
        titles.append(entry.section.map { $0.title.isEmpty ? " " : $0.title } ?? " ")
        if let actions = entry.section?.actions {
            parts.append((name: "actions:\(index)", view: AnyView(HStack(spacing: 4) { actions }.buttonStyle(.borderless))))
        }
    }
    if titles.contains(where: { !$0.isEmpty }) { properties.tabSections = titles }
    return parts
    #endif
}

/// Phones have their tabs below, and desktops above or beside the pages.
func _tabBarPlacement(isTabBar: Bool) -> TabBarPlacement {
    #if os(Android)
    return isTabBar ? .bottomBar : .sidebar
    #else
    return isTabBar ? .topBar : .sidebar
    #endif
}

/// How often the search tab of a tab view was chosen.
final class _SearchTabVisits {
    private var shown: Int?
    private var visits = 0

    func show(tab: Int, activates: Bool) -> Int? {
        if shown != tab { visits += 1 }
        shown = tab
        return activates ? visits : nil
    }
}

/// Whether a search field should have the focus because its tab was chosen.
final class _SearchActivation {
    private var last: Int?
    private var isWanted = false

    func wantsFocus(for activation: Int?) -> Bool {
        if activation != last {
            last = activation
            isWanted = activation != nil
        }
        return isWanted
    }

    /// Whether this changes anything.
    func end() -> Bool {
        defer { isWanted = false }
        return isWanted
    }
}

/// The title and symbol of a `Tab` made from them.
public struct DefaultTabLabel: View {
    nonisolated init() {}
    public var body: some View { EmptyView() }
}

/// What a tab view is made of: tabs, and types that group them.
@MainActor @preconcurrency
public protocol TabContent<TabValue>: View {
    associatedtype TabValue: Hashable
}

/// A type of the app's own has the tabs that are in its body.
extension TabContent where Body: TabContent {
    public typealias TabValue = Body.TabValue
}

extension TabContent {
    /// Nothing can be dropped on the buttons of a tab bar yet.
    public func dropDestination<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping ([T]) -> Void) -> Self {
        _hasNoEffectYet()
        return self
    }
}

extension Tab: TabContent { public typealias TabValue = Value }
extension ForEach: TabContent where Content: TabContent { public typealias TabValue = Content.TabValue }
extension ModifierView: TabContent where Content: TabContent { public typealias TabValue = Content.TabValue }
extension EnvironmentModifierView: TabContent where Content: TabContent { public typealias TabValue = Content.TabValue }

/// Several tabs, as a `@TabContentBuilder` makes them.
public struct _TabGroup<TabValue: Hashable, Content: View>: TabContent, _SelectionEntryProvider {
    nonisolated(unsafe) private let content: Content
    nonisolated init(_ content: Content) { self.content = content }
    public var body: some View { content }
    func _collectSelectionEntries() -> [_SelectionEntry] { _extractEntries(from: content) }
}

public struct AnyTabContent<SelectionValue: Hashable>: TabContent, _SelectionEntryProvider {
    public typealias TabValue = SelectionValue
    private let content: AnyView
    private let entries: @MainActor () -> [_SelectionEntry]

    public init<C: TabContent>(_ content: C) where C.TabValue == SelectionValue {
        self.content = AnyView(content)
        entries = { _extractEntries(from: content) }
    }

    public var body: some View { content }
    func _collectSelectionEntries() -> [_SelectionEntry] { entries() }
}

public struct SearchToolbarBehavior: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = SearchToolbarBehavior(name: "automatic")
    nonisolated public static let minimize = SearchToolbarBehavior(name: "minimize")
}

public struct TabBarMinimizeBehavior: Hashable, Sendable {
    private let name: String
    var edge: String? { name.hasPrefix("onScroll") ? name : nil }
    nonisolated public static let automatic = TabBarMinimizeBehavior(name: "automatic")
    nonisolated public static let onScrollDown = TabBarMinimizeBehavior(name: "onScrollDown")
    nonisolated public static let onScrollUp = TabBarMinimizeBehavior(name: "onScrollUp")
    nonisolated public static let never = TabBarMinimizeBehavior(name: "never")
}

public struct TabBarPlacement: Hashable, Sendable {
    private let name: String
    nonisolated public static let topBar = TabBarPlacement(name: "topBar")
    nonisolated public static let sidebar = TabBarPlacement(name: "sidebar")
    nonisolated public static let bottomBar = TabBarPlacement(name: "bottomBar")
    nonisolated public static let ornament = TabBarPlacement(name: "ornament")
    nonisolated public static let pageIndicator = TabBarPlacement(name: "pageIndicator")
}

public struct TabPlacement: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = TabPlacement(name: "automatic")
    nonisolated public static let pinned = TabPlacement(name: "pinned")
    nonisolated public static let sidebarOnly = TabPlacement(name: "sidebarOnly")
}

public struct TabSearchActivation: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = TabSearchActivation(name: "automatic")
    nonisolated public static let searchTabSelection = TabSearchActivation(name: "searchTabSelection")
}

public struct TabSectionExpansion: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = TabSectionExpansion(name: "automatic")
    nonisolated public static let expanded = TabSectionExpansion(name: "expanded")
    nonisolated public static let collapsed = TabSectionExpansion(name: "collapsed")
}

public struct ContentToolbarPlacement: Hashable, Sendable {
    private let name: String
    nonisolated public static let tabViewSidebar = ContentToolbarPlacement(name: "tabViewSidebar")
}

// MARK: Toolbars

/// A group of items and what they are called where there is no room for them. Bars always show the items.
public struct LabeledToolbarItemGroupContent<Content: View, Label: View>: View {
    let content: Content
    public var body: some View { content }
}

extension ToolbarItemGroup {
    public init<C: View, L: View>(
        placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> C, @ViewBuilder label: () -> L
    ) where Content == LabeledToolbarItemGroupContent<C, L> {
        let items = content()
        self.init(placement: placement) { LabeledToolbarItemGroupContent<C, L>(content: items) }
    }
}

/// Items that are used less, in a menu at the end of the toolbar.
public struct ToolbarOverflowMenu<Content: View>: ToolbarContent {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        ToolbarItem(placement: .automatic) {
            Menu { content } label: { Image(systemName: "ellipsis").accessibilityLabel("More") }.menuIndicator(.hidden)
        }
    }
}

/// What can be done with what the title names: a menu that the title opens, with an arrow after it.
public struct ToolbarTitleMenu<Content: View>: ToolbarContent {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        ToolbarItem(placement: Self.placement) {
            Menu { content } label: { Image(systemName: "chevron.down").accessibilityLabel("Title menu") }.menuIndicator(.hidden)
        }
    }
}

extension ToolbarTitleMenu {
    #if os(Windows)
    private static var placement: ToolbarItemPlacement { .navigation } // beside the title there
    #else
    private static var placement: ToolbarItemPlacement { ._titleMenu }
    #endif
}

/// Hosts place these themselves: the button for the sidebar, the title and the search field.
public struct DefaultToolbarItem: ToolbarContent {
    public init(kind: ToolbarDefaultItemKind, placement: ToolbarItemPlacement = .automatic) {}
    public var body: some View { EmptyView() }
}

extension View {
    public func toolbarOverflowMenu<C: View>(@ViewBuilder content: () -> C) -> some View {
        toolbar { ToolbarOverflowMenu(content: content) }
    }

    public func toolbarTitleMenu<C: View>(@ViewBuilder content: () -> C) -> some View {
        toolbar { ToolbarTitleMenu(content: content) }
    }

    /// Leaves an item of a toolbar out.
    @ViewBuilder public func toolbarItemHidden(_ hidden: Bool = true) -> some View {
        if !hidden { self }
    }

    public func toolbarBackgroundVisibility(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarBackground(visibility)
    }

    /// The width of an inspector, on its content.
    public func inspectorColumnWidth(_ width: CGFloat) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return navigationSplitViewColumnWidth(width)
    }

    /// Inspectors have the ideal width, and can't be dragged to another.
    public func inspectorColumnWidth(min: CGFloat? = nil, ideal: CGFloat, max: CGFloat? = nil) -> some View {
        inspectorColumnWidth(ideal)
    }

    public func statusBar(hidden: Bool) -> some View { statusBarHidden(hidden) }

    /// Where the title of this page is in its bar.
    public func toolbarTitleAlignment(_ alignment: ToolbarTitleAlignment) -> some View {
        #if os(Windows)
        if alignment != .automatic { _hasNoEffectYet() }
        #endif
        return ModifierView(content: self) { $0.titleAlignment = alignment == .automatic ? nil : alignment.name }
            .environment(\.toolbarTitleAlignment, alignment)
    }

    /// Links in lists of other platforms have no arrow to hide.
    public func navigationLinkIndicatorVisibility(_ visibility: Visibility) -> some View {
        environment(\.navigationLinkIndicatorVisibility, visibility)
    }

    /// Only a Mac shows the icon of a file beside the title, and only Apple's title bars share it.
    public func navigationDocument(_ url: URL) -> some View { self }
    public func navigationDocument<D: Transferable>(_ document: D) -> some View { self }
    public func navigationDocument<D: Transferable, I1, I2>(_ document: D, preview: SharePreview<I1, I2>) -> some View { self }

    public func toolbarContainerBehavior(_ behavior: ToolbarContainerBehavior) -> some View { self }
    public func toolbarVerticalBehavior(_ behavior: ToolbarVerticalBehavior) -> some View { self }
    public func toolbarVerticalCompressionBehavior(_ behavior: ToolbarVerticalCompressionBehavior) -> some View { self }

    /// Only the navigation bar of a phone goes away, as on an iPhone. For its tab bar there is `tabBarMinimizeBehavior`.
    public func toolbarMinimizationBehavior(_ behavior: ToolbarMinimizationBehavior, for bars: ToolbarPlacement...) -> some View {
        let isForTitle = bars.isEmpty || bars.contains(.automatic) || bars.contains(.navigationBar)
        #if os(Android)
        if !isForTitle, behavior.edge != nil { _hasNoEffectYet() }
        #endif
        return ModifierView(content: self) { if isForTitle { $0.barMinimizes = behavior.edge } }
    }

    /// Bars come back when content is scrolled the other way, and content gets their room.
    public func toolbarMinimizationRestoration(_ restoration: ToolbarMinimizationRestoration, for bars: ToolbarPlacement...) -> some View { self }
    public func toolbarMinimizationSafeAreaAdjustment(
        _ adjustment: ToolbarMinimizationSafeAreaAdjustment, for bars: ToolbarPlacement...
    ) -> some View { self }
}

/// Toolbars that a person can change. Those of other platforms can't be changed: they show all items.
public protocol CustomizableToolbarContent: ToolbarContent {}

extension ToolbarItem: CustomizableToolbarContent {}
extension ToolbarItemGroup: CustomizableToolbarContent {}
extension ToolbarSpacer: CustomizableToolbarContent {}
extension ToolbarOverflowMenu: CustomizableToolbarContent {}
extension ToolbarTitleMenu: CustomizableToolbarContent {}
extension TupleView: CustomizableToolbarContent {}
extension OptionalView: CustomizableToolbarContent {}
extension ConditionalView: CustomizableToolbarContent {}
extension EmptyView: CustomizableToolbarContent {}
extension Group: CustomizableToolbarContent {}

extension CustomizableToolbarContent {
    public func customizationBehavior(_ behavior: ToolbarCustomizationBehavior) -> Self { self }

    /// An item that is hidden until a person adds it isn't shown, unless it should always be available.
    public func defaultCustomization(
        _ defaultVisibility: Visibility = .automatic, options: ToolbarCustomizationOptions = []
    ) -> some CustomizableToolbarContent {
        OptionalView(defaultVisibility != .hidden || options.contains(.alwaysAvailable) ? self : nil)
    }

    public func defaultCustomization() -> some CustomizableToolbarContent { self }
}

extension ToolbarContent {
    /// Hosts drop no items from a bar that is too narrow, so there is no order to keep.
    public func visibilityPriority(_ priority: ToolbarItemVisibilityPriority) -> Self { self }
    public func axisBehavior(_ behavior: ToolbarItemAxisBehavior) -> Self { self }
}

public struct ToolbarCustomizationBehavior: Sendable {
    nonisolated public static let `default` = ToolbarCustomizationBehavior()
    nonisolated public static let reorderable = ToolbarCustomizationBehavior()
    nonisolated public static let disabled = ToolbarCustomizationBehavior()
}

public struct ToolbarCustomizationOptions: OptionSet, Sendable {
    public var rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    nonisolated public static let alwaysAvailable = ToolbarCustomizationOptions(rawValue: 1)
}

public struct ToolbarItemVisibilityPriority: Hashable, Sendable {
    private let value: Double
    private init(_ value: Double) { self.value = value }
    nonisolated public static let automatic = ToolbarItemVisibilityPriority(0)
    nonisolated public static let low = ToolbarItemVisibilityPriority(-1000)
    nonisolated public static let high = ToolbarItemVisibilityPriority(1000)
    public init(lowerThan other: ToolbarItemVisibilityPriority) { value = other.value - 1 }
    public init(higherThan other: ToolbarItemVisibilityPriority) { value = other.value + 1 }
}

public struct ToolbarContainerBehavior: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ToolbarContainerBehavior(name: "automatic")
    nonisolated public static let local = ToolbarContainerBehavior(name: "local")
}

public struct ToolbarItemAxisBehavior: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ToolbarItemAxisBehavior(name: "automatic")
    nonisolated public static let horizontalOnly = ToolbarItemAxisBehavior(name: "horizontalOnly")
    nonisolated public static let verticalPreferred = ToolbarItemAxisBehavior(name: "verticalPreferred")
}

public struct ToolbarMinimizationBehavior: Hashable, Sendable {
    private let name: String
    var edge: String? { name.hasPrefix("onScroll") ? name : nil }
    nonisolated public static let automatic = ToolbarMinimizationBehavior(name: "automatic")
    nonisolated public static let onScrollDown = ToolbarMinimizationBehavior(name: "onScrollDown")
    nonisolated public static let onScrollUp = ToolbarMinimizationBehavior(name: "onScrollUp")
    nonisolated public static let never = ToolbarMinimizationBehavior(name: "never")
}

public struct ToolbarMinimizationRestoration: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ToolbarMinimizationRestoration(name: "automatic")
    nonisolated public static let atScrollEdge = ToolbarMinimizationRestoration(name: "atScrollEdge")
}

public struct ToolbarMinimizationSafeAreaAdjustment: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ToolbarMinimizationSafeAreaAdjustment(name: "automatic")
    nonisolated public static let enabled = ToolbarMinimizationSafeAreaAdjustment(name: "enabled")
    nonisolated public static let disabled = ToolbarMinimizationSafeAreaAdjustment(name: "disabled")
}

public struct ToolbarTitleAlignment: Hashable, Sendable {
    let name: String
    nonisolated public static let automatic = ToolbarTitleAlignment(name: "automatic")
    nonisolated public static let leading = ToolbarTitleAlignment(name: "leading")
    nonisolated public static let center = ToolbarTitleAlignment(name: "center")
}

public struct ToolbarVerticalBehavior: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ToolbarVerticalBehavior(name: "automatic")
    nonisolated public static let disabled = ToolbarVerticalBehavior(name: "disabled")
}

public struct ToolbarVerticalCompressionBehavior: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ToolbarVerticalCompressionBehavior(name: "automatic")
    nonisolated public static let prefersToolbarItems = ToolbarVerticalCompressionBehavior(name: "prefersToolbarItems")
    nonisolated public static let prefersTabBar = ToolbarVerticalCompressionBehavior(name: "prefersTabBar")
}

// MARK: Navigation transitions

/// How a page comes. Hosts use the platform's own way.
public protocol NavigationTransition: Sendable {}

public struct AutomaticNavigationTransition: NavigationTransition { nonisolated public init() {} }
public struct CrossFadeNavigationTransition: NavigationTransition { nonisolated public init() {} }

public struct ZoomNavigationTransition: NavigationTransition {
    nonisolated init() {}
}

public struct AnyNavigationTransition: NavigationTransition {
    nonisolated public init(_ transition: some NavigationTransition) {}
}

extension NavigationTransition where Self == AutomaticNavigationTransition {
    nonisolated public static var automatic: Self { Self() }
}

extension NavigationTransition where Self == CrossFadeNavigationTransition {
    nonisolated public static var crossFade: Self { Self() }
}

extension NavigationTransition where Self == ZoomNavigationTransition {
    nonisolated public static func zoom(sourceID: some Hashable, in namespace: Namespace.ID) -> Self { Self() }
}
