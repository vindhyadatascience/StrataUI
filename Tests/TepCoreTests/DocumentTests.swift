import Foundation
import Testing
@testable import TepCore
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

private struct Note: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    var text = "New"
    init() {}
    init(configuration: ReadConfiguration) throws {
        guard let text = configuration.file.regularFileContents.flatMap({ String(data: $0, encoding: .utf8) }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = text
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private final class Drawing: ReferenceFileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    @TepCore.Published var text = "Blank"
    init() {}
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }
    func snapshot(contentType: UTType) throws -> String { text }
    func fileWrapper(snapshot: String, configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(snapshot.utf8))
    }
}

/// Answers when told to, as real dialogs do.
@MainActor
private final class LateDialogs: FileDialogHandler {
    var requests: [FileDialogRequest] = []
    private var completion: (@MainActor (Result<[URL], any Error>) -> Void)?
    func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
        requests.append(request)
        self.completion = completion
    }
    func answer(_ result: Result<[URL], any Error>) {
        let completion = completion
        self.completion = nil
        completion?(result)
    }
}

/// Gives each test a window and a list of windows of its own: other suites reset the app's while a test waits.
struct OwnWindowsTrait: SuiteTrait, TestTrait, TestScoping {
    var isRecursive: Bool { true }

    func provideScope(for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
        let (host, links) = await MainActor.run { (TepHostWindow(), TepPlatformIncomingURLCenter()) }
        try await _OwnWindows.$host.withValue(host) {
            try await _OwnWindows.$links.withValue(links) { try await function() }
        }
    }
}

extension Trait where Self == OwnWindowsTrait {
    static var ownWindows: Self { Self() }
}

// The menu's commands reach one document window at a time.
@Suite("Documents and file dialogs", .serialized, .ownWindows)
@MainActor
struct DocumentTests {
    let folder: URL
    private let dialogs = LateDialogs()
    let backend = MockBackend()

    init() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-documents-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func mount<V: View>(_ view: V) -> Reconciler {
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view.environment(\.fileDialogHandler, dialogs))
        backend.drainFlushes()
        return reconciler
    }

    private func press(_ title: String) throws {
        let button = try #require(backend.widgets.first {
            $0.value.descriptor.kind == .button && $0.value.descriptor.properties.title == title
        }?.key, "no button \(title)")
        backend.tap(button)
        backend.drainFlushes()
    }

    private func answer(_ url: URL?) {
        dialogs.answer(url.map { .success([$0]) } ?? .failure(FileDialogError.cancelled))
        backend.drainFlushes()
    }

    private func file(_ name: String, _ text: String? = nil) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try text.map { try Data($0.utf8).write(to: url) }
        return url
    }

    private func read(_ url: URL) throws -> String { String(decoding: try Data(contentsOf: url), as: UTF8.self) }
    private var texts: [String] { backend.widgets.values.compactMap { $0.descriptor.properties.text } }
    private var asksToSave: Bool {
        backend.widgets.values.contains { $0.descriptor.properties.alertTitle?.hasPrefix("Do you want to save") == true
            && $0.descriptor.properties.isPresented == true }
    }

    private var notes: some View {
        DocumentGroup(newDocument: Note()) { file in
            Text(file.document.text)
            Text(verbatim: "at \(file.fileURL?.lastPathComponent ?? "-")")
            Button("Edit") { file.document.text += "!" }
        }.makeRootView()
    }

    @Test("Opening a document reads the file, and saving writes it back without asking where")
    func openAndSave() throws {
        let url = try file("a.txt", "Hello")
        let reconciler = mount(notes)
        defer { withExtendedLifetime(reconciler) {} }
        #expect(texts.contains("New"))
        TepDocumentCommandBridge.shared.onOpen?()
        #expect(dialogs.requests.last?.mode == .open)
        #expect(dialogs.requests.last?.allowedContentTypes == [.plainText])
        answer(url)
        #expect(texts.contains("Hello") && texts.contains("at a.txt"))

        try press("Edit")
        TepDocumentCommandBridge.shared.onSave?()
        #expect(dialogs.requests.count == 1)
        #expect(try read(url) == "Hello!")
    }

    @Test("A file that another app opens is shown, after the changes to the one before it are saved or given up")
    func openedByOtherApps() throws {
        let center = TepPlatformIncomingURLCenter.shared
        center.reset()
        defer { center.reset() }
        // Before there is a window.
        center.deliver(try file("a.txt", "Hello"))
        let reconciler = mount(notes)
        backend.drainFlushes()
        #expect(texts.contains("Hello") && texts.contains("at a.txt"))
        try press("Edit")
        center.deliver(try file("b.txt", "Second"))
        backend.drainFlushes()
        #expect(asksToSave && texts.contains("Hello!"))
        try press("Don't Save")
        #expect(texts.contains("Second") && texts.contains("at b.txt"))
        #expect(dialogs.requests.isEmpty)
        reconciler.unmount()
        center.deliver(try file("c.txt", "Third"))
        #expect(!texts.contains("Third"), "the window is closed")
    }

    @Test("A new document asks where to save, and Save As makes another file")
    func saveAs() throws {
        let reconciler = mount(notes)
        defer { withExtendedLifetime(reconciler) {} }
        TepDocumentCommandBridge.shared.onSave?()
        #expect(dialogs.requests.last?.defaultFilename == "Untitled.txt")
        let first = try file("first.txt")
        answer(first)
        #expect(try read(first) == "New")
        try press("Edit")
        TepDocumentCommandBridge.shared.onSaveAs?()
        #expect(dialogs.requests.last?.defaultFilename == "first.txt")
        let second = try file("second.txt")
        answer(second)
        #expect(try read(first) == "New")
        #expect(try read(second) == "New!")
        #expect(texts.contains("at second.txt"))
    }

    @Test("Unsaved changes are not lost by opening another file, unless the person says so")
    func unsavedChanges() throws {
        let url = try file("b.txt", "Other")
        let reconciler = mount(notes)
        defer { withExtendedLifetime(reconciler) {} }
        try press("Edit")
        TepDocumentCommandBridge.shared.onOpen?()
        backend.drainFlushes()
        #expect(dialogs.requests.isEmpty)
        #expect(asksToSave)
        try press("Save")
        #expect(dialogs.requests.last?.mode == .save)
        let saved = try file("mine.txt")
        answer(saved)
        #expect(try read(saved) == "New!")
        #expect(dialogs.requests.last?.mode == .open)
        answer(url)
        #expect(texts.contains("Other"))

        try press("Edit")
        TepDocumentCommandBridge.shared.onNew?()
        backend.drainFlushes()
        #expect(asksToSave)
        try press("Don't Save")
        #expect(texts.contains("New") && texts.contains("at -"))
        #expect(try read(url) == "Other")
    }

    @Test("Closing the window asks about unsaved changes, and goes on once they are saved or given up")
    func closing() throws {
        let reconciler = mount(notes)
        defer { withExtendedLifetime(reconciler) {} }
        var closed = 0
        func close() -> Bool {
            defer { backend.drainFlushes() }
            return TepHostWindow.shared.canClose { closed += 1 }
        }
        #expect(close() && !asksToSave)
        try press("Edit")
        #expect(!close() && asksToSave)
        try press("Cancel")
        #expect(closed == 0 && texts.contains("New!"))
        #expect(!close())
        try press("Save")
        #expect(closed == 0)
        let url = try file("closed.txt")
        answer(url)
        #expect(try read(url) == "New!" && closed == 1)
        #expect(close())
        try press("Edit")
        #expect(!close())
        try press("Don't Save")
        #expect(try closed == 2 && read(url) == "New!")
    }

    @Test("Each document has a window, with commands of its own")
    func windows() throws {
        struct Notes: App {
            var body: some Scene {
                DocumentGroup(newDocument: Note()) { file in
                    Text(file.document.text)
                    Button("Edit") { file.document.text += "!" }
                }
            }
        }
        @MainActor final class Screen {
            let backend = MockBackend()
            var title = "", presented = 0
            var host: TepHostWindow!
            var reconciler: Reconciler!
            var texts: [String] { backend.widgets.values.compactMap { $0.descriptor.properties.text } }
            init(_ view: some View, _ dialogs: any FileDialogHandler) {
                host = TepHostWindow(setTitle: { [unowned self] in title = $0 }, present: { [unowned self] in presented += 1 })
                var environment = EnvironmentValues()
                environment.hostWindow = host
                environment.fileDialogHandler = dialogs
                reconciler = Reconciler(backend: backend, environment: environment)
                reconciler.mount(view)
                backend.drainFlushes()
            }
            func press(_ title: String) throws {
                backend.tap(try #require(backend.widgets.first { $0.value.descriptor.properties.title == title && $0.value.descriptor.kind == .button }?.key))
                backend.drainFlushes()
            }
        }
        var screens: [Screen] = []
        let dialogs = dialogs
        TepPlatformWindowManager.shared.onOpenWindow = { request in
            #expect(request.kind == TepWindowOpenRequest.documentKind)
            screens.append(Screen(request.makeRootView(), dialogs))
            return true
        }
        defer {
            screens.forEach { $0.host.didClose() }
            TepPlatformWindowManager.shared.reset()
        }
        func open(_ url: URL, in screen: Int) throws {
            try screens[screen].press("Open...")
            dialogs.answer(.success([url]))
            screens.forEach { $0.backend.drainFlushes() }
        }
        screens.append(Screen(AppSceneView(Notes()), dialogs))
        #expect(screens[0].title == "Untitled")
        // An untouched new document gives way to a file.
        let first = try file("first.txt", "One")
        try open(first, in: 0)
        #expect(screens.count == 1 && screens[0].texts.contains("One") && screens[0].title == "first.txt")
        // The next file gets a window; one that is open already is brought forward.
        try open(try file("second.txt", "Two"), in: 0)
        #expect(screens.count == 2 && screens[1].texts.contains("Two") && screens[1].title == "second.txt")
        try open(first, in: 1)
        #expect(screens.count == 2 && screens[0].presented == 1)
        // The menu in a window is about its document.
        try screens[1].press("Edit")
        try screens[1].press("Save")
        #expect(try read(folder.appendingPathComponent("second.txt")) == "Two!" && read(first) == "One")
        try screens[1].press("New")
        #expect(screens.count == 3 && screens[2].title == "Untitled" && screens[1].texts.contains("Two!"))
        try screens[2].press("Edit")
        #expect(screens[0].host.canClose {} && !screens[2].host.canClose {})
    }

    @Test("A file that can't be read leaves the document as it was")
    func unreadable() throws {
        let url = folder.appendingPathComponent("bad.txt")
        try Data([0xFF, 0xFE, 0xFF]).write(to: url)
        let reconciler = mount(notes)
        defer { withExtendedLifetime(reconciler) {} }
        TepDocumentCommandBridge.shared.onOpen?()
        answer(url)
        #expect(texts.contains("New") && texts.contains("at -"))
        #expect(backend.widgets.values.contains { $0.descriptor.properties.alertTitle == "The document has a problem"
            && $0.descriptor.properties.isPresented == true })
    }

    @Test("A document that is an object updates its editor, and saves")
    func reference() throws {
        let url = try file("c.txt", "Line")
        let reconciler = mount(DocumentGroup(newDocument: { Drawing() }) { file in
            Text(file.document.text)
            Button("Edit") { file.document.text += "?" }
        }.makeRootView())
        TepDocumentCommandBridge.shared.onOpen?()
        answer(url)
        #expect(texts.contains("Line"))
        try press("Edit")
        reconciler.flushIfNeeded()
        #expect(texts.contains("Line?"))
        TepDocumentCommandBridge.shared.onSave?()
        #expect(try read(url) == "Line?")
    }

    @Test("A viewer shows a file once one is opened")
    func viewer() throws {
        let url = try file("d.txt", "Seen")
        let reconciler = mount(DocumentGroup(viewing: Note.self) { Text($0.document.text) }.makeRootView())
        defer { withExtendedLifetime(reconciler) {} }
        try press("Open...")
        answer(url)
        #expect(texts.contains("Seen"))
    }

    @Test("An importer can take several files, and cancelling is not an error")
    func importer() throws {
        final class Log { var entries: [String] = [] }
        struct Importer: View {
            let log: Log
            @State private var isPresented = false
            var body: some View {
                Button("Import") { isPresented = true }
                    .fileImporter(isPresented: $isPresented, allowedContentTypes: [.plainText], allowsMultipleSelection: true) {
                        log.entries.append((try? $0.get().map(\.lastPathComponent).joined(separator: ",")) ?? "error")
                    } onCancellation: {
                        log.entries.append("cancelled")
                    }
            }
        }
        let log = Log()
        let reconciler = mount(Importer(log: log))
        defer { withExtendedLifetime(reconciler) {} }
        try press("Import")
        #expect(dialogs.requests.last?.allowsMultipleSelection == true)
        answer(nil)
        try press("Import")
        #expect(dialogs.requests.count == 2)
        dialogs.answer(.success([try file("1.txt"), try file("2.txt")]))
        backend.drainFlushes()
        #expect(log.entries == ["cancelled", "1.txt,2.txt"])
    }
}
