#if compiler(>=6.4) // which has the Foundation for it
import Foundation
import Observation
import Testing
@testable import TepCore
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

@available(macOS 27, *)
@Observable
private final class Page: TepCore.Document {
    static let readableContentTypes: [UTType] = [.plainText]
    let place: URLDocumentConfiguration
    var text: String

    init(_ place: URLDocumentConfiguration, text: String = "New") { (self.place, self.text) = (place, text) }

    func reader(configuration: sending ReadConfiguration) -> sending FileWrapperDocumentReader<String> {
        FileWrapperDocumentReader(configuration) { file in
            guard let text = file.regularFileContents.flatMap({ String(data: $0, encoding: .utf8) }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return text
        }
    }

    @MainActor
    func apply(snapshot: sending String, previous: sending String?) async throws { text = snapshot }

    func writer(configuration: sending WriteConfiguration) -> sending FileWrapperDocumentWriter<String> {
        FileWrapperDocumentWriter(configuration) { snapshot, _ in FileWrapper(regularFileWithContents: Data(snapshot.utf8)) }
    }

    @MainActor
    func snapshot(contentType: UTType) async throws -> sending String { text }
}

/// Reads the file itself, tells how far it is, and writes nothing.
@available(macOS 27, *)
@Observable
private final class Lines: ReadableDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    var count = 0

    struct Reader: DocumentReader {
        @concurrent func read(from source: sending URL, progress: consuming Subprogress) async throws -> sending Int {
            let manager = progress.start(totalCount: 1)
            defer { manager.complete(count: 1) }
            return try String(contentsOf: source, encoding: .utf8).split(separator: "\n").count
        }
    }

    func reader(configuration: sending ReadConfiguration) -> sending Reader { Reader() }
    @MainActor
    func apply(snapshot: sending Int, previous: sending Int?) async throws { count = snapshot }
}

@available(macOS 27, *)
private struct PageEditor: View {
    let page: Page
    @Environment(\.documentConfiguration) private var configuration
    @Environment(\.openDocument) private var openDocument
    let other: URL?
    @State private var isExporting = false
    @State private var exported = "not exported"

    var body: some View {
        Text(page.text)
        Text(verbatim: "at \(configuration?.fileURL?.lastPathComponent ?? "-") \(configuration?.isEditable == true)")
        Text(verbatim: exported)
        Button("Edit") { page.text += "!" }
        Button("Export") { isExporting = true }
            .fileExporter(isPresented: $isExporting, document: page, contentType: .plainText, defaultFilename: "Copy") {
                exported = "exported \((try? $0.get().lastPathComponent) ?? "-")"
            }
        Button("Other") { Task { if let other { try? await openDocument(at: other) } } }
        NewDocumentButton("List", source: DocumentCreationSource(id: "list"))
    }
}

@MainActor
private final class AnsweringDialogs: FileDialogHandler {
    var requests: [FileDialogRequest] = []
    var answer: URL?
    func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
        requests.append(request)
        completion(answer.map { .success([$0]) } ?? .failure(FileDialogError.cancelled))
    }
}

extension DocumentTests {
    @available(macOS 27, *)
    @MainActor
    private final class Stage {
        let backend = MockBackend(), dialogs = AnsweringDialogs()
        let reconciler: Reconciler
        init(_ view: some View) {
            TepPlatformIncomingURLCenter.shared.reset()
            reconciler = Reconciler(backend: backend)
            reconciler.mount(view.environment(\.fileDialogHandler, dialogs))
        }
        var texts: [String] { backend.widgets.values.compactMap { $0.descriptor.properties.text } }
        var asksToSave: Bool {
            backend.widgets.values.contains {
                $0.descriptor.properties.alertTitle?.hasPrefix("Do you want to save") == true && $0.descriptor.properties.isPresented == true
            }
        }
        func wait(_ what: String, _ isDone: () throws -> Bool) async throws {
            for _ in 0..<2000 {
                reconciler.flushIfNeeded()
                backend.drainFlushes()
                if try isDone() { return }
                try await Task.sleep(for: .milliseconds(5))
            }
            Issue.record("\(what): \(texts)")
        }
        func press(_ title: String) throws {
            func says(_ widget: WidgetHandle) -> Bool {
                guard let shown = backend.widgets[widget] else { return false }
                return shown.descriptor.properties.title == title || shown.descriptor.properties.text == title || shown.children.contains(where: says)
            }
            backend.tap(try #require(backend.widgets.first { $0.value.descriptor.kind == .button && says($0.key) }?.key, "no button \(title)"))
            backend.drainFlushes()
        }
        func end() {
            reconciler.unmount()
            TepPlatformIncomingURLCenter.shared.reset()
        }
    }

    @available(macOS 27, *)
    @Test("A document of the new kind is made, opened, changed, saved and exported")
    func newKind() async throws {
        let first = folder.appendingPathComponent("first.txt"), second = folder.appendingPathComponent("second.txt")
        try Data("One".utf8).write(to: first)
        try Data("Two".utf8).write(to: second)
        let stage = Stage(DocumentGroup { page in
            PageEditor(page: page, other: second)
        } makeDocument: { place, context in
            try await Task.sleep(for: .milliseconds(20))
            return Page(place, text: context.creationSource?.id ?? "New")
        }.makeRootView())
        defer { stage.end() }
        try await stage.wait("the first one is new") { stage.texts.contains("New") && stage.texts.contains("at - true") }

        stage.dialogs.answer = first
        TepDocumentCommandBridge.shared.onOpen?()
        try await stage.wait("the file is open") { stage.texts.contains("One") && stage.texts.contains("at first.txt true") }
        #expect(stage.dialogs.requests.last?.allowedContentTypes == [.plainText])

        try stage.press("Edit")
        TepDocumentCommandBridge.shared.onSave?()
        try await stage.wait("the file is saved") { try String(contentsOf: first, encoding: .utf8) == "One!" }

        try stage.press("Edit")
        try stage.press("Other")
        try await stage.wait("the change isn't lost") { stage.asksToSave }
        try stage.press("Save")
        try await stage.wait("the other one is open") { stage.texts.contains("Two") && stage.texts.contains("at second.txt true") }
        #expect(try String(contentsOf: first, encoding: .utf8) == "One!!")

        stage.dialogs.answer = folder.appendingPathComponent("copy.txt")
        try stage.press("Export")
        try await stage.wait("it is exported") { stage.texts.contains("exported copy.txt") }
        #expect(stage.dialogs.requests.last?.defaultFilename == "Copy.txt")
        #expect(try String(contentsOf: folder.appendingPathComponent("copy.txt"), encoding: .utf8) == "Two")

        try stage.press("List")
        try await stage.wait("the button's own kind of document") { stage.texts.contains("list") && stage.texts.contains("at - true") }
    }

    @available(macOS 27, *)
    @Test("Making a document can be cancelled, a viewer only reads, and closing waits for the answer")
    func newKindElsewhere() async throws {
        let file = folder.appendingPathComponent("lines.txt")
        try Data("a\nb\nc".utf8).write(to: file)
        let cancelled = Stage(DocumentGroup { PageEditor(page: $0, other: nil) } makeDocument: { _, _ -> Page in throw CancellationError() }.makeRootView())
        try await cancelled.wait("there is none") { cancelled.texts.contains { $0.contains("No Document") }
            || cancelled.backend.widgets.values.contains { $0.descriptor.properties.title == "Open..." } }
        #expect(!cancelled.backend.widgets.values.contains { $0.descriptor.properties.isPresented == true }, "it is no error")
        cancelled.end()

        let viewer = Stage(DocumentGroup { (lines: Lines) in Text(verbatim: "\(lines.count) lines") }
            makeReadableDocument: { _, _ in Lines() }.makeRootView())
        viewer.dialogs.answer = file
        try viewer.press("Open...")
        try await viewer.wait("the file is read") { viewer.texts.contains("3 lines") }
        viewer.end()

        let stage = Stage(DocumentGroup { PageEditor(page: $0, other: nil) } makeDocument: { place, _ in Page(place) }.makeRootView())
        defer { stage.end() }
        try await stage.wait("a new one") { stage.texts.contains("New") }
        try await Task.sleep(for: .milliseconds(100))
        var closed = 0
        #expect(!TepHostWindow.shared.canClose { closed += 1 }, "what is saved has to be compared first")
        try await stage.wait("nothing was changed") { closed == 1 }
        try stage.press("Edit")
        #expect(!TepHostWindow.shared.canClose { closed += 1 })
        try await stage.wait("a change") { stage.asksToSave }
        try stage.press("Don't Save")
        #expect(closed == 2)
    }

    @Test("newDocument starts with a document of the app's, and a launch page opens a file")
    func newDocumentAction() async throws {
        TepPlatformIncomingURLCenter.shared.reset()
        struct Value: FileDocument {
            static let readableContentTypes: [UTType] = [.plainText]
            var text: String
            init(_ text: String) { self.text = text }
            init(configuration: ReadConfiguration) throws { text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self) }
            func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
        }
        struct Editor: View {
            let text: String
            @Environment(\.newDocument) private var newDocument
            var body: some View {
                Text(text)
                Button("Letter") { newDocument(Value("Dear Ada")) }
            }
        }
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(DocumentGroup(newDocument: Value("Empty")) { Editor(text: $0.document.text) }.makeRootView())
        backend.drainFlushes()
        func texts() -> [String] { backend.widgets.values.compactMap { $0.descriptor.properties.text } }
        func press(_ title: String, _ backend: MockBackend) throws {
            backend.tap(try #require(backend.widgets.first { $0.value.descriptor.properties.title == title }?.key))
            backend.drainFlushes()
        }
        #expect(texts().contains("Empty"))
        try press("Letter", backend)
        #expect(texts().contains("Dear Ada"))
        reconciler.unmount()
        TepPlatformIncomingURLCenter.shared.reset()

        let launch = MockBackend(), dialogs = AnsweringDialogs(), page = Reconciler(backend: launch)
        dialogs.answer = folder.appendingPathComponent("a.txt")
        page.mount(DocumentLaunchView("Notes", for: [.plainText]) { Button("Template") {} } onDocumentOpen: { Text(verbatim: "shows \($0.lastPathComponent)") }
            .documentLaunchSubtitle("Write").environment(\.fileDialogHandler, dialogs))
        launch.drainFlushes()
        func shown() -> [String] { launch.widgets.values.compactMap { $0.descriptor.properties.text } }
        #expect(shown().contains("Notes") && shown().contains("Write"))
        try press("Open...", launch)
        #expect(shown().contains("shows a.txt"))
        page.unmount()
    }
}
#endif
