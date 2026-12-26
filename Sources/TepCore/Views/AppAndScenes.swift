import Foundation
import CTepRuntimeShims

// Desktop-first SwiftUI App, Scene, WindowGroup, Settings, Commands, and KeyboardShortcut types.

// MARK: - KeyEquivalent & KeyboardShortcut

public struct KeyEquivalent: Equatable, Hashable, Sendable, ExpressibleByExtendedGraphemeClusterLiteral {
    public let character: Character

    nonisolated public init(_ character: Character) {
        self.character = character
    }

    nonisolated public init(extendedGraphemeClusterLiteral value: Character) {
        self.character = value
    }

    public static let `return` = KeyEquivalent("\r")
    public static let escape = KeyEquivalent("\u{1B}")
    public static let tab = KeyEquivalent("\t")
    public static let space = KeyEquivalent(" ")
    public static let delete = KeyEquivalent("\u{7F}")
    public static let deleteForward = KeyEquivalent("\u{F728}")
    public static let upArrow = KeyEquivalent("\u{F700}")
    public static let downArrow = KeyEquivalent("\u{F701}")
    public static let leftArrow = KeyEquivalent("\u{F702}")
    public static let rightArrow = KeyEquivalent("\u{F703}")
    public static let home = KeyEquivalent("\u{F729}")
    public static let end = KeyEquivalent("\u{F72B}")
    public static let pageUp = KeyEquivalent("\u{F72C}")
    public static let pageDown = KeyEquivalent("\u{F72D}")
    public static let clear = KeyEquivalent("\u{F739}")
}

public struct KeyboardShortcut: Equatable, Hashable, Sendable {
    public let key: KeyEquivalent
    public let modifiers: EventModifiers

    nonisolated public init(_ key: KeyEquivalent, modifiers: EventModifiers = .command) {
        self.key = key
        self.modifiers = modifiers
    }

    public static let defaultAction = KeyboardShortcut(.return, modifiers: [])
    public static let cancelAction = KeyboardShortcut(.escape, modifiers: [])
}

// MARK: - Desktop Menu Commands

public struct MenuCommandItem: Equatable, Sendable {
    public let title: String
    public let shortcut: KeyboardShortcutDescriptor?
    public let role: String?

    nonisolated public init(title: String, shortcut: KeyboardShortcutDescriptor? = nil, role: String? = nil) {
        self.title = title
        self.shortcut = shortcut
        self.role = role
    }
}

public struct CommandMenuDescriptor: Equatable, Sendable {
    public let title: String
    public let items: [MenuCommandItem]
    /// Where a `CommandGroup` goes (its menu is `CommandGroupPlacement.menuTitle`); nil for a `CommandMenu`.
    public let placement: CommandGroupPlacement?
    /// The menu's views (Buttons, Dividers, Toggles, nested Menus), rendered as the menu's items
    /// so their actions and `.keyboardShortcut`s run as they do anywhere else.
    nonisolated(unsafe) public let content: AnyView?

    /// Whether it is TepUI's own, which an app's `CommandGroup(replacing:)` takes the place of.
    let isStandard: Bool
    let isReplacement: Bool

    nonisolated public init(title: String, items: [MenuCommandItem], placement: CommandGroupPlacement? = nil, content: AnyView? = nil) {
        self.init(title: title, items: items, placement: placement, content: content, isStandard: false)
    }

    nonisolated init(
        title: String, items: [MenuCommandItem], placement: CommandGroupPlacement?, content: AnyView?,
        isStandard: Bool, isReplacement: Bool = false
    ) {
        self.title = title
        self.items = items
        self.placement = placement
        self.content = content
        self.isStandard = isStandard
        self.isReplacement = isReplacement
    }

    /// Without the standard groups that the app replaced.
    nonisolated static func resolved(_ menus: [Self]) -> [Self] {
        let replaced = Set(menus.filter(\.isReplacement).compactMap(\.placement))
        return menus.filter { menu in !(menu.isStandard && menu.placement.map(replaced.contains) == true) }
    }

    nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.title == rhs.title && lhs.items == rhs.items && lhs.placement == rhs.placement
    }
}

/// SwiftUI-compatible `CommandMenu` builder for declarative desktop menu bar items.
@MainActor
public struct CommandMenu<Content: View> {
    public let title: String
    nonisolated(unsafe) public let content: Content

    @_disfavoredOverload
    nonisolated public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public func asDescriptor() -> CommandMenuDescriptor {
        let entries = _extractEntries(from: content)
        let items = entries.compactMap { entry -> MenuCommandItem? in
            guard !entry.title.isEmpty else { return nil }
            return MenuCommandItem(title: entry.title)
        }
        return CommandMenuDescriptor(title: title, items: items, content: AnyView(content))
    }
}

@MainActor @preconcurrency
public protocol Commands {
    associatedtype Body: Commands
    @CommandsBuilder var body: Self.Body { get }
    func asCommandDescriptors() -> [CommandMenuDescriptor]
}

public extension Commands {
    func asCommandDescriptors() -> [CommandMenuDescriptor] {
        // They are no views, so nothing else gives an app's own type its `@Environment`.
        for child in Mirror(reflecting: self).children {
            (child.value as? any EnvironmentPropertyInstallable)?.installEnvironment(_CommandsEnvironment.current)
        }
        return body.asCommandDescriptors()
    }
}

/// What the `@Environment` of commands has while an app's scenes are read.
@MainActor
enum _CommandsEnvironment {
    static var current = EnvironmentValues()
}

extension Never: Commands {
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
}

public struct EmptyCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init() {}
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
}

public struct SidebarCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init() {}
    public func asCommandDescriptors() -> [CommandMenuDescriptor] {
        let toggleView = AnyView(
            Button("Toggle Sidebar") {
                TepSidebarRegistry.shared.toggleSidebar()
            }
            .keyboardShortcut("s", modifiers: [.command, .option])
        )
        return [
            CommandMenuDescriptor(
                title: CommandGroupPlacement.sidebar.menuTitle,
                items: [
                    MenuCommandItem(
                        title: "Toggle Sidebar",
                        shortcut: KeyboardShortcutDescriptor(key: "s", modifiers: [.command, .option]),
                        role: "sidebarToggle"
                    )
                ],
                placement: .sidebar,
                content: toggleView
            )
        ]
    }
}

public struct TextEditingCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init() {}
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
}

public struct TextFormattingCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init() {}
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
}

public struct ToolbarCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init() {}
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
}

public struct InspectorCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init() {}
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
}

public struct ImportFromDevicesCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init() {}
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
}

public struct CommandDescriptorCommands: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public let descriptors: [CommandMenuDescriptor]
    nonisolated public init(_ descriptors: [CommandMenuDescriptor]) {
        self.descriptors = descriptors
    }
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { descriptors }
}

extension CommandMenuDescriptor: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [self] }
}

extension CommandMenu: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [asDescriptor()] }
}

@resultBuilder
@MainActor @preconcurrency
public enum CommandsBuilder {
    public static func buildBlock() -> EmptyCommands {
        EmptyCommands()
    }

    public static func buildBlock<C: Commands>(_ commands: C) -> C {
        commands
    }

    public static func buildBlock<each C: Commands>(_ commands: repeat each C) -> CommandDescriptorCommands {
        var all: [CommandMenuDescriptor] = []
        for item in repeat each commands {
            all.append(contentsOf: item.asCommandDescriptors())
        }
        return CommandDescriptorCommands(all)
    }

    public static func buildOptional<C: Commands>(_ commands: C?) -> CommandDescriptorCommands {
        CommandDescriptorCommands(commands?.asCommandDescriptors() ?? [])
    }

    public static func buildEither<First: Commands>(first: First) -> CommandDescriptorCommands {
        CommandDescriptorCommands(first.asCommandDescriptors())
    }

    public static func buildEither<Second: Commands>(second: Second) -> CommandDescriptorCommands {
        CommandDescriptorCommands(second.asCommandDescriptors())
    }

    public static func buildLimitedAvailability<C: Commands>(_ commands: C) -> C {
        commands
    }
}

// MARK: - Scenes & App Protocol

@MainActor
public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder var body: Self.Body { get }
}

extension Never: Scene {}

public struct TupleScene<each S: Scene>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let scenes: (repeat each S)

    nonisolated public init(_ scenes: repeat each S) {
        self.scenes = (repeat each scenes)
    }
}

@resultBuilder
@MainActor
public enum SceneBuilder {
    public static func buildBlock<S: Scene>(_ scene: S) -> S {
        scene
    }

    public static func buildBlock<each S: Scene>(_ scene: repeat each S) -> TupleScene<repeat each S> {
        TupleScene(repeat each scene)
    }

    public static func buildLimitedAvailability<S: Scene>(_ scene: S) -> S {
        scene
    }
}

/// Primary desktop window scene, supporting multi-window identifiers (`WindowGroup(id:)`)
/// and menu bar command descriptors—explicitly addressing desktop gaps in mobile-only frameworks.
public struct WindowGroup<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let id: String?
    public let title: String?
    public let content: @MainActor () -> Content
    public var commandMenus: [CommandMenuDescriptor]
    public var defaultWindowWidth: Double?
    public var defaultWindowHeight: Double?

    @_disfavoredOverload
    nonisolated public init(
        _ title: String? = nil,
        id: String? = nil,
        @ViewBuilder content: @escaping @MainActor () -> Content
    ) {
        self.title = title
        self.id = id
        self.content = content
        self.commandMenus = []
        self.defaultWindowWidth = nil
        self.defaultWindowHeight = nil
    }

    public func commands(_ menus: [CommandMenuDescriptor]) -> WindowGroup<Content> {
        var copy = self
        copy.commandMenus.append(contentsOf: menus)
        return copy
    }

    public func commands<C: Commands>(@CommandsBuilder _ builder: () -> C) -> WindowGroup<Content> {
        commands(builder().asCommandDescriptors())
    }

    public func defaultSize(width: CGFloat, height: CGFloat) -> WindowGroup<Content> {
        var copy = self
        copy.defaultWindowWidth = Double(width)
        copy.defaultWindowHeight = Double(height)
        return copy
    }

    public func defaultSize(_ size: CGSize) -> WindowGroup<Content> {
        defaultSize(width: size.width, height: size.height)
    }

    /// Mounts this window scene's root view into a `Reconciler`.
    public func mount(into reconciler: Reconciler) {
        reconciler.mount(content())
    }
}

public enum TepSceneIDs {
    public static let settings = "__tepui_settings__"
}

public struct Settings<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public static var sceneID: String { TepSceneIDs.settings }

    public let content: @MainActor () -> Content
    public var defaultWindowWidth: Double?
    public var defaultWindowHeight: Double?

    nonisolated public init(@ViewBuilder content: @escaping @MainActor () -> Content) {
        self.content = content
        self.defaultWindowWidth = nil
        self.defaultWindowHeight = nil
    }

    public func defaultSize(width: CGFloat, height: CGFloat) -> Settings<Content> {
        var copy = self
        copy.defaultWindowWidth = Double(width)
        copy.defaultWindowHeight = Double(height)
        return copy
    }

    public func defaultSize(_ size: CGSize) -> Settings<Content> {
        defaultSize(width: size.width, height: size.height)
    }
}

public struct Window<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let id: String
    public let content: @MainActor () -> Content
    public var commandMenus: [CommandMenuDescriptor]
    public var defaultWindowWidth: Double?
    public var defaultWindowHeight: Double?

    @_disfavoredOverload
    nonisolated public init(_ title: String, id: String, @ViewBuilder content: @escaping @MainActor () -> Content) {
        self.title = title
        self.id = id
        self.content = content
        self.commandMenus = []
        self.defaultWindowWidth = nil
        self.defaultWindowHeight = nil
    }

    public func commands(_ menus: [CommandMenuDescriptor]) -> Window<Content> {
        var copy = self
        copy.commandMenus.append(contentsOf: menus)
        return copy
    }

    public func commands<C: Commands>(@CommandsBuilder _ builder: () -> C) -> Window<Content> {
        commands(builder().asCommandDescriptors())
    }

    public func defaultSize(width: CGFloat, height: CGFloat) -> Window<Content> {
        var copy = self
        copy.defaultWindowWidth = Double(width)
        copy.defaultWindowHeight = Double(height)
        return copy
    }

    public func defaultSize(_ size: CGSize) -> Window<Content> {
        defaultSize(width: size.width, height: size.height)
    }
}

public enum CommandGroupPlacement: String, Equatable, Hashable, Sendable {
    case appInfo
    case appSettings
    case appVisibility
    case appTermination
    case newItem
    case saveItem
    case importExport
    case printItem
    case undoRedo
    case pasteboard
    case textEditing
    case textFormatting
    case toolbar
    case sidebar
    case windowSize
    case windowList
    case singleWindowList
    case windowArrangement
    case systemServices
    case help

    /// The standard menu a group's commands appear in.
    nonisolated public var menuTitle: String {
        switch self {
        case .appInfo, .appSettings, .appVisibility, .appTermination, .systemServices,
             .newItem, .saveItem, .importExport, .printItem:
            return "File"
        case .undoRedo, .pasteboard, .textEditing, .textFormatting:
            return "Edit"
        case .toolbar, .sidebar:
            return "View"
        case .windowSize, .windowList, .singleWindowList, .windowArrangement:
            return "Window"
        case .help:
            return "Help"
        }
    }
}

@MainActor
public struct CommandGroup<Content: View> {
    public let placement: CommandGroupPlacement
    nonisolated(unsafe) public let content: Content
    private let isReplacement: Bool

    nonisolated public init(replacing placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        isReplacement = true
        self.placement = placement
        self.content = addition()
    }

    nonisolated public init(after placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        isReplacement = false
        self.placement = placement
        self.content = addition()
    }

    nonisolated public init(before placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        isReplacement = false
        self.placement = placement
        self.content = addition()
    }

    public func asDescriptor() -> CommandMenuDescriptor {
        let menu = CommandMenu(placement.menuTitle) { content }.asDescriptor()
        return CommandMenuDescriptor(
            title: menu.title, items: menu.items, placement: placement, content: menu.content, isStandard: false, isReplacement: isReplacement)
    }
}

extension CommandGroup: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [asDescriptor()] }
}

public extension Scene {
    func defaultSize(width: CGFloat, height: CGFloat) -> _EnvironmentScene<Self> {
        _EnvironmentScene(content: self, size: CGSize(width: width, height: height)) { _ in }
    }

    func defaultSize(_ size: CGSize) -> _EnvironmentScene<Self> { defaultSize(width: size.width, height: size.height) }

    /// `.contentSize` keeps people from resizing a window whose content has one size only. On Linux and Windows.
    func windowResizability(_ resizability: WindowResizability) -> _EnvironmentScene<Self> {
        _EnvironmentScene(content: self) { $0.hostWindow?.setFitsContent(resizability == .contentSize) }
    }
}

@MainActor @preconcurrency
public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Self.Body { get }
    init()
}

// MARK: - OpenSettingsAction & Multi-Window Host Bridge

public struct OpenSettingsAction: Sendable {
    private let handler: @MainActor @Sendable () -> Void

    nonisolated public init(_ handler: @escaping @MainActor @Sendable () -> Void = {}) {
        self.handler = handler
    }

    @MainActor
    public func callAsFunction() {
        handler()
    }
}

private struct OpenSettingsEnvironmentKey: EnvironmentKey {
    static let defaultValue = OpenSettingsAction()
}

public extension EnvironmentValues {
    var openSettings: OpenSettingsAction {
        get { self[OpenSettingsEnvironmentKey.self] }
        set { self[OpenSettingsEnvironmentKey.self] = newValue }
    }
}

/// Request delivered to a platform host when a SwiftUI `Window(id:)`, `Settings`,
/// or secondary `WindowGroup(id:)` scene is opened via `@Environment(\.openWindow)`
/// or `@Environment(\.openSettings)`.
@MainActor
public struct TepWindowOpenRequest {
    /// The `kind` of a window for one of several documents. It asks before it closes, and the app
    /// goes on while there is one, also without its main window.
    public static let documentKind = "document"
    public let id: String
    public let title: String
    public let kind: String
    public let defaultWidth: Double?
    public let defaultHeight: Double?
    public let makeRootView: @MainActor () -> AnyView
    public let onDidClose: @MainActor () -> Void

    public init(
        id: String,
        title: String,
        kind: String,
        defaultWidth: Double? = nil,
        defaultHeight: Double? = nil,
        makeRootView: @escaping @MainActor () -> AnyView,
        onDidClose: @escaping @MainActor () -> Void = {}
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.defaultWidth = defaultWidth
        self.defaultHeight = defaultHeight
        self.makeRootView = makeRootView
        self.onDidClose = onDidClose
    }
}

/// Pluggable multi-window host manager used by desktop hosts (`TepGTK`, `TepWinUI`)
/// to spawn real secondary OS windows for `Window(id:)` and `Settings` scenes.
/// When no native handler is installed (or it returns `false`), `AppSceneView` presents
/// the scene as a native sheet so Android and headless environments work seamlessly.
@MainActor
public final class TepPlatformWindowManager {
    public static let shared = TepPlatformWindowManager()

    /// Return `true` if the platform host opened (or focused) a native OS window.
    public var onOpenWindow: (@MainActor (TepWindowOpenRequest) -> Bool)?
    /// Return `true` if the platform host closed a native OS window matching `id`.
    public var onDismissWindow: (@MainActor (String) -> Bool)?
    /// For a host whose windows each show the app's scenes for themselves, as Android's activities do: opens one for the
    /// scene with this ID and value, as JSON, also if there is one already when `isNew`. Each has a `TepHostWindow` with
    /// `close`, and `_sceneToShow`.
    public var onOpenScene: (@MainActor (_ id: String, _ value: String?, _ isNew: Bool) -> Bool)?
    /// While `onDismissWindow` is called: whether the window closes without asking.
    public private(set) var dismissesWithoutAsking = false
    private init() {}

    @discardableResult
    public func openWindow(_ request: TepWindowOpenRequest) -> Bool {
        onOpenWindow?(request) ?? false
    }

    @discardableResult
    public func dismissWindow(id: String) -> Bool {
        let before = dismissesWithoutAsking
        dismissesWithoutAsking = Self.dismissBehavior == .destructive
        defer { dismissesWithoutAsking = before }
        return onDismissWindow?(id) ?? false
    }

    static var dismissBehavior: DismissBehavior {
        TepAnimationContext.shared.currentTransaction?.dismissBehavior ?? .interactive
    }

    var opensWindows: Bool { onOpenWindow != nil || onOpenScene != nil }

    public func reset() {
        onOpenWindow = nil
        onOpenScene = nil
        onDismissWindow = nil
    }
}

/// What a test has of its own, so that others at the same time don't change its windows. Nil in apps.
enum _OwnWindows {
    @TaskLocal static var host: TepHostWindow?
    @TaskLocal static var links: TepPlatformIncomingURLCenter?
}

/// A window of the host, as what is in it sees it. A host makes one for each window, puts it into
/// the window's environment, and calls `didClose()` when the window is gone.
@MainActor
public final class TepHostWindow {
    /// What document commands and questions go through where the host has no such windows.
    static var shared: TepHostWindow { _OwnWindows.host ?? app }
    private static let app = TepHostWindow()
    static private(set) var open: [TepHostWindow] = []

    private let setTitle: @MainActor (String) -> Void
    let present: @MainActor () -> Void
    /// Whether the window has the size of its content, if that has only one. The host sets it.
    public var setFitsContent: @MainActor (Bool) -> Void = { _ in }
    /// Closes the window, also if the person can't. The host sets this one and the next two.
    public var close: (@MainActor (_ withoutAsking: Bool) -> Void)?
    /// Takes the window off the screen and brings it back, with all that is in it.
    public var setHidden: @MainActor (Bool) -> Void = { _ in }
    public var onTraitsChange: @MainActor (TepWindowTraits) -> Void = { _ in }
    /// Whether the app ends with this window, though it has others: the app's first scene is a `Window`.
    public internal(set) var endsApp = false
    /// Whether the app's main window was closed while others keep the app going. The app and its state are in that
    /// one, so it is only off the screen, without its views.
    public private(set) var isShut = false
    /// Set by the app whose main window this is: shows the views of its scene, or none if the window is shut.
    var onShut: (@MainActor () -> Void)?
    public private(set) var traits = TepWindowTraits() {
        didSet { if traits != oldValue { onTraitsChange(traits) } }
    }
    var sceneStyle = _WindowSceneStyle() {
        didSet { if sceneStyle != oldValue { updateTraits() } }
    }
    /// What views in the window say about it.
    var limits: [UUID: (WritableKeyPath<TepWindowTraits, Bool>, Bool)] = [:] {
        didSet { updateTraits() }
    }
    var makePlacement: ((WindowLayoutRoot, WindowPlacementContext) -> WindowPlacement)?
    var defaultPosition: UnitPoint?
    var resizeActions: [UUID: (Bool) -> Void] = [:]
    private var resizeEnd: Task<Void, Never>?
    let documentCommands = TepDocumentCommandBridge()
    /// The file it shows.
    var documentURL: URL?
    /// Asks about what isn't saved. Set by a document scene, as is `onStartOver`.
    var onCloses: (@MainActor (_ proceed: @escaping @MainActor () -> Void) -> Bool)?
    var onStartOver: (@MainActor () -> Void)?
    /// What views ask before the window closes. Each gets what to do if the person lets it go.
    var closeQuestions: [UUID: @MainActor (_ proceed: @escaping @MainActor () -> Void) -> Void] = [:]

    init() {
        setTitle = { _ in }
        present = {}
    }

    public init(setTitle: @escaping @MainActor (String) -> Void, present: @escaping @MainActor () -> Void) {
        self.setTitle = setTitle
        self.present = present
        Self.open.append(self)
    }

    var title = "" {
        didSet { if title != oldValue { setTitle(title) } }
    }

    private func updateTraits() {
        var traits = TepWindowTraits()
        // One view that forbids it is enough.
        for (limit, allows) in limits.values where !allows { traits[keyPath: limit] = false }
        traits.movesByBackground = sceneStyle.movesByBackground
        traits.staysAboveMainWindow = switch sceneStyle.level.kind {
        case .floating: true
        case .normal, .desktop: false
        case .automatic: sceneStyle.role.isAssociated ?? sceneStyle.isUtility
        }
        self.traits = traits
    }

    /// The size that the scene wants for a new window, if it says. `measure` gives that of the window for its content.
    public func placedSize(
        default size: CGSize, display: DisplayProxy, measure: @escaping @MainActor (ProposedViewSize) -> CGSize
    ) -> CGSize? {
        placed(default: size, frame: .zero, display: display, measure: measure).size
    }

    /// The same with the place, for a host that can put a window somewhere: its top left corner on the display,
    /// each way if the scene says. `frame` is how much larger the window is than its content.
    public func placed(
        default size: CGSize, frame: CGSize, display: DisplayProxy, measure: @escaping @MainActor (ProposedViewSize) -> CGSize
    ) -> (size: CGSize?, x: CGFloat?, y: CGFloat?) {
        let placement = makePlacement.map { makePlacement in
            let windows = Self.open.filter { $0 !== self && !$0.isShut }.map { WindowProxy(id: $0.sceneID, phase: .active) }
            return makePlacement(WindowLayoutRoot(measure: measure), WindowPlacementContext(defaultDisplay: display, windows: windows))
        }
        let own = placement.map { CGSize(width: $0.width ?? size.width, height: $0.height ?? size.height) }
        switch placement?.place ?? defaultPosition.map({ .unit($0) }) {
        case .point(let x, let y): return (own, x, y)
        case .unit(let point):
            let area = display.visibleRect, content = own ?? size
            return (
                own,
                area.minX + max(0, area.width - content.width - frame.width) * CGFloat(point.x),
                area.minY + max(0, area.height - content.height - frame.height) * CGFloat(point.y)
            )
        case .beside, nil: return (own, nil, nil)
        }
    }

    /// For the window's scene, if it has an ID.
    public internal(set) var sceneID: String?
    /// What it was opened with.
    var sceneValue: AnyHashable?

    /// For a host that is told when a person starts and stops resizing the window.
    public func isResizing(_ resizing: Bool) {
        for action in resizeActions.values { action(resizing) }
    }

    /// For one that isn't: to be called for each size that a person gives the window.
    public func isResized() {
        guard !resizeActions.isEmpty else { return }
        if let resizeEnd { resizeEnd.cancel() } else { for action in resizeActions.values { action(true) } }
        resizeEnd = Task { @MainActor [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(300))) != nil, let self else { return }
            resizeEnd = nil
            for action in resizeActions.values { action(false) }
        }
    }

    /// For a window that is about to close: whether it can. If not, the person is being asked
    /// about unsaved changes, and `proceed` is called if they let the window go.
    public func canClose(orLater proceed: @escaping @MainActor () -> Void) -> Bool {
        if let question = closeQuestions.first?.value {
            // The one that was answered is gone by then; there can be others.
            question { [weak self] in
                if self?.canClose(orLater: proceed) ?? true { proceed() }
            }
            return false
        }
        return onCloses?(proceed) ?? true
    }

    /// For a window that was hidden rather than closed, because other documents needed the app:
    /// it no longer shows its document.
    public func didHide() { documentURL = nil }

    /// Before such a window is shown again.
    public func startOver() { onStartOver?() }

    /// For a host to call instead of closing the window while others keep the app going. False if no app is in it,
    /// so that it can close.
    public func shut() -> Bool {
        guard let onShut else { return false }
        guard !isShut else { return true }
        isShut = true
        forgetContent()
        onShut()
        setHidden(true)
        return true
    }

    /// Shows it again if it is shut, with new views.
    func reopen() {
        guard isShut else { return present() }
        isShut = false
        onShut?()
        setHidden(false)
    }

    public func didClose() {
        Self.open.removeAll { $0 === self }
        onShut = nil
        forgetContent()
    }

    private func forgetContent() {
        documentURL = nil
        onCloses = nil
        onStartOver = nil
        closeQuestions = [:]
        resizeActions = [:]
        resizeEnd?.cancel()
        documentCommands.reset()
    }
}

// MARK: - Reactive App & Scene Hosting

@MainActor
public struct _AuxiliarySceneRegistration {
    public let id: String
    public let title: String
    public let kind: String
    public let defaultWidth: Double?
    public let defaultHeight: Double?
    public let makeView: @MainActor () -> AnyView
    /// The scene's own commands.
    var menus: [CommandMenuDescriptor] = []
    static let utilityKind = "utility"
    /// Of a window group whose windows each show a value.
    var valueType: Any.Type?
    var makeViewForValue: (@MainActor (AnyHashable) -> AnyView?)?
    /// Of the window that the app starts with.
    var firstValue: (@MainActor () -> AnyHashable?)?
    var launch = SceneLaunchBehavior.automatic
    /// Of the command that opens it. Nil unless the app said something, which can be that there is none.
    var shortcut: KeyboardShortcut??
    /// Whether the app removed that command.
    var isUnlisted = false
}

@MainActor
struct _CollectedScenes {
    /// Of the scene that the app starts with. The first one of the highest rank.
    var primaryView: AnyView?
    var primaryRank = Int.min
    var primaryID: String?
    var primaryTitle: String?
    /// Whether it is a `Window`, of which there is only one.
    var primaryIsSingle = false
    var primaryCommandMenus: [CommandMenuDescriptor] = []
    var alerts: [@MainActor (AnyView) -> AnyView] = []
    var primaryWidth: Double?
    var primaryHeight: Double?
    var auxiliaryByID: [String: _AuxiliarySceneRegistration] = [:]
    var settingsScene: _AuxiliarySceneRegistration?

    /// Takes the scene as the one that the app starts with, if it ranks higher: a window group or
    /// documents 2, a window 1, others less.
    mutating func offer(
        rank: Int, id: String? = nil, title: String? = nil, isSingle: Bool = false, menus: [CommandMenuDescriptor]? = nil,
        width: Double? = nil, height: Double? = nil, view: () -> AnyView
    ) {
        guard primaryView == nil || rank > primaryRank else { return }
        primaryView = view()
        (primaryRank, primaryID, primaryTitle, primaryIsSingle) = (rank, id, title, isSingle)
        if let menus { primaryCommandMenus = menus }
        (primaryWidth, primaryHeight) = (width, height)
    }

    /// Takes the scene that a window was opened for.
    mutating func show(_ scene: _AuxiliarySceneRegistration, value: AnyHashable?) {
        primaryView = nil
        offer(
            rank: 0, id: scene.id, title: scene.title, isSingle: scene.kind != "windowGroup", menus: scene.menus,
            width: scene.defaultWidth, height: scene.defaultHeight
        ) { value.flatMap { scene.makeViewForValue?($0) } ?? scene.makeView() }
        alerts = []
    }
}

@MainActor
protocol _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView?
    func _collectScenes(into collected: inout _CollectedScenes)
}

extension _SceneContentProvider {
    func _collectScenes(into collected: inout _CollectedScenes) {
        if collected.primaryView == nil, let v = _extractPrimarySceneView() {
            collected.offer(rank: 0) { v }
        }
    }
}

extension Scene {
    @MainActor
    func _resolvePrimarySceneView() -> AnyView? {
        if let provider = self as? any _SceneContentProvider {
            return provider._extractPrimarySceneView()
        }
        return body._resolvePrimarySceneView()
    }

    @MainActor
    func _collectAllScenes(into collected: inout _CollectedScenes) {
        if let provider = self as? any _SceneContentProvider {
            provider._collectScenes(into: &collected)
            return
        }
        if Body.self != Never.self {
            body._collectAllScenes(into: &collected)
        }
    }
}

extension Never: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? { nil }
}

extension WindowGroup: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? {
        commandMenus.isEmpty ? AnyView(content()) : AnyView(_CommandMenuHost(menus: commandMenus, content: AnyView(content())))
    }

    func _collectScenes(into collected: inout _CollectedScenes) {
        collected.offer(
            rank: 2, id: id, title: title, menus: commandMenus, width: defaultWindowWidth, height: defaultWindowHeight
        ) { AnyView(content()) }
        if let id, !id.isEmpty {
            let contentBuilder = content
            collected.auxiliaryByID[id] = _AuxiliarySceneRegistration(
                id: id,
                title: title ?? id,
                kind: "windowGroup",
                defaultWidth: defaultWindowWidth,
                defaultHeight: defaultWindowHeight,
                makeView: { AnyView(contentBuilder()) },
                menus: commandMenus,
                valueType: (Content.self as? any _ValueWindowContent.Type)?.valueType,
                makeViewForValue: { (contentBuilder() as? any _ValueWindowContent)?.showing($0) },
                firstValue: { (contentBuilder() as? any _ValueWindowContent)?.firstValue }
            )
        }
    }
}

/// A window's `.commands` above its content: a vertical stack marked `hostsCommandMenus` whose
/// first children are the menus (`.menu` nodes marked `isCommandMenu`), then the content.
/// Desktop hosts render the menus as a menu bar (WinUI `MenuBar`); others show menu buttons.
/// Groups for the same standard menu merge; menus go File, Edit, View, custom menus in
/// declaration order, Window, Help, as in SwiftUI.
public struct _CommandMenuHost: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let menus: [CommandMenuDescriptor]
    nonisolated(unsafe) public let content: AnyView

    nonisolated static func merged(_ menus: [CommandMenuDescriptor]) -> [(title: String, contents: [AnyView])] {
        var order: [String] = []
        var contents: [String: [AnyView]] = [:]
        for menu in menus {
            if contents[menu.title] == nil { order.append(menu.title); contents[menu.title] = [] }
            if let view = menu.content { contents[menu.title]!.append(view) }
        }
        let leading = ["File", "Edit", "View"], trailing = ["Window", "Help"]
        let rank: (String) -> Int = { title in
            if let i = leading.firstIndex(of: title) { return i }
            if let i = trailing.firstIndex(of: title) { return 100 + i }
            return 10
        }
        let sorted = order.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
        return sorted.map { (title: $0.element, contents: contents[$0.element] ?? []) }
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.spacing = 0
        props.hostsCommandMenus = true
        props.frame = FrameConstraints(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .vStack, properties: props))

        var children: [ViewNode] = []
        for (index, menu) in Self.merged(menus).enumerated() {
            let id = node.identity.appending(.slot(index))
            children.append(reconciler.reconcile(
                view: _CommandMenuView(title: menu.title, contents: menu.contents),
                existing: node.childrenByIdentity[id],
                identity: id,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            ))
        }
        let contentID = node.identity.appending(.slot(1000))
        children.append(reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[contentID],
            identity: contentID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        ))
        reconciler.attachChildren(children, to: node)
    }
}

/// One menu of a window's menu bar.
struct _CommandMenuView: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let title: String
    nonisolated(unsafe) let contents: [AnyView]

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.isCommandMenu = true
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .menu, properties: props))
        var children: [ViewNode] = []
        for (index, view) in contents.enumerated() {
            let id = node.identity.appending(.slot(index))
            children.append(reconciler.reconcile(
                view: view,
                existing: node.childrenByIdentity[id],
                identity: id,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            ))
        }
        reconciler.attachChildren(children, to: node)
    }
}

extension Window: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? {
        commandMenus.isEmpty ? AnyView(content()) : AnyView(_CommandMenuHost(menus: commandMenus, content: AnyView(content())))
    }

    func _collectScenes(into collected: inout _CollectedScenes) {
        collected.offer(
            rank: 1, id: id, title: title, isSingle: true, menus: commandMenus,
            width: defaultWindowWidth, height: defaultWindowHeight
        ) { AnyView(content()) }
        let contentBuilder = content
        collected.auxiliaryByID[id] = _AuxiliarySceneRegistration(
            id: id,
            title: title.isEmpty ? id : title,
            kind: "window",
            defaultWidth: defaultWindowWidth,
            defaultHeight: defaultWindowHeight,
            makeView: { AnyView(contentBuilder()) },
            menus: commandMenus
        )
    }
}

extension Settings: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? {
        AnyView(content())
    }

    func _collectScenes(into collected: inout _CollectedScenes) {
        collected.offer(rank: 0) { AnyView(content()) }
        let contentBuilder = content
        let reg = _AuxiliarySceneRegistration(
            id: Settings.sceneID,
            title: "Settings",
            kind: "settings",
            defaultWidth: defaultWindowWidth ?? 560,
            defaultHeight: defaultWindowHeight ?? 440,
            makeView: { AnyView(contentBuilder()) }
        )
        collected.settingsScene = reg
        collected.auxiliaryByID[Settings.sceneID] = reg
        if collected.auxiliaryByID["settings"] == nil {
            collected.auxiliaryByID["settings"] = reg
        }
    }
}

extension TupleScene: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? {
        var fallback: AnyView?
        for scene in repeat each scenes {
            if let view = scene._resolvePrimarySceneView() {
                if scene is any _PrimaryWindowScene {
                    return view
                }
                if fallback == nil {
                    fallback = view
                }
            }
        }
        return fallback
    }

    func _collectScenes(into collected: inout _CollectedScenes) {
        for scene in repeat each scenes {
            scene._collectAllScenes(into: &collected)
        }
    }
}

/// A scene whose windows all get the same environment values, and the same size to start with.
public struct _EnvironmentScene<Content: Scene>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let size: CGSize?
    let launch: SceneLaunchBehavior?
    let menus: [CommandMenuDescriptor]
    /// Whether the commands of the scenes in it are left out.
    var removesMenus = false
    var shortcut: KeyboardShortcut??
    let wrap: @MainActor (AnyView) -> AnyView

    public init(content: Content, size: CGSize? = nil, transform: @escaping @MainActor (inout EnvironmentValues) -> Void) {
        self.init(content: content, size: size, wrap: { AnyView(EnvironmentModifierView(content: $0, transform: transform)) })
    }

    init(
        content: Content, size: CGSize? = nil, launch: SceneLaunchBehavior? = nil, menus: [CommandMenuDescriptor] = [],
        wrap: (@MainActor (AnyView) -> AnyView)? = nil
    ) {
        self.content = content
        self.size = size
        self.launch = launch
        self.menus = menus
        self.wrap = wrap ?? { $0 }
    }

    private func apply(to view: AnyView) -> AnyView { wrap(view) }
}

public extension Scene {
    func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some Scene {
        _EnvironmentScene(content: self) { $0[keyPath: keyPath] = value }
    }

    func environment<T: AnyObject & Observable>(_ object: T?) -> some Scene {
        _EnvironmentScene(content: self) { $0[T.self] = object }
    }
}

extension _EnvironmentScene: _SceneContentProvider, _SceneTitleProvider {
    func _extractPrimarySceneView() -> AnyView? { content._resolvePrimarySceneView().map(apply) }
    func _extractPrimarySceneTitle() -> String? { content._resolvePrimarySceneTitle() }

    func _collectScenes(into collected: inout _CollectedScenes) {
        func wrap(_ scene: _AuxiliarySceneRegistration) -> _AuxiliarySceneRegistration {
            var forValue: (@MainActor (AnyHashable) -> AnyView?)?
            if let make = scene.makeViewForValue {
                forValue = { make($0).map(apply) }
            }
            return _AuxiliarySceneRegistration(
                id: scene.id, title: scene.title, kind: scene.kind,
                defaultWidth: size.map { Double($0.width) } ?? scene.defaultWidth,
                defaultHeight: size.map { Double($0.height) } ?? scene.defaultHeight,
                makeView: { apply(to: scene.makeView()) },
                menus: (removesMenus ? [] : scene.menus) + menus,
                valueType: scene.valueType,
                makeViewForValue: forValue,
                firstValue: scene.firstValue,
                launch: launch ?? scene.launch,
                shortcut: scene.shortcut ?? shortcut,
                isUnlisted: scene.isUnlisted || removesMenus
            )
        }
        var inner = _CollectedScenes()
        content._collectAllScenes(into: &inner)
        if removesMenus { inner.primaryCommandMenus = [] }
        // A window group without a name can't be opened again, and documents have their own command.
        if case .some(.some) = shortcut, inner.auxiliaryByID.isEmpty { _hasNoEffectYet("keyboardShortcut") }
        if let view = inner.primaryView {
            let boost = launch == .presented ? 10 : launch == .suppressed ? -10 : 0
            collected.offer(
                rank: inner.primaryRank + boost, id: inner.primaryID, title: inner.primaryTitle, isSingle: inner.primaryIsSingle,
                menus: inner.primaryCommandMenus + menus,
                width: size.map { Double($0.width) } ?? inner.primaryWidth,
                height: size.map { Double($0.height) } ?? inner.primaryHeight
            ) { apply(to: view) }
        }
        collected.alerts += inner.alerts
        collected.auxiliaryByID.merge(inner.auxiliaryByID.mapValues(wrap)) { _, new in new }
        if let settings = inner.settingsScene { collected.settingsScene = wrap(settings) }
    }
}

extension _EnvironmentScene: _PrimaryWindowScene where Content: _PrimaryWindowScene {}

@MainActor
protocol _PrimaryWindowScene {}

@MainActor
protocol _SceneTitleProvider {
    func _extractPrimarySceneTitle() -> String?
}

extension Scene {
    func _resolvePrimarySceneTitle() -> String? {
        if let provider = self as? _SceneTitleProvider {
            return provider._extractPrimarySceneTitle()
        }
        if Body.self == Never.self {
            return nil
        }
        return body._resolvePrimarySceneTitle()
    }
}

extension WindowGroup: _PrimaryWindowScene, _SceneTitleProvider {
    func _extractPrimarySceneTitle() -> String? {
        guard let t = title, !t.isEmpty else { return nil }
        return t
    }
}

extension Window: _SceneTitleProvider {
    func _extractPrimarySceneTitle() -> String? {
        title.isEmpty ? nil : title
    }
}

extension TupleScene: _SceneTitleProvider {
    func _extractPrimarySceneTitle() -> String? {
        for scene in repeat each scenes {
            if let t = scene._resolvePrimarySceneTitle(), !t.isEmpty {
                return t
            }
        }
        return nil
    }
}

/// Shows a document in a window of its own. An object, because two closures that return something
/// can't be compared, and an environment with one would never be the same as another.
@MainActor
final class _DocumentWindowOpener {
    private let open: @MainActor (AnyView) -> Bool

    init(_ open: @escaping @MainActor (AnyView) -> Bool) { self.open = open }

    func callAsFunction(_ view: AnyView) -> Bool { open(view) }
}

/// Persistent scene-window state backing `openWindow`, `openSettings`, and `dismissWindow`
/// inside an `AppSceneView`.
@MainActor
private final class _AppSceneWindowState {
    /// The windows there are, or what is shown in their place, by their own IDs: that of the scene,
    /// with a number or the value if the scene can have more.
    var openSheetSceneIDs: [String] = []
    var nativeOpenWindowIDs: Set<String> = []
    private var shown: [String: (scene: String, value: AnyHashable?)] = [:]
    var registrations: [String: _AuxiliarySceneRegistration] = [:]
    let openWindows = _OpenWindows()
    /// The scene of the main window, and whether that is its only window.
    var primary: (id: String?, isSingle: Bool) = (nil, false)
    /// What the app's own windows have as well: the menus, a size, and the actions that open windows.
    var menus: [CommandMenuDescriptor] = []
    /// Adds the commands that undo, and that open settings and windows, to a scene's own.
    var addStandardMenus: ([CommandMenuDescriptor]) -> [CommandMenuDescriptor] = { $0 }
    /// Updates what each open window shows, by the window.
    var updates: [String: @MainActor () -> Void] = [:]
    var title = ""
    var size: (width: Double?, height: Double?)
    private var documentCount = 0
    weak var reconciler: Reconciler?
    weak var node: ViewNode?

    private var mainWindow: TepHostWindow? { node?.environment.hostWindow }

    /// For what is in `window`, or in the main one.
    func addActions(to environment: inout EnvironmentValues, window: String? = nil) {
        let actions = actions(in: environment.hostWindow, window: window)
        environment.openWindow = actions.open
        environment.pushWindow = actions.push
        environment.dismissWindow = actions.dismiss
        environment.supportsMultipleWindows = TepPlatformWindowManager.shared.opensWindows
        environment.openWindows = openWindows
        environment.openSettings = openSettings
        if TepPlatformWindowManager.shared.onOpenScene == nil { environment.openDocumentWindow = documentOpener }
        environment.undoManager = (environment.hostWindow ?? .shared).documentCommands.undo.manager
    }

    /// The actions that depend on the window they are in.
    private struct WindowActions {
        weak var hostWindow: TepHostWindow?
        let open: OpenWindowAction
        let push: PushWindowAction
        let dismiss: DismissWindowAction
    }

    // These are made once: new closures are other ones to `SameInputs`, and then every view in the
    // window is evaluated whenever the scene is.
    private var windowActions: [String?: WindowActions] = [:]
    private lazy var openSettings = OpenSettingsAction { [weak self] in self?.open(id: TepSceneIDs.settings) }
    private lazy var documentOpener = _DocumentWindowOpener { [weak self] in self?.openDocument($0) ?? false }

    private func actions(in hostWindow: TepHostWindow?, window: String?) -> WindowActions {
        if let known = windowActions[window], known.hostWindow === hostWindow { return known }
        let made = WindowActions(
            hostWindow: hostWindow,
            open: OpenWindowAction { [weak self] id, value in self?.open(id: id, value: value) },
            push: PushWindowAction { [weak self, weak hostWindow] id, value in
                self?.open(id: id, value: value, inPlaceOf: hostWindow)
            },
            dismiss: DismissWindowAction { [weak self] id, value in
                guard let self else { return }
                if id == nil, value == nil, let window { close(window) } else { dismiss(id: id, value: value) }
            }
        )
        windowActions[window] = made
        return made
    }

    private func openDocument(_ view: AnyView) -> Bool {
        documentCount += 1
        let id = "document-\(documentCount)"
        let content = menus.isEmpty ? view : AnyView(_CommandMenuHost(menus: menus, content: view))
        let isOpen = TepPlatformWindowManager.shared.openWindow(TepWindowOpenRequest(
            id: id, title: title, kind: TepWindowOpenRequest.documentKind,
            defaultWidth: size.width, defaultHeight: size.height,
            makeRootView: { [weak self] in
                AnyView(_AuxiliaryWindowDismissInjector(
                    sceneID: id,
                    onDismiss: { _ = TepPlatformWindowManager.shared.dismissWindow(id: id) },
                    addActions: { self?.addActions(to: &$0) },
                    content: { content }
                ))
            }
        ))
        return isOpen
    }

    /// The scene that `id` and `value` mean.
    private func registration(id: String?, value: AnyHashable?) -> _AuxiliarySceneRegistration? {
        if let id { return registrations[id] }
        guard let value else { return nil }
        let type = type(of: value.base) as Any.Type
        return registrations.values.filter { $0.valueType == type }.min { $0.id < $1.id }
    }

    /// The window's scene, with the content for its value.
    func registration(ofWindow window: String) -> _AuxiliarySceneRegistration? {
        guard let scene = shown[window], let reg = registrations[scene.scene] else { return nil }
        return _AuxiliarySceneRegistration(
            id: window, title: reg.title, kind: reg.kind, defaultWidth: reg.defaultWidth, defaultHeight: reg.defaultHeight,
            makeView: { Self.content(of: reg, value: scene.value, menus: reg.menus) }
        )
    }

    private static func content(of reg: _AuxiliarySceneRegistration, value: AnyHashable?, menus: [CommandMenuDescriptor]) -> AnyView {
        let view = value.flatMap { reg.makeViewForValue?($0) } ?? reg.makeView()
        return menus.isEmpty ? view : AnyView(_CommandMenuHost(menus: menus, content: view))
    }

    /// What a window of its own shows, as the app is now. A window of the main one's group has the same menus.
    private func currentContent(of opened: _AuxiliarySceneRegistration, value: AnyHashable?) -> AnyView {
        let reg = registrations[opened.id] ?? opened
        let menus = reg.id == primary.id ? menus : reg.menus.isEmpty ? [] : addStandardMenus(reg.menus)
        return Self.content(of: reg, value: value, menus: menus)
    }

    private func windowID(of reg: _AuxiliarySceneRegistration, value: AnyHashable?) -> String {
        if let value {
            if let window = shown.first(where: { $0.value.scene == reg.id && $0.value.value == value })?.key { return window }
            return "\(reg.id) \(_SceneToShow.json(of: value) ?? String(describing: value.base))"
        }
        guard reg.kind == "windowGroup" else { return reg.id }
        return (1...).lazy.map { $0 == 1 ? reg.id : "\(reg.id) (\($0))" }.first { !nativeOpenWindowIDs.contains($0) } ?? reg.id
    }

    private func didClose(_ window: String) {
        nativeOpenWindowIDs.remove(window)
        windowActions[window] = nil
        updates[window] = nil
        shown[window] = nil
        updateOpenWindows()
    }

    func updateOpenWindows() {
        var scenes = Set(shown.values.map(\.scene))
        if let id = primary.id, mainWindow?.isShut != true { scenes.insert(id) }
        if openWindows.scenes != scenes { openWindows.scenes = scenes }
    }

    func open(id: String?, value: AnyHashable? = nil, inPlaceOf origin: TepHostWindow? = nil) {
        guard let reg = registration(id: id, value: value) else { return }
        if value == nil, reg.id == primary.id, primary.isSingle {
            if let mainWindow { return mainWindow.reopen() }
            if TepPlatformWindowManager.shared.onOpenWindow == nil { return dismissSheets() }
        }
        let opener = reg.kind == "settings" ? nil : TepPlatformWindowManager.shared.onOpenScene
        let isNew = value == nil && reg.kind == "windowGroup"
        if !isNew {
            let windows = opener == nil ? [mainWindow].compactMap(\.self) : TepHostWindow.open
            if let window = windows.first(where: { $0.sceneID == reg.id && $0.sceneValue == value }) { return window.reopen() }
        }
        if let opener {
            let json = value.flatMap(_SceneToShow.json)
            if value == nil || json != nil, opener(reg.id, json, isNew) { return }
        }
        let canonicalID = windowID(of: reg, value: value)
        shown[canonicalID] = (reg.id, value)
        defer { updateOpenWindows() }
        let request = TepWindowOpenRequest(
            id: canonicalID,
            title: reg.title,
            kind: reg.kind,
            defaultWidth: reg.defaultWidth,
            defaultHeight: reg.defaultHeight,
            makeRootView: { [weak self] in
                AnyView(
                    _AuxiliaryWindowDismissInjector(
                        sceneID: canonicalID,
                        onDismiss: { [weak self] in self?.close(canonicalID) },
                        addActions: { [weak self] in
                            $0.hostWindow?.sceneID = reg.id
                            $0.hostWindow?.sceneValue = value
                            self?.addActions(to: &$0, window: canonicalID)
                        },
                        onUpdate: { [weak self] in self?.updates[canonicalID] = $0 },
                        content: { [weak self] in self?.currentContent(of: reg, value: value) ?? reg.makeView() }
                    )
                )
            },
            onDidClose: { [weak self] in
                self?.didClose(canonicalID)
                origin?.setHidden(false)
            }
        )
        if TepPlatformWindowManager.shared.openWindow(request) {
            nativeOpenWindowIDs.insert(canonicalID)
            origin?.setHidden(true)
            return
        }
        if !openSheetSceneIDs.contains(canonicalID) {
            openSheetSceneIDs.append(canonicalID)
            scheduleReconcile()
        }
    }

    private func dismissSheets() {
        for window in openSheetSceneIDs { close(window) }
    }

    /// Closes one window. One that asks first may stay.
    func close(_ window: String) {
        if nativeOpenWindowIDs.contains(window), TepPlatformWindowManager.shared.dismissWindow(id: window) {
            didClose(window)
        }
        if let index = openSheetSceneIDs.firstIndex(of: window) {
            openSheetSceneIDs.remove(at: index)
            didClose(window)
            scheduleReconcile()
        }
    }

    /// Closes the windows of a scene, or those that show a value. With neither, the main window, or
    /// what is shown over it.
    func dismiss(id: String?, value: AnyHashable? = nil) {
        guard id != nil || value != nil else {
            if let last = openSheetSceneIDs.last { return close(last) }
            closeMain()
            return
        }
        let scene = id.map { registrations[$0]?.id ?? $0 }
        for (window, what) in shown where (scene == nil || what.scene == scene) && (value == nil || what.value == value) {
            close(window)
        }
        if TepPlatformWindowManager.shared.onOpenScene != nil {
            for window in TepHostWindow.open
            where window !== mainWindow && (scene == nil || window.sceneID == scene) && (value == nil || window.sceneValue == value) {
                window.close?(TepPlatformWindowManager.dismissBehavior == .destructive)
            }
        }
        let isMain = value == nil ? scene == primary.id : (scene ?? primary.id) == primary.id && mainWindow?.sceneValue == value
        if isMain { closeMain() }
    }

    func closeMain() {
        mainWindow?.close?(TepPlatformWindowManager.dismissBehavior == .destructive)
    }

    private func scheduleReconcile() {
        if let node {
            node.markDirty()
            reconciler?.flushIfNeeded()
        }
    }
}

private struct _AuxiliaryWindowDismissInjector: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let sceneID: String
    let onDismiss: @MainActor () -> Void
    let addActions: @MainActor (inout EnvironmentValues) -> Void
    /// Gets what updates the content.
    var onUpdate: @MainActor (@escaping @MainActor () -> Void) -> Void = { _ in }
    let content: @MainActor () -> AnyView

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var childEnv = environment
        addActions(&childEnv)
        environment.hostWindow?.documentCommands.undo.reconciler = reconciler
        childEnv.dismiss = DismissAction(onDismiss)
        let id = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content(),
            existing: node.childrenByIdentity[id],
            identity: id,
            environment: childEnv,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            _reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
        let nodeID = node.nodeID
        onUpdate { [weak reconciler] in reconciler?.enqueueDirtyNodeFromAnyThread(nodeID) }
    }
}

private struct _AuxiliarySceneSheetView: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let base: AnyView
    let registration: _AuxiliarySceneRegistration?
    let onDismiss: @MainActor () -> Void
    let addActions: @MainActor (inout EnvironmentValues) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        if let registration {
            props.title = registration.title
            props.isPresented = true
            props.windowSceneID = registration.id
            if let w = registration.defaultWidth, let h = registration.defaultHeight {
                props.frame = FrameConstraints(width: w, height: h)
            }
        } else {
            props.isPresented = false
        }
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .sheet, properties: props),
            action: onDismiss
        )

        var children: [ViewNode] = []
        let baseID = node.identity.appending(.slot(0))
        let baseNode = reconciler.reconcile(
            view: base,
            existing: node.childrenByIdentity[baseID],
            identity: baseID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        children.append(baseNode)

        if let registration {
            var sheetEnv = environment
            sheetEnv.dismiss = DismissAction(onDismiss)
            addActions(&sheetEnv)
            let sheetID = node.identity.appending(.slot(1))
            let sheetNode = reconciler.reconcile(
                view: registration.makeView().id(registration.id),
                existing: node.childrenByIdentity[sheetID],
                identity: sheetID,
                environment: sheetEnv,
                modifiers: ModifierContext(),
                parent: node
            )
            children.append(sheetNode)
        }
        reconciler.attachChildren(children, to: node)
    }
}

/// Reconcilable root view that hosts a SwiftUI `App` struct so `@State`, `@StateObject`,
/// `@ObservedObject`, `@AppStorage`, `@SceneStorage`, and `@Observable` properties declared on
/// the `App` persist across renders and re-evaluate `app.body` whenever mutated.
///
/// Also indexes secondary `Window(id:)`, `Settings`, and keyed `WindowGroup(id:)` scenes so
/// `@Environment(\.openWindow)`, `@Environment(\.openSettings)`, and `@Environment(\.dismissWindow)`
/// open native desktop windows (when `TepPlatformWindowManager` is wired) or native sheets.
public struct AppSceneView<A: App>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let app: A
    private var shared: _SharedApp?

    public init(_ app: A = A()) { self.init(app, shared: nil) }

    init(_ app: A, shared: _SharedApp?) {
        (self.app, self.shared) = (app, shared)
        TepApplicationDelegates.shared.finishLaunching()
    }

    /// The commands that open the app's other windows, in the menus that macOS has them in. Without a shortcut they are
    /// only there if the app has menus anyway, and other windows can be open beside this one.
    private func windowCommands(
        of collected: _CollectedScenes, hasMenus: Bool, state: _AppSceneWindowState
    ) -> [CommandMenuDescriptor] {
        let listsAll = hasMenus && TepPlatformWindowManager.shared.opensWindows
        let scenes = collected.auxiliaryByID.values
            .filter { $0.kind != "settings" && !$0.isUnlisted }
            .sorted { ($0.title, $0.id) < ($1.title, $1.id) }
        return scenes.compactMap { scene in
            let id = scene.id, isGroup = scene.kind == "windowGroup", shortcut = scene.shortcut ?? nil
            guard shortcut != nil || (listsAll && id != collected.primaryID && scene.valueType == nil) else { return nil }
            let isUtility = scene.kind == _AuxiliarySceneRegistration.utilityKind
            let title = isGroup ? "New \(scene.title) Window" : isUtility ? "Show \(scene.title)" : scene.title
            let placement: CommandGroupPlacement = isGroup ? .newItem : isUtility ? .sidebar : .singleWindowList
            let button = isUtility ? AnyView(WindowVisibilityToggle(windowID: id)) : AnyView(Button(title) { [weak state] in state?.open(id: id) })
            return CommandMenuDescriptor(
                title: placement.menuTitle,
                items: [MenuCommandItem(
                    title: title, shortcut: shortcut.map { KeyboardShortcutDescriptor(key: String($0.key.character), modifiers: $0.modifiers) })],
                placement: placement,
                content: AnyView(button.keyboardShortcut(shortcut)),
                isStandard: true
            )
        }
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        shared?.follow(from: node)
        reconciler.installDynamicProperties(of: app, into: shared?.node ?? node, environment: environment)

        let windowState: _AppSceneWindowState
        let isStarting = node.stateBackings[100] == nil
        if let existing = node.stateBackings[100] as? _AppSceneWindowState {
            windowState = existing
        } else {
            let created = _AppSceneWindowState()
            node.stateBackings[100] = created
            windowState = created
        }
        windowState.reconciler = reconciler
        windowState.node = node

        var sceneEnv = environment
        windowState.addActions(to: &sceneEnv)
        (environment.hostWindow ?? .shared).documentCommands.undo.reconciler = reconciler
        let outer = _CommandsEnvironment.current
        _CommandsEnvironment.current = sceneEnv
        defer { _CommandsEnvironment.current = outer }

        let nodeID = node.nodeID
        var collected: _CollectedScenes = ObservationBridge.track {
            var bucket = _CollectedScenes()
            app.body._collectAllScenes(into: &bucket)
            return bucket
        } onChange: { [weak reconciler] in
            reconciler?.enqueueDirtyNodeFromAnyThread(nodeID)
        }
        if let wanted = environment._sceneToShow, let scene = collected.auxiliaryByID[wanted.id] {
            let value = wanted.value(as: scene.valueType)
            collected.show(scene, value: value)
            environment.hostWindow?.sceneValue = value
            sceneEnv.dismiss = DismissAction { [weak windowState] in windowState?.closeMain() }
        } else if isStarting {
            environment.hostWindow?.sceneValue = collected.primaryID.flatMap { collected.auxiliaryByID[$0]?.firstValue?() }
        }
        windowState.registrations = collected.auxiliaryByID
        windowState.primary = (collected.primaryID, collected.primaryIsSingle)
        windowState.openWindows.title = { [weak windowState] in windowState?.registrations[$0]?.title }
        // One that was only chosen to be shown first is not what the app is.
        environment.hostWindow?.endsApp = collected.primaryIsSingle && collected.primaryRank < 5
        environment.hostWindow?.sceneID = collected.primaryID
        environment.hostWindow?.onShut = { [weak windowState] in
            windowState?.updateOpenWindows()
            windowState?.node?.markDirty()
        }
        let isShut = environment.hostWindow?.isShut == true
        if isStarting {
            windowState.updateOpenWindows()
            let others = collected.auxiliaryByID.values.filter { $0.launch == .presented && $0.id != collected.primaryID }
            if !others.isEmpty, TepPlatformWindowManager.shared.onOpenWindow != nil {
                // Once the main window is there.
                Task { @MainActor [weak windowState] in
                    for scene in others.sorted(by: { $0.id < $1.id }) { windowState?.open(id: scene.id) }
                }
            }
        }

        var settingsMenus: [CommandMenuDescriptor] = []
        if let settings = collected.settingsScene, !settings.isUnlisted {
            let shortcut = settings.shortcut ?? KeyboardShortcut(",")
            let settingsItemView = AnyView(
                Button("Settings…") { [weak windowState] in
                    windowState?.open(id: TepSceneIDs.settings)
                }
                .keyboardShortcut(shortcut)
            )
            settingsMenus.append(
                CommandMenuDescriptor(
                    title: CommandGroupPlacement.appSettings.menuTitle,
                    items: [
                        MenuCommandItem(
                            title: "Settings…",
                            shortcut: shortcut.map { KeyboardShortcutDescriptor(key: String($0.key.character), modifiers: $0.modifiers) },
                            role: "settings"
                        )
                    ],
                    placement: .appSettings,
                    content: settingsItemView,
                    isStandard: true
                )
            )
        }
        windowState.addStandardMenus = { [weak windowState, collected] own in
            guard let windowState else { return own }
            var menus = own + settingsMenus
            if !own.isEmpty { menus.append(_UndoMenuItems.descriptor) }
            return CommandMenuDescriptor.resolved(menus + windowCommands(of: collected, hasMenus: !menus.isEmpty, state: windowState))
        }
        let menus = windowState.addStandardMenus(collected.primaryCommandMenus)

        windowState.menus = menus
        if !menus.isEmpty {
            FocusedValuesStore.shared.addReader(node)
        }
        windowState.size = (collected.primaryWidth, collected.primaryHeight)
        windowState.updates.values.forEach { $0() }
        let basePrimary = collected.alerts.reduce(collected.primaryView ?? AnyView(EmptyView())) { $1($0) }
        let primaryHost: AnyView = isShut
            ? AnyView(EmptyView())
            : menus.isEmpty
            ? basePrimary
            : AnyView(_CommandMenuHost(menus: menus, content: basePrimary))

        let rootView: AnyView
        if collected.auxiliaryByID.isEmpty {
            rootView = primaryHost
        } else {
            let activeReg = windowState.openSheetSceneIDs.last.flatMap { windowState.registration(ofWindow: $0) }
            let activeID = activeReg?.id
            rootView = AnyView(
                _AuxiliarySceneSheetView(
                    base: primaryHost,
                    registration: activeReg,
                    onDismiss: { [weak windowState] in
                        if let activeID { windowState?.close(activeID) }
                    },
                    addActions: { [weak windowState] in windowState?.addActions(to: &$0, window: activeID) }
                )
            )
        }

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: rootView,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: sceneEnv,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(
                into: node,
                reconciler: reconciler,
                environment: node.environment,
                modifiers: modifiers
            )
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

public extension App {
    /// Wraps this `App` in a reactive `AppSceneView` suitable for mounting in a `Reconciler`
    /// or platform host session.
    func makeRootView() -> AppSceneView<Self> {
        AppSceneView(self)
    }

    /// Standard SwiftUI `@main` entry point.
    ///
    /// Registers `Self` with `TepAppLauncher` and invokes the installed platform runner
    /// (auto-bootstrapping `GTK4AppHost` on Linux when `TepGTK` is linked and a display is
    /// available), or performs a single headless mount on `MockBackend` when running headless
    /// or inside unit tests.
    static func main() {
        let appInstance = Self()
        TepApplicationDelegates.shared.finishLaunching()
        let sceneTitle = TepAppLauncher.primaryTitle(of: appInstance) ?? appInstance.body._resolvePrimarySceneTitle()
        TepAppLauncher.register(Self.self, title: sceneTitle)
        TepAppLauncher.primaryWindowSize = TepAppLauncher.primaryWindowSize(of: appInstance)
        let title = sceneTitle ?? TepAppLauncher.appName ?? TepAppLauncher.registeredAppTitle ?? String(describing: Self.self)
        let factory: @MainActor () -> AnyView = {
            AnyView(AppSceneView(Self()))
        }
        if TepAppLauncher.runner == nil && TepAppLauncher.shouldAutoBootstrapPlatformRunner {
            _ = TepAppLauncher.bootstrapDefaultLauncherIfAvailable()
        }
        if let runner = TepAppLauncher.runner {
            runner(factory, title)
        } else {
            let backend = MockBackend(autoFlush: true)
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(app: appInstance)
        }
    }
}

/// Pluggable launcher & active-app registry backing `App.main()` and generic C-ABI hosts.
@MainActor
public enum TepAppLauncher {
    public static var runner: (@MainActor (_ rootFactory: @escaping @MainActor () -> AnyView, _ title: String) -> Void)?
    public private(set) static var registeredAppFactory: (@MainActor () -> AnyView)?
    /// The same app for each window.
    public private(set) static var _sharedAppFactory: (@MainActor () -> AnyView)?
    public private(set) static var registeredAppTitle: String?
    /// What the app is called in its windows, unless they have titles. Set before the app starts.
    public static var appName: String?
    /// The `.defaultSize` of the app's main window, for the runner.
    public internal(set) static var primaryWindowSize: CGSize?

    static func primaryTitle<A: App>(of app: A) -> String? {
        var scenes = _CollectedScenes()
        app.body._collectAllScenes(into: &scenes)
        return scenes.primaryTitle.flatMap { $0.isEmpty ? nil : $0 }
    }

    public static func primaryWindowSize<A: App>(of app: A) -> CGSize? {
        var scenes = _CollectedScenes()
        app.body._collectAllScenes(into: &scenes)
        guard let width = scenes.primaryWidth, let height = scenes.primaryHeight else { return nil }
        return CGSize(width: width, height: height)
    }

    /// Returns `true` when `App.main()` should auto-bootstrap the linked desktop runner
    /// (for example `GTK4AppHost` on Linux). Disabled under `TEPUI_HEADLESS=1` or test runners.
    public static var shouldAutoBootstrapPlatformRunner: Bool {
        let env = ProcessInfo.processInfo.environment
        if env["TEPUI_HEADLESS"] == "1" { return false }
        if env["XCTestConfigurationFilePath"] != nil { return false }
        if let exe = CommandLine.arguments.first {
            if exe.hasSuffix(".xctest") || exe.contains("test-runner") || exe.contains("TepCoreTests") {
                return false
            }
        }
        #if os(Linux)
        if (env["DISPLAY"] ?? "").isEmpty && (env["WAYLAND_DISPLAY"] ?? "").isEmpty {
            return false
        }
        #endif
        return true
    }

    /// Invokes the weak-linked platform launcher bootstrapper (e.g. `TepGTK`'s
    /// `tepui_gtk4_bootstrap_launcher`) if present in the current binary.
    @discardableResult
    public static func bootstrapDefaultLauncherIfAvailable() -> Bool {
        tepui_runtime_bootstrap_default_launcher() != 0
    }

    public static func register<A: App>(_ appType: A.Type, title: String? = nil) {
        registeredAppTitle = title ?? appName ?? String(describing: appType)
        registeredAppFactory = {
            AnyView(AppSceneView(appType.init()))
        }
        _sharedAppFactory = { AnyView(_SharedApp.view { appType.init() }) }
    }

    public static func reset() {
        runner = nil
        registeredAppFactory = nil
        _sharedAppFactory = nil
        registeredAppTitle = nil
    }
}

public extension Reconciler {
    /// Mounts a SwiftUI `App` reactively so `@State`, `@StateObject`, `@AppStorage`, and
    /// `@Observable` properties on the `App` struct drive live scene re-renders.
    func mount<A: App>(app: A) {
        mount(AppSceneView(app))
    }
}
