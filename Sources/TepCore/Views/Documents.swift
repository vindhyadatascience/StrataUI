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
    private let makeRoot: @MainActor () -> AnyView

    nonisolated public init(
        newDocument: @autoclosure @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping @MainActor (FileDocumentConfiguration<Document>) -> Content
    ) where Document: FileDocument {
        self.init(kind: "group", new: newDocument, access: .values, editor: Self.valueEditor(editor, isEditable: true))
    }

    @_disfavoredOverload
    nonisolated public init(
        newDocument: @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping @MainActor (FileDocumentConfiguration<Document>) -> Content
    ) where Document: FileDocument {
        self.init(kind: "group", new: newDocument, access: .values, editor: Self.valueEditor(editor, isEditable: true))
    }

    nonisolated public init(
        viewing documentType: Document.Type,
        @ViewBuilder viewer: @escaping @MainActor (FileDocumentConfiguration<Document>) -> Content
    ) where Document: FileDocument {
        self.init(kind: "viewer", new: nil, access: .values, editor: Self.valueEditor(viewer, isEditable: false))
    }

    nonisolated public init(
        newDocument: @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping @MainActor (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) where Document: ReferenceFileDocument {
        self.init(kind: "group", new: newDocument, access: .objects, editor: Self.objectEditor(editor, isEditable: true))
    }

    nonisolated public init(
        viewing documentType: Document.Type,
        @ViewBuilder viewer: @escaping @MainActor (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) where Document: ReferenceFileDocument {
        self.init(kind: "viewer", new: nil, access: .objects, editor: Self.objectEditor(viewer, isEditable: false))
    }

    nonisolated private init(
        kind: String, new: (@Sendable () -> Document)?, access: _DocumentAccess<Document>,
        editor: @escaping @MainActor (Binding<Document>, URL?) -> AnyView
    ) {
        id = "document-\(kind)-\(String(describing: Document.self))"
        title = String(describing: Document.self)
        isEditable = new != nil
        makeRoot = { AnyView(_DocumentGroupHostView(new: new, access: access, editor: editor)) }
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
        if isEditable {
            items.insert(("New", "n", .command, { $0.onNew?() }), at: 0)
            items.append(("Save", "s", .command, { $0.onSave?() }))
            items.append(("Save As...", "s", [.command, .shift], { $0.onSaveAs?() }))
        }
        collected.primaryCommandMenus.append(CommandMenuDescriptor(
            title: CommandGroupPlacement.newItem.menuTitle,
            items: items.map {
                MenuCommandItem(title: $0.title, shortcut: KeyboardShortcutDescriptor(key: String($0.key), modifiers: $0.modifiers))
            },
            placement: .saveItem,
            content: AnyView(_DocumentMenuItems(items: items))
        ))
    }
}

/// Commands for the document of the window that the menu is in.
private struct _DocumentMenuItems: View {
    typealias Item = (title: String, key: Character, modifiers: EventModifiers, run: @MainActor (TepDocumentCommandBridge) -> Void)
    let items: [Item]
    @Environment(\.hostWindow) private var hostWindow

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

/// Connects a menu's commands to the document in its window.
@MainActor
final class TepDocumentCommandBridge {
    static var shared: TepDocumentCommandBridge { TepHostWindow.shared.documentCommands }
    var onNew: (@MainActor () -> Void)?
    var onOpen: (@MainActor () -> Void)?
    var onSave: (@MainActor () -> Void)?
    var onSaveAs: (@MainActor () -> Void)?

    func reset() { (onNew, onOpen, onSave, onSaveAs) = (nil, nil, nil, nil) }
}

/// How a kind of document is read and written.
struct _DocumentAccess<Document>: Sendable {
    let readable: @Sendable () -> [UTType]
    let writable: @Sendable () -> [UTType]
    let read: @MainActor @Sendable (FileDocumentReadConfiguration) throws -> Document
    let write: @MainActor @Sendable (Document, FileDocumentWriteConfiguration) throws -> FileWrapper
}

extension _DocumentAccess where Document: FileDocument {
    static var values: Self {
        Self(readable: { Document.readableContentTypes }, writable: { Document.writableContentTypes },
             read: { try Document(configuration: $0) }, write: { try $0.fileWrapper(configuration: $1) })
    }
}

extension _DocumentAccess where Document: ReferenceFileDocument {
    static var objects: Self {
        Self(readable: { Document.readableContentTypes }, writable: { Document.writableContentTypes },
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
    /// What the window shows. Kept in one object, so that dialogs that answer later see it as it is then.
    @MainActor
    final class Session {
        var document: Document?
        var fileURL: URL?
        /// What saving would have written when the document was new, opened or last saved.
        var savedData: Data?
        /// Goes up with each document, so that the editor starts over.
        var number = 0
        /// What to do once unsaved changes are saved or given up.
        var next: (@MainActor () -> Void)?
    }

    @State private var session = Session()
    @State private var version = 0
    @State private var asksToSave = false
    @State private var failure: String?
    @Environment(\.fileDialogHandler) private var dialogs
    @Environment(\.hostWindow) private var hostWindow
    @Environment(\.openDocumentWindow) private var openDocumentWindow
    /// The file to start with, instead of a new document.
    var opened: (document: Document, url: URL)?
    let new: (@Sendable () -> Document)?
    let access: _DocumentAccess<Document>
    let editor: @MainActor (Binding<Document>, URL?) -> AnyView

    @ViewBuilder private var window: some View {
        if let document = session.document {
            editor(Binding(get: { session.document ?? document }, set: { session.document = $0; version += 1 }), session.fileURL)
                .id(session.number)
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
        guard session.document == nil else { return }
        if let opened {
            start(opened.document, at: opened.url)
        } else if let new {
            start(new(), at: nil)
        }
    }

    var body: some View {
        let _ = prepare()
        window
            .onAppear { connect() }
            .onDisappear { TepPlatformIncomingURLCenter.shared.removeDocumentWindow(ObjectIdentifier(session)) }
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

    private func connect() {
        let window = hostWindow ?? .shared
        let commands = window.documentCommands
        if let new {
            commands.onNew = { if !showInOwnWindow(nil) { afterSaving { startOver(with: new()) } } }
            window.onStartOver = { startOver(with: new()) }
        } else {
            commands.onNew = nil
            window.onStartOver = { startOver(with: nil) }
        }
        commands.onOpen = { if hasOwnWindows { open() } else { afterSaving { open() } } }
        commands.onSave = { save() }
        commands.onSaveAs = { save(elsewhere: true) }
        window.onCloses = { proceed in
            guard hasUnsavedChanges else { return true }
            afterSaving(proceed)
            return false
        }
        TepPlatformIncomingURLCenter.shared.setDocumentWindow(ObjectIdentifier(session)) { url in
            if hasOwnWindows { show(url) } else { afterSaving { show(url) } }
        }
    }

    private var hasOwnWindows: Bool { hostWindow != nil && openDocumentWindow != nil }

    /// Shows a file, or else a new document, in another window, if there can be more than one.
    private func showInOwnWindow(_ opened: (document: Document, url: URL)?) -> Bool {
        guard hasOwnWindows, let openDocumentWindow else { return false }
        return openDocumentWindow(AnyView(_DocumentGroupHostView(opened: opened, new: new, access: access, editor: editor)))
    }

    private func startOver(with document: Document?) {
        if let document {
            start(document, at: nil)
        } else {
            session.document = nil
            session.fileURL = nil
        }
        version += 1
    }

    private func tellWindow() {
        guard let hostWindow, session.document != nil else { return }
        hostWindow.documentURL = session.fileURL?.standardizedFileURL
        hostWindow.title = session.fileURL?.lastPathComponent ?? "Untitled"
    }

    private var hasUnsavedChanges: Bool {
        guard new != nil, let document = session.document else { return false }
        return (try? data(of: document, as: contentType(for: session.fileURL), existing: nil)) != session.savedData
    }

    private var hasFailed: Binding<Bool> {
        Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
    }

    private func start(_ document: Document, at url: URL?) {
        session.document = document
        session.fileURL = url
        session.number += 1
        session.savedData = new == nil ? nil : try? data(of: document, as: contentType(for: url), existing: nil)
        tellWindow()
    }

    private func afterSaving(_ next: @escaping @MainActor () -> Void) {
        guard hasUnsavedChanges else { return next() }
        session.next = next
        asksToSave = true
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
        do {
            if let window = TepHostWindow.open.first(where: { $0.documentURL == url.standardizedFileURL }) {
                return window.present()
            }
            let file = FileWrapper(regularFileWithContents: try Data(contentsOf: url))
            file.preferredFilename = url.lastPathComponent
            let contentType: UTType? = UTType(filenameExtension: url.pathExtension)
            let type = contentType ?? access.readable().first ?? .data
            let document = try access.read(FileDocumentReadConfiguration(contentType: type, file: file))
            // A new document that nothing was done with gives way to the file.
            let isUntouched = session.document == nil || (session.fileURL == nil && new != nil && !hasUnsavedChanges)
            if !isUntouched, showInOwnWindow((document, url)) { return }
            start(document, at: url)
            version += 1
        } catch {
            fail(error)
        }
    }

    private func save(elsewhere: Bool = false, then next: @escaping @MainActor () -> Void = {}) {
        guard new != nil, let document = session.document else { return }
        guard let dialogs else { return fail(FileDialogError.noHandlerConfigured) }
        do {
            if !elsewhere, let url = session.fileURL, access.writable().contains(where: { contentType(for: url).conforms(to: $0) }) {
                let existing = (try? Data(contentsOf: url)).map { FileWrapper(regularFileWithContents: $0) }
                let data = try self.data(of: document, as: contentType(for: url), existing: existing)
                let saved = try? self.data(of: document, as: contentType(for: url), existing: nil)
                dialogs.write(data, to: url) { result in
                    do {
                        try result.get()
                        session.savedData = saved
                        next()
                    } catch {
                        fail(error)
                    }
                }
                return
            }
            let type = access.writable().first ?? .data
            let data = try self.data(of: document, as: type, existing: nil)
            let request = FileDialogRequest(
                mode: .save, allowedContentTypes: access.writable(),
                defaultFilename: _suggestedFilename(session.fileURL?.deletingPathExtension().lastPathComponent, for: type))
            dialogs.save(data, request) { result in
                switch result {
                case .success(let url):
                    session.fileURL = url
                    session.savedData = data
                    tellWindow()
                    version += 1
                    next()
                case .failure(let error):
                    fail(error)
                }
            }
        } catch {
            fail(error)
        }
    }

    /// The type to write a file as: its own if the document can be written so.
    private func contentType(for url: URL?) -> UTType {
        let writable = access.writable()
        let own: UTType? = url.flatMap { UTType(filenameExtension: $0.pathExtension) }
        if let own, writable.contains(where: { own.conforms(to: $0) }) { return own }
        return writable.first ?? .data
    }

    private func data(of document: Document, as type: UTType, existing: FileWrapper?) throws -> Data {
        let file = try access.write(document, FileDocumentWriteConfiguration(contentType: type, existingFile: existing))
        guard let data = file.regularFileContents else { throw CocoaError(.fileWriteUnknown) }
        return data
    }

    private func fail(_ error: any Error) {
        guard !error.isFileDialogCancellation else { return }
        failure = (error as? FileDialogError) == .noHandlerConfigured
            ? "This device has no way to choose a file." : error.localizedDescription
    }
}
