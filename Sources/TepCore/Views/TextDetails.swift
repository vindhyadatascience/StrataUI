// What is selected in a text field, suggestions under it, and what only Apple's own text system does.

import Foundation

// MARK: Selection

/// What is selected in a `TextField` or `TextEditor`, or where the cursor is.
public struct TextSelection: Equatable, Hashable {
    public enum Indices: Equatable, Hashable {
        case selection(Range<String.Index>)
        #if !canImport(Darwin)
        /// The hosts select one range: the first of these.
        case multiSelection(RangeSet<String.Index>)
        #endif
    }

    public var indices: Indices
    public let affinity: TextSelectionAffinity = .automatic

    nonisolated public init(range: Range<String.Index>) { indices = .selection(range) }
    nonisolated public init(insertionPoint: String.Index) { indices = .selection(insertionPoint..<insertionPoint) }
    #if !canImport(Darwin)
    nonisolated public init(ranges: RangeSet<String.Index>) { indices = .multiSelection(ranges) }
    #endif

    private var range: Range<String.Index>? {
        switch indices {
        case .selection(let range): range
        #if !canImport(Darwin)
        case .multiSelection(let ranges): ranges.ranges.first
        #endif
        }
    }

    public var isInsertion: Bool { range?.isEmpty ?? true }

    /// In UTF-16 units, as the hosts count. An index past the end of a text that got shorter is its end.
    nonisolated func offsets(in text: String) -> [Int]? {
        let range: Range<String.Index>?
        switch indices {
        case .selection(let only): range = only
        #if !canImport(Darwin)
        case .multiSelection(let ranges): range = ranges.ranges.first
        #endif
        }
        guard let range else { return nil }
        return [range.lowerBound, range.upperBound].map { min($0, text.endIndex).utf16Offset(in: text) }
    }

    nonisolated init(offsets: Range<Int>, in text: String) {
        let count = text.utf16.count
        let lower = String.Index(utf16Offset: min(max(0, offsets.lowerBound), count), in: text)
        let upper = String.Index(utf16Offset: min(max(0, offsets.upperBound), count), in: text)
        self.init(range: lower..<upper)
    }
}

public enum TextSelectionAffinity: Equatable, Hashable, Sendable { case automatic, upstream, downstream }

/// The selection that a text widget has or should get.
public struct _TextSelectionLink: Equatable, Hashable, Sendable {
    /// Start and end in UTF-16 units; empty if the host decides.
    public let offsets: [Int]
    let changed: @MainActor @Sendable (Range<Int>) -> Void

    nonisolated init(_ selection: TextSelection?, in text: String, changed: @escaping @MainActor @Sendable (Range<Int>) -> Void) {
        offsets = selection?.offsets(in: text) ?? []
        self.changed = changed
    }

    nonisolated init(offsets: Range<Int>?, changed: @escaping @MainActor @Sendable (Range<Int>) -> Void) {
        self.offsets = offsets.map { [$0.lowerBound, $0.upperBound] } ?? []
        self.changed = changed
    }

    nonisolated public static func == (lhs: Self, rhs: Self) -> Bool { lhs.offsets == rhs.offsets }
    nonisolated public func hash(into hasher: inout Hasher) { hasher.combine(offsets) }
}

@MainActor
func _selectionLink(_ selection: Binding<TextSelection?>?, text: Binding<String>) -> _TextSelectionLink? {
    guard let selection else { return nil }
    nonisolated(unsafe) let unsafeSelection = selection, unsafeText = text
    return _TextSelectionLink(selection.wrappedValue, in: text.wrappedValue) { offsets in
        let now = TextSelection(offsets: offsets, in: unsafeText.wrappedValue)
        if unsafeSelection.wrappedValue != now { unsafeSelection.wrappedValue = now }
    }
}

extension TextField {
    nonisolated public init(
        text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil, axis: Axis? = nil, @ViewBuilder label: () -> Label
    ) {
        self.init(text: text, prompt: prompt, axis: axis ?? .horizontal, label: label)
        self.selection = selection
    }
}

extension TextField where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil, axis: Axis? = nil) {
        self.init(text: text, selection: selection, prompt: prompt, axis: axis) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil, axis: Axis? = nil) {
        self.init(text: text, selection: selection, prompt: prompt, axis: axis) { Text(verbatim: String(title)) }
    }
}

/// Whether text can be selected: `.enabled` or `.disabled`.
public protocol TextSelectability { nonisolated static var allowsSelection: Bool { get } }

public struct EnabledTextSelectability: TextSelectability {
    nonisolated public init() {}
    nonisolated public static var allowsSelection: Bool { true }
}

public struct DisabledTextSelectability: TextSelectability {
    nonisolated public init() {}
    nonisolated public static var allowsSelection: Bool { false }
}

extension TextSelectability where Self == EnabledTextSelectability { nonisolated public static var enabled: Self { Self() } }
extension TextSelectability where Self == DisabledTextSelectability { nonisolated public static var disabled: Self { Self() } }

// MARK: Suggestions

@MainActor
final class _TextSuggesting {
    let shown = _SearchSuggesting()
    var text: Binding<String>?
}

private struct _TextSuggestingKey: EnvironmentKey {
    static var defaultValue: _TextSuggesting? { nil }
}

private struct _SelectionAffinityKey: EnvironmentKey {
    static var defaultValue: TextSelectionAffinity { .automatic }
}

private struct _WritingToolsKey: EnvironmentKey {
    static var defaultValue: WritingToolsBehavior { .automatic }
}

extension EnvironmentValues {
    var textSuggesting: _TextSuggesting? {
        get { self[_TextSuggestingKey.self] }
        set { self[_TextSuggestingKey.self] = newValue }
    }

    public var textSelectionAffinity: TextSelectionAffinity {
        get { self[_SelectionAffinityKey.self] }
        set { self[_SelectionAffinityKey.self] = newValue }
    }

    public var writingToolsBehavior: WritingToolsBehavior {
        get { self[_WritingToolsKey.self] }
        set { self[_WritingToolsKey.self] = newValue }
    }

    /// Nil: there is no find bar to show.
    public var findContext: FindContext? { nil }
}

private struct _TextSuggestionsView<Content: View, Suggestions: View>: View {
    let content: Content
    let suggestions: Suggestions
    @State private var suggesting = _TextSuggesting()
    @State private var isShown = false

    init(content: Content, suggestions: Suggestions) { (self.content, self.suggestions) = (content, suggestions) }

    var body: some View {
        let suggesting = suggesting
        VStack(alignment: .leading, spacing: 4) {
            content.environment(\.textSuggesting, suggesting)
            if isShown, !_extractEntries(from: suggestions).isEmpty {
                VStack(alignment: .leading, spacing: 12) { suggestions }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BackgroundStyle(level: 2))
                    .environment(\.completeSearch) { completion in
                        suggesting.text?.wrappedValue = completion
                        suggesting.shown.set(false)
                    }
            }
        }
        .onAppear {
            suggesting.shown.changed = { [weak suggesting] in isShown = suggesting?.shown.isShown ?? false }
        }
    }
}

extension View {
    /// Shown under a text field in this view while it is in use: until one is chosen or the field
    /// loses the focus. Give each a `textInputCompletion`.
    public func textInputSuggestions<S: View>(@ViewBuilder _ suggestions: () -> S) -> some View {
        _TextSuggestionsView(content: self, suggestions: suggestions())
    }

    public func textInputSuggestions<Data: RandomAccessCollection, Content: View>(
        _ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content
    ) -> some View where Data.Element: Identifiable {
        textInputSuggestions { ForEach(data) { content($0) } }
    }

    public func textInputSuggestions<Data: RandomAccessCollection, ID: Hashable, Content: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content
    ) -> some View {
        textInputSuggestions { ForEach(data, id: id) { content($0) } }
    }

    /// Choosing this suggestion puts `completion` in the text field.
    public func textInputCompletion(_ completion: String) -> some View { searchCompletion(completion) }

    public func textSelection<S: TextSelectability>(_ selectability: S) -> ModifierView<Self> {
        ModifierView(content: self) { $0.isTextSelectable = S.allowsSelection }
    }

    /// Which end of a line the cursor is drawn at. The hosts choose.
    public func textSelectionAffinity(_ affinity: TextSelectionAffinity) -> some View { environment(\.textSelectionAffinity, affinity) }
}

// MARK: What belongs to Apple's text system

public struct WritingToolsBehavior: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = WritingToolsBehavior(name: "automatic")
    nonisolated public static let complete = WritingToolsBehavior(name: "complete")
    nonisolated public static let limited = WritingToolsBehavior(name: "limited")
    nonisolated public static let disabled = WritingToolsBehavior(name: "disabled")
}

public struct FindContext {
    public var isPresented: Binding<Bool>?
    public var supportsReplace: Bool
}

public struct TextInputDictationActivation: Equatable, Sendable {
    private let name: String
    nonisolated public static let onSelect = TextInputDictationActivation(name: "onSelect")
    nonisolated public static let onLook = TextInputDictationActivation(name: "onLook")
}

public struct TextInputDictationBehavior: Equatable, Sendable {
    private let name: String
    private var activation: TextInputDictationActivation?
    nonisolated public static let automatic = TextInputDictationBehavior(name: "automatic")
    nonisolated public static let preventDictation = TextInputDictationBehavior(name: "preventDictation")
    nonisolated public static func inline(activation: TextInputDictationActivation) -> TextInputDictationBehavior {
        TextInputDictationBehavior(name: "inline", activation: activation)
    }
}

public struct TextInputFormattingControlPlacement: Sendable {
    public struct Set: OptionSet, Sendable {
        public let rawValue: UInt
        nonisolated public init(rawValue: UInt) { self.rawValue = rawValue }
        nonisolated public static let accessoryBar = Set(rawValue: 1)
        nonisolated public static let contextMenu = Set(rawValue: 2)
        nonisolated public static let inputAssistant = Set(rawValue: 4)
        nonisolated public static let fontPanel = Set(rawValue: 8)
        nonisolated public static let all: Set = [.accessoryBar, .contextMenu, .inputAssistant, .fontPanel]
        nonisolated public static let `default`: Set = .all
    }
}

extension View {
    /// The hosts have no Writing Tools.
    public func writingToolsBehavior(_ behavior: WritingToolsBehavior) -> some View { environment(\.writingToolsBehavior, behavior) }

    public func writingToolsAffordanceVisibility(_ visibility: Visibility) -> some View { self }

    /// The system's keyboard decides about dictation.
    public func searchDictationBehavior(_ dictationBehavior: TextInputDictationBehavior) -> some View { self }

    /// Text is edited without formatting, so there are no controls to hide.
    public func textInputFormattingControlVisibility(
        _ visibility: Visibility, for placement: TextInputFormattingControlPlacement.Set
    ) -> some View { self }

    public func findNavigator(isPresented: Binding<Bool>) -> some View {
        _hasNoEffectYet()
        return self
    }

    /// There is no find bar to turn off.
    public func findDisabled(_ isDisabled: Bool = true) -> some View { self }
}

/// The color of a field's placeholder.
public struct PlaceholderTextShapeStyle: ShapeStyle, Equatable, Hashable, Sendable {
    nonisolated public init() {}
    public var resolvedColorValue: ColorValue? { HierarchicalShapeStyle.tertiary.resolvedColorValue }
}

extension ShapeStyle where Self == PlaceholderTextShapeStyle {
    nonisolated public static var placeholder: PlaceholderTextShapeStyle { PlaceholderTextShapeStyle() }
}
