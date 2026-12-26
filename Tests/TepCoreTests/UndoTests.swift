import Foundation
import Observation
import Testing
@testable import TepCore
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

@Suite("Undo")
@MainActor
struct UndoManagerTests {
    private final class Counter {
        var value = 0
        let undo = TepUndoManager()
        func set(_ new: Int) {
            let old = value
            undo.registerUndo(withTarget: self) { $0.set(old) }
            value = new
        }
    }

    @Test("What one event registers is undone and redone together")
    func events() async throws {
        let counter = Counter(), undo = counter.undo
        #expect(!undo.canUndo && undo.undoMenuItemTitle == "Undo")
        counter.set(1)
        counter.set(2)
        undo.setActionName("Count")
        #expect(undo.canUndo && undo.groupingLevel == 1)
        for _ in 0..<1000 where undo.groupingLevel > 0 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(undo.groupingLevel == 0, "the event is over")
        counter.set(3)
        undo.undo()
        #expect(counter.value == 2)
        #expect(undo.undoMenuItemTitle == "Undo Count" && undo.canRedo)
        undo.undo()
        #expect(counter.value == 0)
        #expect(!undo.canUndo && undo.redoMenuItemTitle == "Redo Count")
        undo.redo()
        #expect(counter.value == 2 && undo.undoActionName == "Count")
        undo.redo()
        #expect(counter.value == 3 && !undo.canRedo)
        undo.undo()
        counter.set(9)
        #expect(!undo.canRedo, "there is nothing to go back to after a change")
    }

    @Test("Groups of the app's own, limits, pauses, and targets that are gone")
    func groups() {
        let counter = Counter(), undo = counter.undo
        undo.groupsByEvent = false
        for value in 1...3 { counter.set(value) }
        undo.undo()
        #expect(counter.value == 2)
        undo.beginUndoGrouping()
        counter.set(5)
        undo.beginUndoGrouping()
        counter.set(6)
        undo.endUndoGrouping()
        undo.endUndoGrouping()
        undo.undo()
        #expect(counter.value == 2)
        undo.disableUndoRegistration()
        counter.set(7)
        undo.enableUndoRegistration()
        undo.levelsOfUndo = 1
        undo.undo()
        #expect(counter.value == 1 && !undo.canUndo)
        undo.registerUndo(withTarget: Counter()) { _ in Issue.record("it is gone") }
        undo.undo()
        counter.set(4)
        undo.removeAllActions(withTarget: counter)
        #expect(!undo.canUndo)
    }

    @Test("An app's group takes the place of a standard one")
    func replacedGroups() {
        struct Value: FileDocument {
            static let readableContentTypes: [UTType] = [.plainText]
            init() {}
            init(configuration: ReadConfiguration) throws {}
            func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data()) }
        }
        func titles(_ scene: some Scene) -> [String] {
            var collected = _CollectedScenes()
            (scene as? any _SceneContentProvider)?._collectScenes(into: &collected)
            return CommandMenuDescriptor.resolved(collected.primaryCommandMenus + [_UndoMenuItems.descriptor]).flatMap { $0.items.map(\.title) }
        }
        let group = DocumentGroup(newDocument: Value()) { _ in Text("Page") }
        #expect(titles(group) == ["New", "Open...", "Save", "Save As...", "Undo", "Redo"])
        let own = titles(group.commands {
            CommandGroup(replacing: .undoRedo) { Button("Back") {} }
            CommandGroup(after: .newItem) { Button("Import") {} }
        })
        #expect(Set(own) == ["New", "Open...", "Save", "Save As...", "Back", "Import"])
    }
}

extension DocumentTests {
    @Observable
    fileprivate final class Note: ReferenceFileDocument, @unchecked Sendable {
        nonisolated static let readableContentTypes: [UTType] = [.plainText]
        var text: String
        init(_ text: String) { self.text = text }
        init(configuration: ReadConfiguration) throws {
            text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
        }
        func snapshot(contentType: UTType) throws -> String { text }
        func fileWrapper(snapshot: String, configuration: WriteConfiguration) throws -> FileWrapper {
            FileWrapper(regularFileWithContents: Data(snapshot.utf8))
        }
    }

    private struct NoteEditor: View {
        let note: Note
        @Environment(\.undoManager) private var undoManager
        var body: some View {
            Text(note.text)
            Button("Write") { note.text += "!" }
                .onChange(of: note.text) { old, _ in
                    undoManager?.registerUndo(withTarget: note) { $0.text = old }
                    undoManager?.setActionName("Typing")
                }
        }
    }

    private struct DocumentApp: App {
        var body: some Scene { DocumentGroup(newDocument: { Note("A") }) { NoteEditor(note: $0.document) } }
    }

    private struct WindowApp: App {
        @State private var note = Note("A")
        var body: some Scene {
            WindowGroup { NoteEditor(note: note) }.commands { CommandMenu("Tools") { Button("Tidy") {} } }
        }
    }

    @Test("The Edit menu undoes and redoes what an editor registers, in a document or any other window", arguments: [true, false])
    func undoInWindow(ofDocument: Bool) async throws {
        TepPlatformIncomingURLCenter.shared.reset()
        let backend = MockBackend(), reconciler = Reconciler(backend: backend)
        if ofDocument { reconciler.mount(app: DocumentApp()) } else { reconciler.mount(app: WindowApp()) }
        defer {
            reconciler.unmount()
            TepHostWindow.shared.documentCommands.reset()
            TepPlatformIncomingURLCenter.shared.reset()
        }
        func settle() {
            reconciler.flushIfNeeded()
            backend.drainFlushes()
        }
        func shows(_ text: String) -> Bool { backend.widgets.values.contains { $0.descriptor.properties.text == text } }
        func item(_ prefix: String) throws -> (handle: WidgetHandle, title: String, isDisabled: Bool) {
            let found = try #require(backend.widgets.first { $0.value.descriptor.properties.title?.hasPrefix(prefix) == true }, "no \(prefix)")
            return (found.key, found.value.descriptor.properties.title ?? "", found.value.descriptor.properties.isDisabled == true)
        }
        func press(_ prefix: String) throws {
            backend.tap(try item(prefix).handle)
            settle()
        }
        let undo = TepHostWindow.shared.documentCommands.undo
        // The menu hears of a change a moment later where the main actor isn't on the main thread, as in tests on Linux.
        func wait(_ what: String, _ isDone: () throws -> Bool) async throws {
            for _ in 0..<1000 {
                settle()
                if try isDone() { return }
                try await Task.sleep(for: .milliseconds(5))
            }
            Issue.record("\(what)")
        }
        settle()
        try press("Write")
        #expect(shows("A!"))
        #if !os(macOS)
        try await wait("there is something to undo") {
            try item("Undo").title == "Undo Typing" && !item("Undo").isDisabled && item("Redo").isDisabled
        }
        try await wait("the event ends before the next one") { undo.manager.groupingLevel == 0 }
        try press("Write")
        #expect(shows("A!!"))
        try press("Undo")
        #expect(shows("A!"))
        try await wait("there is something to redo") { try item("Redo").title == "Redo Typing" && !item("Redo").isDisabled }
        try press("Undo")
        #expect(shows("A"))
        try await wait("all is undone") { try item("Undo").isDisabled }
        try press("Redo")
        #expect(shows("A!"))
        try await wait("one is left") { try !item("Undo").isDisabled && !item("Redo").isDisabled }
        try press("Redo")
        #expect(shows("A!!"))
        try await wait("all is back") { try item("Redo").isDisabled }
        TepDocumentCommandBridge.shared.onNew?()
        settle()
        #else
        try press("Undo")
        #expect(shows("A") && undo.canUndo)
        #endif
    }
}
