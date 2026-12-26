import Foundation
import Testing
@testable import TepCore
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

private struct Letter: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    var text = "New"
    init() {}
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
        if text == "broken" { throw CocoaError(.fileReadCorruptFile) }
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}

/// Knows where files came from, and can be forbidden to write there.
@MainActor
private final class Places: FileDialogHandler {
    var origins: [String: String] = [:]
    var canWrite = true
    var answer: URL?
    var saves = 0
    func present(_ request: FileDialogRequest) -> Result<URL, any Error> {
        if request.mode == .save { saves += 1 }
        return answer.map { .success($0) } ?? .failure(FileDialogError.cancelled)
    }
    func write(_ data: Data, to url: URL, completion: @escaping @MainActor (Result<Void, any Error>) -> Void) {
        completion(Result { if canWrite || url == answer { try data.write(to: url) } else { throw CocoaError(.fileWriteNoPermission) } })
    }
    func _origin(of url: URL) -> String? { origins[url.path] }
    func _setOrigin(_ origin: String, of url: URL) { origins[url.path] = origin }
}

@Suite("Unsaved documents outlive the end of the app", .serialized, .ownWindows)
@MainActor
struct DocumentDraftTests {
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-drafts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private var draftFolder: URL { folder.appendingPathComponent("drafts") }
    private var draftCount: Int { ((try? FileManager.default.contentsOfDirectory(atPath: draftFolder.path)) ?? []).count }

    /// One run of the app.
    @MainActor private final class Run {
        let backend = MockBackend(), dialogs = Places()
        let reconciler: Reconciler

        init(_ drafts: _DocumentDrafts) {
            reconciler = Reconciler(backend: backend)
            reconciler.mount(DocumentGroup(newDocument: Letter()) { file in
                VStack {
                    Text("\(file.fileURL?.lastPathComponent ?? "none"): \(file.document.text)")
                    Button("Write") { file.$document.wrappedValue.text += "!" }
                }
            }.makeRootView().environment(\.fileDialogHandler, dialogs).environment(\._documentDrafts, drafts))
            backend.drainFlushes()
        }

        func write() throws {
            backend.tap(try #require(backend.widgets.first { $0.value.descriptor.properties.title == "Write" }?.key))
            backend.drainFlushes()
        }
        func phase(_ phase: ScenePhase) { reconciler.setScenePhase(phase); backend.drainFlushes() }
        func command(_ command: KeyPath<TepDocumentCommandBridge, (@MainActor () -> Void)?>) {
            TepDocumentCommandBridge.shared[keyPath: command]?()
            backend.drainFlushes()
        }
        func shows(_ text: String) -> Bool { backend.widgets.values.contains { $0.descriptor.properties.text == text } }
        func end() { reconciler.unmount() }
    }

    @Test("A new document with changes is there again, still unsaved")
    func unsaved() throws {
        let first = Run(_DocumentDrafts(folder: draftFolder))
        first.phase(.background)
        #expect(draftCount == 0, "nothing was changed")
        first.phase(.active)
        try first.write()
        first.phase(.background)
        #expect(draftCount == 1)
        first.end()

        let second = Run(_DocumentDrafts(folder: draftFolder))
        #expect(second.shows("none: New!"))
        second.phase(.background)
        #expect(draftCount == 1, "it still isn't saved")
        second.phase(.active)
        second.dialogs.answer = folder.appendingPathComponent("a.txt")
        second.command(\.onSave)
        #expect(draftCount == 0)
        second.end()
        let third = Run(_DocumentDrafts(folder: draftFolder))
        #expect(third.shows("none: New"))
        third.end()
    }

    @Test("A document from a file keeps its place")
    func place() throws {
        let file = folder.appendingPathComponent("b.txt")
        try Data("Hello".utf8).write(to: file)
        let first = Run(_DocumentDrafts(folder: draftFolder))
        (first.dialogs.answer, first.dialogs.origins[file.path]) = (file, "content://b")
        first.command(\.onOpen)
        try first.write()
        first.phase(.background)
        first.end()

        let second = Run(_DocumentDrafts(folder: draftFolder))
        #expect(second.shows("b.txt: Hello!") && second.dialogs.origins[file.path] == "content://b")
        second.command(\.onSave)
        #expect(try Data(contentsOf: file) == Data("Hello!".utf8))
        #expect(second.dialogs.saves == 0 && draftCount == 0)
        second.end()
    }

    @Test("It asks for another place if the first can't be written any more")
    func lostPlace() throws {
        let file = folder.appendingPathComponent("c.txt"), other = folder.appendingPathComponent("d.txt")
        try Data("Hello".utf8).write(to: file)
        let first = Run(_DocumentDrafts(folder: draftFolder))
        first.dialogs.answer = file
        first.command(\.onOpen)
        try first.write()
        first.phase(.background)
        first.end()
        let second = Run(_DocumentDrafts(folder: draftFolder))
        (second.dialogs.canWrite, second.dialogs.answer) = (false, other)
        second.command(\.onSave)
        #expect(second.dialogs.saves == 1 && draftCount == 0)
        #expect(try Data(contentsOf: other) == Data("Hello!".utf8))
        second.end()
    }

    @Test("Each window has its own draft, and one that can't be read goes")
    func several() throws {
        let drafts = _DocumentDrafts(folder: draftFolder)
        let details = _DocumentDrafts.Details(name: "x.txt", type: UTType.plainText.identifier)
        let mine = drafts.newID()
        try drafts.keep(Data("mine".utf8), details, as: mine)
        #expect(drafts.take() == nil, "a window has it")
        drafts.release(mine)
        #expect(drafts.take()?.id == mine && drafts.take() == nil)
        try drafts.keep(Data("broken".utf8), details, as: mine)
        let run = Run(_DocumentDrafts(folder: draftFolder))
        #expect(run.shows("none: New") && draftCount == 0)
        run.end()
    }
}
