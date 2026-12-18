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

@MainActor
public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Self.Body { get }
    init()
}
