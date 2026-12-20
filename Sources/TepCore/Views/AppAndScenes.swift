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

    nonisolated public init(title: String, items: [MenuCommandItem], placement: CommandGroupPlacement? = nil, content: AnyView? = nil) {
        self.title = title
        self.items = items
        self.placement = placement
        self.content = content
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
        body.asCommandDescriptors()
    }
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
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [] }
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

    nonisolated public init(
        _ title: String? = nil,
        id: String? = nil,
        @ViewBuilder content: @escaping @MainActor () -> Content
    ) {
        self.title = title
        self.id = id
        self.content = content
        self.commandMenus = []
    }

    public func commands(_ menus: [CommandMenuDescriptor]) -> WindowGroup<Content> {
        var copy = self
        copy.commandMenus.append(contentsOf: menus)
        return copy
    }

    public func commands<C: Commands>(@CommandsBuilder _ builder: () -> C) -> WindowGroup<Content> {
        commands(builder().asCommandDescriptors())
    }

    /// Mounts this window scene's root view into a `Reconciler`.
    public func mount(into reconciler: Reconciler) {
        reconciler.mount(content())
    }
}

public struct Settings<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let content: @MainActor () -> Content

    nonisolated public init(@ViewBuilder content: @escaping @MainActor () -> Content) {
        self.content = content
    }
}

public struct Window<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let id: String
    public let content: @MainActor () -> Content

    nonisolated public init(_ title: String, id: String, @ViewBuilder content: @escaping @MainActor () -> Content) {
        self.title = title
        self.id = id
        self.content = content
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
    case help

    /// The standard menu a group's commands appear in.
    nonisolated public var menuTitle: String {
        switch self {
        case .appInfo, .appSettings, .appVisibility, .appTermination,
             .newItem, .saveItem, .importExport, .printItem:
            return "File"
        case .undoRedo, .pasteboard, .textEditing, .textFormatting:
            return "Edit"
        case .toolbar, .sidebar:
            return "View"
        case .windowSize, .windowList:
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

    nonisolated public init(replacing placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.content = addition()
    }

    nonisolated public init(after placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.content = addition()
    }

    nonisolated public init(before placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.content = addition()
    }

    public func asDescriptor() -> CommandMenuDescriptor {
        let menu = CommandMenu(placement.menuTitle) { content }.asDescriptor()
        return CommandMenuDescriptor(title: menu.title, items: menu.items, placement: placement, content: menu.content)
    }
}

extension CommandGroup: Commands {
    public typealias Body = Never
    public var body: Never { fatalError() }
    public func asCommandDescriptors() -> [CommandMenuDescriptor] { [asDescriptor()] }
}

public extension Scene {
    func defaultSize(width: CGFloat, height: CGFloat) -> Self {
        _ = (width, height)
        return self
    }

    func defaultSize(_ size: CGSize) -> Self {
        _ = size
        return self
    }
}

@MainActor
public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Self.Body { get }
    nonisolated init()
}

// MARK: - Reactive App & Scene Hosting

@MainActor
protocol _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView?
}

extension Scene {
    @MainActor
    func _resolvePrimarySceneView() -> AnyView? {
        if let provider = self as? any _SceneContentProvider {
            return provider._extractPrimarySceneView()
        }
        return body._resolvePrimarySceneView()
    }
}

extension Never: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? { nil }
}

extension WindowGroup: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? {
        commandMenus.isEmpty ? AnyView(content()) : AnyView(_CommandMenuHost(menus: commandMenus, content: AnyView(content())))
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
        AnyView(content())
    }
}

extension Settings: _SceneContentProvider {
    func _extractPrimarySceneView() -> AnyView? {
        AnyView(content())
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
}

@MainActor
private protocol _PrimaryWindowScene {}

@MainActor
private protocol _SceneTitleProvider {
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

/// Reconcilable root view that hosts a SwiftUI `App` struct so `@State`, `@StateObject`,
/// `@ObservedObject`, `@AppStorage`, `@SceneStorage`, and `@Observable` properties declared on
/// the `App` persist across renders and re-evaluate `app.body` whenever mutated.
public struct AppSceneView<A: App>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let app: A

    public init(_ app: A = A()) {
        self.app = app
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        reconciler.installDynamicProperties(of: app, into: node, environment: environment)

        let nodeID = node.nodeID
        let rootView: AnyView = ObservationBridge.track {
            app.body._resolvePrimarySceneView() ?? AnyView(EmptyView())
        } onChange: { [weak reconciler] in
            reconciler?.enqueueDirtyNodeFromAnyThread(nodeID)
        }

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: rootView,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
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
        let sceneTitle = appInstance.body._resolvePrimarySceneTitle()
        TepAppLauncher.register(Self.self, title: sceneTitle)
        let title = sceneTitle ?? TepAppLauncher.registeredAppTitle ?? String(describing: Self.self)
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
    public private(set) static var registeredAppTitle: String?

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
        registeredAppTitle = title ?? String(describing: appType)
        registeredAppFactory = {
            AnyView(AppSceneView(appType.init()))
        }
    }

    public static func reset() {
        runner = nil
        registeredAppFactory = nil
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
