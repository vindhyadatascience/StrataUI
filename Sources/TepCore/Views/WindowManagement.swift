// What people and the app can do with windows: how a scene's windows open, what they allow,
// windows that show a value, and links that open windows.

import Foundation
import Observation

// MARK: - What a window allows

public struct WindowInteractionBehavior: Equatable, Sendable {
    let allows: Bool?
    public static let automatic = WindowInteractionBehavior(allows: nil)
    public static let enabled = WindowInteractionBehavior(allows: true)
    public static let disabled = WindowInteractionBehavior(allows: false)
}

public struct WindowLevel: Hashable, Sendable {
    enum Kind { case automatic, desktop, floating, normal }
    let kind: Kind
    public static let automatic = WindowLevel(kind: .automatic)
    public static let desktop = WindowLevel(kind: .desktop)
    public static let floating = WindowLevel(kind: .floating)
    public static let normal = WindowLevel(kind: .normal)
}

public struct WindowManagerRole: Equatable, Sendable {
    let isAssociated: Bool?
    public static let automatic = WindowManagerRole(isAssociated: nil)
    public static let principal = WindowManagerRole(isAssociated: false)
    public static let associated = WindowManagerRole(isAssociated: true)
}

/// What a host does for a window, as its scene and the views in it want it.
public struct TepWindowTraits: Equatable, Sendable {
    /// Whether the person can close it. The app always can.
    public var canClose = true
    public var canMinimize = true
    public var canResize = true
    public var canEnterFullScreen = true
    /// Whether it stays in front of the app's main window.
    public var staysAboveMainWindow = false
    /// Whether dragging where nothing else is moves it.
    public var movesByBackground = false
    public init() {}
}

/// What a scene says about its windows.
struct _WindowSceneStyle: Equatable {
    var level = WindowLevel.automatic
    var role = WindowManagerRole.automatic
    var isUtility = false
    var movesByBackground = false
}

private struct _WindowLimitView<Content: View>: View {
    let content: Content
    let limit: WritableKeyPath<TepWindowTraits, Bool>
    let behavior: WindowInteractionBehavior
    @Environment(\.hostWindow) private var window
    @State private var id = UUID()

    var body: some View {
        content
            .onChange(of: behavior, initial: true) { _, behavior in
                window?.limits[id] = behavior.allows.map { (limit, $0) }
            }
            .onDisappear { window?.limits[id] = nil }
    }
}

private struct _WindowResizeView<Content: View>: View {
    let content: Content
    let action: (Bool) -> Void
    @Environment(\.hostWindow) private var window
    @State private var id = UUID()

    var body: some View {
        content
            .onAppear { window?.resizeActions[id] = action }
            .onDisappear { window?.resizeActions[id] = nil }
    }
}

public extension View {
    private func windowLimit(_ limit: WritableKeyPath<TepWindowTraits, Bool>, _ behavior: WindowInteractionBehavior) -> some View {
        _WindowLimitView(content: self, limit: limit, behavior: behavior)
    }

    /// Whether people can close the window that this view is in. On Linux and Windows.
    func windowDismissBehavior(_ behavior: WindowInteractionBehavior) -> some View { windowLimit(\.canClose, behavior) }

    /// Whether people can minimize the window that this view is in. On Linux and Windows.
    func windowMinimizeBehavior(_ behavior: WindowInteractionBehavior) -> some View { windowLimit(\.canMinimize, behavior) }

    /// Whether people can resize the window that this view is in. On Linux and Windows.
    func windowResizeBehavior(_ behavior: WindowInteractionBehavior) -> some View { windowLimit(\.canResize, behavior) }

    /// Whether the app's main window can fill the screen when the app asks for it. On Linux.
    func windowFullScreenBehavior(_ behavior: WindowInteractionBehavior) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return windowLimit(\.canEnterFullScreen, behavior)
    }

    /// Tells when someone starts and stops resizing the window. On Linux and Windows. Linux says nothing
    /// of the mouse: there it stops when the size has been the same for a moment.
    func onInteractiveResizeChange(_ action: @escaping (_ isResizing: Bool) -> Void) -> some View {
        _WindowResizeView(content: self, action: action)
    }

    /// Only for the source to compile: elsewhere the system decides which edges stay in place.
    func windowResizeAnchor(_ anchor: UnitPoint?) -> some View {
        _ = anchor
        _hasNoEffectYet()
        return self
    }

    /// Off Apple platforms a click that brings a window forward always does what it does in one that
    /// is in front, as with `true`.
    func allowsWindowActivationEvents(_ value: Bool? = true) -> some View {
        if value == false { _hasNoEffectYet() }
        return self
    }

    /// Off Apple platforms the bar stays visible.
    func windowToolbarFullScreenVisibility(_ visibility: WindowToolbarFullScreenVisibility) -> some View {
        if visibility == .onHover { _hasNoEffectYet() }
        return self
    }
}

public struct WindowToolbarFullScreenVisibility: Equatable, Sendable {
    let name: String
    public static let automatic = WindowToolbarFullScreenVisibility(name: "automatic")
    public static let visible = WindowToolbarFullScreenVisibility(name: "visible")
    public static let onHover = WindowToolbarFullScreenVisibility(name: "onHover")
}

// MARK: - Where and how large

public struct DisplayProxy: Equatable {
    public let bounds: CGRect
    public let safeAreaInsets: EdgeInsets
    /// Without the system's bars, where the host knows them.
    public let visibleRect: CGRect

    public init(bounds: CGRect, visibleRect: CGRect) {
        self.bounds = bounds
        self.visibleRect = visibleRect
        safeAreaInsets = EdgeInsets()
    }
}

public struct WindowProxy {
    /// Of the scene.
    public let id: String?
    public let phase: ScenePhase
}

public struct WindowPlacementContext {
    public let defaultDisplay: DisplayProxy
    public let windows: [WindowProxy]
}

public struct WindowLayoutRoot {
    let measure: @MainActor (ProposedViewSize) -> CGSize

    @MainActor
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { measure(proposal) }
}

/// The size counts wherever windows have one, and a point or `UnitPoint` on Windows: on Linux the
/// desktop decides where a window goes. A place beside another window has no effect yet.
public struct WindowPlacement: Equatable {
    public struct Position: Equatable {
        let name: String
        let window: String?

        public static var utilityPanel: Position { Position(name: "utilityPanel", window: nil) }
        public static func leading(_ relativeWindow: WindowProxy) -> Position { Position(name: "leading", window: relativeWindow.id) }
        public static func trailing(_ relativeWindow: WindowProxy) -> Position { Position(name: "trailing", window: relativeWindow.id) }
        public static func above(_ relativeWindow: WindowProxy) -> Position { Position(name: "above", window: relativeWindow.id) }
        public static func below(_ relativeWindow: WindowProxy) -> Position { Position(name: "below", window: relativeWindow.id) }
        public static func replacing(_ relativeWindow: WindowProxy) -> Position { Position(name: "replacing", window: relativeWindow.id) }
    }

    enum Place: Equatable {
        /// Of the window's top left corner on the display.
        case point(x: CGFloat?, y: CGFloat?)
        case unit(UnitPoint)
        case beside(Position)
    }

    public let width: CGFloat?
    public let height: CGFloat?
    let place: Place?

    init(place: Place?, width: CGFloat?, height: CGFloat?) {
        (self.place, self.width, self.height) = (place, width, height)
    }

    public init(_ position: CGPoint? = nil, size: CGSize? = nil) {
        self.init(place: position.map { .point(x: $0.x, y: $0.y) }, width: size?.width, height: size?.height)
    }

    public init(x: CGFloat? = nil, y: CGFloat? = nil, width: CGFloat? = nil, height: CGFloat? = nil) {
        self.init(place: x == nil && y == nil ? nil : .point(x: x, y: y), width: width, height: height)
    }

    public init(_ position: UnitPoint, size: CGSize? = nil) {
        self.init(place: .unit(position), width: size?.width, height: size?.height)
    }

    public init(_ position: UnitPoint, width: CGFloat? = nil, height: CGFloat? = nil) {
        self.init(place: .unit(position), width: width, height: height)
    }

    @_disfavoredOverload
    public init(_ position: Position?, size: CGSize? = nil) {
        self.init(place: position.map { .beside($0) }, width: size?.width, height: size?.height)
    }

    @_disfavoredOverload
    public init(_ position: Position?, width: CGFloat? = nil, height: CGFloat? = nil, depth: CGFloat? = nil) {
        self.init(place: position.map { .beside($0) }, width: width, height: height)
    }
}

public struct WindowIdealSize: Equatable, Sendable {
    let name: String
    public static let automatic = WindowIdealSize(name: "automatic")
    public static let fitToContent = WindowIdealSize(name: "fitToContent")
    public static let maximum = WindowIdealSize(name: "maximum")
}

public struct SceneLaunchBehavior: Equatable, Sendable {
    let name: String
    public static let automatic = SceneLaunchBehavior(name: "automatic")
    public static let presented = SceneLaunchBehavior(name: "presented")
    public static let suppressed = SceneLaunchBehavior(name: "suppressed")
}

public struct SceneRestorationBehavior: Equatable, Sendable {
    let isDisabled: Bool
    public static let automatic = SceneRestorationBehavior(isDisabled: false)
    public static let disabled = SceneRestorationBehavior(isDisabled: true)
}

/// Keeps `@SceneStorage` for as long as the window is there, and no longer.
private struct _WindowOnlyStorageView: View {
    let content: AnyView
    @State private var store = InMemoryPreferencesStore()

    var body: some View { content.environment(\.sceneStorageStore, store) }
}

public extension Scene {
    /// Where a new window goes on its display: at `.topTrailing`, its top trailing corner is in the display's.
    /// On Windows; on Linux the desktop decides.
    func defaultPosition(_ position: UnitPoint) -> some Scene {
        _EnvironmentScene(content: self) { $0.hostWindow?.defaultPosition = position }
    }

    /// The size and place of a new window, from its content and the display. The place counts on Windows only.
    func defaultWindowPlacement(
        _ makePlacement: @escaping (_ content: WindowLayoutRoot, _ context: WindowPlacementContext) -> WindowPlacement
    ) -> some Scene {
        _EnvironmentScene(content: self) { $0.hostWindow?.makePlacement = makePlacement }
    }

    /// Only for the source to compile: elsewhere a zoomed window fills the screen.
    func windowIdealPlacement(
        _ makePlacement: @escaping (_ content: WindowLayoutRoot, _ context: WindowPlacementContext) -> WindowPlacement
    ) -> some Scene {
        _ = makePlacement
        _hasNoEffectYet()
        return self
    }

    /// Only for the source to compile: elsewhere a zoomed window fills the screen, as with `.maximum`.
    func windowIdealSize(_ idealSize: WindowIdealSize) -> some Scene {
        if idealSize == .fitToContent { _hasNoEffectYet() }
        return self
    }

    /// `.floating` keeps the scene's windows in front of the app's main window. On Linux and Windows,
    /// but not in front of other apps' windows, and none are behind everything.
    func windowLevel(_ level: WindowLevel) -> some Scene {
        if level == .desktop { _hasNoEffectYet() }
        return _EnvironmentScene(content: self) { $0.hostWindow?.sceneStyle.level = level }
    }

    /// `.associated` keeps the scene's windows in front of the app's main window. On Linux and Windows.
    func windowManagerRole(_ role: WindowManagerRole) -> some Scene {
        _EnvironmentScene(content: self) { $0.hostWindow?.sceneStyle.role = role }
    }

    /// `.enabled` lets people move the window by dragging where nothing else is. On Linux and Windows.
    func windowBackgroundDragBehavior(_ behavior: WindowInteractionBehavior) -> some Scene {
        _EnvironmentScene(content: self) { $0.hostWindow?.sceneStyle.movesByBackground = behavior == .enabled }
    }

    /// Which scene the app starts with: one that is `.presented`, or else the first that isn't
    /// `.suppressed`. There is always one, since the app is in its window.
    func defaultLaunchBehavior(_ behavior: SceneLaunchBehavior) -> some Scene {
        _EnvironmentScene(content: self, launch: behavior)
    }

    /// `.disabled` forgets the `@SceneStorage` of a window when it closes.
    func restorationBehavior(_ behavior: SceneRestorationBehavior) -> some Scene {
        _EnvironmentScene(content: self, wrap: { behavior.isDisabled ? AnyView(_WindowOnlyStorageView(content: $0)) : $0 })
    }

    func commands<C: Commands>(@CommandsBuilder content: () -> C) -> some Scene {
        _EnvironmentScene(content: self, menus: content().asCommandDescriptors())
    }
}

// MARK: - Scenes

/// A window for tools, which stays in front of the app's main window. The app never starts with it,
/// unless `.defaultLaunchBehavior(.presented)` says so.
public struct UtilityWindow<Content: View>: Scene {
    let title: String
    let id: String
    let content: @MainActor () -> Content

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, id: String, @ViewBuilder content: @escaping @MainActor () -> Content) {
        (self.title, self.id, self.content) = (String(title), id, content)
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, id: String, @ViewBuilder content: @escaping @MainActor () -> Content) {
        (title, self.id, self.content) = (titleKey.stringValue, id, content)
    }

    public init(_ title: Text, id: String, @ViewBuilder content: @escaping @MainActor () -> Content) {
        (self.title, self.id, self.content) = (title.content, id, content)
    }

    public typealias Body = Never
    public var body: Never { fatalError() }
}

extension UtilityWindow: _SceneContentProvider, _SceneTitleProvider {
    func _extractPrimarySceneView() -> AnyView? { nil }
    func _extractPrimarySceneTitle() -> String? { nil }

    func _collectScenes(into collected: inout _CollectedScenes) {
        let content = self.content
        let makeView: @MainActor () -> AnyView = {
            AnyView(EnvironmentModifierView(content: AnyView(content())) { $0.hostWindow?.sceneStyle.isUtility = true })
        }
        collected.auxiliaryByID[id] = _AuxiliarySceneRegistration(
            id: id, title: title.isEmpty ? id : title, kind: _AuxiliarySceneRegistration.utilityKind,
            defaultWidth: 280, defaultHeight: 360, makeView: makeView
        )
        collected.offer(rank: -5, id: id, title: title, width: 280, height: 360, view: makeView)
    }
}

/// An alert of the app, and of no view in particular. It is shown in the main window.
public struct AlertScene<Actions: View, Message: View>: Scene {
    let title: Text
    let isPresented: Binding<Bool>
    let actions: @MainActor () -> Actions
    let message: @MainActor () -> Message

    public init(
        _ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping @MainActor () -> Actions,
        @ViewBuilder message: @escaping @MainActor () -> Message
    ) {
        (self.title, self.isPresented, self.actions, self.message) = (title, isPresented, actions, message)
    }

    public init(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping @MainActor () -> Actions,
        @ViewBuilder message: @escaping @MainActor () -> Message
    ) {
        self.init(Text(titleKey), isPresented: isPresented, actions: actions, message: message)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping @MainActor () -> Actions,
        @ViewBuilder message: @escaping @MainActor () -> Message
    ) {
        self.init(Text(verbatim: String(title)), isPresented: isPresented, actions: actions, message: message)
    }

    public init(
        _ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping @MainActor () -> Actions
    ) where Message == EmptyView {
        self.init(title, isPresented: isPresented, actions: actions, message: { EmptyView() })
    }

    public init(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping @MainActor () -> Actions
    ) where Message == EmptyView {
        self.init(Text(titleKey), isPresented: isPresented, actions: actions)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping @MainActor () -> Actions
    ) where Message == EmptyView {
        self.init(Text(verbatim: String(title)), isPresented: isPresented, actions: actions)
    }

    public typealias Body = Never
    public var body: Never { fatalError() }
}

extension AlertScene: _SceneContentProvider, _SceneTitleProvider {
    func _extractPrimarySceneView() -> AnyView? { nil }
    func _extractPrimarySceneTitle() -> String? { nil }

    func _collectScenes(into collected: inout _CollectedScenes) {
        collected.alerts.append { view in
            if Message.self == EmptyView.self { return AnyView(view.alert(title, isPresented: isPresented, actions: actions)) }
            return AnyView(view.alert(title, isPresented: isPresented, actions: actions, message: message))
        }
    }
}

// MARK: - Windows that show a value

/// A window group's content for the value that `openWindow(value:)` was called with.
public struct PresentedWindowContent<Data: Codable & Hashable, Content: View>: View {
    /// Made when it is first asked for, and kept.
    private final class Start {
        let make: () -> Data?
        lazy var value = make()
        init(_ make: @escaping () -> Data?) { self.make = make }
    }

    fileprivate let content: @MainActor (Binding<Data?>) -> Content
    @State private var start: Start
    @State private var changed: Data??

    fileprivate init(value: @escaping () -> Data?, content: @escaping @MainActor (Binding<Data?>) -> Content) {
        self.content = content
        _start = State(initialValue: Start(value))
    }

    public var body: some View {
        let start = start, changed = $changed
        return content(Binding(get: { changed.wrappedValue ?? start.value }, set: { changed.wrappedValue = .some($0) }))
    }
}

@MainActor
protocol _ValueWindowContent {
    static var valueType: Any.Type { get }
    func showing(_ value: AnyHashable) -> AnyView?
    var firstValue: AnyHashable? { get }
}

/// The scene that a window was opened for, and its value as JSON.
public struct _SceneToShow: Sendable {
    let id: String
    let value: String?

    public init(id: String, value: String?) { (self.id, self.value) = (id, value) }

    func value(as type: Any.Type?) -> AnyHashable? {
        func decode<T: Decodable>(_ type: T.Type, _ json: String) -> AnyHashable? {
            (try? JSONDecoder().decode(type, from: Data(json.utf8))) as? AnyHashable
        }
        guard let value, let type = type as? any Decodable.Type else { return nil }
        return decode(type, value)
    }

    /// The same for the same value each time.
    static func json(of value: AnyHashable) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (value.base as? any Encodable).flatMap { try? encoder.encode($0) }.map { String(decoding: $0, as: UTF8.self) }
    }
}

private struct SceneToShowKey: EnvironmentKey {
    static let defaultValue: _SceneToShow? = nil
}

extension EnvironmentValues {
    /// For hosts. Nil for the window that the app starts with.
    public var _sceneToShow: _SceneToShow? {
        get { self[SceneToShowKey.self] }
        set { self[SceneToShowKey.self] = newValue }
    }
}

extension PresentedWindowContent: _ValueWindowContent {
    static var valueType: Any.Type { Data.self }

    func showing(_ value: AnyHashable) -> AnyView? {
        guard let value = value.base as? Data else { return nil }
        return AnyView(Self(value: { value }, content: content))
    }

    var firstValue: AnyHashable? { start.value.map(AnyHashable.init) }
}

public extension WindowGroup {
    /// The same value has one window: opening it again brings that one forward.
    @_disfavoredOverload
    nonisolated init<D: Codable & Hashable, C: View>(
        _ title: String? = nil, id: String? = nil, for type: D.Type, @ViewBuilder content: @escaping @MainActor (Binding<D?>) -> C
    ) where Content == PresentedWindowContent<D, C> {
        self.init(title, id: id ?? "WindowGroup \(D.self)") { PresentedWindowContent(value: { nil }, content: content) }
    }

    nonisolated init<D: Codable & Hashable, C: View>(
        _ titleKey: LocalizedStringKey, id: String? = nil, for type: D.Type,
        @ViewBuilder content: @escaping @MainActor (Binding<D?>) -> C
    ) where Content == PresentedWindowContent<D, C> {
        self.init(titleKey.stringValue, id: id, for: type, content: content)
    }

    @_disfavoredOverload
    nonisolated init<D: Codable & Hashable, C: View>(
        _ title: String? = nil, id: String? = nil, for type: D.Type = D.self,
        @ViewBuilder content: @escaping @MainActor (Binding<D>) -> C, defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C> {
        nonisolated(unsafe) let makeDefault = defaultValue
        self.init(title, id: id ?? "WindowGroup \(D.self)") {
            PresentedWindowContent(value: makeDefault) { value in
                content(Binding(get: { value.wrappedValue ?? makeDefault() }, set: { value.wrappedValue = $0 }))
            }
        }
    }

    nonisolated init<D: Codable & Hashable, C: View>(
        _ titleKey: LocalizedStringKey, id: String? = nil, for type: D.Type = D.self,
        @ViewBuilder content: @escaping @MainActor (Binding<D>) -> C, defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C> {
        self.init(titleKey.stringValue, id: id, for: type, content: content, defaultValue: defaultValue)
    }
}

// MARK: - Actions and links

/// Opens a window in place of the one it is called in, which comes back when the new one closes.
/// Where the app has one window, the new one covers it.
public struct PushWindowAction {
    let open: @MainActor (_ id: String?, _ value: AnyHashable?) -> Void

    @MainActor
    public func callAsFunction(id: String) { open(id, nil) }

    @MainActor
    public func callAsFunction<D: Codable & Hashable>(value: D) { open(nil, AnyHashable(value)) }

    @MainActor
    public func callAsFunction<D: Codable & Hashable>(id: String, value: D) { open(id, AnyHashable(value)) }
}

private struct PushWindowKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue = PushWindowAction { _, _ in }
}

private struct SupportsMultipleWindowsKey: EnvironmentKey {
    static let defaultValue = false
}

/// Which of an app's windows are open, for views that show it.
@Observable
@MainActor
final class _OpenWindows {
    var scenes: Set<String> = []
    @ObservationIgnored var title: (String) -> String? = { _ in nil }
}

private struct OpenWindowsKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue: _OpenWindows? = nil
}

public extension EnvironmentValues {
    internal(set) var pushWindow: PushWindowAction {
        get { self[PushWindowKey.self] }
        set { self[PushWindowKey.self] = newValue }
    }

    /// Whether `openWindow` opens a window. If not, it covers the one there is.
    internal(set) var supportsMultipleWindows: Bool {
        get { self[SupportsMultipleWindowsKey.self] }
        set { self[SupportsMultipleWindowsKey.self] = newValue }
    }

    internal var openWindows: _OpenWindows? {
        get { self[OpenWindowsKey.self] }
        set { self[OpenWindowsKey.self] = newValue }
    }
}

public struct DismissBehavior: Equatable, Sendable {
    let asks: Bool
    /// The window can ask before it closes.
    public static let interactive = DismissBehavior(asks: true)
    /// It closes without asking.
    public static let destructive = DismissBehavior(asks: false)
}

private struct DismissBehaviorKey: TransactionKey {
    static let defaultValue = DismissBehavior.interactive
}

public extension Transaction {
    var dismissBehavior: DismissBehavior {
        get { self[DismissBehaviorKey.self] }
        set { self[DismissBehaviorKey.self] = newValue }
    }
}

public struct DefaultSettingsLinkLabel: View {
    public var body: some View { Text("Settings…") }
}

/// A button that opens the app's `Settings`.
public struct SettingsLink<Label: View>: View {
    private let label: Label
    @Environment(\.openSettings) private var openSettings

    public init(@ViewBuilder label: () -> Label) { self.label = label() }
    public init() where Label == DefaultSettingsLinkLabel { label = DefaultSettingsLinkLabel() }

    public var body: some View {
        Button { openSettings() } label: { label }
    }
}

/// A button with a question mark.
public struct HelpLink: View {
    private let action: (() -> Void)?
    private let destination: URL?
    @Environment(\.openURL) private var openURL

    public init(action: @escaping () -> Void) { (self.action, destination) = (action, nil) }
    public init(destination: URL) { (action, self.destination) = (nil, destination) }
    /// Help books are only on macOS: elsewhere this button does nothing.
    public init(anchor: String, book: String? = nil) {
        (action, destination) = (nil, nil)
        _hasNoEffectYet()
    }

    public var body: some View {
        Button {
            if let destination { openURL(destination) } else { action?() }
        } label: {
            Image(systemName: "questionmark.circle")
        }
        .accessibilityLabel(Text("Help"))
    }
}

public struct DefaultWindowVisibilityToggleLabel: View {
    let windowID: String
    @Environment(\.openWindows) private var openWindows

    public var body: some View {
        let title = openWindows?.title(windowID) ?? windowID
        Text(verbatim: openWindows?.scenes.contains(windowID) == true ? "Hide \(title)" : "Show \(title)")
    }
}

/// A button that opens a window, or closes it if it is open.
public struct WindowVisibilityToggle<Label: View>: View {
    private let windowID: String
    private let label: Label
    @Environment(\.openWindows) private var openWindows
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    public init(windowID: String) where Label == DefaultWindowVisibilityToggleLabel {
        self.windowID = windowID
        label = DefaultWindowVisibilityToggleLabel(windowID: windowID)
    }

    public var body: some View {
        Button {
            if openWindows?.scenes.contains(windowID) == true { dismissWindow(id: windowID) } else { openWindow(id: windowID) }
        } label: {
            label
        }
    }
}

// MARK: - Window background

/// The color that windows have behind their content.
public struct WindowBackgroundShapeStyle: ShapeStyle, Equatable, Sendable {
    public init() {}
    public var resolvedColorValue: ColorValue? { BackgroundStyle().resolvedColorValue }
}

public extension ShapeStyle where Self == WindowBackgroundShapeStyle {
    static var windowBackground: WindowBackgroundShapeStyle { WindowBackgroundShapeStyle() }
}
