// Copy, cut and paste for the view that has the focus; focus scopes; and the modifier keys that are held.

import Foundation
#if canImport(Darwin)
import CoreTransferable
import UniformTypeIdentifiers
#endif

// MARK: The clipboard

@MainActor
private final class _SystemClipboard: TepClipboard {
    #if canImport(Darwin)
    func setString(_ value: String) { InMemoryClipboard.shared.setString(value) }
    func getString() -> String? { InMemoryClipboard.shared.getString() }
    func setImage(_ data: Data, text: String?) { InMemoryClipboard.shared.setImage(data, text: text) }
    func getImage() -> Data? { InMemoryClipboard.shared.getImage() }
    #else
    func setString(_ value: String) { UIPasteboard.general.string = value }
    func getString() -> String? { UIPasteboard.general.string }
    func setImage(_ data: Data, text: String?) { UIPasteboard.general.setImage(data, text: text) }
    func getImage() -> Data? { UIPasteboard.general.imageData }
    var hasContents: Bool { UIPasteboard.general.hasStrings || UIPasteboard.general.hasImages }
    #endif
}

/// What was copied. Other programs get its text and its first image. The app itself gets everything back, as long as
/// nothing else was copied since.
@MainActor
enum _Clipboard {
    typealias Item = [(type: UTType, data: Data)]

    private static var held: (text: String, image: Data?, items: [Item])?
    /// The copy that is still being made: an app's own types are encoded in the background.
    private static var copying: Task<Void, Never>?

    /// The system's clipboard; a test puts its own here.
    static var system: any TepClipboard = _SystemClipboard()

    static func write(_ items: [Item]) {
        guard items.contains(where: { !$0.isEmpty }) else { return }
        let lines = items.compactMap { item in
            (item.first { $0.type.conforms(to: .text) } ?? item.first { $0.type.conforms(to: .url) }).map { String(decoding: $0.data, as: UTF8.self) }
        }
        let text = lines.joined(separator: "\n")
        let images = items.lazy.flatMap { $0 }.filter { _imageType(of: $0.data) != nil && $0.type.conforms(to: .image) }
        if let image = images.first(where: { $0.type.conforms(to: .png) }) ?? images.first {
            system.setImage(image.data, text: text.isEmpty ? nil : text)
        } else {
            system.setString(text)
        }
        held = (text, system.getImage(), items)
    }

    static func read() -> [Item] {
        let text = system.getString() ?? ""
        let image = system.getImage()
        if let held, held.text == text, held.image == image { return held.items }
        var item: Item = []
        if let image, let type = _imageType(of: image) { item.append((type, image)) }
        if !text.isEmpty {
            item.append((.utf8PlainText, Data(text.utf8)))
            if let url = URL(string: text), url.scheme != nil { item.append((.url, Data(text.utf8))) }
        }
        return item.isEmpty ? [] : [item]
    }

    static func copy(_ make: @escaping @MainActor () async -> [Item]) {
        let last = copying
        copying = Task {
            await last?.value
            write(await make())
        }
    }

    /// Waits for a copy that isn't finished.
    static func paste(_ use: @escaping @MainActor ([Item]) async -> Void) {
        let last = copying
        Task {
            await last?.value
            await use(read())
        }
    }

    /// An app's own types may be all that was copied: the system then has an empty text.
    static var mayHaveItems: Bool { copying != nil || system.hasContents || held?.text.isEmpty == true }

    static func finishCopying() async { await copying?.value }

    // MARK: Transferable

    static func item<T: Transferable>(of value: T) async -> Item {
        if let text = value as? String { return [(.utf8PlainText, Data(text.utf8))] }
        if let url = value as? URL { return [(.url, Data(url.absoluteString.utf8))] }
        #if canImport(Darwin)
        return []
        #else
        nonisolated(unsafe) let value = value
        return (try? await T._parts(of: value)) ?? []
        #endif
    }

    static func value<T: Transferable>(_ type: T.Type, in item: Item) async -> T? {
        #if canImport(Darwin)
        let wanted: UTType? = type == String.self ? .text : type == URL.self ? .url : nil
        guard let wanted, let data = item.first(where: { $0.type.conforms(to: wanted) })?.data else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        return text as? T ?? URL(string: text) as? T
        #else
        for part in item {
            if let value = try? await T._item(from: _TransferSource(types: [part.type], data: part.data, file: nil)) { return value }
        }
        return nil
        #endif
    }

    static func values<T: Transferable>(_ type: T.Type, in items: [Item]) async -> [T] {
        var values: [T] = []
        for item in items {
            if let value = await value(T.self, in: item) { values.append(value) }
        }
        return values
    }

    // MARK: NSItemProvider

    static func providers(of types: [UTType], in items: [Item]) -> [NSItemProvider] {
        items.filter { item in item.contains { part in types.contains { part.type.conforms(to: $0) } } }.map(provider(of:))
    }

    static func item(of provider: NSItemProvider) async -> Item {
        var item: Item = []
        for identifier in provider.registeredTypeIdentifiers {
            guard let type = UTType(identifier) else { continue }
            let data: Data? = await withCheckedContinuation { continuation in
                _ = provider.loadDataRepresentation(forTypeIdentifier: identifier) { data, _ in continuation.resume(returning: data) }
            }
            if let data { item.append((type, data)) }
        }
        return item
    }

    static func provider(of item: Item) -> NSItemProvider {
        let provider = NSItemProvider()
        for part in item {
            let data = part.data
            provider.registerDataRepresentation(forTypeIdentifier: part.type.identifier, visibility: .all) { done in
                done(data, nil)
                return nil
            }
        }
        return provider
    }
}

/// What kind of image file `data` is the contents of, if programs exchange that kind.
nonisolated func _imageType(of data: Data) -> UTType? {
    let start = [UInt8](data.prefix(12))
    if start.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return .png }
    if start.starts(with: [0xFF, 0xD8, 0xFF]) { return .jpeg }
    if start.starts(with: Array("GIF8".utf8)) { return .gif }
    if start.count == 12, start.starts(with: Array("RIFF".utf8)), start[8...] == ArraySlice("WEBP".utf8) { return .webP }
    return nil
}

extension View {
    /// Handles Control (Command on a Mac keyboard) with `letter` while the focus is in this view. A text
    /// field in it that has the focus keeps the keys for its own text.
    fileprivate func editCommand(_ letter: Character, _ action: @escaping @MainActor () -> Bool) -> some View {
        KeyPressModifierView(content: self, action: { event in
            guard event.key.character.lowercased() == String(letter),
                  !event.modifiers.isDisjoint(with: [.control, .command]),
                  event.modifiers.isDisjoint(with: [.shift, .option]) else { return .ignored }
            return action() ? .handled : .ignored
        }, isEditCommand: true)
    }

    private func copies<T: Transferable>(_ letter: Character, _ payload: @escaping @MainActor () -> [T]) -> some View {
        editCommand(letter) {
            let values = payload()
            guard !values.isEmpty else { return false }
            _Clipboard.copy {
                var items: [_Clipboard.Item] = []
                for value in values { items.append(await _Clipboard.item(of: value)) }
                return items
            }
            return true
        }
    }

    /// What Control-C copies while the focus is in this view. Other programs get text and links; the
    /// app itself gets values of its own types too.
    public func copyable<T: Transferable>(_ payload: @autoclosure @escaping @MainActor () -> [T]) -> some View { copies("c", payload) }

    /// What Control-X takes out: `action` removes the values and returns them.
    public func cuttable<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping @MainActor () -> [T]) -> some View { copies("x", action) }

    /// Gets what Control-V pastes while the focus is in this view.
    public func pasteDestination<T: Transferable>(
        for payloadType: T.Type = T.self,
        action: @escaping @MainActor ([T]) -> Void,
        validator: @escaping @MainActor ([T]) -> [T] = { $0 }
    ) -> some View {
        editCommand("v") {
            guard _Clipboard.mayHaveItems else { return false }
            _Clipboard.paste { items in
                let accepted = validator(await _Clipboard.values(T.self, in: items))
                if !accepted.isEmpty { action(accepted) }
            }
            return true
        }
    }

    private func copiesProviders(_ letter: Character, _ payload: (@MainActor () -> [NSItemProvider])?) -> some View {
        editCommand(letter) {
            guard let providers = payload?(), !providers.isEmpty else { return false }
            _Clipboard.copy {
                var items: [_Clipboard.Item] = []
                for provider in providers { items.append(await _Clipboard.item(of: provider)) }
                return items
            }
            return true
        }
    }

    public func onCopyCommand(perform payloadAction: (@MainActor () -> [NSItemProvider])?) -> some View { copiesProviders("c", payloadAction) }

    public func onCutCommand(perform payloadAction: (@MainActor () -> [NSItemProvider])?) -> some View { copiesProviders("x", payloadAction) }

    public func onPasteCommand<Payload>(
        of supportedContentTypes: [UTType],
        validator: @escaping @MainActor ([NSItemProvider]) -> Payload?,
        perform payloadAction: @escaping @MainActor (Payload) -> Void
    ) -> some View {
        editCommand("v") {
            guard _Clipboard.mayHaveItems else { return false }
            _Clipboard.paste { items in
                let fitting = _Clipboard.providers(of: supportedContentTypes, in: items)
                guard !fitting.isEmpty, let payload = validator(fitting) else { return }
                payloadAction(payload)
            }
            return true
        }
    }

    public func onPasteCommand(of supportedContentTypes: [UTType], perform payloadAction: @escaping @MainActor ([NSItemProvider]) -> Void) -> some View {
        onPasteCommand(of: supportedContentTypes, validator: { $0 }, perform: payloadAction)
    }

    public func onPasteCommand(of supportedTypes: [String], perform payloadAction: @escaping @MainActor ([NSItemProvider]) -> Void) -> some View {
        onPasteCommand(of: supportedTypes.compactMap { UTType($0) }, validator: { $0 }, perform: payloadAction)
    }

    public func onPasteCommand<Payload>(
        of supportedTypes: [String],
        validator: @escaping @MainActor ([NSItemProvider]) -> Payload?,
        perform payloadAction: @escaping @MainActor (Payload) -> Void
    ) -> some View {
        onPasteCommand(of: supportedTypes.compactMap { UTType($0) }, validator: validator, perform: payloadAction)
    }
}

// MARK: Focus

/// When `defaultFocus` applies. The focus is set when the view appears, with either.
public struct DefaultFocusEvaluationPriority: Equatable, Sendable {
    private let name: String
    nonisolated public static let automatic = DefaultFocusEvaluationPriority(name: "automatic")
    nonisolated public static let userInitiated = DefaultFocusEvaluationPriority(name: "userInitiated")
}

/// The views that would like the focus, by the namespace of their scope.
@MainActor
final class _FocusScopes {
    static let shared = _FocusScopes()

    final class Candidate {
        var prefersFocus = false
        var hasFocus = false
        weak var node: ViewNode?
    }

    private var candidates: [Namespace.ID: [Candidate]] = [:]

    func add(_ candidate: Candidate, in namespace: Namespace.ID) { candidates[namespace, default: []].append(candidate) }

    func remove(_ candidate: Candidate, in namespace: Namespace.ID) {
        candidates[namespace]?.removeAll { $0 === candidate }
        if candidates[namespace]?.isEmpty == true { candidates[namespace] = nil }
    }

    func focusDefault(in namespace: Namespace.ID, unlessFocused: Bool) {
        let all = candidates[namespace] ?? []
        if unlessFocused, all.contains(where: \.hasFocus) { return }
        guard let wanted = all.first(where: \.prefersFocus) else { return }
        for candidate in all where candidate.hasFocus != (candidate === wanted) {
            candidate.hasFocus = candidate === wanted
            candidate.node?.markDirty()
        }
    }
}

struct _FocusCandidateView<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: Content
    let prefersFocus: Bool
    let namespace: Namespace.ID

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        let candidate: _FocusScopes.Candidate
        if let backing = node.stateBackings[0] as? StateBacking<_FocusScopes.Candidate> {
            candidate = backing.value
        } else {
            candidate = _FocusScopes.Candidate()
            node.stateBackings[0] = StateBacking(initialValue: candidate)
            if !reconciler.isMeasurementProbe {
                _FocusScopes.shared.add(candidate, in: namespace)
                node.cleanupActions.append { [namespace] in _FocusScopes.shared.remove(candidate, in: namespace) }
            }
        }
        candidate.node = node
        candidate.prefersFocus = prefersFocus
        let focused = FocusedModifierView(content: content, isFocused: candidate.hasFocus) { [weak node] isFocused in
            guard candidate.hasFocus != isFocused else { return }
            candidate.hasFocus = isFocused
            // The host has to be told anew if this gets the focus back.
            node?.markDirty()
        }
        focused._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }
}

/// `@Environment(\.resetFocus)`: gives the focus to the view of a scope that prefers it.
@MainActor
public struct ResetFocusAction {
    nonisolated init() {}
    public func callAsFunction(in namespace: Namespace.ID) { _FocusScopes.shared.focusDefault(in: namespace, unlessFocused: false) }
}

private struct _SearchFocusKey: EnvironmentKey {
    static var defaultValue: _SearchFocus? { nil }
}

struct _SearchFocus {
    let isFocused: Bool
    let changed: @MainActor (Bool) -> Void
}

extension EnvironmentValues {
    public var resetFocus: ResetFocusAction { ResetFocusAction() }

    public var isFocusEffectEnabled: Bool { inheritedStyles.hidesFocusEffect != true }

    var searchFocus: _SearchFocus? {
        get { self[_SearchFocusKey.self] }
        set { self[_SearchFocusKey.self] = newValue }
    }
}

extension View {
    /// Names the scope in which `prefersDefaultFocus` and `resetFocus` choose.
    public func focusScope(_ namespace: Namespace.ID) -> some View { self }

    /// Gives this view the focus when its scope appears, and again with `resetFocus`.
    public func prefersDefaultFocus(_ prefersDefaultFocus: Bool = true, in namespace: Namespace.ID) -> some View {
        _FocusCandidateView(content: self, prefersFocus: prefersDefaultFocus, namespace: namespace)
            .onAppear { _FocusScopes.shared.focusDefault(in: namespace, unlessFocused: true) }
    }

    /// Ties the focus of the search field of a `searchable` in this view to `binding`.
    public func searchFocused(_ binding: FocusState<Bool>.Binding) -> some View {
        environment(\.searchFocus, _SearchFocus(isFocused: binding.wrappedValue) { binding.wrappedValue = $0 })
    }

    public func searchFocused<V: Hashable>(_ binding: FocusState<V?>.Binding, equals value: V) -> some View {
        environment(\.searchFocus, _SearchFocus(isFocused: binding.wrappedValue == value) { isFocused in
            if isFocused {
                binding.wrappedValue = value
            } else if binding.wrappedValue == value {
                binding.wrappedValue = nil
            }
        })
    }

    /// Keeps what is submitted in this view from an `onSubmit` outside it.
    public func submitScope(_ isBlocking: Bool = true) -> some View {
        transformEnvironment(\.inheritedStyles.submitActions) { if isBlocking { $0 = nil } }
    }
}

/// What `onSubmit` does, passed down to the fields in a view.
struct _SubmitAction {
    let triggers: SubmitTriggers
    let action: @MainActor () -> Void
}

extension EnvironmentValues {
    /// Runs every `onSubmit` around a field, from the inside out. Nil if there is none.
    func submitAction(for trigger: SubmitTriggers) -> (@MainActor () -> Void)? {
        let actions = (inheritedStyles.submitActions ?? []).filter { $0.triggers.contains(trigger) }
        guard !actions.isEmpty else { return nil }
        return { @MainActor in for submit in actions { submit.action() } }
    }
}

// MARK: Focused objects

struct _FocusedObjectKey<T>: FocusedValueKey, Hashable, Sendable { typealias Value = T }

extension FocusedValues {
    subscript<T>(object key: _FocusedObjectKey<T>) -> T? {
        get { self[_FocusedObjectKey<T>.self] }
        set { self[_FocusedObjectKey<T>.self] = newValue }
    }
}

extension View {
    /// Offers `object` to `@FocusedObject`, as `focusedValue` offers a value.
    public func focusedObject<T: TepCombine.ObservableObject>(_ object: T?) -> some View {
        focusedValue(\FocusedValues[object: _FocusedObjectKey<T>()], object)
    }

    public func focusedObject<T: TepCombine.ObservableObject>(_ object: T) -> some View { focusedObject(Optional(object)) }

    public func focusedSceneObject<T: TepCombine.ObservableObject>(_ object: T?) -> some View { focusedObject(object) }

    public func focusedSceneObject<T: TepCombine.ObservableObject>(_ object: T) -> some View { focusedObject(Optional(object)) }
}

/// The object that the view with the focus offers. The view is updated when the object changes.
@propertyWrapper @MainActor
public struct FocusedObject<ObjectType: TepCombine.ObservableObject>: StatePropertyInstallable {
    public typealias Wrapper = ObservedObjectWrapper<ObjectType>

    nonisolated public init() {}

    public var wrappedValue: ObjectType? { FocusedValuesStore.shared.values[object: _FocusedObjectKey<ObjectType>()] }

    public var projectedValue: Wrapper? { wrappedValue.map(ObservedObjectWrapper.init) }

    func installState(into node: ViewNode, slot: Int) {
        FocusedValuesStore.shared.addReader(node)
        let box = node.stateBackings[slot] as? ObjectSubscriptionBox ?? ObjectSubscriptionBox()
        node.stateBackings[slot] = box
        if let object = wrappedValue { box.subscribe(to: object, node: node) } else { box.cancel() }
    }
}

// MARK: Modifier keys

/// The modifier keys that are held now, as the host tells.
@MainActor
public final class _HeldModifierKeys {
    public static let shared = _HeldModifierKeys()

    private struct Reader { weak var node: ViewNode? }
    private var readers: [ObjectIdentifier: Reader] = [:]

    public var keys: EventModifiers = [] {
        didSet {
            guard keys != oldValue else { return }
            readers = readers.filter { $0.value.node != nil }
            for reader in readers.values { reader.node?.markDirty() }
        }
    }

    func addReader(_ node: ViewNode) { readers[ObjectIdentifier(node)] = Reader(node: node) }
}

@propertyWrapper
private struct _HeldKeys: StatePropertyInstallable {
    @MainActor var wrappedValue: EventModifiers { _HeldModifierKeys.shared.keys }
    func installState(into node: ViewNode, slot: Int) { _HeldModifierKeys.shared.addReader(node) }
}

private struct _ModifierKeysChangedView<Content: View>: View {
    let content: Content
    let mask: EventModifiers
    let initial: Bool
    let action: @MainActor (EventModifiers, EventModifiers) -> Void
    @_HeldKeys private var held

    init(content: Content, mask: EventModifiers, initial: Bool, action: @escaping @MainActor (EventModifiers, EventModifiers) -> Void) {
        (self.content, self.mask, self.initial, self.action) = (content, mask, initial, action)
    }

    var body: some View { content.onChange(of: held.intersection(mask), initial: initial) { action($0, $1) } }
}

private struct _ModifierKeyAlternateView<Content: View, Alternate: View>: View {
    let content: Content
    let keys: EventModifiers
    let alternate: Alternate
    @_HeldKeys private var held

    init(content: Content, keys: EventModifiers, alternate: Alternate) {
        (self.content, self.keys, self.alternate) = (content, keys, alternate)
    }

    var body: some View {
        if !keys.isEmpty, held.withBothCommandKeys == keys.withBothCommandKeys { alternate } else { content }
    }
}

extension EventModifiers {
    /// Control stands for Command where a keyboard has no Command key.
    fileprivate var withBothCommandKeys: EventModifiers { isDisjoint(with: [.control, .command]) ? self : union([.control, .command]) }
}

extension View {
    /// Tells which modifier keys are held, whenever that changes.
    public func onModifierKeysChanged(
        mask: EventModifiers = .all,
        initial: Bool = true,
        _ action: @escaping @MainActor (_ old: EventModifiers, _ new: EventModifiers) -> Void
    ) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return _ModifierKeysChangedView(content: self, mask: mask, initial: initial, action: action)
    }

    /// Shows `alternate` in place of this view while exactly these modifier keys are held.
    public func modifierKeyAlternate<V: View>(_ modifiers: EventModifiers, @ViewBuilder _ alternate: () -> V) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return _ModifierKeyAlternateView(content: self, keys: modifiers, alternate: alternate())
    }
}
