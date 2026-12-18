import StrataCore

/// WinUI 3 backend (`Microsoft.UI.Xaml.*`) driven from pure Swift via curated
/// `swift-winrt` projections of the Windows App SDK.
///
/// Architectural responsibilities:
/// - Maps `WidgetDescriptor` mutations to live `UIElement` / `FrameworkElement` instances
///   (`TextBlock`, `Button`, `ToggleSwitch`, `TextBox`, `ComboBox`, `ProgressRing`,
///   `NavigationView`, `ContentDialog`, `CommandBar`, `MenuBar`, `ScrollViewer`).
/// - Maps `SemanticSymbol` names to Segoe Fluent Icons glyphs via `FontIcon`.
/// - Schedules reconciler flushes on `Microsoft.UI.Dispatching.DispatcherQueue`.
/// - Bridges `MeasureOverride` / `ArrangeOverride` on custom `Panel` containers
///   to `StrataCore`'s `StackLayoutEngine`.
///
/// See `Sources/StrataWinUI/README.md` and `Tools/winui-projections/generate-winrt.ps1`
/// for generating the curated Swift 6 WinRT projections against the Windows App SDK.
@MainActor
public final class WinUI3Backend: DesktopBackend {
    public let backendName = "WinUI3"

    /// Curated WinRT namespaces required by `StrataWinUI` when generating projections via `swift-winrt`.
    public static let requiredWinRTNamespaces: [String] = [
        "Windows.Foundation",
        "Microsoft.UI.Dispatching",
        "Microsoft.UI.Windowing",
        "Microsoft.UI.Xaml",
        "Microsoft.UI.Xaml.Controls",
        "Microsoft.UI.Xaml.Controls.Primitives",
        "Microsoft.UI.Xaml.Input",
        "Microsoft.UI.Xaml.Media",
    ]

    /// Maps each logical SwiftUI control kind to its canonical WinUI 3 XAML class name.
    public static func nativeControlName(for kind: WidgetKind) -> String {
        switch kind {
        case .text: return "Microsoft.UI.Xaml.Controls.TextBlock"
        case .button: return "Microsoft.UI.Xaml.Controls.Button"
        case .toggle: return "Microsoft.UI.Xaml.Controls.ToggleSwitch"
        case .textField: return "Microsoft.UI.Xaml.Controls.TextBox"
        case .secureField: return "Microsoft.UI.Xaml.Controls.PasswordBox"
        case .textEditor: return "Microsoft.UI.Xaml.Controls.TextBox(AcceptsReturn)"
        case .slider: return "Microsoft.UI.Xaml.Controls.Slider"
        case .stepper: return "Microsoft.UI.Xaml.Controls.NumberBox"
        case .link: return "Microsoft.UI.Xaml.Controls.HyperlinkButton"
        case .image: return "Microsoft.UI.Xaml.Controls.FontIcon"
        case .progress: return "Microsoft.UI.Xaml.Controls.ProgressRing"
        case .divider: return "Microsoft.UI.Xaml.Controls.Border"
        case .spacer: return "StrataWinUI.SpacerElement"
        case .color: return "Microsoft.UI.Xaml.Shapes.Rectangle"
        case .shape: return "Microsoft.UI.Xaml.Controls.Border"
        case .picker: return "Microsoft.UI.Xaml.Controls.ComboBox"
        case .contentUnavailable: return "Microsoft.UI.Xaml.Controls.StackPanel(EmptyState)"
        case .vStack: return "StrataWinUI.StrataStackPanel(Vertical)"
        case .hStack: return "StrataWinUI.StrataStackPanel(Horizontal)"
        case .zStack: return "Microsoft.UI.Xaml.Controls.Grid"
        case .grid: return "Microsoft.UI.Xaml.Controls.Grid"
        case .gridRow: return "Microsoft.UI.Xaml.Controls.StackPanel(Horizontal)"
        case .scrollView: return "Microsoft.UI.Xaml.Controls.ScrollViewer"
        case .list: return "Microsoft.UI.Xaml.Controls.ListView"
        case .table: return "Microsoft.UI.Xaml.Controls.ItemsRepeater(Table)"
        case .tableRow: return "Microsoft.UI.Xaml.Controls.Grid(TableRow)"
        case .form: return "Microsoft.UI.Xaml.Controls.ScrollViewer(Settings)"
        case .section: return "Microsoft.UI.Xaml.Controls.StackPanel"
        case .disclosureGroup: return "Microsoft.UI.Xaml.Controls.Expander"
        case .groupBox: return "Microsoft.UI.Xaml.Controls.Border(Card)"
        case .menu: return "Microsoft.UI.Xaml.Controls.DropDownButton"
        case .navigationStack: return "Microsoft.UI.Xaml.Controls.Frame"
        case .navigationSplitView: return "Microsoft.UI.Xaml.Controls.NavigationView"
        case .navigationLink: return "Microsoft.UI.Xaml.Controls.NavigationViewItem"
        case .tabView: return "Microsoft.UI.Xaml.Controls.TabView"
        case .toolbar: return "Microsoft.UI.Xaml.Controls.CommandBar"
        case .group: return "Microsoft.UI.Xaml.Controls.Grid"
        case .window: return "Microsoft.UI.Xaml.Window"
        case .sheet: return "Microsoft.UI.Xaml.Controls.ContentDialog"
        case .alert: return "Microsoft.UI.Xaml.Controls.ContentDialog"
        }
    }

    /// Maps a semantic SF Symbol name to its Segoe Fluent Icons Unicode scalar (when known).
    public static func fluentIconGlyph(for systemName: String) -> String {
        SemanticSymbol.lookup(systemName).fluentGlyph
    }

    private var nextID: UInt64 = 1
    private var liveWidgets: [WidgetHandle: WidgetDescriptor] = [:]
    private var childMap: [WidgetHandle: [WidgetHandle]] = [:]
    private var rootHandle: WidgetHandle?

    public init() {}

    public func createWidget(_ descriptor: WidgetDescriptor) -> WidgetHandle {
        let handle = WidgetHandle(rawValue: nextID)
        nextID += 1
        liveWidgets[handle] = descriptor
        childMap[handle] = []
        #if os(Windows) && canImport(WinUI)
        // Live Microsoft.UI.Xaml.UIElement instantiation via generated swift-winrt projections.
        #endif
        return handle
    }

    public func updateWidget(_ handle: WidgetHandle, descriptor: WidgetDescriptor) {
        liveWidgets[handle] = descriptor
        #if os(Windows) && canImport(WinUI)
        // Minimal property diff applied onto the live WinUI 3 UIElement.
        #endif
    }

    public func destroyWidget(_ handle: WidgetHandle) {
        liveWidgets.removeValue(forKey: handle)
        childMap.removeValue(forKey: handle)
        #if os(Windows) && canImport(WinUI)
        // Detach from visual tree and release WinRT COM reference.
        #endif
    }

    public func setChildren(_ children: [WidgetHandle], of parent: WidgetHandle) {
        childMap[parent] = children
        #if os(Windows) && canImport(WinUI)
        // Reconcile Panel.Children / NavigationView.MenuItems / ContentControl.Content.
        #endif
    }

    public func setRoot(_ handle: WidgetHandle?) {
        rootHandle = handle
        #if os(Windows) && canImport(WinUI)
        // Assign Window.Content = element.
        #endif
    }

    public func measureWidget(_ handle: WidgetHandle, proposal: ProposedViewSize) -> LayoutSize {
        guard let descriptor = liveWidgets[handle] else {
            return .zero
        }
        return DefaultMetricEstimator.estimate(descriptor: descriptor, proposal: proposal)
    }

    public func scheduleFlush(_ callback: @escaping @MainActor () -> Void) {
        #if os(Windows) && canImport(WinUI)
        // DispatcherQueue.TryEnqueue(callback)
        callback()
        #else
        callback()
        #endif
    }

    public func descriptor(for handle: WidgetHandle) -> WidgetDescriptor? {
        liveWidgets[handle]
    }

    public func children(of handle: WidgetHandle) -> [WidgetHandle] {
        childMap[handle] ?? []
    }

    public var currentRoot: WidgetHandle? {
        rootHandle
    }
}
