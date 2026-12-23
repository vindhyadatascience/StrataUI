import Foundation

// Tier-1 AppKit Window, View, ViewController, and SplitViewController shims for non-AppKit
// targets (Linux, Windows, Android, iOS).
//
// Bridges real-world SwiftUI macOS introspection & window-management patterns (`NSWindow`,
// `NSApplication.shared.keyWindow`, `NSView`, `NSViewController`, `NSSplitView`,
// `NSSplitViewItem`, and `NSSplitViewController`) directly onto `TepPlatformWindowBridge`
// and `TepSidebarRegistry` (driving live `NavigationSplitView` column visibility and width).

#if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))

// MARK: - NSResponder, NSView, NSViewController

@MainActor
open class NSResponder {
    open weak var nextResponder: NSResponder?

    public init() {}

    @discardableResult
    open func becomeFirstResponder() -> Bool { true }

    @discardableResult
    open func resignFirstResponder() -> Bool { true }
}

@MainActor
open class NSView: NSResponder {
    open var frame: CGRect
    open var bounds: CGRect {
        get { CGRect(x: 0, y: 0, width: frame.size.width, height: frame.size.height) }
        set { frame.size = newValue.size }
    }
    open var isHidden: Bool = false
    open var alphaValue: CGFloat = 1.0
    open var wantsLayer: Bool = false
    open var needsLayout: Bool = false
    open var needsDisplay: Bool = false
    open var appearance: NSAppearance?

    public private(set) weak var superview: NSView?
    public private(set) var subviews: [NSView] = []
    open weak var window: NSWindow?

    public init(frame frameRect: CGRect = .zero) {
        self.frame = frameRect
        super.init()
    }

    open func addSubview(_ view: NSView) {
        if view.superview != nil {
            view.removeFromSuperview()
        }
        view.superview = self
        view.window = self.window
        subviews.append(view)
    }

    open func removeFromSuperview() {
        guard let parent = superview else { return }
        parent.subviews.removeAll { $0 === self }
        superview = nil
        window = nil
    }

    open func layoutSubtreeIfNeeded() {
        needsLayout = false
    }
}

@MainActor
open class NSViewController: NSResponder {
    private var _view: NSView?
    open var view: NSView {
        get {
            if _view == nil {
                loadView()
                viewDidLoad()
            }
            return _view!
        }
        set {
            _view = newValue
        }
    }

    public var isViewLoaded: Bool { _view != nil }
    open var title: String?
    open var representedObject: Any?
    public private(set) weak var parent: NSViewController?
    public private(set) var children: [NSViewController] = []

    public override init() {
        super.init()
    }

    open func loadView() {
        _view = NSView(frame: NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1280, height: 800))
    }

    open func viewDidLoad() {}
    open func viewWillAppear() {}
    open func viewDidAppear() {}
    open func viewWillDisappear() {}
    open func viewDidDisappear() {}

    open func addChild(_ childViewController: NSViewController) {
        if childViewController.parent != nil {
            childViewController.removeFromParent()
        }
        childViewController.parent = self
        children.append(childViewController)
    }

    open func removeFromParent() {
        guard let parent else { return }
        parent.children.removeAll { $0 === self }
        self.parent = nil
    }

    open func dismiss(_ sender: Any?) {
        _ = sender
    }
}

// MARK: - NSWindow

@MainActor
open class NSWindow: NSResponder {
    public struct StyleMask: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: UInt
        nonisolated public init(rawValue: UInt) { self.rawValue = rawValue }

        nonisolated public static let borderless = StyleMask([])
        nonisolated public static let titled = StyleMask(rawValue: 1 << 0)
        nonisolated public static let closable = StyleMask(rawValue: 1 << 1)
        nonisolated public static let miniaturizable = StyleMask(rawValue: 1 << 2)
        nonisolated public static let resizable = StyleMask(rawValue: 1 << 3)
        nonisolated public static let fullScreen = StyleMask(rawValue: 1 << 14)
        nonisolated public static let fullSizeContentView = StyleMask(rawValue: 1 << 15)
    }

    public enum TitleVisibility: Int, Equatable, Hashable, Sendable {
        case visible = 0
        case hidden = 1
    }

    public enum ToolbarStyle: Int, Equatable, Hashable, Sendable {
        case automatic = 0
        case expanded = 1
        case preference = 2
        case unified = 3
        case unifiedCompact = 4
    }

    public static let primary: NSWindow = NSWindow(
        contentRect: TepPlatformWindowBridge.shared.frame,
        styleMask: [.titled, .closable, .miniaturizable, .resizable]
    )

    open var title: String {
        get { TepPlatformWindowBridge.shared.title }
        set { TepPlatformWindowBridge.shared.title = newValue }
    }

    open var subtitle: String = ""

    open var frame: CGRect {
        get {
            WindowSize.wasRead = true
            return TepPlatformWindowBridge.shared.frame
        }
        set { TepPlatformWindowBridge.shared.frame = newValue }
    }

    open var minSize: CGSize = CGSize(width: 320, height: 240)
    open var maxSize: CGSize = CGSize(width: 10_000, height: 10_000)
    open var styleMask: StyleMask
    open var titleVisibility: TitleVisibility = .visible
    open var titlebarAppearsTransparent: Bool = false
    open var toolbarStyle: ToolbarStyle = .automatic
    open var isMovableByWindowBackground: Bool = false
    open var appearance: NSAppearance?
    open var backgroundColor: NSColor? = .windowBackgroundColor
    open var contentView: NSView? {
        didSet { contentView?.window = self }
    }
    open var contentViewController: NSViewController? {
        didSet {
            if let vc = contentViewController {
                contentView = vc.view
            }
        }
    }
    open private(set) weak var firstResponder: NSResponder?

    open var isKeyWindow: Bool { TepPlatformWindowBridge.shared.isKeyWindow }
    open var isMainWindow: Bool { TepPlatformWindowBridge.shared.isKeyWindow }
    open var isVisible: Bool { TepPlatformWindowBridge.shared.isVisible }
    open private(set) var isMiniaturized: Bool = false

    public init(
        contentRect: CGRect = CGRect(x: 0, y: 0, width: 1280, height: 800),
        styleMask style: StyleMask = [.titled, .closable, .miniaturizable, .resizable]
    ) {
        self.styleMask = style
        super.init()
        TepPlatformWindowBridge.shared.frame = contentRect
    }

    open func setContentSize(_ size: CGSize) {
        var next = frame
        next.size = size
        frame = next
    }

    open func setFrame(_ frameRect: CGRect, display flag: Bool) {
        _ = flag
        frame = frameRect
    }

    open func center() {}

    open func makeKeyAndOrderFront(_ sender: Any?) {
        _ = sender
        TepPlatformWindowBridge.shared.isVisible = true
        TepPlatformWindowBridge.shared.isKeyWindow = true
    }

    open func orderFront(_ sender: Any?) {
        _ = sender
        TepPlatformWindowBridge.shared.isVisible = true
    }

    open func orderOut(_ sender: Any?) {
        _ = sender
        TepPlatformWindowBridge.shared.isVisible = false
    }

    open func close() {
        TepPlatformWindowBridge.shared.requestClose()
    }

    open func performClose(_ sender: Any?) {
        _ = sender
        close()
    }

    open func miniaturize(_ sender: Any?) {
        _ = sender
        isMiniaturized = true
    }

    open func deminiaturize(_ sender: Any?) {
        _ = sender
        isMiniaturized = false
    }

    open func toggleFullScreen(_ sender: Any?) {
        _ = sender
        TepPlatformWindowBridge.shared.requestToggleFullScreen()
        if TepPlatformWindowBridge.shared.isFullScreen {
            styleMask.insert(.fullScreen)
        } else {
            styleMask.remove(.fullScreen)
        }
    }

    @discardableResult
    open func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        _ = firstResponder?.resignFirstResponder()
        firstResponder = responder
        _ = responder?.becomeFirstResponder()
        return true
    }
}

public extension NSApplication {
    var windows: [NSWindow] {
        [NSWindow.primary]
    }

    var keyWindow: NSWindow? {
        NSWindow.primary.isKeyWindow ? NSWindow.primary : nil
    }

    var mainWindow: NSWindow? {
        NSWindow.primary
    }

    @discardableResult
    func sendAction(_ actionName: String, to target: Any?, from sender: Any?) -> Bool {
        _ = (target, sender)
        if actionName == "toggleSidebar:" {
            return TepSidebarRegistry.shared.toggleSidebar()
        }
        return false
    }
}

// MARK: - NSSplitView, NSSplitViewItem & NSSplitViewController (Bridged to NavigationSplitView)

@MainActor
open class NSSplitView: NSView {
    public enum DividerStyle: Int, Equatable, Hashable, Sendable {
        case thick = 1
        case thin = 2
        case paneSplitter = 3
    }

    open var isVertical: Bool = true
    open var dividerStyle: DividerStyle = .thin
    public private(set) var dividerPositions: [Int: CGFloat] = [:]

    open func setPosition(_ position: CGFloat, ofDividerAt dividerIndex: Int) {
        dividerPositions[dividerIndex] = position
        if dividerIndex == 0 && position > 0 {
            TepSidebarRegistry.shared.activeController?.sidebarWidth = Double(position)
        }
    }

    open func adjustSubviews() {}
}

@MainActor
open class NSSplitViewItem {
    public enum Behavior: Int, Equatable, Hashable, Sendable {
        case `default` = 0
        case sidebar = 1
        case contentList = 2
        case inspector = 3
    }

    public static let unspecifiedDimension: CGFloat = -1

    public let behavior: Behavior
    public let viewController: NSViewController
    open var canCollapse: Bool = true
    open var holdingPriority: Float = 250

    open var isCollapsed: Bool = false {
        didSet {
            if behavior == .sidebar {
                TepSidebarRegistry.shared.activeController?.setVisibility(isCollapsed ? .detailOnly : .all)
            }
        }
    }

    open var minimumThickness: CGFloat = NSSplitViewItem.unspecifiedDimension {
        didSet {
            if behavior == .sidebar && minimumThickness > 0 {
                TepSidebarRegistry.shared.activeController?.minimumSidebarWidth = Double(minimumThickness)
                if TepSidebarRegistry.shared.activeController?.sidebarWidth == nil {
                    TepSidebarRegistry.shared.activeController?.sidebarWidth = Double(minimumThickness)
                }
            }
        }
    }

    open var maximumThickness: CGFloat = NSSplitViewItem.unspecifiedDimension {
        didSet {
            if behavior == .sidebar && maximumThickness > 0 {
                TepSidebarRegistry.shared.activeController?.maximumSidebarWidth = Double(maximumThickness)
            }
        }
    }

    public init(viewController: NSViewController, behavior: Behavior = .default) {
        self.viewController = viewController
        self.behavior = behavior
    }

    public static func sidebar(withViewController viewController: NSViewController) -> NSSplitViewItem {
        NSSplitViewItem(viewController: viewController, behavior: .sidebar)
    }

    public static func contentList(withViewController viewController: NSViewController) -> NSSplitViewItem {
        NSSplitViewItem(viewController: viewController, behavior: .contentList)
    }

    public static func inspector(withViewController viewController: NSViewController) -> NSSplitViewItem {
        NSSplitViewItem(viewController: viewController, behavior: .inspector)
    }
}

/// Tier-1 `NSSplitViewController` shim whose `toggleSidebar(_:)` and sidebar `NSSplitViewItem`
/// properties (`isCollapsed`, `minimumThickness`, `maximumThickness`) directly drive the active
/// TepUI `NavigationSplitView` via `TepSidebarRegistry`.
@MainActor
open class NSSplitViewController: NSViewController {
    public static let active = NSSplitViewController()

    open var splitView: NSSplitView = NSSplitView()
    open var splitViewItems: [NSSplitViewItem] = []
    open var minimumThicknessForInlineSidebars: CGFloat = 180

    public override init() {
        super.init()
    }

    open func addSplitViewItem(_ splitViewItem: NSSplitViewItem) {
        addChild(splitViewItem.viewController)
        splitViewItems.append(splitViewItem)
    }

    open func insertSplitViewItem(_ splitViewItem: NSSplitViewItem, at index: Int) {
        addChild(splitViewItem.viewController)
        let clamped = max(0, min(index, splitViewItems.count))
        splitViewItems.insert(splitViewItem, at: clamped)
    }

    open func removeSplitViewItem(_ splitViewItem: NSSplitViewItem) {
        splitViewItem.viewController.removeFromParent()
        splitViewItems.removeAll { $0 === splitViewItem }
    }

    open func splitViewItem(for viewController: NSViewController) -> NSSplitViewItem? {
        splitViewItems.first { $0.viewController === viewController }
    }

    open func toggleSidebar(_ sender: Any?) {
        _ = sender
        if let active = TepSidebarRegistry.shared.activeController {
            active.toggleSidebar()
            let collapsed = active.currentVisibility == .detailOnly
            for item in splitViewItems where item.behavior == .sidebar {
                if item.isCollapsed != collapsed {
                    item.isCollapsed = collapsed
                }
            }
        } else if let sidebarItem = splitViewItems.first(where: { $0.behavior == .sidebar }) {
            sidebarItem.isCollapsed.toggle()
        }
    }

    open func toggleInspector(_ sender: Any?) {
        _ = sender
        if let inspectorItem = splitViewItems.first(where: { $0.behavior == .inspector }) {
            inspectorItem.isCollapsed.toggle()
        }
    }
}

#endif
