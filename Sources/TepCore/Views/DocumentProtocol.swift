import Foundation
import Observation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#else
import TepUniformTypeIdentifiers
#endif

// Documents as they are from the 2027 systems on: objects that read and write themselves away from the main actor.

// Swift's Foundation has `Subprogress` from 6.4 on.
#if compiler(>=6.4)
/// A document that an app shows and changes.
@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
public protocol Document: ReadableDocument, WritableDocument {}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
public protocol DocumentReader<Snapshot> {
    associatedtype Snapshot
    associatedtype Source = URL
    @concurrent func read(from source: sending Source, progress: consuming Subprogress) async throws -> sending Snapshot
}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
public protocol DocumentWriter<Snapshot> {
    associatedtype Snapshot
    associatedtype Destination = URL
    @concurrent func write(
        snapshot: sending Snapshot, to destination: sending Destination, previous: sending Snapshot?, progress: consuming Subprogress
    ) async throws
}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
public protocol ReadableDocument: AnyObject {
    associatedtype Reader: DocumentReader
    typealias ReadConfiguration = DocumentReadConfiguration
    static var readableContentTypes: [UTType] { get }
    func reader(configuration: sending ReadConfiguration) -> sending Reader
    /// Called on the main actor.
    nonisolated(nonsending) func apply(snapshot: sending Reader.Snapshot, previous: sending Reader.Snapshot?) async throws
}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
public protocol WritableDocument: AnyObject {
    associatedtype Writer: DocumentWriter
    typealias WriteConfiguration = DocumentWriteConfiguration
    static var writableContentTypes: [UTType] { get }
    func writer(configuration: sending WriteConfiguration) -> sending Writer
    /// Called on the main actor.
    nonisolated(nonsending) func snapshot(contentType: UTType) async throws -> sending Writer.Snapshot
}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
extension ReadableDocument where Self: WritableDocument {
    public static var writableContentTypes: [UTType] { readableContentTypes }
}
#endif

public struct DocumentReadConfiguration: Hashable, Sendable, CustomStringConvertible {
    public let contentType: UTType
    public var description: String { "DocumentReadConfiguration(\(contentType.identifier))" }
}

public struct DocumentWriteConfiguration: Hashable, Sendable, CustomStringConvertible {
    public let contentType: UTType
    public var description: String { "DocumentWriteConfiguration(\(contentType.identifier))" }
}

/// Where the wish for a new document comes from: which `NewDocumentButton`.
public struct DocumentCreationSource: Hashable, Sendable {
    let id: String
    public init(id: String) { self.id = id }
}

public struct DocumentCreationContext: Hashable, Sendable, CustomStringConvertible {
    public let creationSource: DocumentCreationSource?
    public var description: String { "DocumentCreationContext(\(creationSource?.id ?? "-"))" }
}

/// Where a document is.
@Observable
public final class URLDocumentConfiguration: Hashable, CustomStringConvertible, @unchecked Sendable {
    /// Nil until the document is saved.
    public var fileURL: URL?
    public var lastContentModificationDate: Date?
    public let creationSource: DocumentCreationSource?

    init(fileURL: URL? = nil, creationSource: DocumentCreationSource? = nil) {
        self.creationSource = creationSource
        move(to: fileURL)
    }

    func move(to url: URL?) {
        fileURL = url
        lastContentModificationDate = url.flatMap {
            try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date
        }
    }

    public func makeFileCoordinator() -> sending NSFileCoordinator { NSFileCoordinator(filePresenter: nil) }

    public var description: String { "URLDocumentConfiguration(\(fileURL?.path ?? "-"))" }
    public static func == (a: URLDocumentConfiguration, b: URLDocumentConfiguration) -> Bool { a === b }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// The document of a view's window.
public struct DocumentConfiguration: Sendable {
    public let isEditable: Bool
    public let fileURL: URL?
}

private struct DocumentConfigurationKey: EnvironmentKey {
    static let defaultValue: DocumentConfiguration? = nil
}

extension EnvironmentValues {
    /// Nil outside a `DocumentGroup`.
    public internal(set) var documentConfiguration: DocumentConfiguration? {
        get { self[DocumentConfigurationKey.self] }
        set { self[DocumentConfigurationKey.self] = newValue }
    }
}

// MARK: - Readers and writers of file wrappers

#if compiler(>=6.4)
@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
public struct FileWrapperDocumentReader<Snapshot>: DocumentReader, @unchecked Sendable {
    public typealias ReadConfiguration = DocumentReadConfiguration
    private let makeSnapshot: (FileWrapper) async throws -> sending Snapshot

    public init(_ configuration: sending ReadConfiguration, makeSnapshot: @escaping (FileWrapper) async throws -> sending Snapshot) {
        self.makeSnapshot = makeSnapshot
    }

    @concurrent public func read(from source: sending URL, progress: consuming Subprogress) async throws -> sending Snapshot {
        try await makeSnapshot(FileWrapper(url: source))
    }
}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
public struct FileWrapperDocumentWriter<Snapshot>: DocumentWriter, @unchecked Sendable {
    public typealias WriteConfiguration = DocumentWriteConfiguration
    private let makeFileWrapper: (_ snapshot: Snapshot, _ previous: FileWrapper?) async throws -> FileWrapper

    public init(
        _ configuration: sending WriteConfiguration,
        makeFileWrapper: @escaping (_ snapshot: Snapshot, _ previous: FileWrapper?) async throws -> FileWrapper
    ) {
        self.makeFileWrapper = makeFileWrapper
    }

    @concurrent public func write(
        snapshot: sending Snapshot, to destination: sending URL, previous: sending Snapshot?, progress: consuming Subprogress
    ) async throws {
        guard let data = try await makeFileWrapper(snapshot, nil).regularFileContents else { throw _packageProblem }
        try data.write(to: destination)
    }
}

/// `FileWrapper` off Apple platforms, and the places that system dialogs give, are for single files.
private var _packageProblem: any Error {
    CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: "Documents that are folders can't be saved yet."])
}

// MARK: - In a DocumentGroup

/// Goes to where the document is used: on the main actor only.
private struct _OnMain<Value>: @unchecked Sendable { let value: Value }

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
@MainActor
func _readDocument<D: ReadableDocument>(_ document: D, from url: URL, as type: UTType) async throws where D.Reader.Source == URL {
    nonisolated(unsafe) let document = document
    nonisolated(unsafe) let reader = document.reader(configuration: DocumentReadConfiguration(contentType: type))
    let progress = ProgressManager(totalCount: 1)
    nonisolated(unsafe) let snapshot = try await reader.read(from: url, progress: progress.subprogress(assigningCount: 1))
    try await document.apply(snapshot: snapshot, previous: nil)
}

/// What the document writes. To a file of its own first, as hosts copy it to where the person wants it.
@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
@MainActor
func _writtenData<D: WritableDocument>(of document: D, as type: UTType) async throws -> Data where D.Writer.Destination == URL {
    nonisolated(unsafe) let document = document
    nonisolated(unsafe) let snapshot = try await document.snapshot(contentType: type)
    nonisolated(unsafe) let writer = document.writer(configuration: DocumentWriteConfiguration(contentType: type))
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-document-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appendingPathComponent("document").appendingPathExtension(type.preferredFilenameExtension ?? "data")
    let progress = ProgressManager(totalCount: 1)
    try await writer.write(snapshot: snapshot, to: file, previous: nil, progress: progress.subprogress(assigningCount: 1))
    var isFolder: ObjCBool = false
    guard FileManager.default.fileExists(atPath: file.path, isDirectory: &isFolder), !isFolder.boolValue else { throw _packageProblem }
    return try Data(contentsOf: file)
}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
extension _DocumentAccess where Document: ReadableDocument, Document.Reader.Source == URL {
    typealias Maker = @MainActor (URLDocumentConfiguration, DocumentCreationContext) async throws -> Document

    static func making(_ make: @escaping Maker) -> Self {
        Self(readable: { Document.readableContentTypes }, writable: { [] },
             read: { url, type, done in
                 let place = URLDocumentConfiguration(fileURL: url)
                 answer(done) {
                     let document = try await make(place, DocumentCreationContext(creationSource: nil))
                     try await _readDocument(document, from: url, as: type)
                     return (document, place)
                 }
             }, write: { _, _, _, done in done(.failure(CocoaError(.fileWriteUnknown))) }, make: nil)
    }

    fileprivate static func answer<Value>(
        _ done: @escaping @MainActor (Result<Value, any Error>) -> Void, _ work: @escaping @MainActor () async throws -> Value
    ) {
        Task { @MainActor in
            let result: Result<Value, any Error>
            do { result = .success(try await work()) } catch { result = .failure(error) }
            done(result)
        }
    }
}

@available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
extension _DocumentAccess
where Document: ReadableDocument & WritableDocument, Document.Reader.Source == URL, Document.Writer.Destination == URL {
    static func editing(allowCreating: Bool, _ make: @escaping Maker) -> Self {
        var access = making(make)
        access.writable = { Document.writableContentTypes }
        access.write = { document, type, _, done in answer(done) { try await _writtenData(of: document, as: type) } }
        if allowCreating {
            access.make = { source, done in
                let place = URLDocumentConfiguration(creationSource: source)
                answer(done) { (try await make(place, DocumentCreationContext(creationSource: source)), place) }
            }
        }
        return access
    }
}

#endif

// MARK: - Actions and buttons

/// Opens a file in a `DocumentGroup`.
@MainActor
public struct OpenDocumentAction {
    nonisolated init() {}
    public func callAsFunction(at url: URL) async throws {
        guard TepPlatformIncomingURLCenter.shared.openDocument(at: url) else { throw CocoaError(.fileReadUnsupportedScheme) }
    }
}

/// Starts a new document in a `DocumentGroup`.
@MainActor
public struct NewDocumentAction {
    nonisolated init() {}
    public func callAsFunction<D: FileDocument>(_ newDocument: @autoclosure @escaping @Sendable () -> D) { create(newDocument()) }
    public func callAsFunction<D: ReferenceFileDocument>(_ newDocument: @escaping @Sendable () -> D) { create(newDocument()) }
    #if compiler(>=6.4)
    @available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
    public func callAsFunction<D: ReadableDocument>(_ newDocument: @autoclosure @escaping @Sendable () -> sending D) {
        create(newDocument())
    }
    #endif
    public func callAsFunction(contentType: UTType) { create(nil, contentType: contentType) }

    private func create(_ document: Any?, contentType: UTType? = nil) {
        TepPlatformIncomingURLCenter.shared.createDocument(document, contentType: contentType, source: nil)
    }
}

extension EnvironmentValues {
    public var openDocument: OpenDocumentAction { OpenDocumentAction() }
    public var newDocument: NewDocumentAction { NewDocumentAction() }
}

public struct DefaultNewDocumentButtonLabel: View {
    public init() {}
    public var body: some View { Text("New Document") }
}

/// Starts a new document, or opens the file that `prepareDocumentURL` gives.
public struct NewDocumentButton<Label: View>: View {
    private let label: Label
    private let contentType: UTType?
    private let source: DocumentCreationSource?
    private let prepare: (@MainActor () async throws -> URL?)?
    @State private var failure: String?

    private func create() {
        guard let prepare else { return TepPlatformIncomingURLCenter.shared.createDocument(nil, contentType: contentType, source: source) }
        Task { @MainActor in
            do {
                if let url = try await prepare() {
                    try await OpenDocumentAction()(at: url)
                } else {
                    TepPlatformIncomingURLCenter.shared.createDocument(nil, contentType: contentType, source: source)
                }
            } catch is CancellationError {
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    public var body: some View {
        Button(action: create) { label }
            .alert("The document has a problem", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK") {}
            } message: {
                Text(verbatim: failure ?? "")
            }
    }
}

extension NewDocumentButton where Label == Text {
    private init(text: Text, _ contentType: UTType?, _ source: DocumentCreationSource?, _ prepare: (@MainActor () async throws -> URL?)?) {
        (label, self.contentType, self.source, self.prepare) = (text, contentType, source, prepare)
    }

    public init(_ label: Text? = nil, contentType: UTType? = nil) {
        self.init(text: label ?? Text("New Document"), contentType, nil, nil)
    }
    public init(_ title: LocalizedStringKey, contentType: UTType? = nil) { self.init(text: Text(title), contentType, nil, nil) }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, contentType: UTType? = nil) { self.init(text: Text(title), contentType, nil, nil) }

    public init(_ label: Text? = nil, contentType: UTType? = nil, source: DocumentCreationSource) {
        self.init(text: label ?? Text("New Document"), contentType, source, nil)
    }
    public init(_ title: LocalizedStringKey, contentType: UTType? = nil, source: DocumentCreationSource) {
        self.init(text: Text(title), contentType, source, nil)
    }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, contentType: UTType? = nil, source: DocumentCreationSource) {
        self.init(text: Text(title), contentType, source, nil)
    }

    public init(_ label: Text? = nil, contentType: UTType, prepareDocumentURL: @escaping @MainActor () async throws -> URL?) {
        self.init(text: label ?? Text("New Document"), contentType, nil, prepareDocumentURL)
    }
    public init(_ title: LocalizedStringKey, contentType: UTType, prepareDocumentURL: @escaping @MainActor () async throws -> URL?) {
        self.init(text: Text(title), contentType, nil, prepareDocumentURL)
    }
    @_disfavoredOverload
    public init(_ title: some StringProtocol, contentType: UTType, prepareDocumentURL: @escaping @MainActor () async throws -> URL?) {
        self.init(text: Text(title), contentType, nil, prepareDocumentURL)
    }
    public init(
        _ title: LocalizedStringKey, contentType: UTType, source: DocumentCreationSource,
        prepareDocumentURL: @escaping @MainActor () async throws -> URL?
    ) {
        self.init(text: Text(title), contentType, source, prepareDocumentURL)
    }
}
