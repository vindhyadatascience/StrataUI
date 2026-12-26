/// Deterministic, in-memory `DesktopBackend` for cross-platform unit testing of the
/// reconciler, state storage, `@Observable` invalidation, and minimal imperative patching.
@MainActor
public final class MockBackend: DesktopBackend {
    public let backendName = "MockBackend"

    public struct MutationStats: Equatable, Sendable {
        public var createCount = 0
        public var updateCount = 0
        public var destroyCount = 0
        public var setChildrenCount = 0
        public var setRootCount = 0
    }

    public struct WidgetRecord: Equatable, Sendable {
        public var handle: WidgetHandle
        public var descriptor: WidgetDescriptor
        public var children: [WidgetHandle]
    }

    public private(set) var stats = MutationStats()
    public private(set) var widgets: [WidgetHandle: WidgetRecord] = [:]
    public private(set) var rootHandle: WidgetHandle?

    private var nextID: UInt64 = 1
    private var actions: [WidgetHandle: @MainActor () -> Void] = [:]
    private var boolHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var textHandlers: [WidgetHandle: @MainActor (String) -> Void] = [:]
    private var doubleHandlers: [WidgetHandle: @MainActor (Double) -> Void] = [:]
    private var focusHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var selectionHandlers: [WidgetHandle: @MainActor (Int) -> Void] = [:]
    private var hoverHandlers: [WidgetHandle: @MainActor (Bool) -> Void] = [:]
    private var geometryHandlers: [WidgetHandle: @MainActor (CGSize) -> Void] = [:]
    private var positionHandlers: [WidgetHandle: @MainActor (CGPoint) -> Void] = [:]
    private var rowsNeededHandlers: [WidgetHandle: @MainActor (Range<Int>) -> Void] = [:]
    private var longPressHandlers: [WidgetHandle: @MainActor () -> Void] = [:]
    private var textSelectionHandlers: [WidgetHandle: @MainActor (Range<Int>) -> Void] = [:]
    private var keyPressHandlers: [WidgetHandle: @MainActor (KeyPressEvent) -> KeyPressResult] = [:]
    private var dropHandlers: [WidgetHandle: @MainActor ([String]) -> Bool] = [:]
    private var gestureHandlers: [WidgetHandle: @MainActor (GestureEvent) -> Void] = [:]
    public private(set) var nativeViews: [WidgetHandle: AnyObject] = [:]
    private var pendingFlushes: [@MainActor () -> Void] = []

    /// When `true` (default), `scheduleFlush` executes immediately for ergonomic synchronous tests.
    /// Set to `false` to explicitly test coalescing and deferred flush batching via `drainFlushes()`.
    public var autoFlush: Bool
    public var largeImageData = LargeImageDataTiming.immediately
    /// Set to `true` in tests that play a host's size reports with `layOut(_:size:)`.
    public var reportsLaidOutSizes = false
    public var buildsRowsLazily = false
    public var sectionRowsBuiltFirst: Int?
    /// Every `scrollIntoView` so far.
    public private(set) var scrolls: [(handle: WidgetHandle, anchor: UnitPoint?)] = []

    public func scrollIntoView(_ handle: WidgetHandle, anchor: UnitPoint?) { scrolls.append((handle, anchor)) }

    public init(autoFlush: Bool = true) {
        self.autoFlush = autoFlush
    }

    public func createWidget(_ descriptor: WidgetDescriptor) -> WidgetHandle {
        let handle = WidgetHandle(rawValue: nextID)
        nextID += 1
        stats.createCount += 1
        widgets[handle] = WidgetRecord(handle: handle, descriptor: descriptor, children: [])
        return handle
    }

    public func updateWidget(_ handle: WidgetHandle, descriptor: WidgetDescriptor) {
        stats.updateCount += 1
        if var record = widgets[handle] {
            record.descriptor = descriptor
            widgets[handle] = record
        }
    }

    public func destroyWidget(_ handle: WidgetHandle) {
        stats.destroyCount += 1
        widgets.removeValue(forKey: handle)
        actions.removeValue(forKey: handle)
        boolHandlers.removeValue(forKey: handle)
        textHandlers.removeValue(forKey: handle)
        doubleHandlers.removeValue(forKey: handle)
        focusHandlers.removeValue(forKey: handle)
        selectionHandlers.removeValue(forKey: handle)
        hoverHandlers.removeValue(forKey: handle)
        geometryHandlers.removeValue(forKey: handle)
        positionHandlers.removeValue(forKey: handle)
        rowsNeededHandlers.removeValue(forKey: handle)
        longPressHandlers.removeValue(forKey: handle)
        keyPressHandlers.removeValue(forKey: handle)
        textSelectionHandlers.removeValue(forKey: handle)
        dropHandlers.removeValue(forKey: handle)
        gestureHandlers.removeValue(forKey: handle)
        nativeViews.removeValue(forKey: handle)
    }

    public func setChildren(_ children: [WidgetHandle], of parent: WidgetHandle) {
        stats.setChildrenCount += 1
        if var record = widgets[parent] {
            record.children = children
            widgets[parent] = record
        }
    }

    public func setRoot(_ handle: WidgetHandle?) {
        stats.setRootCount += 1
        rootHandle = handle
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

    public func setHoverChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {
        hoverHandlers[handle] = handler
    }

    public func setGeometryChanged(_ handler: (@MainActor (CGSize) -> Void)?, for handle: WidgetHandle) {
        geometryHandlers[handle] = handler
    }

    public var reportsPositions = false
    public var showsTransitionFrames = true
    public var boxesFramesOfRatios = false
    public var opensRowsOnTap = false
    public var fillsWhenOpened = false
    public var showsProgressTitles = true
    public var boxesFramedStacks = false

    private var accessibilityHandlers: [WidgetHandle: @MainActor (Int, Bool) -> Void] = [:]

    public func setAccessibilityAction(_ handler: (@MainActor (Int, Bool) -> Void)?, for handle: WidgetHandle) {
        accessibilityHandlers[handle] = handler
    }

    /// Runs one of the widget's `accessibilityActions`, as a screen reader would.
    public func performAccessibilityAction(_ handle: WidgetHandle, at index: Int, increments: Bool = false) {
        accessibilityHandlers[handle]?(index, increments)
    }

    public func setTextSelectionChanged(_ handler: (@MainActor (Range<Int>) -> Void)?, for handle: WidgetHandle) {
        textSelectionHandlers[handle] = handler
    }

    /// Selects text as a person would.
    public func selectText(_ handle: WidgetHandle, _ range: Range<Int>) { textSelectionHandlers[handle]?(range) }

    public func setPositionChanged(_ handler: (@MainActor (CGPoint) -> Void)?, for handle: WidgetHandle) {
        positionHandlers[handle] = handler
    }

    public func setRowsNeeded(_ handler: (@MainActor (Range<Int>) -> Void)?, for handle: WidgetHandle) {
        rowsNeededHandlers[handle] = handler
    }

    public func setLongPress(_ action: (@MainActor () -> Void)?, for handle: WidgetHandle) {
        longPressHandlers[handle] = action
    }

    public func setKeyPress(_ handler: (@MainActor (KeyPressEvent) -> KeyPressResult)?, for handle: WidgetHandle) {
        keyPressHandlers[handle] = handler
    }

    public func setDropReceived(_ handler: (@MainActor ([String]) -> Bool)?, for handle: WidgetHandle) {
        dropHandlers[handle] = handler
    }

    public func setGestureEvent(_ handler: (@MainActor (GestureEvent) -> Void)?, for handle: WidgetHandle) {
        gestureHandlers[handle] = handler
    }

    public func setNativeView(_ nativeView: AnyObject, for handle: WidgetHandle) {
        nativeViews[handle] = nativeView
    }

    public func measureWidget(_ handle: WidgetHandle, proposal: ProposedViewSize) -> LayoutSize {
        guard let record = widgets[handle] else { return .zero }
        return DefaultMetricEstimator.estimate(descriptor: record.descriptor, proposal: proposal)
    }

    /// Whether there is a display, whose frames the tests show with `frame`.
    public var hasDisplay = false
    public private(set) var frame: (@MainActor () -> Void)?

    public func wantsFrames(_ show: (@MainActor () -> Void)?) -> Bool {
        guard hasDisplay else { return false }
        frame = show
        return true
    }

    public func scheduleFlush(_ callback: @escaping @MainActor () -> Void) {
        if autoFlush {
            callback()
        } else {
            pendingFlushes.append(callback)
        }
    }

    /// Runs all queued flushes when `autoFlush == false`.
    public func drainFlushes() {
        while !pendingFlushes.isEmpty {
            let batch = pendingFlushes
            pendingFlushes.removeAll()
            for fn in batch {
                fn()
            }
        }
    }

    // MARK: - Test Interaction Helpers

    public private(set) var eventLocation: CGPoint?

    public func tap(_ handle: WidgetHandle, at location: CGPoint? = nil) {
        eventLocation = location
        defer { eventLocation = nil }
        actions[handle]?()
    }

    public func setToggle(_ handle: WidgetHandle, isOn: Bool) {
        boolHandlers[handle]?(isOn)
    }

    public func enterText(_ handle: WidgetHandle, text: String) {
        textHandlers[handle]?(text)
    }

    public func setDoubleValue(_ handle: WidgetHandle, value: Double) {
        doubleHandlers[handle]?(value)
    }

    public func setFocused(_ handle: WidgetHandle, isFocused: Bool) {
        focusHandlers[handle]?(isFocused)
    }

    public func selectOption(_ handle: WidgetHandle, index: Int) {
        selectionHandlers[handle]?(index)
    }

    public func setHover(_ handle: WidgetHandle, isHovering: Bool, at location: CGPoint? = nil) {
        eventLocation = location
        defer { eventLocation = nil }
        hoverHandlers[handle]?(isHovering)
    }

    /// Reports a laid-out size for a `.onGeometryChange` host, as a native host would.
    public func layOut(_ handle: WidgetHandle, size: CGSize) {
        geometryHandlers[handle]?(size)
    }

    /// Reports where a widget with `positionSources` is, as a native host would.
    public func place(_ handle: WidgetHandle, at origin: CGPoint) {
        positionHandlers[handle]?(origin)
    }

    /// Asks for rows through a `lazyRows` placeholder, as a native host does when it scrolls.
    public func needRows(_ handle: WidgetHandle, _ rows: Range<Int>) {
        rowsNeededHandlers[handle]?(rows)
    }

    public func longPress(_ handle: WidgetHandle) {
        longPressHandlers[handle]?()
    }

    @discardableResult
    public func sendKeyPress(_ handle: WidgetHandle, event: KeyPressEvent) -> KeyPressResult {
        keyPressHandlers[handle]?(event) ?? .ignored
    }

    public func sendGestureEvent(_ handle: WidgetHandle, event: GestureEvent) {
        gestureHandlers[handle]?(event)
    }

    @discardableResult
    public func deliverDrop(_ handle: WidgetHandle, items: [String], at location: CGPoint? = nil) -> Bool {
        eventLocation = location
        defer { eventLocation = nil }
        return deliver(items, on: handle)
    }

    private func deliver(_ items: [String], on handle: WidgetHandle) -> Bool {
        dropHandlers[handle]?(items) ?? false
    }

    /// Finds all live widgets matching a predicate in depth-first traversal from `rootHandle`.
    public func findWidgets(where predicate: (WidgetRecord) -> Bool) -> [WidgetRecord] {
        guard let root = rootHandle else { return [] }
        var results: [WidgetRecord] = []
        func visit(_ handle: WidgetHandle) {
            guard let record = widgets[handle] else { return }
            if predicate(record) {
                results.append(record)
            }
            for child in record.children {
                visit(child)
            }
        }
        visit(root)
        return results
    }

    public func findFirst(kind: WidgetKind) -> WidgetRecord? {
        findWidgets { $0.descriptor.kind == kind }.first
    }

    public func resetStats() {
        stats = MutationStats()
    }
}
