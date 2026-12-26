import TepCore

/// Batched mutation operation emitted by `ComposeBackend` and delivered across JNI
/// to the reactive Kotlin `TepComposeHost` (`SnapshotStateMap<Long, TepWidgetState>`).
///
/// Batching diffs at the `TepBackend` boundary eliminates chatty per-property JNI calls
/// and removes the need for a transpiled Swift-to-Kotlin SwiftUI runtime.
public enum ComposeMutation: Equatable, Sendable {
    case create(handle: WidgetHandle, descriptor: WidgetDescriptor)
    case update(handle: WidgetHandle, descriptor: WidgetDescriptor)
    case destroy(handle: WidgetHandle)
    case setChildren(parent: WidgetHandle, children: [WidgetHandle])
    case setRoot(handle: WidgetHandle?)
    case scrollIntoView(handle: WidgetHandle, anchor: UnitPoint?)
    case openURL(String)
    /// With the file of an image, if that was copied.
    case copyText(String, imageFile: String?)
    /// A text that the system neither shows nor passes on.
    case copyLocalText(String)
    /// What was copied last goes after this many milliseconds.
    case expireClipboard(Int)
    case shareText(String)
    /// The key press that was just sent goes no further.
    case keyHandled
    /// The answer to a drag that is about to begin: the text to drag, or nil not to.
    case dragBegins(String?, picture: WireDragPicture?)
    case sceneState(String)
    case requestFiles(WireFileRequest)
    case openWindow(sceneID: String, payload: String?, isNew: Bool)
    case setFullscreen(Bool)
    case keepScreenOn(Bool)
    case haptic(String)
    case sound(TepSoundRequest)
    case finish
    /// Brings the window forward.
    case present
}

/// Native Android Jetpack Compose (Material 3) backend driven from compiled Swift 6
/// via the official Swift SDK for Android and a lightweight JNI / `swift-java` bridge.
///
/// See `docs/RFC-0002-Android-Compose.md` and `Sources/TepAndroid/Android/TepComposeHost.kt`.
@MainActor
public final class ComposeBackend: TepBackend {
    var fileDialogs: AndroidFileDialogs?
    public let backendName = "AndroidComposeMaterial3"
    public func layout(_ text: CanvasText) -> CanvasTextLayout? { TepAndroidSessionRegistry.shared.canvasTexts.layout(text) }

    /// Maps each logical SwiftUI control kind to its canonical Jetpack Compose Material 3 composable.
    public static func nativeComposableName(for kind: WidgetKind) -> String {
        switch kind {
        case .text: return "androidx.compose.material3.Text"
        case .button: return "androidx.compose.material3.Button"
        case .toggle: return "androidx.compose.material3.Switch"
        case .textField: return "androidx.compose.material3.OutlinedTextField"
        case .secureField: return "androidx.compose.material3.OutlinedTextField(Password)"
        case .textEditor: return "androidx.compose.material3.OutlinedTextField(Multiline)"
        case .slider: return "androidx.compose.material3.Slider"
        case .stepper: return "androidx.compose.material3.Row(Stepper)"
        case .link: return "androidx.compose.material3.TextButton(Link)"
        case .image: return "androidx.compose.material3.Icon"
        case .progress: return "androidx.compose.material3.CircularProgressIndicator"
        case .gauge: return "androidx.compose.material3.LinearProgressIndicator(Gauge)"
        case .divider: return "androidx.compose.material3.HorizontalDivider"
        case .spacer: return "androidx.compose.foundation.layout.Spacer"
        case .color: return "androidx.compose.foundation.layout.Box(background)"
        case .shape: return "androidx.compose.foundation.layout.Box(clip)"
        case .linearGradient: return "androidx.compose.ui.graphics.Brush.linearGradient"
        case .radialGradient: return "androidx.compose.ui.graphics.Brush.radialGradient"
        case .canvas: return "androidx.compose.foundation.Canvas"
        case .webView: return "android.webkit.WebView"
        case .videoPlayer: return "android.widget.VideoView"
        case .nativeHost: return "androidx.compose.ui.viewinterop.AndroidView(NativeRepresentable)"
        case .picker: return "androidx.compose.material3.ExposedDropdownMenuBox"
        case .datePicker: return "androidx.compose.material3.DatePicker"
        case .colorPicker: return "androidx.compose.foundation.layout.Row(ColorPicker)"
        case .contentUnavailable: return "androidx.compose.foundation.layout.Column(EmptyState)"
        case .vStack: return "androidx.compose.foundation.layout.Column"
        case .hStack: return "androidx.compose.foundation.layout.Row"
        case .zStack: return "androidx.compose.foundation.layout.Box"
        case .grid: return "androidx.compose.foundation.layout.Column(Grid)"
        case .gridRow: return "androidx.compose.foundation.layout.Row(GridRow)"
        case .lazyVGrid: return "androidx.compose.foundation.lazy.grid.LazyVerticalGrid"
        case .lazyHGrid: return "androidx.compose.foundation.lazy.grid.LazyHorizontalGrid"
        case .scrollView: return "androidx.compose.foundation.verticalScroll"
        case .list: return "androidx.compose.foundation.lazy.LazyColumn"
        case .table: return "androidx.compose.foundation.lazy.LazyColumn(Table)"
        case .tableRow: return "androidx.compose.foundation.layout.Row(TableRow)"
        case .form: return "androidx.compose.foundation.lazy.LazyColumn(Form)"
        case .section: return "androidx.compose.material3.ElevatedCard"
        case .disclosureGroup: return "androidx.compose.material3.ElevatedCard(Expandable)"
        case .groupBox: return "androidx.compose.material3.OutlinedCard"
        case .menu: return "androidx.compose.material3.DropdownMenu"
        case .group: return "androidx.compose.foundation.layout.Box"
        case .navigationStack: return "androidx.compose.material3.Scaffold+TopAppBar"
        case .navigationSplitView: return "androidx.compose.material3.adaptive.NavigationSuiteScaffold"
        case .navigationLink: return "androidx.compose.material3.ListItem(Navigation)"
        case .hSplitView: return "androidx.compose.foundation.layout.Row(Split)"
        case .vSplitView: return "androidx.compose.foundation.layout.Column(Split)"
        case .inspector: return "androidx.compose.foundation.layout.Row(Inspector)"
        case .searchBar: return "androidx.compose.material3.SearchBar"
        case .swipeActions: return "androidx.compose.material3.SwipeToDismissBox"
        case .tabView: return "androidx.compose.material3.NavigationBar"
        case .toolbar: return "androidx.compose.material3.TopAppBar"
        case .window: return "androidx.activity.ComponentActivity"
        case .sheet: return "androidx.compose.material3.ModalBottomSheet"
        case .popover: return "androidx.compose.material3.DropdownMenu(Popover)"
        case .alert: return "androidx.compose.material3.AlertDialog"
        case .confirmationDialog: return "androidx.compose.material3.ModalBottomSheet(ActionSheet)"
        case .contextMenu: return "androidx.compose.material3.DropdownMenu(ContextMenu)"
        }
    }

    /// Maps a semantic SF Symbol name to its Material Symbols icon identifier.
    public static func materialIconName(for systemName: String) -> String {
        SemanticSymbol.lookup(systemName).materialIconName
    }

    /// Optional sink invoked when a batch of mutations is drained for JNI delivery to Kotlin.
    public var onCommitBatch: ((@Sendable ([ComposeMutation]) -> Void))?

    private var nextID: UInt64 = 1
    private(set) var liveWidgets: [WidgetHandle: WidgetDescriptor] = [:]
    private var childMap: [WidgetHandle: [WidgetHandle]] = [:]
    private var rootHandle: WidgetHandle?
    private var pendingMutations: [ComposeMutation] = []
    /// Whether there are changes the host has not collected.
    var hasPendingMutations: Bool { !pendingMutations.isEmpty }

    private var actions: [WidgetHandle: @MainActor () -> Void] = [:]
    private var boolHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var textHandlers: [WidgetHandle: @MainActor (String) -> Void] = [:]
    private var doubleHandlers: [WidgetHandle: @MainActor (Double) -> Void] = [:]
    private var focusHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var selectionHandlers: [WidgetHandle: @MainActor (Int) -> Void] = [:]
    private var dropHandlers: [WidgetHandle: @MainActor ([String]) -> Bool] = [:]
    private var hoverHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var longPressHandlers: [WidgetHandle: @MainActor () -> Void] = [:]
    private var textSelectionHandlers: [WidgetHandle: @MainActor (Range<Int>) -> Void] = [:]
    private var keyPressHandlers: [WidgetHandle: @MainActor (KeyPressEvent) -> KeyPressResult] = [:]
    private var gestureHandlers: [WidgetHandle: @MainActor (GestureEvent) -> Void] = [:]
    private var geometryHandlers: [WidgetHandle: @MainActor (CGSize) -> Void] = [:]
    private var positionHandlers: [WidgetHandle: @MainActor (CGPoint) -> Void] = [:]
    private var accessibilityHandlers: [WidgetHandle: @MainActor (Int, Bool) -> Void] = [:]
    public var onFoldingFeatureChanged: (@MainActor (TepFoldingFeature) -> Void)?
    var onWindowActive: (@MainActor (Bool) -> Void)?
    private var isApplyingEvents = false
    private var deferredFlushes: [@MainActor () -> Void] = []

    public init() {}

    public func createWidget(_ descriptor: WidgetDescriptor) -> WidgetHandle {
        let descriptor = descriptor.hidingLabel
        let handle = WidgetHandle(rawValue: nextID)
        nextID += 1
        liveWidgets[handle] = descriptor
        childMap[handle] = []
        pendingMutations.append(.create(handle: handle, descriptor: descriptor))
        return handle
    }

    public func updateWidget(_ handle: WidgetHandle, descriptor: WidgetDescriptor) {
        let descriptor = descriptor.hidingLabel
        liveWidgets[handle] = descriptor
        pendingMutations.append(.update(handle: handle, descriptor: descriptor))
    }

    public func destroyWidget(_ handle: WidgetHandle) {
        liveWidgets.removeValue(forKey: handle)
        childMap.removeValue(forKey: handle)
        actions.removeValue(forKey: handle)
        boolHandlers.removeValue(forKey: handle)
        textHandlers.removeValue(forKey: handle)
        doubleHandlers.removeValue(forKey: handle)
        focusHandlers.removeValue(forKey: handle)
        selectionHandlers.removeValue(forKey: handle)
        dropHandlers.removeValue(forKey: handle)
        hoverHandlers.removeValue(forKey: handle)
        longPressHandlers.removeValue(forKey: handle)
        keyPressHandlers.removeValue(forKey: handle)
        textSelectionHandlers.removeValue(forKey: handle)
        gestureHandlers.removeValue(forKey: handle)
        geometryHandlers.removeValue(forKey: handle)
        positionHandlers.removeValue(forKey: handle)
        accessibilityHandlers.removeValue(forKey: handle)
        pendingMutations.append(.destroy(handle: handle))
    }

    public func setChildren(_ children: [WidgetHandle], of parent: WidgetHandle) {
        childMap[parent] = children
        pendingMutations.append(.setChildren(parent: parent, children: children))
    }

    public func setRoot(_ handle: WidgetHandle?) {
        rootHandle = handle
        pendingMutations.append(.setRoot(handle: handle))
    }

    public func scrollIntoView(_ handle: WidgetHandle, anchor: UnitPoint?) {
        pendingMutations.append(.scrollIntoView(handle: handle, anchor: anchor))
    }

    /// Has the host open a link in whatever app shows it.
    func openURL(_ url: URL) {
        pendingMutations.append(.openURL(url.absoluteString))
    }

    func keepScreenOn(_ keepsOn: Bool) { pendingMutations.append(.keepScreenOn(keepsOn)) }

    /// Has the host vibrate, as for `sensoryFeedback`.
    func vibrate(_ kind: String) { pendingMutations.append(.haptic(kind)) }

    func sound(_ request: TepSoundRequest) { pendingMutations.append(.sound(request)) }

    /// Has the host close the app's window.
    func finish() { pendingMutations.append(.finish) }
    func present() { pendingMutations.append(.present) }

    /// Has the host put text on the system's clipboard.
    func copyText(_ text: String, imageFile: String? = nil) {
        pendingMutations.append(.copyText(text, imageFile: imageFile))
    }

    func copyLocalText(_ text: String) { pendingMutations.append(.copyLocalText(text)) }

    func expireClipboard(at date: Date) {
        pendingMutations.append(.expireClipboard(Int(max(0, date.timeIntervalSinceNow) * 1000)))
    }

    /// Has the host show the system's share sheet.
    func shareText(_ text: String) {
        pendingMutations.append(.shareText(text))
    }

    /// What `copyText` was given and the host doesn't have yet.
    var pendingCopy: (text: String, imageFile: String?)? {
        for mutation in pendingMutations.reversed() {
            switch mutation {
            case .copyText(let text, let imageFile): return (text, imageFile)
            case .copyLocalText(let text): return (text, nil)
            default: continue
            }
        }
        return nil
    }

    /// Has the host show a file dialog, or copy a file to where it belongs.
    func requestFiles(_ request: WireFileRequest) {
        pendingMutations.append(.requestFiles(request))
    }

    /// Has the host keep the window's `@SceneStorage`, for when Android ends the app.
    func keepSceneState(_ values: String) {
        pendingMutations.append(.sceneState(values))
    }

    /// Has the host open a window for a scene and its value, or bring that one forward unless it `isNew`.
    public func openWindow(sceneID: String, payload: String? = nil, isNew: Bool = false) {
        pendingMutations.append(.openWindow(sceneID: sceneID, payload: payload, isNew: isNew))
    }

    /// Asks the Android host to enter or exit desktop fullscreen mode (API 35+ `requestFullscreenMode` with compat fallback).
    public func setFullscreen(_ enabled: Bool) {
        pendingMutations.append(.setFullscreen(enabled))
    }

    public func dispatchFoldingFeature(_ feature: TepFoldingFeature) {
        onFoldingFeatureChanged?(feature)
    }

    public func setAction(_ action: (@MainActor () -> Void)?, for handle: WidgetHandle) {
        actions[handle] = action
    }

    public func setBoolChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        boolHandlers[handle] = handler
    }

    public func setTextChanged(_ handler: (@MainActor (String) -> Void)?, for handle: WidgetHandle) {
        textHandlers[handle] = handler
    }

    public func setDoubleChanged(_ handler: (@MainActor (Double) -> Void)?, for handle: WidgetHandle) {
        doubleHandlers[handle] = handler
    }

    public func setFocusChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        focusHandlers[handle] = handler
    }

    public func setSelectionChanged(_ handler: (@MainActor (Int) -> Void)?, for handle: WidgetHandle) {
        selectionHandlers[handle] = handler
    }

    public func setDropReceived(_ handler: (@MainActor ([String]) -> Bool)?, for handle: WidgetHandle) {
        dropHandlers[handle] = handler
    }

    public func setHoverChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        hoverHandlers[handle] = handler
    }

    public func setLongPress(_ action: (@MainActor () -> Void)?, for handle: WidgetHandle) {
        longPressHandlers[handle] = action
    }

    public func setKeyPress(_ handler: (@MainActor (KeyPressEvent) -> KeyPressResult)?, for handle: WidgetHandle) {
        keyPressHandlers[handle] = handler
    }

    public func setGestureEvent(_ handler: (@MainActor (GestureEvent) -> Void)?, for handle: WidgetHandle) {
        gestureHandlers[handle] = handler
    }

    public var reportsPositions: Bool { true }
    public var showsTransitionFrames: Bool { true }
    public var opensRowsOnTap: Bool { true }
    public var fillsWhenOpened: Bool { true }
    /// Compose measures; without this a custom layout would hold its views at estimated widths.
    public var reportsLaidOutSizes: Bool { true }
    public var boxesFramedStacks: Bool { true }
    public var boxesFramesOfRatios: Bool { true }
    public internal(set) var eventLocation: CGPoint?

    public func setTextSelectionChanged(_ handler: (@MainActor (Range<Int>) -> Void)?, for handle: WidgetHandle) {
        textSelectionHandlers[handle] = handler
    }

    public func dispatchTextSelectionChange(handle: WidgetHandle, range: Range<Int>) { textSelectionHandlers[handle]?(range) }

    public func setPositionChanged(_ handler: (@MainActor (CGPoint) -> Void)?, for handle: WidgetHandle) {
        positionHandlers[handle] = handler
    }

    public func setGeometryChanged(_ handler: (@MainActor (CGSize) -> Void)?, for handle: WidgetHandle) {
        geometryHandlers[handle] = handler
    }

    public func measureWidget(_ handle: WidgetHandle, proposal: ProposedViewSize) -> LayoutSize {
        guard let descriptor = liveWidgets[handle] else { return .zero }
        return DefaultMetricEstimator.estimate(descriptor: descriptor, proposal: proposal)
    }

    /// What to do for each frame of the display. Each batch tells the host whether there is something.
    private(set) var showFrame: (@MainActor () -> Void)?

    public func wantsFrames(_ show: (@MainActor () -> Void)?) -> Bool {
        showFrame = show
        return true
    }

    public func scheduleFlush(_ callback: @escaping @MainActor () -> Void) {
        // Hold renders until all inbound events in a batch have been applied so multiple state
        // or laid-out size updates settle in a single reconciliation pass.
        if isApplyingEvents {
            deferredFlushes.append(callback)
            return
        }
        callback()
    }

    /// Runs `body` while coalescing any `scheduleFlush` calls into a single flush at the end.
    internal func withDeferredFlushes(_ body: () throws -> Void) rethrows {
        let wasApplying = isApplyingEvents
        isApplyingEvents = true
        defer {
            isApplyingEvents = wasApplying
            if !wasApplying {
                let flushes = deferredFlushes
                deferredFlushes.removeAll()
                for flush in flushes {
                    flush()
                }
            }
        }
        try body()
    }

    /// Drains and returns all queued mutations since the last commit, notifying `onCommitBatch` if attached.
    @discardableResult
    public func drainMutationBatch() -> [ComposeMutation] {
        let batch = pendingMutations
        pendingMutations.removeAll()
        if !batch.isEmpty {
            onCommitBatch?(batch)
        }
        return batch
    }

    // MARK: - Inbound JNI Event Entry Points (called from Kotlin on Android Main Looper)

    public func dispatchClick(handle: WidgetHandle) {
        guard isTouchable(handle) else { return }
        actions[handle]?()
    }

    /// Compose cannot pass touches through a control, so the control does nothing with them.
    private func isTouchable(_ handle: WidgetHandle) -> Bool {
        liveWidgets[handle]?.properties.allowsHitTesting != false
    }

    public func dispatchBoolChange(handle: WidgetHandle, isOn: Bool) {
        guard isTouchable(handle) else { return }
        boolHandlers[handle]?(isOn)
    }

    public func dispatchTextChange(handle: WidgetHandle, text: String) {
        textHandlers[handle]?(text)
    }

    public func dispatchDoubleChange(handle: WidgetHandle, value: Double) {
        guard isTouchable(handle) else { return }
        doubleHandlers[handle]?(value)
    }

    public func dispatchFocusChange(handle: WidgetHandle, isFocused: Bool) {
        focusHandlers[handle]?(isFocused)
    }

    public func dispatchSelectionChange(handle: WidgetHandle, index: Int) {
        guard isTouchable(handle) else { return }
        selectionHandlers[handle]?(index)
    }

    public func dispatchDrop(handle: WidgetHandle, items: [String]) {
        _ = dropHandlers[handle]?(items)
    }

    public func dispatchDragBegan(payload: String, at location: CGPoint) {
        let text = _DragCenter.began(payload, at: location), scale = 3.0
        let picture = text == nil ? nil : _DragCenter.picture(scale: scale).flatMap { WireDragPicture($0, scale: scale) }
        pendingMutations.append(.dragBegins(text, picture: picture))
    }

    public func dispatchHoverChange(handle: WidgetHandle, isHovering: Bool) {
        hoverHandlers[handle]?(isHovering)
    }

    public func dispatchLongPress(handle: WidgetHandle) {
        if let handler = longPressHandlers[handle] {
            handler()
        } else {
            actions[handle]?()
        }
    }

    @discardableResult
    public func dispatchKeyPress(handle: WidgetHandle, event: KeyPressEvent) -> KeyPressResult {
        let result = keyPressHandlers[handle]?(event) ?? .ignored
        if result == .handled { pendingMutations.append(.keyHandled) }
        return result
    }

    public func dispatchGestureEvent(handle: WidgetHandle, event: GestureEvent) {
        gestureHandlers[handle]?(event)
    }

    public func setAccessibilityAction(_ handler: (@MainActor (Int, Bool) -> Void)?, for handle: WidgetHandle) {
        accessibilityHandlers[handle] = handler
    }

    public func dispatchAccessibilityAction(handle: WidgetHandle, index: Int, increments: Bool) {
        accessibilityHandlers[handle]?(index, increments)
    }

    public func dispatchPositionChange(handle: WidgetHandle, origin: CGPoint) {
        positionHandlers[handle]?(origin)
    }

    public func dispatchGeometryChange(handle: WidgetHandle, size: CGSize) {
        geometryHandlers[handle]?(size)
    }

    public var currentRoot: WidgetHandle? {
        rootHandle
    }

    public func children(of handle: WidgetHandle) -> [WidgetHandle] {
        childMap[handle] ?? []
    }
}
