import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
@_exported import UniformTypeIdentifiers
#else
@_exported import TepUniformTypeIdentifiers
#endif

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
/// Cross-platform `FileWrapper` compatibility type for non-Apple SwiftUI `FileDocument` implementations.
public final class FileWrapper: @unchecked Sendable {
    public struct ReadingOptions: OptionSet, Sendable {
        public let rawValue: UInt
        nonisolated public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let immediate = ReadingOptions(rawValue: 1 << 0)
        public static let withoutMapping = ReadingOptions(rawValue: 1 << 1)
    }

    public let regularFileContents: Data?
    public let sourceURL: URL?
    public var preferredFilename: String?

    nonisolated public init(regularFileWithContents contents: Data) {
        self.regularFileContents = contents
        self.sourceURL = nil
    }

    nonisolated public init(url: URL, options: ReadingOptions = []) throws {
        _ = options
        self.sourceURL = url
        self.preferredFilename = url.lastPathComponent
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue {
            self.regularFileContents = try Data(contentsOf: url)
        } else {
            self.regularFileContents = nil
        }
    }
}
#endif

public struct FileDocumentReadConfiguration: @unchecked Sendable {
    public let contentType: UTType
    public let file: FileWrapper

    nonisolated public init(contentType: UTType, file: FileWrapper) {
        self.contentType = contentType
        self.file = file
    }
}

public struct FileDocumentWriteConfiguration: @unchecked Sendable {
    public let contentType: UTType
    public let existingFile: FileWrapper?

    nonisolated public init(contentType: UTType, existingFile: FileWrapper? = nil) {
        self.contentType = contentType
        self.existingFile = existingFile
    }
}

/// A document kept as a value, for `DocumentGroup` and `.fileExporter`.
public protocol FileDocument: Sendable {
    typealias ReadConfiguration = FileDocumentReadConfiguration
    typealias WriteConfiguration = FileDocumentWriteConfiguration

    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }
    init(configuration: ReadConfiguration) throws
    func encodeData() throws -> Data
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper
}

public extension FileDocument {
    static var writableContentTypes: [UTType] { readableContentTypes }

    func encodeData() throws -> Data {
        let type = Self.writableContentTypes.first ?? .data
        let wrapper = try fileWrapper(configuration: WriteConfiguration(contentType: type))
        return wrapper.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        _ = configuration
        return FileWrapper(regularFileWithContents: try encodeData())
    }
}

public struct FileDialogRequest: Equatable, Sendable {
    public enum Mode: String, Equatable, Sendable {
        case open
        case save
    }

    public let mode: Mode
    public var allowedContentTypes: [UTType]
    public let defaultFilename: String?
    public let allowsMultipleSelection: Bool
    /// From a photo picker, for platforms that have one of their own.
    public var picksPhotos = false
    /// On the button that accepts, if not the platform's word.
    public var confirmationLabel: String?
    /// What the dialog is for.
    public var message: String?
    /// The folder it opens in.
    public var directory: URL?
    /// Dialogs with the same one open where the last was left.
    public var customizationID: String?

    nonisolated public init(
        mode: Mode, allowedContentTypes: [UTType], defaultFilename: String? = nil, allowsMultipleSelection: Bool = false
    ) {
        self.mode = mode
        self.allowedContentTypes = allowedContentTypes
        self.defaultFilename = defaultFilename
        self.allowsMultipleSelection = allowsMultipleSelection
    }
}

extension FileDialogRequest {
    /// Whether it is folders that are asked for. No platform but the Mac has a dialog for both, so files come first.
    public var asksForFolders: Bool {
        !allowedContentTypes.isEmpty && allowedContentTypes.allSatisfy { $0.conforms(to: .directory) }
    }

    /// For a dialog that shows files: without the types of folders.
    public var forFiles: FileDialogRequest {
        var files = self
        files.allowedContentTypes.removeAll { $0.conforms(to: .directory) }
        return files
    }
}

/// Which files a dialog offers. All of them, if everything is empty.
public struct FileTypeFilter: Equatable, Sendable {
    public var mimeTypes: [String] = []
    public var suffixes: [String] = []
    public var suffixesWithoutMIMEType: [String] = []
}

public extension FileDialogRequest {
    var typeFilter: FileTypeFilter {
        var filter = FileTypeFilter()
        for type in allowedContentTypes {
            let families: [String] = switch type.identifier {
            case "public.image": ["image/*"]
            case "public.text": ["text/*"]
            case "public.audio": ["audio/*"]
            case "public.movie", "public.video": ["video/*"]
            case "public.audiovisual-content": ["audio/*", "video/*"]
            default: []
            }
            filter.mimeTypes += families
            guard families.isEmpty else { continue }
            if let mimeType = type.preferredMIMEType { filter.mimeTypes.append(mimeType) }
            if let suffix = type.preferredFilenameExtension {
                filter.suffixes.append(suffix)
                if type.preferredMIMEType == nil { filter.suffixesWithoutMIMEType.append(suffix) }
            } else if type.preferredMIMEType == nil {
                return FileTypeFilter() // Such as .data: no way to tell.
            }
        }
        return filter
    }
}

public enum FileDialogError: Error, Equatable, Sendable {
    case cancelled
    case noHandlerConfigured
}

/// Shows the platform's file dialogs, for `.fileImporter`, `.fileExporter` and `DocumentGroup`.
/// A host sets one in `\.fileDialogHandler`; tests can set their own.
@MainActor
public protocol FileDialogHandler: AnyObject {
    /// For handlers that have the answer at once. Others implement `present(_:completion:)`.
    func present(_ request: FileDialogRequest) -> Result<URL, any Error>
    /// Fails with `FileDialogError.cancelled` when the person closes the dialog.
    func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void)
    /// Asks where to save, and saves there.
    func save(_ data: Data, _ request: FileDialogRequest, completion: @escaping @MainActor (Result<URL, any Error>) -> Void)
    /// Whether a chosen folder is the real one, which files can be moved into.
    var movesIntoFolders: Bool { get }
    /// Saves to a place that a dialog gave earlier.
    func write(_ data: Data, to url: URL, completion: @escaping @MainActor (Result<Void, any Error>) -> Void)
    /// What the system calls the place of a file that the app has a copy of, to use it again after a new start.
    func _origin(of url: URL) -> String?
    func _setOrigin(_ origin: String, of url: URL)
}

public extension FileDialogHandler {
    func present(_ request: FileDialogRequest) -> Result<URL, any Error> {
        .failure(FileDialogError.noHandlerConfigured)
    }

    func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
        completion(present(request).map { [$0] })
    }

    func save(_ data: Data, _ request: FileDialogRequest, completion: @escaping @MainActor (Result<URL, any Error>) -> Void) {
        present(request) { result in
            switch result {
            case .failure(let error): completion(.failure(error))
            case .success(let urls):
                guard let url = urls.first else { return completion(.failure(FileDialogError.cancelled)) }
                self.write(data, to: url) { completion($0.map { url }) }
            }
        }
    }

    func _origin(of url: URL) -> String? { nil }
    func _setOrigin(_ origin: String, of url: URL) {}

    func write(_ data: Data, to url: URL, completion: @escaping @MainActor (Result<Void, any Error>) -> Void) {
        completion(Result { try data.write(to: url, options: .atomic) })
    }
}

struct _FileDialogLabels: Equatable, Sendable {
    var confirmation: String?
    var message: String?
    var directory: URL?
    var customizationID: String?
}

private struct FileDialogLabelsKey: EnvironmentKey {
    static var defaultValue: _FileDialogLabels { _FileDialogLabels() }
}

extension EnvironmentValues {
    var fileDialogLabels: _FileDialogLabels {
        get { self[FileDialogLabelsKey.self] }
        set { self[FileDialogLabelsKey.self] = newValue }
    }
}

private struct FileDialogHandlerKey: EnvironmentKey {
    static var defaultValue: (any FileDialogHandler)? { nil }
}

public extension EnvironmentValues {
    var fileDialogHandler: (any FileDialogHandler)? {
        get { self[FileDialogHandlerKey.self] }
        set { self[FileDialogHandlerKey.self] = newValue }
    }
}

/// Shows a file dialog when `isPresented` becomes true.
struct FileDialogModifierView<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: Content
    let isPresented: Binding<Bool>
    /// False while there is nothing to export.
    var isReady = true
    let request: FileDialogRequest
    let present: @MainActor (
        _ handler: any FileDialogHandler, _ request: FileDialogRequest, _ finish: @escaping @MainActor () -> Void
    ) -> Void
    let fail: @MainActor (any Error) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])

        let wasPresented = (node.previousObservedValue as? Bool) ?? false
        let isNowPresented = isPresented.wrappedValue && isReady
        node.previousObservedValue = isNowPresented
        guard isNowPresented, !wasPresented else { return }
        let finish: @MainActor () -> Void = { [isPresented, weak node] in
            isPresented.wrappedValue = false
            node?.previousObservedValue = false
        }
        if let handler = environment.fileDialogHandler {
            var request = request
            request.confirmationLabel = environment.fileDialogLabels.confirmation
            request.message = environment.fileDialogLabels.message
            request.directory = environment.fileDialogLabels.directory
            request.customizationID = environment.fileDialogLabels.customizationID
            present(handler, request, finish)
        } else {
            finish()
            fail(FileDialogError.noHandlerConfigured)
        }
    }
}

extension Error {
    var isFileDialogCancellation: Bool { (self as? FileDialogError) == .cancelled }
}

/// The name a save dialog suggests, with the type's extension as on Apple platforms.
func _suggestedFilename(_ name: String?, for type: UTType?) -> String {
    let name = name.flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled"
    guard let ext = type?.preferredFilenameExtension, !ext.isEmpty, (name as NSString).pathExtension.isEmpty else { return name }
    return "\(name).\(ext)"
}

public extension View {
    func fileImporter(
        isPresented: Binding<Bool>,
        allowedContentTypes: [UTType],
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: allowedContentTypes, allowsMultipleSelection: false) { result in
            onCompletion(Result {
                guard let url = try result.get().first else { throw FileDialogError.cancelled }
                return url
            })
        }
    }

    /// When the person cancels, `onCompletion` is not called.
    func fileImporter(
        isPresented: Binding<Bool>,
        allowedContentTypes: [UTType],
        allowsMultipleSelection: Bool,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View {
        _fileImporter(
            isPresented: isPresented,
            FileDialogRequest(mode: .open, allowedContentTypes: allowedContentTypes, allowsMultipleSelection: allowsMultipleSelection),
            onCompletion: onCompletion, onCancellation: onCancellation)
    }

    internal func _fileImporter(
        isPresented: Binding<Bool>, _ request: FileDialogRequest,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View {
        FileDialogModifierView(content: self, isPresented: isPresented, request: request, present: { handler, request, finish in
            handler.present(request) { result in
                finish()
                if case .failure(let error) = result, error.isFileDialogCancellation {
                    onCancellation()
                } else {
                    onCompletion(result)
                }
            }
        }, fail: { onCompletion(.failure($0)) })
    }

    func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>,
        document: D?,
        contentType: UTType,
        defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> some View {
        fileExporter(isPresented: isPresented, document: document, contentTypes: [contentType],
                     defaultFilename: defaultFilename, onCompletion: onCompletion)
    }

    func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>,
        document: D?,
        contentTypes: [UTType] = [],
        defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View {
        _fileExporter(
            isPresented: isPresented, contentTypes: contentTypes.isEmpty ? D.writableContentTypes : contentTypes,
            defaultFilename: defaultFilename,
            write: document.map { document in { type, done in
                done(Result { try document.fileWrapper(configuration: .init(contentType: type)).regularFileContents })
            } },
            onCompletion: onCompletion, onCancellation: onCancellation)
    }

    func fileExporter<D: ReferenceFileDocument>(
        isPresented: Binding<Bool>,
        document: D?,
        contentType: UTType,
        defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> some View {
        fileExporter(isPresented: isPresented, document: document, contentTypes: [contentType],
                     defaultFilename: defaultFilename, onCompletion: onCompletion)
    }

    func fileExporter<D: ReferenceFileDocument>(
        isPresented: Binding<Bool>,
        document: D?,
        contentTypes: [UTType] = [],
        defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View {
        _fileExporter(
            isPresented: isPresented, contentTypes: contentTypes.isEmpty ? D.writableContentTypes : contentTypes,
            defaultFilename: defaultFilename,
            write: document.map { document in { type, done in
                done(Result {
                    try document.fileWrapper(snapshot: document.snapshot(contentType: type), configuration: .init(contentType: type)).regularFileContents
                })
            } },
            onCompletion: onCompletion, onCancellation: onCancellation)
    }

    #if compiler(>=6.4)
    @available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
    public func fileExporter<D: WritableDocument>(
        isPresented: Binding<Bool>, document: D?, contentType: UTType? = nil, defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void, onCancellation: (@MainActor () -> Void)? = nil
    ) -> some View where D.Writer.Destination == URL {
        _fileExporter(
            isPresented: isPresented, contentTypes: contentType.map { [$0] } ?? D.writableContentTypes, defaultFilename: defaultFilename,
            write: document.map { document in { type, done in
                Task { @MainActor in
                    do { done(.success(try await _writtenData(of: document, as: type))) } catch { done(.failure(error)) }
                }
            } },
            onCompletion: onCompletion, onCancellation: onCancellation ?? {})
    }
    #endif

    /// Asks for a folder and saves the documents there, under the names of their file wrappers. On Android, asks for the
    /// place of one file after the other.
    func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentType: UTType,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void
    ) -> some View where C.Element: FileDocument {
        fileExporter(isPresented: isPresented, documents: documents, contentTypes: [contentType], onCompletion: onCompletion)
    }

    func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentTypes: [UTType] = [],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void, onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View where C.Element: FileDocument {
        _filesExporter(
            isPresented: isPresented, contentTypes: contentTypes.isEmpty ? C.Element.writableContentTypes : contentTypes,
            files: documents.map { document in { type in
                let file = try document.fileWrapper(configuration: .init(contentType: type))
                return (file.preferredFilename, file.regularFileContents)
            } },
            onCompletion: onCompletion, onCancellation: onCancellation)
    }

    func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentType: UTType,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void
    ) -> some View where C.Element: ReferenceFileDocument {
        fileExporter(isPresented: isPresented, documents: documents, contentTypes: [contentType], onCompletion: onCompletion)
    }

    func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentTypes: [UTType] = [],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void, onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View where C.Element: ReferenceFileDocument {
        _filesExporter(
            isPresented: isPresented, contentTypes: contentTypes.isEmpty ? C.Element.writableContentTypes : contentTypes,
            files: documents.map { document in { type in
                let file = try document.fileWrapper(snapshot: document.snapshot(contentType: type), configuration: .init(contentType: type))
                return (file.preferredFilename, file.regularFileContents)
            } },
            onCompletion: onCompletion, onCancellation: onCancellation)
    }

    #if compiler(>=6.4)
    @available(macOS 27, iOS 27, tvOS 27, watchOS 27, visionOS 27, *)
    func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentTypes: [UTType] = [],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void, onCancellation: (@MainActor () -> Void)? = nil
    ) -> some View where C.Element: WritableDocument, C.Element.Writer.Destination == URL {
        _filesExporter(
            isPresented: isPresented, contentTypes: contentTypes.isEmpty ? C.Element.writableContentTypes : contentTypes,
            files: documents.map { document in { type in (nil, try await _writtenData(of: document, as: type)) } },
            onCompletion: onCompletion, onCancellation: onCancellation ?? {})
    }
    #endif

    internal func _filesExporter(
        isPresented: Binding<Bool>, contentTypes: [UTType],
        files: [@MainActor (UTType) async throws -> (name: String?, data: Data?)],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void
    ) -> some View {
        FileDialogModifierView(
            content: self, isPresented: isPresented, isReady: !files.isEmpty,
            request: FileDialogRequest(mode: .open, allowedContentTypes: [.folder]),
            present: { handler, request, finish in
                Task { @MainActor in
                    do {
                        var written: [(name: String, data: Data)] = []
                        for file in files {
                            let (name, data) = try await file(contentTypes.first ?? .data)
                            guard let data else { throw CocoaError(.fileWriteUnknown) }
                            written.append((_suggestedFilename(name, for: contentTypes.first), data))
                        }
                        handler.export(written, contentTypes, request) { result in
                            finish()
                            if case .failure(let error) = result, error.isFileDialogCancellation { onCancellation() } else { onCompletion(result) }
                        }
                    } catch {
                        finish()
                        onCompletion(.failure(error))
                    }
                }
            }, fail: { onCompletion(.failure($0)) })
    }

    internal func _fileExporter(
        isPresented: Binding<Bool>, contentTypes: [UTType], defaultFilename: String?,
        write: (@MainActor (UTType, @escaping @MainActor (Result<Data?, any Error>) -> Void) -> Void)?,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void
    ) -> some View {
        let request = FileDialogRequest(
            mode: .save, allowedContentTypes: contentTypes,
            defaultFilename: _suggestedFilename(defaultFilename, for: contentTypes.first))
        return FileDialogModifierView(
            content: self, isPresented: isPresented, isReady: write != nil, request: request, present: { handler, request, finish in
            write?(contentTypes.first ?? .data) { written in
                do {
                    guard let data = try written.get() else { throw CocoaError(.fileWriteUnknown) }
                    handler.save(data, request) { result in
                        finish()
                        if case .failure(let error) = result, error.isFileDialogCancellation {
                            onCancellation()
                        } else {
                            onCompletion(result)
                        }
                    }
                } catch {
                    finish()
                    onCompletion(.failure(error))
                }
            }
        }, fail: { onCompletion(.failure($0)) })
    }
}
