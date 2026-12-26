import Foundation

/// Where a tab of a `.sidebarAdaptable` tab view shows.
public struct AdaptableTabBarPlacement: Hashable, Sendable {
    private let name: String
    public static let automatic = AdaptableTabBarPlacement(name: "automatic")
    public static let tabBar = AdaptableTabBarPlacement(name: "tabBar")
    public static let sidebar = AdaptableTabBarPlacement(name: "sidebar")
}

/// What people may change about a tab. TepUI's sidebars have no way to edit tabs yet, so there is
/// nothing to restrict.
public struct TabCustomizationBehavior: Equatable, Sendable {
    private let name: String
    public static let automatic = TabCustomizationBehavior(name: "automatic")
    public static let reorderable = TabCustomizationBehavior(name: "reorderable")
    public static let disabled = TabCustomizationBehavior(name: "disabled")
}

/// Which tabs the sidebar shows, and in which order those of a section are, by `.customizationID`. People change it with
/// the sidebar's Edit button. The app can change it too, and keep it in `@AppStorage`.
public struct TabViewCustomization: Equatable, Sendable, Codable {
    private var sidebar: [String: String] = [:]
    /// Nil if none was changed.
    private var orders: [String: [String]]?

    public init() {}

    public struct TabCustomization: Sendable {
        public var sidebarVisibility: Visibility
        public let tabBarVisibility: Visibility
    }

    public struct SectionCustomization: Sendable {
        /// Nil if nobody has moved a tab of the section.
        public fileprivate(set) var tabOrder: [String]?
        public mutating func resetTabOrder() { tabOrder = nil }
    }

    public subscript(tab id: String) -> TabCustomization {
        get { TabCustomization(sidebarVisibility: self[sidebarVisibility: id], tabBarVisibility: .automatic) }
        set { self[sidebarVisibility: id] = newValue.sidebarVisibility }
    }

    public subscript(section id: String) -> SectionCustomization {
        get { SectionCustomization(tabOrder: orders?[id]) }
        set { setTabOrder(newValue.tabOrder, in: id) }
    }

    public subscript(sectionID id: String) -> [String]? { orders?[id] }

    var hasOrders: Bool { orders != nil }

    mutating func setTabOrder(_ order: [String]?, in sectionID: String) {
        var all = orders ?? [:]
        all[sectionID] = order
        orders = all.isEmpty ? nil : all
    }

    public subscript(sidebarVisibility id: String) -> Visibility {
        get {
            switch sidebar[id] {
            case "visible": .visible
            case "hidden": .hidden
            default: .automatic
            }
        }
        set {
            switch newValue {
            case .visible: sidebar[id] = "visible"
            case .hidden: sidebar[id] = "hidden"
            default: sidebar[id] = nil
            }
        }
    }

    public mutating func resetVisibility() { sidebar = [:] }
    public mutating func resetSectionOrder() { orders = nil }
    public mutating func resetSectionOrder(for sectionID: String) { setTabOrder(nil, in: sectionID) }

    init?(stored: String?) {
        guard let stored, let value = try? JSONDecoder().decode(Self.self, from: Data(stored.utf8)) else { return nil }
        self = value
    }

    var stored: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}

/// What the modifiers of a `Tab` or `TabSection` say about showing it.
struct _TabTraits: Sendable {
    var customizationID: String?
    /// People can't change it in a sidebar.
    var isFixedInSidebar = false
    var isHidden = false
    var placement = TabPlacement.automatic
    var defaults: [AdaptableTabBarPlacement: Visibility] = [:]

    mutating func setBehavior(_ behavior: TabCustomizationBehavior, for placements: [AdaptableTabBarPlacement]) {
        if placements.isEmpty || placements.contains(.sidebar) || placements.contains(.automatic) { isFixedInSidebar = behavior == .disabled }
    }

    mutating func setDefault(_ visibility: Visibility, for placements: [AdaptableTabBarPlacement]) {
        for placement in placements.isEmpty ? [.automatic] : placements { defaults[placement] = visibility }
    }

    func isVisible(in placement: AdaptableTabBarPlacement, customization: TabViewCustomization?) -> Bool {
        if isHidden { return false }
        if placement == .sidebar, let customizationID, let customization {
            switch customization[sidebarVisibility: customizationID] {
            case .visible: return true
            case .hidden: return false
            default: break
            }
        }
        if let own = defaults[placement] ?? defaults[.automatic] { return own != .hidden }
        return placement == .sidebar || self.placement != .sidebarOnly
    }

    /// Those of a tab, inside a section with these.
    func applied(to tab: _TabTraits) -> _TabTraits {
        var result = tab
        result.isHidden = isHidden || tab.isHidden
        if tab.placement == .automatic { result.placement = placement }
        result.defaults = defaults.merging(tab.defaults) { $1 }
        return result
    }
}

public extension Tab {
    /// A tab that is `.sidebarOnly` isn't in a tab bar. Tab bars show all others, so none needs to be pinned.
    nonisolated func tabPlacement(_ placement: TabPlacement) -> Self {
        with { $0.placement = placement }
    }

    nonisolated func customizationID(_ id: String) -> Self {
        with { $0.customizationID = id }
    }

    nonisolated func customizationBehavior(
        _ behavior: TabCustomizationBehavior, for placements: AdaptableTabBarPlacement...
    ) -> Self {
        with { $0.setBehavior(behavior, for: placements) }
    }

    nonisolated func defaultVisibility(_ visibility: Visibility, for placements: AdaptableTabBarPlacement...) -> Self {
        with { $0.setDefault(visibility, for: placements) }
    }

    nonisolated func hidden(_ hidden: Bool = true) -> Self {
        with { $0.isHidden = hidden }
    }

    nonisolated private func with(_ change: (inout _TabTraits) -> Void) -> Self {
        var copy = self
        change(&copy.traits)
        return copy
    }
}

public extension TabSection {
    /// Buttons beside the title of the section in a sidebar.
    nonisolated func sectionActions<Actions: View>(@ViewBuilder content: () -> Actions) -> Self {
        var copy = self
        copy.actions = AnyView(content())
        return copy
    }

    /// Tabs that are `.sidebarOnly` aren't in a tab bar. Tab bars show all others, so none needs to be pinned.
    nonisolated func tabPlacement(_ placement: TabPlacement) -> Self {
        with { $0.placement = placement }
    }

    nonisolated func customizationID(_ id: String) -> Self {
        with { $0.customizationID = id }
    }

    nonisolated func customizationBehavior(
        _ behavior: TabCustomizationBehavior, for placements: AdaptableTabBarPlacement...
    ) -> Self {
        with { $0.setBehavior(behavior, for: placements) }
    }

    nonisolated func defaultVisibility(_ visibility: Visibility, for placements: AdaptableTabBarPlacement...) -> Self {
        with { $0.setDefault(visibility, for: placements) }
    }

    nonisolated func hidden(_ hidden: Bool = true) -> Self {
        with { $0.isHidden = hidden }
    }

    nonisolated private func with(_ change: (inout _TabTraits) -> Void) -> Self {
        var copy = self
        change(&copy.traits)
        return copy
    }
}

private struct TabViewCustomizationKey: EnvironmentKey {
    static let defaultValue: Binding<TabViewCustomization>? = nil
}

extension EnvironmentValues {
    var tabViewCustomization: Binding<TabViewCustomization>? {
        get { self[TabViewCustomizationKey.self] }
        set { self[TabViewCustomizationKey.self] = newValue }
    }
}

public extension View {
    /// Shows and hides the sidebar's tabs as the customization says.
    func tabViewCustomization(_ customization: Binding<TabViewCustomization>?) -> some View {
        environment(\.tabViewCustomization, customization)
    }
}
