import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#else
@_exported import TepUniformTypeIdentifiers
#endif

/// A document kept as an object, for `DocumentGroup` and `.fileExporter`.
public protocol ReferenceFileDocument: ObservableObject {
    associatedtype Snapshot
    typealias ReadConfiguration = FileDocumentReadConfiguration
    typealias WriteConfiguration = FileDocumentWriteConfiguration

    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }
    init(configuration: ReadConfiguration) throws
    func snapshot(contentType: UTType) throws -> Snapshot
    func fileWrapper(snapshot: Snapshot, configuration: WriteConfiguration) throws -> FileWrapper
}

public extension ReferenceFileDocument {
    static var writableContentTypes: [UTType] { readableContentTypes }
}

@MainActor
public struct FileDocumentConfiguration<Document> {
    @Binding public var document: Document
    public let fileURL: URL?
    public let isEditable: Bool

    public init(document: Binding<Document>, fileURL: URL? = nil, isEditable: Bool = true) {
        self._document = document
        self.fileURL = fileURL
        self.isEditable = isEditable
    }
}

@MainActor
public struct ReferenceFileDocumentConfiguration<Document: ReferenceFileDocument> {
    @ObservedObject public var document: Document
    public let fileURL: URL?
    public let isEditable: Bool
}

/// A window that edits one document, with New, Open, Save and Save As commands.
public struct DocumentGroup<Document, Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError("DocumentGroup is a primitive scene") }

    public let id: String
    public let title: String
    private let isEditable: Bool
    private let canCreate: Bool
    private let makeRoot: @MainActor () -> AnyView

    nonisolated public init(
        newDocument: @autoclosure @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping @MainActor (FileDocumentConfiguration<Document>) -> Content
    ) where Document: FileDocument {
        self.init(kind: "group", access: .values(newDocument), editor: Self.valueEditor(editor, isEditable: true))
    }

    @_disfavoredOverload
    nonisolated public init(
        newDocument: @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping @MainActor (FileDocumentConfiguration<Document>) -> Content
    ) where Document: FileDocument {
        self.init(kind: "group", access: .values(newDocument), editor: Self.valueEditor(editor, isEditable: true))
    }

    nonisolated public init(
        viewing documentType: Document.Type,
        @ViewBuilder viewer: @escaping @MainActor (FileDocumentConfiguration<Document>) -> Content
    ) where Document: FileDocument {
        self.init(kind: "viewer", access: .values(nil), editor: Self.valueEditor(viewer, isEditable: false))
    }

    nonisolated public init(
        newDocument: @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping @MainActor (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) where Document: ReferenceFileDocument {
        self.init(kind: "group", access: .objects(newDocument), editor: Self.objectEditor(editor, isEditable: true))
    }

    nonisolated public init(
        viewing documentType: Document.Type,
        @ViewBuilder viewer: @escaping @MainActor (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) where Document: ReferenceFileDocument {
        self.init(kind: "viewer", access: .objects(nil), editor: Self.objectEditor(viewer, isEditable: false))
    }

    #if compiler(>=6.4)
    /// `makeDocument` may take its time, and ask the person something. A `CancellationError` leaves the window without a document.
    @available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
    nonisolated public init(
        allowCreating: Bool = true, @ViewBuilder editor: @escaping @MainActor (_ document: Document) -> Content,
        makeDocument: @escaping @MainActor (
            _ configuration: URLDocumentConfiguration, _ context: DocumentCreationContext
        ) async throws -> Document
    ) where Document: Observable & TepCore.Document, Document.Reader.Source == URL, Document.Writer.Destination == URL {
        self.init(kind: "group", access: .editing(allowCreating: allowCreating, makeDocument)) { document, _ in
            AnyView(editor(document.wrappedValue))
        }
    }

    @available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
    nonisolated public init(
        @ViewBuilder viewer: @escaping @MainActor (_ document: Document) -> Content,
        makeReadableDocument: @escaping @MainActor (
            _ configuration: URLDocumentConfiguration, _ context: DocumentCreationContext
        ) async throws -> Document
    ) where Document: Observable & ReadableDocument, Document.Reader.Source == URL {
        self.init(kind: "viewer", access: .making(makeReadableDocument)) { document, _ in AnyView(viewer(document.wrappedValue)) }
    }
    #endif

    nonisolated private init(
        kind: String, access: _DocumentAccess<Document>,
        editor: @escaping @MainActor (Binding<Document>, URL?) -> AnyView
    ) {
        id = "document-\(kind)-\(String(describing: Document.self))"
        title = String(describing: Document.self)
        isEditable = kind == "group"
        canCreate = access.make != nil
        makeRoot = { [isEditable] in AnyView(_DocumentGroupHostView(isEditable: isEditable, access: access, editor: editor)) }
    }

    nonisolated private static func valueEditor(
        _ editor: @escaping @MainActor (FileDocumentConfiguration<Document>) -> Content, isEditable: Bool
    ) -> @MainActor (Binding<Document>, URL?) -> AnyView where Document: FileDocument {
        { AnyView(editor(FileDocumentConfiguration(document: $0, fileURL: $1, isEditable: isEditable))) }
    }

    nonisolated private static func objectEditor(
        _ editor: @escaping @MainActor (ReferenceFileDocumentConfiguration<Document>) -> Content, isEditable: Bool
    ) -> @MainActor (Binding<Document>, URL?) -> AnyView where Document: ReferenceFileDocument {
        { AnyView(_ObjectDocumentView(document: $0.wrappedValue, fileURL: $1, isEditable: isEditable, editor: editor)) }
    }

    @MainActor
    public func makeRootView() -> AnyView {
        makeRoot()
    }
}

extension DocumentGroup: _SceneContentProvider, _PrimaryWindowScene, _SceneTitleProvider {
    func _extractPrimarySceneView() -> AnyView? {
        makeRoot()
    }

    func _extractPrimarySceneTitle() -> String? {
        title.isEmpty ? nil : title
    }

    func _collectScenes(into collected: inout _CollectedScenes) {
        collected.offer(rank: 2, title: title) { makeRoot() }
        var items: [_DocumentMenuItems.Item] = [("Open...", "o", .command, { $0.onOpen?() })]
        if canCreate { items.insert(("New", "n", .command, { $0.onNew?() }), at: 0) }
        collected.primaryCommandMenus.append(_DocumentMenuItems(items: items).asDescriptor(.newItem))
        guard isEditable else { return }
        collected.primaryCommandMenus.append(_DocumentMenuItems(items: [
            ("Save", "s", .command, { $0.onSave?() }), ("Save As...", "s", [.command, .shift], { $0.onSaveAs?() }),
        ]).asDescriptor(.saveItem))
    }
}

/// Commands for the document of the window that the menu is in.
private struct _DocumentMenuItems: View {
    typealias Item = (title: String, key: Character, modifiers: EventModifiers, run: @MainActor (TepDocumentCommandBridge) -> Void)
    let items: [Item]
    @Environment(\.hostWindow) private var hostWindow

    func asDescriptor(_ placement: CommandGroupPlacement) -> CommandMenuDescriptor {
        CommandMenuDescriptor(
            title: placement.menuTitle,
            items: items.map {
                MenuCommandItem(title: $0.title, shortcut: KeyboardShortcutDescriptor(key: String($0.key), modifiers: $0.modifiers))
            },
            placement: placement, content: AnyView(self), isStandard: true)
    }

    var body: some View {
        let commands = (hostWindow ?? .shared).documentCommands
        VStack {
            ForEach(items, id: \.title) { item in
                Button(item.title) { item.run(commands) }
                    .keyboardShortcut(KeyEquivalent(item.key), modifiers: item.modifiers)
            }
        }
    }
}

/// Undo and Redo for the window that the menu is in.
struct _UndoMenuItems: View {
    @Environment(\.hostWindow) private var hostWindow

    static var descriptor: CommandMenuDescriptor {
        let items = [("Undo", EventModifiers.command), ("Redo", [.command, .shift])].map {
            MenuCommandItem(title: $0.0, shortcut: KeyboardShortcutDescriptor(key: "z", modifiers: $0.1))
        }
        return CommandMenuDescriptor(
            title: CommandGroupPlacement.undoRedo.menuTitle, items: items, placement: .undoRedo, content: AnyView(Self()), isStandard: true)
    }

    var body: some View {
        let undo = (hostWindow ?? .shared).documentCommands.undo
        VStack {
            Button(undo.undoTitle) { undo.manager.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!undo.canUndo)
            Button(undo.redoTitle) { undo.manager.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!undo.canRedo)
        }
    }
}

/// Connects a menu's commands to the document in its window.
@MainActor
final class TepDocumentCommandBridge {
    static var shared: TepDocumentCommandBridge { TepHostWindow.shared.documentCommands }
    var onNew: (@MainActor () -> Void)?
    var onOpen: (@MainActor () -> Void)?
    var onSave: (@MainActor () -> Void)?
    var onSaveAs: (@MainActor () -> Void)?
    let undo = _DocumentUndo()

    func reset() {
        (onNew, onOpen, onSave, onSaveAs) = (nil, nil, nil, nil)
        undo.manager.removeAllActions()
    }
}

/// How a kind of document is made, read and written. Each answers when it is done, which may be at once.
struct _DocumentAccess<Document>: Sendable {
    typealias Done<Value> = @MainActor (Result<Value, any Error>) -> Void

    var readable: @Sendable () -> [UTType]
    var writable: @Sendable () -> [UTType]
    var read: @MainActor @Sendable (URL, UTType, @escaping Done<(Document, URLDocumentConfiguration)>) -> Void
    var write: @MainActor @Sendable (Document, UTType, FileWrapper?, @escaping Done<Data>) -> Void
    /// Nil if the app makes no new ones.
    var make: (@MainActor @Sendable (DocumentCreationSource?, @escaping Done<(Document, URLDocumentConfiguration)>) -> Void)?

    fileprivate static func atOnce(
        _ readable: @escaping @Sendable () -> [UTType], _ writable: @escaping @Sendable () -> [UTType],
        _ new: (@Sendable () -> Document)?,
        read: @escaping @MainActor @Sendable (FileDocumentReadConfiguration) throws -> Document,
        write: @escaping @MainActor @Sendable (Document, FileDocumentWriteConfiguration) throws -> FileWrapper
    ) -> Self {
        var access = Self(readable: readable, writable: writable, read: { url, type, done in
            done(Result { () throws -> (Document, URLDocumentConfiguration) in
                let file = FileWrapper(regularFileWithContents: try Data(contentsOf: url))
                file.preferredFilename = url.lastPathComponent
                let document = try read(FileDocumentReadConfiguration(contentType: type, file: file))
                return (document, URLDocumentConfiguration(fileURL: url))
            })
        }, write: { document, type, existing, done in
            done(Result { () throws -> Data in
                let file = try write(document, FileDocumentWriteConfiguration(contentType: type, existingFile: existing))
                guard let data = file.regularFileContents else { throw CocoaError(.fileWriteUnknown) }
                return data
            })
        }, make: nil)
        if let new {
            access.make = { source, done in done(.success((new(), URLDocumentConfiguration(creationSource: source)))) }
        }
        return access
    }
}

extension _DocumentAccess where Document: FileDocument {
    static func values(_ new: (@Sendable () -> Document)?) -> Self {
        atOnce({ Document.readableContentTypes }, { Document.writableContentTypes }, new,
               read: { try Document(configuration: $0) }, write: { try $0.fileWrapper(configuration: $1) })
    }
}

extension _DocumentAccess where Document: ReferenceFileDocument {
    static func objects(_ new: (@Sendable () -> Document)?) -> Self {
        atOnce({ Document.readableContentTypes }, { Document.writableContentTypes }, new,
               read: { try Document(configuration: $0) },
               write: { try $0.fileWrapper(snapshot: $0.snapshot(contentType: $1.contentType), configuration: $1) })
    }
}

/// Updates when the document says it changes.
private struct _ObjectDocumentView<Document: ReferenceFileDocument, Content: View>: View {
    @ObservedObject var document: Document
    let fileURL: URL?
    let isEditable: Bool
    let editor: @MainActor (ReferenceFileDocumentConfiguration<Document>) -> Content

    var body: some View {
        editor(ReferenceFileDocumentConfiguration(document: document, fileURL: fileURL, isEditable: isEditable))
    }
}

private struct _DocumentGroupHostView<Document>: View {
    typealias Placed = (document: Document, place: URLDocumentConfiguration)

    /// What the window shows. Kept in one object, so that dialogs that answer later see it as it is then.
    @MainActor
    final class Session {
        var document: Document?
        var place = URLDocumentConfiguration()
        var fileURL: URL? { place.fileURL }
        /// What saving would have written when the document was new, opened or last saved.
        var savedData: Data?
        /// What waits for `savedData`, while it is being written.
        var waiting: [@MainActor () -> Void]?
        /// Goes up with each document, so that the editor starts over.
        var number = 0
        /// What to do once unsaved changes are saved or given up.
        var next: (@MainActor () -> Void)?
        /// The first document is asked for once: making it can take a while, or be cancelled.
        var hasAsked = false
        /// Whether the document has changes from before the app was ended. Its place may not be there any more.
        var isRestored = false
        /// The name of this window's draft, once it can have one.
        var draftID: String?
        /// Goes up when the draft is written or removed: an older one that is ready later doesn't count.
        var draftNumber = 0
    }

    @State private var session = Session()
    @State private var version = 0
    @State private var asksToSave = false
    @State private var failure: String?
    @Environment(\.fileDialogHandler) private var dialogs
    @Environment(\.hostWindow) private var hostWindow
    @Environment(\.openDocumentWindow) private var openDocumentWindow
    @Environment(\._documentDrafts) private var drafts
    @Environment(\.scenePhase) private var scenePhase
    /// The document to start with, instead of a new one.
    var opened: Placed?
    /// Where the wish for the first new document comes from.
    var source: DocumentCreationSource?
    let isEditable: Bool
    let access: _DocumentAccess<Document>
    let editor: @MainActor (Binding<Document>, URL?) -> AnyView

    @ViewBuilder private var window: some View {
        if let document = session.document {
            _UndoSettling(
                undo: undo,
                content: editor(Binding(get: { session.document ?? document }, set: { session.document = $0; version += 1 }), session.fileURL)
            )
                .id(session.number)
                .environment(\.undoManager, isEditable ? undo.manager : nil)
                .environment(\.documentConfiguration, DocumentConfiguration(isEditable: isEditable, fileURL: session.fileURL))
        } else {
            ContentUnavailableView {
                Label("No Document", systemImage: "doc")
            } actions: {
                Button("Open...") { open() }
            }
        }
    }

    private func prepare() {
        _ = version
        guard session.document == nil, !session.hasAsked else { return }
        if let opened {
            start(opened)
        } else if restoreDraft() {
        } else if access.make != nil {
            session.hasAsked = true
            var isNow = true
            make(source) {
                start($0)
                if !isNow { version += 1 }
            }
            isNow = false
        }
    }

    var body: some View {
        let _ = prepare()
        window
            .onAppear { connect() }
            .onDisappear {
                TepPlatformIncomingURLCenter.shared.removeDocumentWindow(ObjectIdentifier(session))
                if let id = session.draftID { drafts?.release(id) }
                session.draftID = nil
            }
            .onChange(of: scenePhase) { if scenePhase == .background { keepDraft() } }
            .alert("Do you want to save the changes to this document?", isPresented: $asksToSave) {
                Button("Save") { save(then: session.next ?? {}) }
                Button("Don't Save", role: .destructive) { session.next?() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your changes will be lost if you don't save them.")
            }
            .alert("The document has a problem", isPresented: hasFailed) {
                Button("OK") {}
            } message: {
                Text(verbatim: failure ?? "")
            }
    }

    /// Shows the changes that an earlier run of the app had to leave. Whether there are any.
    private func restoreDraft() -> Bool {
        guard isEditable, let (id, draft) = drafts?.take() else { return false }
        session.draftID = id
        session.hasAsked = true
        var isNow = true
        access.read(draft.content, UTType(draft.details.type) ?? access.readable().first ?? .data) { result in
            do {
                let new: Placed = try result.get()
                let url = draft.details.path.map { URL(fileURLWithPath: $0) }
                new.place.move(to: url)
                if let url, let origin = draft.details.origin { dialogs?._setOrigin(origin, of: url) }
                start(new, isRestored: true)
            } catch {
                // It would fail the next time too.
                removeDraft()
                if access.make != nil { make(nil) { start($0); version += 1 } }
                Task { fail(error) }
            }
            if !isNow { version += 1 }
        }
        isNow = false
        return true
    }

    /// Before the system may end the app.
    private func keepDraft() {
        guard isEditable, let drafts, let document = session.document else { return }
        session.draftNumber += 1
        let number = session.draftNumber
        checkChanges { hasChanges in
            guard number == session.draftNumber else { return }
            guard hasChanges else { return removeDraft() }
            let url = session.fileURL, type = contentType(for: url)
            access.write(document, type, nil) { result in
                guard number == session.draftNumber, let data = try? result.get() else { return }
                let id = session.draftID ?? drafts.newID()
                session.draftID = id
                try? drafts.keep(data, _DocumentDrafts.Details(
                    name: url?.lastPathComponent ?? _suggestedFilename(nil, for: type), type: type.identifier,
                    path: url?.path, origin: url.flatMap { dialogs?._origin(of: $0) }
                ), as: id)
            }
        }
    }

    private func removeDraft() {
        session.draftNumber += 1
        if let id = session.draftID { drafts?.remove(id) }
    }

    private func connect() {
        let window = hostWindow ?? .shared
        let commands = window.documentCommands
        if access.make != nil {
            commands.onNew = { create(from: nil) }
            window.onStartOver = { make(nil) { startOver(with: $0) } }
        } else {
            commands.onNew = nil
            window.onStartOver = { startOver(with: nil) }
        }
        commands.onOpen = { if hasOwnWindows { open() } else { afterSaving { open() } } }
        commands.onSave = { save() }
        commands.onSaveAs = { save(elsewhere: true) }
        window.onCloses = { proceed in
            var canClose = false, isNow = true
            afterSaving { if isNow { canClose = true } else { proceed() } }
            isNow = false
            return canClose
        }
        TepPlatformIncomingURLCenter.shared.setDocumentWindow(_DocumentWindow(
            id: ObjectIdentifier(session),
            reads: { type in access.readable().contains { type.conforms(to: $0) } },
            open: { url in if hasOwnWindows { show(url) } else { afterSaving { show(url) } } },
            create: { document, source in
                guard let document else {
                    guard access.make != nil else { return false }
                    create(from: source)
                    return true
                }
                guard isEditable, let document = document as? Document else { return false }
                let placed = (document, URLDocumentConfiguration())
                if !showInOwnWindow(placed) { afterSaving { startOver(with: placed) } }
                return true
            }
        ))
    }

    private var undo: _DocumentUndo { (hostWindow ?? .shared).documentCommands.undo }

    private var hasOwnWindows: Bool { hostWindow != nil && openDocumentWindow != nil }

    /// Shows a document, or else a new one, in another window, if there can be more than one.
    private func showInOwnWindow(_ opened: Placed?, source: DocumentCreationSource? = nil) -> Bool {
        guard hasOwnWindows, let openDocumentWindow else { return false }
        return openDocumentWindow(AnyView(_DocumentGroupHostView(
            opened: opened, source: source, isEditable: isEditable, access: access, editor: editor
        )))
    }

    private func create(from source: DocumentCreationSource?) {
        if showInOwnWindow(nil, source: source) { return }
        afterSaving { make(source) { startOver(with: $0) } }
    }

    private func make(_ source: DocumentCreationSource?, _ use: @escaping @MainActor (Placed) -> Void) {
        access.make?(source) { result in
            do {
                use(try result.get())
            } catch is CancellationError {
            } catch {
                fail(error)
            }
        }
    }

    private func startOver(with new: Placed?) {
        if let new {
            start(new)
        } else {
            removeDraft()
            session.document = nil
            session.place = URLDocumentConfiguration()
        }
        version += 1
    }

    private func tellWindow() {
        guard let hostWindow, session.document != nil else { return }
        hostWindow.documentURL = session.fileURL?.standardizedFileURL
        hostWindow.title = session.fileURL?.lastPathComponent ?? "Untitled"
    }

    private var hasFailed: Binding<Bool> {
        Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
    }

    private func start(_ new: Placed, isRestored: Bool = false) {
        if !isRestored { removeDraft() }
        session.isRestored = isRestored
        session.document = new.document
        session.place = new.place
        session.number += 1
        session.savedData = nil
        undo.manager.removeAllActions()
        // One that is restored has changes, whatever its file has in it now.
        if isRestored {
            session.waiting = nil
        } else if isEditable {
            let number = session.number
            let earlier = session.waiting ?? []
            session.waiting = earlier
            access.write(new.document, contentType(for: new.place.fileURL), nil) {
                guard number == session.number else { return }
                session.savedData = try? $0.get()
                let waiting = session.waiting ?? []
                session.waiting = nil
                waiting.forEach { $0() }
            }
        }
        tellWindow()
    }

    /// Whether the document has changes that aren't saved.
    private func checkChanges(_ then: @escaping @MainActor (Bool) -> Void) {
        guard isEditable, let document = session.document else { return then(false) }
        guard session.waiting == nil else {
            session.waiting?.append { checkChanges(then) }
            return
        }
        access.write(document, contentType(for: session.fileURL), nil) { then((try? $0.get()) != session.savedData) }
    }

    private func afterSaving(_ next: @escaping @MainActor () -> Void) {
        checkChanges { hasChanges in
            guard hasChanges else { return next() }
            session.next = next
            asksToSave = true
        }
    }

    private func open() {
        guard let dialogs else { return fail(FileDialogError.noHandlerConfigured) }
        dialogs.present(FileDialogRequest(mode: .open, allowedContentTypes: access.readable())) { result in
            do {
                guard let url = try result.get().first else { return }
                show(url)
            } catch {
                fail(error)
            }
        }
    }

    private func show(_ url: URL) {
        if let window = TepHostWindow.open.first(where: { $0.documentURL == url.standardizedFileURL }) {
            return window.present()
        }
        let contentType: UTType? = UTType(filenameExtension: url.pathExtension)
        access.read(url, contentType ?? access.readable().first ?? .data) { result in
            do {
                let opened = try result.get()
                checkChanges { hasChanges in
                    // A new document that nothing was done with gives way to the file.
                    let isUntouched = session.document == nil || (session.fileURL == nil && isEditable && !hasChanges)
                    if !isUntouched, showInOwnWindow(opened) { return }
                    start(opened)
                    version += 1
                }
            } catch is CancellationError {
            } catch {
                fail(error)
            }
        }
    }

    private func save(elsewhere: Bool = false, then next: @escaping @MainActor () -> Void = {}) {
        guard isEditable, let document = session.document else { return }
        guard let dialogs else { return fail(FileDialogError.noHandlerConfigured) }
        if !elsewhere, let url = session.fileURL, access.writable().contains(where: { contentType(for: url).conforms(to: $0) }) {
            let type = contentType(for: url)
            let existing = (try? Data(contentsOf: url)).map { FileWrapper(regularFileWithContents: $0) }
            access.write(document, type, existing) { written in
                access.write(document, type, nil) { saved in
                    guard let data = get(written) else { return }
                    dialogs.write(data, to: url) { result in
                        // After a new start the app may not be allowed to write there any more.
                        if session.isRestored, (try? result.get()) == nil { return save(elsewhere: true, then: next) }
                        guard get(result) != nil else { return }
                        hasSaved(try? saved.get())
                        session.place.move(to: url)
                        next()
                    }
                }
            }
            return
        }
        let type = access.writable().first ?? .data
        access.write(document, type, nil) { written in
            guard let data = get(written) else { return }
            let request = FileDialogRequest(
                mode: .save, allowedContentTypes: access.writable(),
                defaultFilename: _suggestedFilename(session.fileURL?.deletingPathExtension().lastPathComponent, for: type))
            dialogs.save(data, request) { result in
                guard let url = get(result) else { return }
                session.place.move(to: url)
                hasSaved(data)
                tellWindow()
                version += 1
                next()
            }
        }
    }

    private func hasSaved(_ data: Data?) {
        session.savedData = data
        session.isRestored = false
        removeDraft()
    }

    /// The value, or nil after telling the person what went wrong.
    private func get<Value>(_ result: Result<Value, any Error>) -> Value? {
        switch result {
        case .success(let value): return value
        case .failure(let error):
            fail(error)
            return nil
        }
    }

    /// The type to write a file as: its own if the document can be written so.
    private func contentType(for url: URL?) -> UTType {
        let writable = access.writable()
        let own: UTType? = url.flatMap { UTType(filenameExtension: $0.pathExtension) }
        if let own, writable.contains(where: { own.conforms(to: $0) }) { return own }
        return writable.first ?? .data
    }

    private func fail(_ error: any Error) {
        guard !error.isFileDialogCancellation else { return }
        failure = (error as? FileDialogError) == .noHandlerConfigured
            ? "This device has no way to choose a file." : error.localizedDescription
    }
}

/// A window of a `DocumentGroup`, for what comes from elsewhere in the app or from another one.
@MainActor
struct _DocumentWindow {
    let id: ObjectIdentifier
    let reads: (UTType) -> Bool
    let open: (URL) -> Void
    /// A document that the app made, or nil for the group to make one. The answer is whether it can.
    let create: (Any?, DocumentCreationSource?) -> Bool
}
