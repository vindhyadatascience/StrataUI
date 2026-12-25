// `TextEditor` for an `AttributedString`: what is selected, what new text looks like, and which formats are allowed.

import Foundation

// MARK: - Selection

/// What is selected in a `TextEditor` for an `AttributedString`, or where the cursor is and how text typed there looks.
public struct AttributedTextSelection: Equatable, Sendable {
    public enum Indices: Equatable, Sendable {
        case insertionPoint(AttributedString.Index)
        #if !canImport(Darwin)
        case ranges(RangeSet<AttributedString.Index>)
        #else
        case range(Range<AttributedString.Index>)
        #endif
    }

    /// The hosts select one range. Nil if none has been set.
    var range: Range<AttributedString.Index>?
    var typing: AttributeContainer?

    public init() {}

    public init(insertionPoint: AttributedString.Index, typingAttributes: AttributeContainer? = nil) {
        range = insertionPoint..<insertionPoint
        typing = typingAttributes
    }

    public init(range: Range<AttributedString.Index>) { self.range = range }

    #if !canImport(Darwin)
    /// The hosts select one range: the first of these.
    public init(ranges: RangeSet<AttributedString.Index>) { range = ranges.ranges.first }
    #endif

    init(offsets: Range<Int>, in text: AttributedString) {
        range = text.index(atUTF16: offsets.lowerBound)..<text.index(atUTF16: offsets.upperBound)
    }

    /// An index past the end of a text that got shorter is its end.
    func range(in text: AttributedString) -> Range<AttributedString.Index> {
        let end = text.endIndex, start = text.startIndex
        guard let range else { return end..<end }
        return min(max(range.lowerBound, start), end)..<min(max(range.upperBound, start), end)
    }

    func offsets(in text: AttributedString) -> Range<Int> {
        let range = range(in: text)
        let lower = String(text.characters[text.startIndex..<range.lowerBound]).utf16.count
        return lower..<lower + String(text.characters[range]).utf16.count
    }

    public func indices(in text: AttributedString) -> Indices {
        let range = range(in: text)
        if range.isEmpty { return .insertionPoint(range.lowerBound) }
        #if !canImport(Darwin)
        return .ranges(RangeSet(range))
        #else
        return .range(range)
        #endif
    }

    public func affinity(in text: AttributedString) -> TextSelectionAffinity { .automatic }

    /// How text looks that is typed now: as what is selected, or as the character before the cursor.
    public func typingAttributes(in text: AttributedString) -> AttributeContainer {
        if let typing { return typing }
        let range = range(in: text)
        return range.isEmpty ? text.attributesOfNewText(at: range.lowerBound) : text.runs[range.lowerBound].attributes
    }

    /// Those of each part of what is selected, or of what is typed now.
    public func attributes(in text: AttributedString) -> Attributes<AttributedString> {
        let range = range(in: text)
        return Attributes(containers: range.isEmpty ? [typingAttributes(in: text)] : text[range].runs.map(\.attributes))
    }

    public struct Attributes<Text>: Sequence {
        let containers: [AttributeContainer]
        public func makeIterator() -> some IteratorProtocol<AttributeContainer> { containers.makeIterator() }

        public subscript<K: AttributedStringKey>(type: K.Type) -> [K.Value?] where K.Value: Sendable { containers.map { $0[type] } }
        public subscript<K: AttributedStringKey>(type: KeyPath<AttributeDynamicLookup, K>) -> [K.Value?] where K.Value: Sendable { self[K.self] }
    }
}

extension AttributedString {
    func index(atUTF16 offset: Int) -> Index {
        var index = startIndex, passed = 0
        while index < endIndex, passed < offset {
            passed += characters[index].utf16.count
            index = characters.index(after: index)
        }
        return index
    }

    func attributesOfNewText(at index: Index) -> AttributeContainer {
        guard startIndex < endIndex else { return AttributeContainer() }
        guard index > startIndex else { return runs[startIndex].attributes }
        var attributes = runs[characters.index(before: index)].attributes
        // What is typed after a link isn't a part of it.
        if attributes.link != nil, index == endIndex || runs[index].link != attributes.link { attributes.link = nil }
        return attributes
    }

    /// Changes the text to `new`, as someone typed it: what stays keeps its attributes. Returns where the change ends.
    @discardableResult
    mutating func edit(to new: String, selection: AttributedTextSelection? = nil) -> Index {
        let old = Array(characters), new = Array(new)
        let most = Swift.min(old.count, new.count)
        var same = 0
        while same < most, old[same] == new[same] { same += 1 }
        var end = 0
        while end < most - same, old[old.count - 1 - end] == new[new.count - 1 - end] { end += 1 }
        // One of several equal letters: the new one is where the cursor was.
        if let selection, new.count > old.count {
            let cursor = characters.distance(from: startIndex, to: selection.range(in: self).lowerBound)
            if cursor < same, end == old.count - same, old[cursor...] == new[(cursor + new.count - old.count)...] { (same, end) = (cursor, old.count - cursor) }
        }
        let start = characters.index(startIndex, offsetBy: same), stop = characters.index(startIndex, offsetBy: old.count - end)
        var attributes = start < stop ? runs[start].attributes : attributesOfNewText(at: start)
        if let selection, let typing = selection.typing, selection.range(in: self).lowerBound == start { attributes = typing }
        let inserted = AttributedString(String(new[same..<new.count - end]), attributes: attributes)
        replaceSubrange(start..<stop, with: inserted)
        return characters.index(startIndex, offsetBy: new.count - end)
    }
}

public extension AttributedString {
    /// Changes the attributes of what is selected. Without a selection, of what is typed next.
    mutating func transformAttributes<E: Error>(
        in selection: inout AttributedTextSelection, body: (inout AttributeContainer) throws(E) -> Void
    ) throws(E) {
        let range = selection.range(in: self)
        guard !range.isEmpty else {
            var typing = selection.typingAttributes(in: self)
            try body(&typing)
            selection = AttributedTextSelection(insertionPoint: range.lowerBound, typingAttributes: typing)
            return
        }
        let parts = self[range].runs.map { ($0.range, $0.attributes) }
        for (part, attributes) in parts {
            var attributes = attributes
            try body(&attributes)
            self[part].setAttributes(attributes)
        }
    }

    /// Changes the text, and the selection so that it selects the same as before.
    mutating func transform<E: Error>(
        updating selection: inout AttributedTextSelection, body: (inout AttributedString) throws(E) -> Void
    ) throws(E) {
        let old = Array(characters), range = selection.range(in: self)
        let lower = characters.distance(from: startIndex, to: range.lowerBound), upper = characters.distance(from: startIndex, to: range.upperBound)
        try body(&self)
        let new = Array(characters), most = Swift.min(old.count, new.count)
        var same = 0
        while same < most, old[same] == new[same] { same += 1 }
        var end = 0
        while end < most - same, old[old.count - 1 - end] == new[new.count - 1 - end] { end += 1 }
        func moved(_ offset: Int) -> Index {
            let place = offset <= same ? offset : offset >= old.count - end ? offset + new.count - old.count : Swift.min(offset, new.count - end)
            return characters.index(startIndex, offsetBy: Swift.min(Swift.max(place, 0), new.count))
        }
        let (first, last) = (moved(lower), moved(upper))
        let typing = selection.typing
        selection = AttributedTextSelection(range: first..<Swift.max(first, last))
        selection.typing = typing
    }

    mutating func replaceSelection(_ selection: inout AttributedTextSelection, withCharacters newContent: some Collection<Character>) {
        replaceSelection(&selection, with: AttributedString(String(newContent), attributes: selection.typingAttributes(in: self)))
    }

    mutating func replaceSelection(_ selection: inout AttributedTextSelection, with newContent: some AttributedStringProtocol) {
        let range = selection.range(in: self)
        let end = characters.distance(from: startIndex, to: range.lowerBound) + newContent.characters.count
        replaceSubrange(range, with: newContent)
        selection = AttributedTextSelection(insertionPoint: characters.index(startIndex, offsetBy: end))
    }

    #if !canImport(Darwin)
    subscript(selection: AttributedTextSelection) -> DiscontiguousAttributedSubstring { self[RangeSet(selection.range(in: self))] }
    #endif
}

// MARK: - Allowed formats

/// Which attributes a text can have in an editor: a list of constraints.
public protocol AttributedTextFormattingDefinition<Scope> {
    associatedtype Body: AttributedTextFormattingDefinition
    associatedtype Scope: AttributeScope where Scope == Body.Scope
    @AttributedTextFormatting.DefinitionBuilder<Scope> var body: Body { get }
    func _constrain(_ attributes: inout AttributeContainer)
}

public extension AttributedTextFormattingDefinition {
    typealias ValueConstraint = AttributedTextFormatting.ValueConstraint

    func _constrain(_ attributes: inout AttributeContainer) { body._constrain(&attributes) }
    func constrain(_ container: inout AttributeContainer) { _constrain(&container) }

    func constrain(_ string: inout AttributedString) {
        for (range, attributes) in string.runs.map({ ($0.range, $0.attributes) }) {
            var allowed = attributes
            _constrain(&allowed)
            if allowed != attributes { string[range].setAttributes(allowed) }
        }
    }
}

/// Decides about the value of one attribute, by those of all.
public protocol AttributedTextValueConstraint: Hashable, Sendable, AttributedTextFormattingDefinition {
    associatedtype AttributeKey: AttributedStringKey where AttributeKey.Value: Sendable
    typealias Attributes = AttributedTextFormatting.AttributeContainerProxy<Scope, AttributeKey>
    func constrain(_ container: inout Attributes)
}

public extension AttributedTextValueConstraint {
    var body: Self { self }

    func _constrain(_ attributes: inout AttributeContainer) {
        var proxy = Attributes(container: attributes)
        constrain(&proxy)
        attributes = proxy.container
    }
}

public enum AttributedTextFormatting {
    /// The attributes of a part of a text. Only the constraint's own can be changed.
    @dynamicMemberLookup
    public struct AttributeContainerProxy<Scope: AttributeScope, Attribute: AttributedStringKey>: Sendable where Attribute.Value: Sendable {
        var container: AttributeContainer

        public subscript<K: AttributedStringKey>(key: K.Type) -> K.Value? where K.Value: Sendable { container[key] }
        public subscript<K: AttributedStringKey>(dynamicMember keyPath: KeyPath<AttributeDynamicLookup, K>) -> K.Value? where K.Value: Sendable { container[K.self] }
        public subscript<K: AttributedStringKey>(dynamicMember keyPath: KeyPath<Scope, K>) -> K.Value? where K.Value: Sendable { container[K.self] }

        public subscript(key: Attribute.Type) -> Attribute.Value? {
            get { container[key] }
            set { container[key] = newValue }
        }
        public subscript(dynamicMember keyPath: KeyPath<Scope, Attribute>) -> Attribute.Value? {
            get { container[Attribute.self] }
            set { container[Attribute.self] = newValue }
        }
        public subscript(dynamicMember keyPath: KeyPath<AttributeDynamicLookup, Attribute>) -> Attribute.Value? {
            get { container[Attribute.self] }
            set { container[Attribute.self] = newValue }
        }
    }

    /// Allows some values, and changes others to a default.
    public struct ValueConstraint<Scope: AttributeScope, AttributeKey: AttributedStringKey>: AttributedTextValueConstraint
    where AttributeKey.Value: Sendable & Hashable {
        let allowed: Set<AttributeKey.Value?>
        let fallback: AttributeKey.Value?

        public init(for keyPath: KeyPath<Scope, AttributeKey>, values allowedValues: Set<AttributeKey.Value?>, default defaultValue: AttributeKey.Value?) {
            (allowed, fallback) = (allowedValues, defaultValue)
        }

        public init(for attribute: AttributeKey.Type, values allowedValues: Set<AttributeKey.Value?>, default defaultValue: AttributeKey.Value?) {
            (allowed, fallback) = (allowedValues, defaultValue)
        }

        public func constrain(_ container: inout Attributes) {
            if !allowed.contains(container[AttributeKey.self]) { container[AttributeKey.self] = fallback }
        }
    }

    public struct EmptyDefinition<Scope: AttributeScope>: AttributedTextFormattingDefinition {
        public init() {}
        public var body: Self { self }
        public func _constrain(_ attributes: inout AttributeContainer) {}
    }

    public struct AnyDefinition<Scope: AttributeScope>: AttributedTextFormattingDefinition {
        private let constrained: (inout AttributeContainer) -> Void
        public init<D: AttributedTextFormattingDefinition>(_ definition: D) where Scope == D.Scope { constrained = { definition._constrain(&$0) } }
        public var body: Self { self }
        public func _constrain(_ attributes: inout AttributeContainer) { constrained(&attributes) }
    }

    /// One after the other: a later one sees what those before it allowed.
    public struct TupleDefinition<Scope: AttributeScope, each Definition: AttributedTextFormattingDefinition>: AttributedTextFormattingDefinition {
        let definition: (repeat each Definition)
        public init(definition: repeat each Definition) { self.definition = (repeat each definition) }
        public var body: Self { self }
        public func _constrain(_ attributes: inout AttributeContainer) { repeat (each definition)._constrain(&attributes) }
    }

    @resultBuilder
    public struct DefinitionBuilder<Scope: AttributeScope> {
        public static func buildExpression<D: AttributedTextFormattingDefinition>(_ definition: D) -> D where Scope == D.Scope { definition }
        public static func buildBlock<D: AttributedTextFormattingDefinition>(_ definition: D) -> D { definition }
        public static func buildBlock() -> EmptyDefinition<Scope> { .init() }
        public static func buildBlock<F: AttributedTextFormattingDefinition, each D: AttributedTextFormattingDefinition>(
            _ first: F, _ definition: repeat each D
        ) -> TupleDefinition<F.Scope, F, repeat each D> { .init(definition: first, repeat each definition) }
        public static func buildLimitedAvailability<D: AttributedTextFormattingDefinition>(_ definition: D) -> AnyDefinition<Scope> where Scope == D.Scope { .init(definition) }
        public static func buildIf<D: AttributedTextFormattingDefinition>(_ definition: D?) -> AnyDefinition<Scope> where Scope == D.Scope {
            definition.map(AnyDefinition.init) ?? .init(EmptyDefinition())
        }
        public static func buildEither<D: AttributedTextFormattingDefinition>(first: D) -> AnyDefinition<Scope> where Scope == D.Scope { .init(first) }
        public static func buildEither<D: AttributedTextFormattingDefinition>(second: D) -> AnyDefinition<Scope> where Scope == D.Scope { .init(second) }
    }
}

private struct TextFormattingKey: EnvironmentKey {
    static var defaultValue: (any AttributedTextFormattingDefinition)? { nil }
}

extension EnvironmentValues {
    var textFormatting: (any AttributedTextFormattingDefinition)? {
        get { self[TextFormattingKey.self] }
        set { self[TextFormattingKey.self] = newValue }
    }
}

public extension View {
    /// What the text in the editors inside can look like. Attributes outside of the definition's scope stay as they are.
    func attributedTextFormattingDefinition<D: AttributedTextFormattingDefinition>(_ definition: D) -> some View {
        environment(\.textFormatting, definition)
    }

    func attributedTextFormattingDefinition<S: AttributeScope>(_ scope: S.Type) -> some View {
        environment(\.textFormatting, AttributedTextFormatting.EmptyDefinition<S>())
    }

    func attributedTextFormattingDefinition<S: AttributeScope>(_ path: KeyPath<AttributeScopes, S.Type>) -> some View {
        environment(\.textFormatting, AttributedTextFormatting.EmptyDefinition<S>())
    }
}

// MARK: - The editor

/// The text of a `TextEditor` that has attributes.
struct RichText {
    let text: Binding<AttributedString>
    let selection: Binding<AttributedTextSelection>?

    @MainActor
    func apply(to props: inout WidgetProperties, _ environment: EnvironmentValues) {
        var shown = text.wrappedValue
        environment.textFormatting?.constrain(&shown)
        props.text = String(shown.characters)
        props.textRuns = Text(shown).styledPieces.map(TextRun.init)
        guard let selection else { return }
        nonisolated(unsafe) let (text, now) = (text, selection)
        let offsets = now.wrappedValue.range == nil ? nil : now.wrappedValue.offsets(in: text.wrappedValue)
        props.textSelection = _TextSelectionLink(offsets: offsets) { offsets in
            let current = text.wrappedValue
            // Where the cursor is already, it keeps what is typed next.
            if now.wrappedValue.range != nil, now.wrappedValue.offsets(in: current) == offsets { return }
            now.wrappedValue = AttributedTextSelection(offsets: offsets, in: current)
        }
    }

    /// Each keeps the attributes of its first character.
    @MainActor
    func replace(_ ranges: [Range<Int>], with new: String, _ environment: EnvironmentValues) {
        var changed = text.wrappedValue
        for range in ranges.reversed() {
            let place = changed.index(atUTF16: range.lowerBound)..<changed.index(atUTF16: range.upperBound)
            let attributes = changed[place].runs.first?.attributes ?? AttributeContainer()
            changed.replaceSubrange(place, with: AttributedString(new, attributes: attributes))
        }
        environment.textFormatting?.constrain(&changed)
        text.wrappedValue = changed
        // Its places were in the old text.
        if let first = ranges.first {
            selection?.wrappedValue = AttributedTextSelection(insertionPoint: changed.index(atUTF16: first.lowerBound + new.utf16.count))
        }
    }

    @MainActor
    func edited(to new: String, _ environment: EnvironmentValues) {
        var changed = text.wrappedValue
        guard String(changed.characters) != new else { return }
        let end = changed.edit(to: new, selection: selection?.wrappedValue)
        environment.textFormatting?.constrain(&changed)
        text.wrappedValue = changed
        selection?.wrappedValue = AttributedTextSelection(insertionPoint: end)
    }
}

public extension TextEditor {
    /// Edits text with attributes. On Windows they are kept, but not shown yet.
    nonisolated init(text: Binding<AttributedString>, selection: Binding<AttributedTextSelection>? = nil) {
        self.init(RichText(text: text, selection: selection))
    }
}
