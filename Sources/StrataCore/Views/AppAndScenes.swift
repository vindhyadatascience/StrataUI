// Desktop-first SwiftUI App, Scene, WindowGroup, Settings, Commands, and KeyboardShortcut types.

// MARK: - KeyEquivalent & KeyboardShortcut

public struct KeyEquivalent: Equatable, Hashable, Sendable, ExpressibleByExtendedGraphemeClusterLiteral {
    public let character: Character

    public init(_ character: Character) {
        self.character = character
    }

    public init(extendedGraphemeClusterLiteral value: Character) {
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
}

public struct KeyboardShortcut: Equatable, Hashable, Sendable {
    public let key: KeyEquivalent
    public let modifiers: EventModifiers

    public init(_ key: KeyEquivalent, modifiers: EventModifiers = .command) {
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

    public init(title: String, shortcut: KeyboardShortcutDescriptor? = nil, role: String? = nil) {
        self.title = title
        self.shortcut = shortcut
        self.role = role
    }
}

public struct CommandMenuDescriptor: Equatable, Sendable {
    public let title: String
    public let items: [MenuCommandItem]

    public init(title: String, items: [MenuCommandItem]) {
        self.title = title
        self.items = items
    }
}

/// SwiftUI-compatible `CommandMenu` builder for declarative desktop menu bar items.
@MainActor
public struct CommandMenu<Content: View> {
    public let title: String
    public let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public func asDescriptor() -> CommandMenuDescriptor {
        let entries = _extractEntries(from: content)
        let items = entries.compactMap { entry -> MenuCommandItem? in
            guard !entry.title.isEmpty else { return nil }
            return MenuCommandItem(title: entry.title)
        }
        return CommandMenuDescriptor(title: title, items: items)
    }
}

@resultBuilder
@MainActor
public enum CommandsBuilder {
    public static func buildBlock(_ menus: CommandMenuDescriptor...) -> [CommandMenuDescriptor] {
        menus
    }

    public static func buildExpression<Content: View>(_ menu: CommandMenu<Content>) -> CommandMenuDescriptor {
        menu.asDescriptor()
    }

    public static func buildExpression(_ descriptor: CommandMenuDescriptor) -> CommandMenuDescriptor {
        descriptor
    }
}

// MARK: - Scenes & App Protocol

@MainActor
public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder var body: Self.Body { get }
}

extension Never: Scene {}

@resultBuilder
@MainActor
public enum SceneBuilder {
    public static func buildBlock<S: Scene>(_ scene: S) -> S {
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

    public init(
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

    public func commands(@CommandsBuilder _ builder: () -> [CommandMenuDescriptor]) -> WindowGroup<Content> {
        commands(builder())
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

    public init(@ViewBuilder content: @escaping @MainActor () -> Content) {
        self.content = content
    }
}

public struct Window<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let id: String
    public let content: @MainActor () -> Content

    public init(_ title: String, id: String, @ViewBuilder content: @escaping @MainActor () -> Content) {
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
}

@MainActor
public struct CommandGroup<Content: View> {
    public let placement: CommandGroupPlacement
    public let content: Content

    public init(replacing placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.content = addition()
    }

    public init(after placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.content = addition()
    }

    public init(before placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.content = addition()
    }

    public func asDescriptor() -> CommandMenuDescriptor {
        CommandMenu(placement.rawValue) { content }.asDescriptor()
    }
}

public extension CommandsBuilder {
    static func buildExpression<Content: View>(_ group: CommandGroup<Content>) -> CommandMenuDescriptor {
        group.asDescriptor()
    }
}

@MainActor
public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Self.Body { get }
    init()
}
