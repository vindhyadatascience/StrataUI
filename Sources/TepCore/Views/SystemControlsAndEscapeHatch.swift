import Foundation

// Cross-platform system controls (Gauge, ShareLink, PasteButton, TepClipboard)
// and the native escape hatch (`TepNativeViewRepresentable`) for embedding raw
// GTK4, WinUI 3, or Jetpack Compose widgets directly inside a TepUI view tree.

// MARK: - Cross-Platform Clipboard & PasteButton

@MainActor
public protocol TepClipboard: AnyObject {
    func setString(_ value: String)
    func getString() -> String?
    /// Puts an image (the contents of a PNG, JPEG, GIF or WebP file) on it, with a text for programs that take no images.
    func setImage(_ data: Data, text: String?)
    func getImage() -> Data?
    /// Whether there is a text or an image, without reading it, as some systems tell people of each read.
    var hasContents: Bool { get }
}

extension TepClipboard {
    /// A clipboard for text only gets that.
    public func setImage(_ data: Data, text: String?) { setString(text ?? "") }
    public func getImage() -> Data? { nil }
    public var hasContents: Bool { getString()?.isEmpty == false || getImage() != nil }
}

@MainActor
public final class InMemoryClipboard: TepClipboard {
    public static let shared = InMemoryClipboard()
    private var content: String?
    private var image: Data?

    nonisolated public init(initial: String? = nil) {
        self.content = initial
    }

    public func setString(_ value: String) {
        content = value
        image = nil
    }

    public func setImage(_ data: Data, text: String?) {
        content = text
        image = data
    }

    public func getImage() -> Data? { image }

    public func getString() -> String? {
        content
    }
}

private struct ClipboardKey: EnvironmentKey {
    static var defaultValue: (any TepClipboard)? { nil }
}

public extension EnvironmentValues {
    @MainActor
    var clipboard: any TepClipboard {
        get { self[ClipboardKey.self] ?? InMemoryClipboard.shared }
        set { self[ClipboardKey.self] = newValue }
    }
}

public struct PasteButton: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let onPaste: @MainActor (any TepClipboard) -> Void

    nonisolated public init(
        payloadType: String.Type,
        onPaste: @escaping @MainActor ([String]) -> Void
    ) {
        _ = payloadType
        self.onPaste = { clipboard in
            if let text = clipboard.getString() { onPaste([text]) }
        }
    }

    @_disfavoredOverload
    nonisolated public init<T: Transferable>(payloadType: T.Type, onPaste: @escaping @MainActor ([T]) -> Void) {
        self.onPaste = { _ in
            _Clipboard.paste { items in
                let values = await _Clipboard.values(T.self, in: items)
                if !values.isEmpty { onPaste(values) }
            }
        }
    }

    nonisolated public init(supportedContentTypes: [UTType], payloadAction: @escaping @MainActor ([NSItemProvider]) -> Void) {
        self.onPaste = { _ in
            _Clipboard.paste { items in
                let providers = _Clipboard.providers(of: supportedContentTypes, in: items)
                if !providers.isEmpty { payloadAction(providers) }
            }
        }
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = "Paste"
        props.systemImage = "doc.on.clipboard"
        modifiers.applying(to: &props, environment: environment)

        let clipboard = environment.clipboard
        let handler = onPaste
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .button, properties: props),
            action: { handler(clipboard) }
        )
    }
}

// MARK: - Gauge

public struct Gauge<LabelView: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let value: Double
    public let bounds: ClosedRange<Double>
    public let title: String
    nonisolated(unsafe) private let labelView: LabelView?
    private var currentValueLabel: _StyleContent?
    private var minimumValueLabel: _StyleContent?
    private var maximumValueLabel: _StyleContent?

    nonisolated public init<V: BinaryFloatingPoint, C: View>(
        value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> LabelView, @ViewBuilder currentValueLabel: () -> C
    ) {
        self.init(value: Double(value), in: Double(bounds.lowerBound)...Double(bounds.upperBound), label: label)
        self.currentValueLabel = _StyleContent(currentValueLabel())
    }

    nonisolated public init<V: BinaryFloatingPoint, C: View, B: View>(
        value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> LabelView, @ViewBuilder currentValueLabel: () -> C,
        @ViewBuilder minimumValueLabel: () -> B, @ViewBuilder maximumValueLabel: () -> B
    ) {
        self.init(value: value, in: bounds, label: label, currentValueLabel: currentValueLabel)
        self.minimumValueLabel = _StyleContent(minimumValueLabel())
        self.maximumValueLabel = _StyleContent(maximumValueLabel())
    }

    @_disfavoredOverload
    nonisolated public init<V: BinaryFloatingPoint>(value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> LabelView) {
        self.init(value: Double(value), in: Double(bounds.lowerBound)...Double(bounds.upperBound), label: label)
    }

    nonisolated public init(
        value: Double,
        in bounds: ClosedRange<Double> = 0...1,
        @ViewBuilder label: () -> LabelView
    ) {
        let built = label()
        self.value = value
        self.bounds = bounds
        self.labelView = built
        if let provider = built as? any _LabelDescriptorProvider {
            self.title = provider._extractLabel().title
        } else {
            self.title = ""
        }
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let range = bounds.upperBound - bounds.lowerBound
        let configuration = GaugeStyleConfiguration(
            value: range > 0 ? min(max((value - bounds.lowerBound) / range, 0), 1) : 0, label: _StyleContent(labelView),
            currentValueLabel: currentValueLabel, minimumValueLabel: minimumValueLabel, maximumValueLabel: maximumValueLabel)
        if reconciler.showsStyled(on: node, environment: environment, modifiers: modifiers, configuration: configuration) { return }
        if !(labelView is EmptyView) || currentValueLabel != nil {
            let id = node.identity.appending(.slot(91))
            let child = reconciler.reconcile(
                view: _LinearGauge(configuration: configuration, title: title), existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node)
            reconciler.releaseWidget(of: node)
            return reconciler.replaceChildren(of: node, with: [child])
        }
        var props = WidgetProperties()
        props.title = title
        props.doubleValue = min(max(value, bounds.lowerBound), bounds.upperBound)
        props.rangeLower = bounds.lowerBound
        props.rangeUpper = bounds.upperBound
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .gauge, properties: props)
        )
    }
}

// MARK: - ShareLink & Pluggable ShareHandler

@MainActor
public protocol ShareHandler: AnyObject {
    func share(_ items: [String])
}

private struct ShareHandlerKey: EnvironmentKey {
    static var defaultValue: (any ShareHandler)? { nil }
}

public extension EnvironmentValues {
    var shareHandler: (any ShareHandler)? {
        get { self[ShareHandlerKey.self] }
        set { self[ShareHandlerKey.self] = newValue }
    }
}

public struct ShareLink<LabelView: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let title: String
    public let itemDescription: String
    nonisolated(unsafe) private let customLabel: LabelView?

    nonisolated public init(item: URL) where LabelView == Text {
        self.title = "Share"
        self.itemDescription = item.absoluteString
        self.customLabel = nil
    }

    nonisolated public init(item: String) where LabelView == Text {
        self.title = "Share"
        self.itemDescription = item
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, item: URL) where LabelView == Text {
        self.title = title
        self.itemDescription = item.absoluteString
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, item: String) where LabelView == Text {
        self.title = title
        self.itemDescription = item
        self.customLabel = nil
    }

    nonisolated public init(item: URL, @ViewBuilder label: () -> LabelView) {
        self.title = "Share"
        self.itemDescription = item.absoluteString
        self.customLabel = label()
    }

    nonisolated public init(item: String, @ViewBuilder label: () -> LabelView) {
        self.title = "Share"
        self.itemDescription = item
        self.customLabel = label()
    }

    nonisolated public init(
        item: String,
        subject: Text?,
        message: Text? = nil,
        @ViewBuilder label: () -> LabelView
    ) {
        _ = message
        self.title = subject?.content ?? "Share"
        self.itemDescription = item
        self.customLabel = label()
    }

    nonisolated public init(
        item: URL,
        subject: Text?,
        message: Text? = nil,
        @ViewBuilder label: () -> LabelView
    ) {
        _ = message
        self.title = subject?.content ?? "Share"
        self.itemDescription = item.absoluteString
        self.customLabel = label()
    }

    @_disfavoredOverload
    nonisolated public init<Item, PreviewImage, PreviewIcon>(
        item: Item,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where LabelView == Text {
        self.title = preview.title.isEmpty ? "Share" : preview.title
        self.itemDescription = String(describing: item)
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init<Item, PreviewImage, PreviewIcon>(
        _ title: String,
        item: Item,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where LabelView == Text {
        _ = preview
        self.title = title
        self.itemDescription = String(describing: item)
        self.customLabel = nil
    }

    @_disfavoredOverload
    nonisolated public init<Item, PreviewImage, PreviewIcon>(
        item: Item,
        preview: SharePreview<PreviewImage, PreviewIcon>,
        @ViewBuilder label: () -> LabelView
    ) {
        _ = preview
        self.title = "Share"
        self.itemDescription = String(describing: item)
        self.customLabel = label()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = title
        props.systemImage = "square.and.arrow.up"
        props.urlString = itemDescription
        modifiers.applying(to: &props, environment: environment)

        let handler = environment.shareHandler
        let payload = itemDescription
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .button, properties: props),
            action: {
                handler?.share([payload])
            }
        )
        if let customLabel {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: customLabel,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
        }
    }
}

// MARK: - TepNativeViewRepresentable (Cross-Platform Native Escape Hatch)

@MainActor
public struct TepNativeViewContext<Coordinator> {
    nonisolated(unsafe) public let coordinator: Coordinator
    nonisolated(unsafe) public let environment: EnvironmentValues
    public let backendName: String

    nonisolated public init(coordinator: Coordinator, environment: EnvironmentValues, backendName: String) {
        self.coordinator = coordinator
        self.environment = environment
        self.backendName = backendName
    }
}

/// Cross-platform equivalent of `NSViewRepresentable` / `UIViewRepresentable`.
/// Allows embedding custom platform-native controls (GTK4 `GtkWidget`, WinUI 3 `UIElement`,
/// or Android Jetpack Compose `@Composable`) directly inside any TepUI `View` hierarchy.
@MainActor
public protocol TepNativeViewRepresentable: View {
    associatedtype NativeViewHandle: AnyObject
    associatedtype Coordinator = Void

    /// The name that the Kotlin or C# factory of the view is registered with.
    var nativeViewTypeName: String { get }
    /// What the factory gets to show. It is told again when this changes.
    var nativeViewData: [String: String] { get }

    func makeCoordinator() -> Coordinator
    func makeNativeView(context: TepNativeViewContext<Coordinator>) -> NativeViewHandle
    func updateNativeView(_ nativeView: NativeViewHandle, context: TepNativeViewContext<Coordinator>)
    /// The Kotlin or C# view sent this, such as what was tapped in it. For more than a word, send JSON.
    func nativeViewSent(_ message: String, context: TepNativeViewContext<Coordinator>)
    static func dismantleNativeView(_ nativeView: NativeViewHandle, coordinator: Coordinator)
}

public extension TepNativeViewRepresentable where Coordinator == Void {
    func makeCoordinator() -> Void { () }
}

public extension TepNativeViewRepresentable {
    var nativeViewTypeName: String { String(describing: Self.self) }
    var nativeViewData: [String: String] { [:] }
    func nativeViewSent(_ message: String, context: TepNativeViewContext<Coordinator>) {}
    static func dismantleNativeView(_ nativeView: NativeViewHandle, coordinator: Coordinator) {}

    var body: some View {
        _NativeViewHostWrapper(representable: self)
    }
}

@MainActor
private final class NativeRepresentableStorage<R: TepNativeViewRepresentable> {
    let coordinator: R.Coordinator
    let nativeView: R.NativeViewHandle

    init(coordinator: R.Coordinator, nativeView: R.NativeViewHandle) {
        self.coordinator = coordinator
        self.nativeView = nativeView
    }
}

private struct _NativeViewHostWrapper<R: TepNativeViewRepresentable>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let representable: R

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let storage: NativeRepresentableStorage<R>
        if let existing = node.stateBackings[0] as? NativeRepresentableStorage<R> {
            storage = existing
        } else {
            let coordinator = representable.makeCoordinator()
            let ctx = TepNativeViewContext(
                coordinator: coordinator,
                environment: environment,
                backendName: reconciler.backend.backendName
            )
            let nativeView = representable.makeNativeView(context: ctx)
            let created = NativeRepresentableStorage<R>(coordinator: coordinator, nativeView: nativeView)
            node.stateBackings[0] = created
            node.cleanupActions.append {
                R.dismantleNativeView(created.nativeView, coordinator: created.coordinator)
            }
            storage = created
        }

        let ctx = TepNativeViewContext(
            coordinator: storage.coordinator,
            environment: environment,
            backendName: reconciler.backend.backendName
        )
        representable.updateNativeView(storage.nativeView, context: ctx)

        var props = WidgetProperties()
        props.nativeViewType = representable.nativeViewTypeName
        let data = representable.nativeViewData
        if !data.isEmpty { props.nativeViewData = data }
        modifiers.applying(to: &props, environment: environment)
        let handle = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .nativeHost, properties: props),
            textChanged: { representable.nativeViewSent($0, context: ctx) }
        )
        reconciler.backend.setNativeView(storage.nativeView, for: handle)
    }
}
