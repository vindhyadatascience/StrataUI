// More modifiers of scenes, and more ways to write tables.

import Foundation

// MARK: Scenes

/// Watches a value for as long as the app runs, whatever windows are open.
struct _WatchingScene<Content: Scene>: Scene, _SceneContentProvider, _SceneTitleProvider {
    var body: Never { fatalError() }

    let content: Content
    let watch: @MainActor (AnyView) -> AnyView

    func _extractPrimarySceneView() -> AnyView? { content._resolvePrimarySceneView() }
    func _extractPrimarySceneTitle() -> String? { content._resolvePrimarySceneTitle() }

    func _collectScenes(into collected: inout _CollectedScenes) {
        content._collectAllScenes(into: &collected)
        collected.alerts.append(watch)
    }
}

extension _WatchingScene: _PrimaryWindowScene where Content: _PrimaryWindowScene {}

extension Scene {
    public func onChange<V: Equatable>(
        of value: V, initial: Bool = false, _ action: @escaping @MainActor (_ oldValue: V, _ newValue: V) -> Void
    ) -> some Scene {
        _WatchingScene(content: self) { AnyView($0.onChange(of: value, initial: initial, action)) }
    }

    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping @MainActor () -> Void) -> some Scene {
        _WatchingScene(content: self) { AnyView($0.onChange(of: value, initial: initial, action)) }
    }

    public func onChange<V: Equatable>(of value: V, perform action: @escaping @MainActor (_ newValue: V) -> Void) -> some Scene {
        _WatchingScene(content: self) { AnyView($0.onChange(of: value, perform: action)) }
    }

    public func environmentObject<T: ObservableObject>(_ object: T) -> some Scene {
        _EnvironmentScene(content: self, wrap: { AnyView($0.environmentObject(object)) })
    }

    /// Leaves out the commands of these scenes. The host's own menus stay.
    public func commandsRemoved() -> some Scene {
        var scene = _EnvironmentScene(content: self)
        scene.removesMenus = true
        return scene
    }

    public func commandsReplaced<C: Commands>(@CommandsBuilder content: () -> C) -> some Scene {
        var scene = _EnvironmentScene(content: self, menus: content().asCommandDescriptors())
        scene.removesMenus = true
        return scene
    }

    /// Work that the system starts while the app isn't used. Hosts don't start any yet.
    public func backgroundTask<D: Sendable, R: Sendable>(
        _ task: BackgroundTask<D, R>, action: @escaping @Sendable (D) async -> R
    ) -> some Scene {
        _hasNoEffectYet()
        return self
    }

    /// The shortcut of the command that opens the window, or another one of a window group with a name. The command is
    /// in a menu of the app's first window, and the shortcut works there.
    public func keyboardShortcut(
        _ key: KeyEquivalent, modifiers: EventModifiers = .command, localization: KeyboardShortcut.Localization = .automatic
    ) -> some Scene {
        keyboardShortcut(KeyboardShortcut(key, modifiers: modifiers))
    }

    /// Nil takes the shortcut away that settings have by themselves.
    public func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> some Scene {
        var scene = _EnvironmentScene(content: self)
        scene.shortcut = .some(shortcut)
        return scene
    }

    /// There are no such overlays here.
    public func persistentSystemOverlays(_ visibility: Visibility) -> some Scene { self }
}

public struct BackgroundTask<Request: Sendable, Response: Sendable>: Sendable {
    let name: String
}

extension BackgroundTask where Request == Void, Response == Void {
    public static func appRefresh(_ identifier: String) -> BackgroundTask { BackgroundTask(name: identifier) }
    public static func urlSession(_ identifier: String) -> BackgroundTask { BackgroundTask(name: identifier) }
}

extension WindowGroup {
    @_disfavoredOverload
    nonisolated public init(_ titleKey: LocalizedStringKey, id: String? = nil, makeContent: @escaping @MainActor () -> Content) {
        self.init(titleKey, id: id, content: makeContent)
    }
}

extension MenuBarExtra where Label == TepCore.Label<Text, Image> {
    nonisolated public init(
        _ titleKey: LocalizedStringKey, systemImage: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(titleKey.stringValue, systemImage: systemImage, isInserted: isInserted, content: content)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, systemImage: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(String(title), systemImage: systemImage, content: content)
        self.isInserted = isInserted
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, image: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(titleKey.stringValue, image: image, content: content)
        self.isInserted = isInserted
    }
}

// MARK: Tables

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
/// The comparators of `String.StandardComparator` that Foundation has on Apple's systems only.
public struct _LocalizedComparator: SortComparator, Sendable {
    public var order: SortOrder = .forward
    /// Whether numbers in the text are compared as numbers, as in a list of files.
    let isStandard: Bool

    public func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let result = isStandard
            ? lhs.compare(rhs, options: [.caseInsensitive, .numeric, .widthInsensitive], range: nil, locale: Locale.current)
            : lhs.compare(rhs, options: [], range: nil, locale: Locale.current)
        // Texts that differ only in their case still have an order.
        let decided = result == .orderedSame && isStandard ? lhs.compare(rhs) : result
        guard order == .reverse else { return decided }
        return decided == .orderedAscending ? .orderedDescending : decided == .orderedDescending ? .orderedAscending : .orderedSame
    }
}

extension SortComparator where Self == _LocalizedComparator {
    public static var localizedStandard: _LocalizedComparator { _LocalizedComparator(isStandard: true) }
    public static var localized: _LocalizedComparator { _LocalizedComparator(isStandard: false) }
}
#endif

extension TableColumn {
    nonisolated public init<C: SortComparator>(
        _ titleKey: LocalizedStringKey, value keyPath: KeyPath<RowValue, String>, comparator: C
    ) where C.Compared == String {
        self.init(titleKey.stringValue, value: keyPath, comparator: comparator)
    }

    @_disfavoredOverload
    nonisolated public init<C: SortComparator>(
        _ title: String, value keyPath: KeyPath<RowValue, String>, comparator: C
    ) where C.Compared == String {
        nonisolated(unsafe) let path = keyPath
        self.init(title, value: keyPath, comparator: comparator) { row in Text(verbatim: row[keyPath: path]) }
    }

    nonisolated public init<V: View>(_ title: Text, @ViewBuilder content: @escaping @MainActor (RowValue) -> V) {
        self.init(title.content, content: content)
    }

    nonisolated public init<Value: Comparable, V: View>(
        _ title: Text, value keyPath: KeyPath<RowValue, Value>, @ViewBuilder content: @escaping @MainActor (RowValue) -> V
    ) {
        self.init(title.content, value: keyPath, content: content)
    }

    nonisolated public init(_ title: Text, value keyPath: KeyPath<RowValue, String>) {
        self.init(title.content, value: keyPath)
    }
}
