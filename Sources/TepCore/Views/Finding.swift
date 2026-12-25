// The find bar of `.findNavigator`, made of TepUI's own views, for the text editors in a view.

import Foundation

public struct FindContext: Sendable {
    public var isPresented: Binding<Bool>?
    public var supportsReplace: Bool
}

/// The editors to search, what is searched for, and where the person is.
@MainActor
final class _Finder {
    struct Editor {
        weak var node: ViewNode?
        var text: @MainActor () -> String
        /// Replaces these ranges, in UTF-16 units and in order.
        var replace: @MainActor ([Range<Int>], String) -> Void
        var canReplace: Bool
        var searched: (text: String, query: String, matches: [Range<Int>])?
    }

    struct Match: Equatable {
        var editor: ObjectIdentifier
        var range: Range<Int>
    }

    private var editors: [Editor] = []
    /// The current match is the first from here on.
    private var place: (editor: ObjectIdentifier, offset: Int)?
    /// Whether the current match should be selected, until the person selects something.
    private var isSelecting = false
    private var isTelling = false
    var changed: (@MainActor () -> Void)?
    private(set) var query = ""

    var hasEditors: Bool { editors.contains { $0.node != nil } }
    var canReplace: Bool { editors.contains { $0.node != nil && $0.canReplace } }

    // MARK: Editors

    func add(_ editor: Editor) {
        editors.removeAll { $0.node == nil }
        guard let index = editors.firstIndex(where: { $0.node === editor.node }) else {
            editors.append(editor)
            return tellLater()
        }
        let last = editors[index]
        editors[index] = editor
        editors[index].searched = last.searched
        if last.canReplace != editor.canReplace || !query.isEmpty && last.searched?.text != editor.text() { tellLater() }
    }

    func remove(_ node: ViewNode) {
        guard let index = editors.firstIndex(where: { $0.node === node }) else { return }
        editors.remove(at: index)
        tellLater()
    }

    /// The bar isn't updated while views are.
    private func tellLater() {
        guard !isTelling else { return }
        isTelling = true
        Task { @MainActor [weak self] in
            self?.isTelling = false
            self?.changed?()
        }
    }

    // MARK: Matches

    static func matches(of query: String, in text: String) -> [Range<Int>] {
        guard !query.isEmpty else { return [] }
        var found: [Range<Int>] = [], start = text.startIndex
        // Counted on from the last match: from the start each time would take long in a long text.
        var counted = text.startIndex, units = 0
        while let range = text.range(of: query, options: .caseInsensitive, range: start..<text.endIndex), !range.isEmpty {
            units += text.utf16.distance(from: counted, to: range.lowerBound)
            let length = text.utf16.distance(from: range.lowerBound, to: range.upperBound)
            found.append(units..<(units + length))
            units += length
            (counted, start) = (range.upperBound, range.upperBound)
        }
        return found
    }

    var matches: [Match] {
        editors.indices.flatMap { index -> [Match] in
            guard let node = editors[index].node else { return [] }
            let text = editors[index].text()
            if editors[index].searched.map({ $0.text != text || $0.query != query }) ?? true {
                editors[index].searched = (text, query, Self.matches(of: query, in: text))
            }
            return editors[index].searched!.matches.map { Match(editor: ObjectIdentifier(node), range: $0) }
        }
    }

    /// The place of the current one in `matches`.
    func currentIndex(in matches: [Match]) -> Int? {
        guard !matches.isEmpty else { return nil }
        guard let place else { return 0 }
        if let index = matches.firstIndex(where: { $0.editor == place.editor && $0.range.lowerBound >= place.offset }) { return index }
        // After the last one of this editor comes the next editor.
        return matches.lastIndex { $0.editor == place.editor }.map { ($0 + 1) % matches.count } ?? 0
    }

    // MARK: What the person does

    func search(for new: String) {
        query = new
        isSelecting = true
        changed?()
    }

    func move(by step: Int) {
        let matches = matches
        guard let current = currentIndex(in: matches) else { return }
        // From the cursor, the next match is the current one.
        let next = isSelecting ? (current + step + matches.count) % matches.count : step > 0 ? current : (current - 1 + matches.count) % matches.count
        place = (matches[next].editor, matches[next].range.lowerBound)
        isSelecting = true
        changed?()
    }

    func replaceCurrent(with replacement: String) {
        let matches = matches
        guard let current = currentIndex(in: matches), let editor = editor(matches[current].editor), editor.canReplace else { return }
        editor.replace([matches[current].range], replacement)
        // What was put in isn't found again.
        place = (matches[current].editor, matches[current].range.lowerBound + replacement.utf16.count)
        isSelecting = true
        changed?()
    }

    func replaceAll(with replacement: String) {
        let matches = matches
        for editor in editors where editor.canReplace {
            guard let node = editor.node else { continue }
            let ranges = matches.filter { $0.editor == ObjectIdentifier(node) }.map(\.range)
            if !ranges.isEmpty { editor.replace(ranges, replacement) }
        }
        isSelecting = false
        changed?()
    }

    func selected(_ range: Range<Int>, in node: ViewNode, isActive: Bool) {
        let matches = isActive ? matches : []
        if isSelecting, let current = currentIndex(in: matches), matches[current] == Match(editor: ObjectIdentifier(node), range: range) { return }
        isSelecting = false
        place = (ObjectIdentifier(node), range.lowerBound)
        if isActive, !query.isEmpty { changed?() }
    }

    private func editor(_ id: ObjectIdentifier) -> Editor? { editors.first { $0.node.map(ObjectIdentifier.init) == id } }

    // MARK: What the editor shows

    /// Marks the matches in the editor of `node`, and selects the current one.
    func mark(_ props: inout WidgetProperties, in node: ViewNode, isActive: Bool) {
        let link = props.textSelection, matches = isActive ? matches : [], id = ObjectIdentifier(node)
        let current = currentIndex(in: matches).map { matches[$0] }
        var offsets = link?.offsets ?? []
        if isSelecting, let current, current.editor == id { offsets = [current.range.lowerBound, current.range.upperBound] }
        props.textSelection = _TextSelectionLink(offsets: offsets.count == 2 ? offsets[0]..<offsets[1] : nil) { [weak self, weak node] range in
            if let self, let node { selected(range, in: node, isActive: isActive) }
            link?.changed(range)
        }
        props.showsTextRuns = true
        let own = matches.filter { $0.editor == id }
        guard !own.isEmpty else { return }
        let runs = props.textRuns ?? [TextRun(TextPiece(text: props.text ?? ""))]
        props.textRuns = TextRun.marking(runs, own.map { ($0.range, $0 == current) })
    }
}

extension TextRun {
    /// The runs with a background behind these ranges, which are in order and in UTF-16 units.
    static func marking(_ runs: [TextRun], _ marks: [(range: Range<Int>, isCurrent: Bool)]) -> [TextRun] {
        var result: [TextRun] = [], start = 0, next = 0
        for run in runs {
            let units = run.text.utf16, end = start + units.count
            var from = start
            func add(upTo to: Int, _ isCurrent: Bool?) {
                guard to > from else { return }
                var part = run
                part.text = String(
                    decoding: units[units.index(units.startIndex, offsetBy: from - start)..<units.index(units.startIndex, offsetBy: to - start)], as: UTF16.self)
                if let isCurrent {
                    part.backgroundColor = Color(red: 1, green: isCurrent ? 0.6 : 0.9, blue: isCurrent ? 0 : 0.4).value
                    part.foregroundColor = Color.black.value
                }
                result.append(part)
                from = to
            }
            while next < marks.count, marks[next].range.lowerBound < end {
                let mark = marks[next]
                add(upTo: max(from, mark.range.lowerBound), nil)
                add(upTo: min(end, mark.range.upperBound), mark.isCurrent)
                // The rest of it is in the next run.
                if mark.range.upperBound > end { break }
                next += 1
            }
            add(upTo: end, nil)
            start = end
        }
        return result
    }
}

/// What a `.findNavigator` tells the editors in it. Another `revision` has them shown again.
struct _Finding: Equatable {
    let finder: _Finder
    var isActive: Bool
    var revision: Int

    nonisolated static func == (a: Self, b: Self) -> Bool { a.finder === b.finder && a.isActive == b.isActive && a.revision == b.revision }
}

private struct _FindingKey: EnvironmentKey { static var defaultValue: _Finding? { nil } }
private struct _FindPresentedKey: EnvironmentKey { static var defaultValue: Binding<Bool>? { nil } }
private struct _FindDisabledKey: EnvironmentKey { static var defaultValue: Bool { false } }
private struct _ReplaceDisabledKey: EnvironmentKey { static var defaultValue: Bool { false } }

extension EnvironmentValues {
    var finding: _Finding? {
        get { self[_FindingKey.self] }
        set { self[_FindingKey.self] = newValue }
    }

    var findPresented: Binding<Bool>? {
        get { self[_FindPresentedKey.self] }
        set { self[_FindPresentedKey.self] = newValue }
    }

    var isFindDisabled: Bool {
        get { self[_FindDisabledKey.self] }
        set { self[_FindDisabledKey.self] = newValue }
    }

    var isReplaceDisabled: Bool {
        get { self[_ReplaceDisabledKey.self] }
        set { self[_ReplaceDisabledKey.self] = newValue }
    }

    /// The find bar of the `.findNavigator` around the view.
    public var findContext: FindContext? {
        guard let findPresented, !isFindDisabled else { return nil }
        return FindContext(isPresented: findPresented, supportsReplace: !isReplaceDisabled)
    }
}

private struct _FindNavigator<Content: View>: View {
    let content: Content
    @Binding var isPresented: Bool
    @State private var finder = _Finder()
    @State private var revision = 0

    init(content: Content, isPresented: Binding<Bool>) {
        self.content = content
        _isPresented = isPresented
    }

    var body: some View {
        let finder = finder, isShown = isPresented && finder.hasEditors
        VStack(spacing: 0) {
            // Over the text on a desktop, and by the keyboard on a phone.
            #if !os(Android)
            if isShown { _FindBar(finder: finder, revision: revision) { isPresented = false } }
            #endif
            content
                .environment(\.finding, _Finding(finder: finder, isActive: isShown, revision: revision))
                .environment(\.findPresented, $isPresented)
            #if os(Android)
            if isShown { _FindBar(finder: finder, revision: revision) { isPresented = false } }
            #endif
        }
        .onAppear { finder.changed = { revision += 1 } }
    }
}

private struct _FindBar: View {
    let finder: _Finder
    let revision: Int
    let close: @MainActor () -> Void
    @State private var query = ""
    @State private var replacement = ""
    @FocusState private var isFocused: Bool

    init(finder: _Finder, revision: Int, close: @escaping @MainActor () -> Void) {
        (self.finder, self.revision, self.close) = (finder, revision, close)
        _query = State(initialValue: finder.query)
    }

    var body: some View {
        let matches = finder.matches, current = finder.currentIndex(in: matches)
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("Find", text: Binding(get: { query }, set: { query = $0; finder.search(for: $0) }))
                    .textFieldStyle(.roundedBorder)
                    .focused($isFocused)
                    .onSubmit { finder.move(by: 1) }
                if let current {
                    Text("\(current + 1) of \(matches.count)").font(.caption).foregroundStyle(.secondary)
                } else if !query.isEmpty {
                    Text("No results").font(.caption).foregroundStyle(.secondary)
                }
                Button("Previous", systemImage: "chevron.up") { finder.move(by: -1) }
                    .keyboardShortcut("g", modifiers: [.command, .shift])
                    .disabled(matches.isEmpty)
                Button("Next", systemImage: "chevron.down") { finder.move(by: 1) }
                    .keyboardShortcut("g")
                    .disabled(matches.isEmpty)
                Button("Done", systemImage: "xmark") { close() }
                    .keyboardShortcut(.cancelAction)
            }
            if finder.canReplace {
                HStack(spacing: 8) {
                    TextField("Replace with", text: $replacement)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { finder.replaceCurrent(with: replacement) }
                    Button("Replace") { finder.replaceCurrent(with: replacement) }.disabled(matches.isEmpty)
                    Button("All") { finder.replaceAll(with: replacement) }.disabled(matches.isEmpty)
                }
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(8)
        .background(BackgroundStyle(level: 1))
        .onAppear { isFocused = true }
    }
}

extension View {
    /// Shows a bar to find and replace text in the text editors in this view. It opens and closes with
    /// `isPresented`: the app has the button or menu item for it.
    public func findNavigator(isPresented: Binding<Bool>) -> some View { _FindNavigator(content: self, isPresented: isPresented) }

    public func findDisabled(_ isDisabled: Bool = true) -> some View { transformEnvironment(\.isFindDisabled) { $0 = $0 || isDisabled } }

    public func replaceDisabled(_ isDisabled: Bool = true) -> some View { transformEnvironment(\.isReplaceDisabled) { $0 = $0 || isDisabled } }
}
