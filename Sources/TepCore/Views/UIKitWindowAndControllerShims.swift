import Foundation

// Tier-1 UIKit Window, Scene, View, ViewController, and SplitViewController shims.
//
// Bridges real-world SwiftUI introspection & configuration patterns (`UIWindow`,
// `UIWindowScene`, `UIApplication.shared.connectedScenes`, `UIView`, `UIViewController`,
// and `UISplitViewController`) directly onto `TepPlatformWindowBridge` and
// `TepSidebarRegistry` (driving live `NavigationSplitView` column visibility and width)
// without reimplementing UIKit's full imperative Auto Layout hierarchy.

// MARK: - Cross-Platform Window Bridge (Shared by UIWindow, NSWindow, GTK4, WinUI 3, Android)

/// Shared live-window bridge allowing platform hosts (GTK4, WinUI 3, Android) and
/// `UIWindow` / `NSWindow` shims to synchronize window title, bounds, fullscreen state,
/// and close requests.
@MainActor
public final class TepPlatformWindowBridge {
    public static let shared = TepPlatformWindowBridge()

    public var title: String = "TepUI" {
        didSet {
            if title != oldValue {
                onTitleChanged?(title)
            }
        }
    }

    public var frame: CGRect = CGRect(x: 0, y: 0, width: 1280, height: 800) {
        didSet {
            if frame != oldValue {
                onFrameChanged?(frame)
            }
        }
    }

    public var isFullScreen: Bool = false
    public var isKeyWindow: Bool = true
    public var isVisible: Bool = true
    public var isTitleBarHidden: Bool = false {
        didSet {
            if isTitleBarHidden != oldValue {
                onTitleBarHiddenChanged?(isTitleBarHidden)
            }
        }
    }

    public var onTitleChanged: (@MainActor (String) -> Void)?
    public var onFrameChanged: (@MainActor (CGRect) -> Void)?
    public var onTitleBarHiddenChanged: (@MainActor (Bool) -> Void)?
    public var onCloseRequested: (@MainActor () -> Void)?
    public var onToggleFullScreenRequested: (@MainActor () -> Void)?

    private init() {}

    public func requestClose() {
        isVisible = false
        isKeyWindow = false
        onCloseRequested?()
    }

    public func requestToggleFullScreen() {
        isFullScreen.toggle()
        onToggleFullScreenRequested?()
    }

    public func reset() {
        title = "TepUI"
        frame = CGRect(x: 0, y: 0, width: 1280, height: 800)
        isFullScreen = false
        isKeyWindow = true
        isVisible = true
        isTitleBarHidden = false
        onTitleChanged = nil
        onFrameChanged = nil
        onTitleBarHiddenChanged = nil
        onCloseRequested = nil
        onToggleFullScreenRequested = nil
    }
}

#if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))

// MARK: - UIResponder, UIView, UIViewController

@MainActor @preconcurrency
open class UIResponder {
    open weak var next: UIResponder?
    open private(set) var isFirstResponder: Bool = false

    public init() {}

    @discardableResult
    open func becomeFirstResponder() -> Bool {
        isFirstResponder = true
        return true
    }

    @discardableResult
    open func resignFirstResponder() -> Bool {
        isFirstResponder = false
        return true
    }
}

@MainActor @preconcurrency
open class UIView: UIResponder {
    open var frame: CGRect
    open var bounds: CGRect {
        get { CGRect(x: 0, y: 0, width: frame.size.width, height: frame.size.height) }
        set { frame.size = newValue.size }
    }
    open var backgroundColor: UIColor?
    open var tintColor: UIColor?
    open var alpha: CGFloat = 1.0
    open var isHidden: Bool = false
    open var isUserInteractionEnabled: Bool = true
    open var clipsToBounds: Bool = false
    open var tag: Int = 0
    open var translatesAutoresizingMaskIntoConstraints: Bool = true
    open var overrideUserInterfaceStyle: UIUserInterfaceStyle = .unspecified

    public private(set) weak var superview: UIView?
    public private(set) var subviews: [UIView] = []
    open weak var window: UIWindow?

    public init(frame: CGRect = .zero) {
        self.frame = frame
        super.init()
    }

    open func addSubview(_ view: UIView) {
        if view.superview != nil {
            view.removeFromSuperview()
        }
        view.superview = self
        view.window = (self as? UIWindow) ?? self.window
        subviews.append(view)
    }

    open func removeFromSuperview() {
        guard let parent = superview else { return }
        parent.subviews.removeAll { $0 === self }
        superview = nil
        window = nil
    }

    open func setNeedsLayout() {}
    open func layoutIfNeeded() {}
    open func setNeedsDisplay() {}

    @discardableResult
    open func endEditing(_ force: Bool) -> Bool {
        _ = force
        resignFirstResponder()
        for sub in subviews {
            _ = sub.endEditing(force)
        }
        return true
    }
}

@MainActor @preconcurrency
open class UIViewController: UIResponder {
    private var _view: UIView?
    open var view: UIView! {
        get {
            if _view == nil {
                loadView()
                viewDidLoad()
            }
            return _view
        }
        set {
            _view = newValue
        }
    }

    public var isViewLoaded: Bool { _view != nil }
    open var title: String?
    public private(set) weak var parent: UIViewController?
    public private(set) var children: [UIViewController] = []
    public private(set) var presentedViewController: UIViewController?
    public private(set) weak var presentingViewController: UIViewController?

    /// Returns the nearest ancestor `UISplitViewController`, or the active bridged
    /// `UISplitViewController` when mounted inside a TepUI `NavigationSplitView`.
    open var splitViewController: UISplitViewController? {
        if let split = self as? UISplitViewController {
            return split
        }
        var cursor = parent
        while let vc = cursor {
            if let split = vc as? UISplitViewController {
                return split
            }
            cursor = vc.parent
        }
        if TepSidebarRegistry.shared.activeController != nil {
            return UISplitViewController.active
        }
        return nil
    }

    public override init() {
        super.init()
    }

    open func loadView() {
        _view = UIView(frame: UIScreen.main.bounds)
    }

    open func viewDidLoad() {}
    open func viewWillAppear(_ animated: Bool) { _ = animated }
    open func viewDidAppear(_ animated: Bool) { _ = animated }
    open func viewWillDisappear(_ animated: Bool) { _ = animated }
    open func viewDidDisappear(_ animated: Bool) { _ = animated }

    open func addChild(_ childController: UIViewController) {
        if childController.parent != nil {
            childController.removeFromParent()
        }
        childController.parent = self
        children.append(childController)
    }

    open func removeFromParent() {
        guard let parent else { return }
        parent.children.removeAll { $0 === self }
        self.parent = nil
    }

    open func present(
        _ viewControllerToPresent: UIViewController,
        animated flag: Bool,
        completion: (@MainActor () -> Void)? = nil
    ) {
        _ = flag
        presentedViewController = viewControllerToPresent
        viewControllerToPresent.presentingViewController = self
        completion?()
    }

    open func dismiss(animated flag: Bool, completion: (@MainActor () -> Void)? = nil) {
        _ = flag
        if let presented = presentedViewController {
            presented.presentingViewController = nil
            presentedViewController = nil
        } else if let presenter = presentingViewController {
            presenter.presentedViewController = nil
            presentingViewController = nil
        }
        completion?()
    }
}

// MARK: - UIScene, UIWindowScene & UIWindow

@MainActor @preconcurrency
open class UIScene: UIResponder, Hashable {
    public enum ActivationState: Int, Equatable, Hashable, Sendable {
        case unattached = -1
        case foregroundActive = 0
        case foregroundInactive = 1
        case background = 2
    }

    open var activationState: ActivationState = .foregroundActive
    open var delegate: (any UISceneDelegate)?
    public let session = UISceneSession()
    open var title: String {
        get { TepPlatformWindowBridge.shared.title }
        set { TepPlatformWindowBridge.shared.title = newValue }
    }

    public override init() {
        super.init()
    }

    nonisolated public static func == (lhs: UIScene, rhs: UIScene) -> Bool {
        lhs === rhs
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

@MainActor @preconcurrency
open class UIWindowScene: UIScene {
    public static let primary = UIWindowScene()

    open var screen: UIScreen = UIScreen.main
    open var windows: [UIWindow] = []
    open var keyWindow: UIWindow? {
        windows.first(where: { $0.isKeyWindow }) ?? windows.first
    }

    public override init() {
        super.init()
    }
}

@MainActor @preconcurrency
open class UIWindow: UIView {
    public struct Level: RawRepresentable, Equatable, Hashable, Comparable, Sendable {
        public let rawValue: CGFloat
        nonisolated public init(rawValue: CGFloat) { self.rawValue = rawValue }
        nonisolated public static let normal = Level(rawValue: 0)
        nonisolated public static let alert = Level(rawValue: 2000)
        nonisolated public static let statusBar = Level(rawValue: 1000)
        nonisolated public static func < (lhs: Level, rhs: Level) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public static let primary: UIWindow = {
        let win = UIWindow(windowScene: UIWindowScene.primary)
        win.isKeyWindow = true
        return win
    }()

    open weak var windowScene: UIWindowScene?
    open var rootViewController: UIViewController?
    open var windowLevel: Level = .normal
    open var isKeyWindow: Bool {
        get { TepPlatformWindowBridge.shared.isKeyWindow }
        set { TepPlatformWindowBridge.shared.isKeyWindow = newValue }
    }

    public override var frame: CGRect {
        get {
            WindowSize.wasRead = true
            return TepPlatformWindowBridge.shared.frame
        }
        set {
            super.frame = newValue
            TepPlatformWindowBridge.shared.frame = newValue
        }
    }

    public override init(frame: CGRect = TepPlatformWindowBridge.shared.frame) {
        super.init(frame: frame)
        self.window = self
    }

    public convenience init(windowScene: UIWindowScene) {
        self.init(frame: windowScene.screen.bounds)
        self.windowScene = windowScene
        if !windowScene.windows.contains(where: { $0 === self }) {
            windowScene.windows.append(self)
        }
    }

    open func makeKey() {
        isKeyWindow = true
    }

    open func makeKeyAndVisible() {
        isHidden = false
        TepPlatformWindowBridge.shared.isVisible = true
        isKeyWindow = true
    }

    open func resignKey() {
        isKeyWindow = false
    }
}

public extension UIApplication {
    var connectedScenes: Set<UIScene> {
        _ = UIWindow.primary
        return Set<UIScene>([UIWindowScene.primary])
    }

    var windows: [UIWindow] {
        _ = UIWindow.primary
        return UIWindowScene.primary.windows
    }

    var keyWindow: UIWindow? {
        UIWindowScene.primary.keyWindow ?? UIWindow.primary
    }
}

// MARK: - UISplitViewController (Bridged to TepCore NavigationSplitView)

/// Tier-1 `UISplitViewController` shim whose display mode, show/hide actions, and column width
/// properties directly control the active TepUI `NavigationSplitView` via `TepSidebarRegistry`.
@MainActor @preconcurrency
open class UISplitViewController: UIViewController {
    public enum Style: Int, Equatable, Hashable, Sendable {
        case unspecified = 0
        case doubleColumn = 1
        case tripleColumn = 2
    }

    public enum Column: Int, Equatable, Hashable, Sendable {
        case primary = 0
        case supplementary = 1
        case secondary = 2
        case compact = 3
    }

    public enum DisplayMode: Int, Equatable, Hashable, Sendable {
        case automatic = 0
        case secondaryOnly = 1
        case oneBesideSecondary = 2
        case oneOverSecondary = 3
        case twoBesideSecondary = 4
        case twoOverSecondary = 5
        case twoDisplaceSecondary = 6
    }

    public enum SplitBehavior: Int, Equatable, Hashable, Sendable {
        case automatic = 0
        case tile = 1
        case overlay = 2
        case displace = 3
    }

    public static let automaticDimension: CGFloat = -1

    /// Shared proxy controller synced to the currently mounted `NavigationSplitView`.
    public static let active = UISplitViewController(style: .doubleColumn)

    public let style: Style
    open var preferredSplitBehavior: SplitBehavior = .automatic
    open var showsSecondaryOnlyButton: Bool = false
    open var presentsWithGesture: Bool = true
    open var preferredPrimaryColumnWidthFraction: CGFloat = 0.25

    private var storedDisplayMode: DisplayMode = .automatic
    private var columnControllers: [Column: UIViewController] = [:]

    open var preferredDisplayMode: DisplayMode {
        get { storedDisplayMode }
        set {
            storedDisplayMode = newValue
            syncVisibilityToActiveSplitView(for: newValue)
        }
    }

    open var displayMode: DisplayMode {
        guard let active = TepSidebarRegistry.shared.activeController else {
            return storedDisplayMode
        }
        switch active.currentVisibility {
        case .detailOnly:
            return .secondaryOnly
        case .doubleColumn:
            return .oneBesideSecondary
        case .all:
            return style == .tripleColumn ? .twoBesideSecondary : .oneBesideSecondary
        case .automatic:
            return storedDisplayMode == .automatic ? .oneBesideSecondary : storedDisplayMode
        }
    }

    open var preferredPrimaryColumnWidth: CGFloat = UISplitViewController.automaticDimension {
        didSet {
            if preferredPrimaryColumnWidth > 0 {
                TepSidebarRegistry.shared.activeController?.sidebarWidth = Double(preferredPrimaryColumnWidth)
            }
        }
    }

    open var minimumPrimaryColumnWidth: CGFloat = UISplitViewController.automaticDimension {
        didSet {
            if minimumPrimaryColumnWidth > 0 {
                TepSidebarRegistry.shared.activeController?.minimumSidebarWidth = Double(minimumPrimaryColumnWidth)
                if TepSidebarRegistry.shared.activeController?.sidebarWidth == nil {
                    TepSidebarRegistry.shared.activeController?.sidebarWidth = Double(minimumPrimaryColumnWidth)
                }
            }
        }
    }

    open var maximumPrimaryColumnWidth: CGFloat = UISplitViewController.automaticDimension {
        didSet {
            if maximumPrimaryColumnWidth > 0 {
                TepSidebarRegistry.shared.activeController?.maximumSidebarWidth = Double(maximumPrimaryColumnWidth)
            }
        }
    }

    open var viewControllers: [UIViewController] {
        get {
            [Column.primary, .supplementary, .secondary].compactMap { columnControllers[$0] }
        }
        set {
            columnControllers.removeAll()
            if newValue.count >= 1 { setViewController(newValue[0], for: .primary) }
            if newValue.count == 2 { setViewController(newValue[1], for: .secondary) }
            if newValue.count >= 3 {
                setViewController(newValue[1], for: .supplementary)
                setViewController(newValue[2], for: .secondary)
            }
        }
    }

    public init(style: Style = .doubleColumn) {
        self.style = style
        super.init()
    }

    open func setViewController(_ vc: UIViewController?, for column: Column) {
        if let old = columnControllers[column] {
            old.removeFromParent()
        }
        if let vc {
            addChild(vc)
            columnControllers[column] = vc
        } else {
            columnControllers.removeValue(forKey: column)
        }
    }

    open func viewController(for column: Column) -> UIViewController? {
        columnControllers[column]
    }

    open func show(_ column: Column) {
        switch column {
        case .primary:
            storedDisplayMode = .oneBesideSecondary
            TepSidebarRegistry.shared.activeController?.setVisibility(.all)
        case .supplementary:
            storedDisplayMode = .twoBesideSecondary
            TepSidebarRegistry.shared.activeController?.setVisibility(.all)
        case .secondary, .compact:
            storedDisplayMode = .secondaryOnly
            TepSidebarRegistry.shared.activeController?.setVisibility(.detailOnly)
        }
    }

    open func hide(_ column: Column) {
        switch column {
        case .primary:
            storedDisplayMode = .secondaryOnly
            TepSidebarRegistry.shared.activeController?.setVisibility(.detailOnly)
        case .supplementary:
            storedDisplayMode = .oneBesideSecondary
            TepSidebarRegistry.shared.activeController?.setVisibility(.doubleColumn)
        case .secondary, .compact:
            break
        }
    }

    open func toggleSidebar() {
        if let active = TepSidebarRegistry.shared.activeController {
            active.toggleSidebar()
            storedDisplayMode = active.currentVisibility == .detailOnly ? .secondaryOnly : .oneBesideSecondary
        } else {
            storedDisplayMode = storedDisplayMode == .secondaryOnly ? .oneBesideSecondary : .secondaryOnly
        }
    }

    private func syncVisibilityToActiveSplitView(for mode: DisplayMode) {
        guard let active = TepSidebarRegistry.shared.activeController else { return }
        switch mode {
        case .secondaryOnly:
            active.setVisibility(.detailOnly)
        case .oneBesideSecondary, .oneOverSecondary:
            active.setVisibility(.all)
        case .twoBesideSecondary, .twoOverSecondary, .twoDisplaceSecondary:
            active.setVisibility(.all)
        case .automatic:
            active.setVisibility(.automatic)
        }
    }
}

#endif
