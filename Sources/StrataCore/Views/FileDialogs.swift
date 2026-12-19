import Foundation
#if canImport(UniformTypeIdentifiers)
@_exported import UniformTypeIdentifiers
#else
/// Cross-platform Uniform Type Identifier for non-Apple hosts (Windows, Linux, Android).
public struct UTType: Equatable, Hashable, Sendable {
    public let identifier: String
    public let preferredFilenameExtension: String?

    nonisolated public init(identifier: String, preferredFilenameExtension: String? = nil) {
        self.identifier = identifier
        self.preferredFilenameExtension = preferredFilenameExtension
    }

    nonisolated public init(filenameExtension: String) {
        let ext = filenameExtension.lowercased()
        self.identifier = "dyn.ext.\(ext)"
        self.preferredFilenameExtension = ext
    }

    public static let item = UTType(identifier: "public.item")
    public static let data = UTType(identifier: "public.data")
    public static let plainText = UTType(identifier: "public.plain-text", preferredFilenameExtension: "txt")
    public static let json = UTType(identifier: "public.json", preferredFilenameExtension: "json")
    public static let commaSeparatedText = UTType(identifier: "public.comma-separated-values-text", preferredFilenameExtension: "csv")
    public static let png = UTType(identifier: "public.png", preferredFilenameExtension: "png")
    public static let pdf = UTType(identifier: "com.adobe.pdf", preferredFilenameExtension: "pdf")
    public static let html = UTType(identifier: "public.html", preferredFilenameExtension: "html")
    public static let svg = UTType(identifier: "public.svg-image", preferredFilenameExtension: "svg")
    public static let folder = UTType(identifier: "public.folder")
}
#endif

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
/// Cross-platform `FileWrapper` compatibility type for non-Apple SwiftUI `FileDocument` implementations.
public final class FileWrapper: @unchecked Sendable {
    public let regularFileContents: Data?
    public var preferredFilename: String?

    nonisolated public init(regularFileWithContents contents: Data) {
        self.regularFileContents = contents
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

/// SwiftUI-compatible document abstraction for `.fileExporter`.
public protocol FileDocument: Sendable {
    typealias ReadConfiguration = FileDocumentReadConfiguration
    typealias WriteConfiguration = FileDocumentWriteConfiguration

    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }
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
    public let allowedContentTypes: [UTType]
    public let defaultFilename: String?

    nonisolated public init(mode: Mode, allowedContentTypes: [UTType], defaultFilename: String? = nil) {
        self.mode = mode
        self.allowedContentTypes = allowedContentTypes
        self.defaultFilename = defaultFilename
    }
}

public enum FileDialogError: Error, Equatable, Sendable {
    case cancelled
    case noHandlerConfigured
}

/// Pluggable host handler invoked by `.fileImporter` and `.fileExporter`.
/// Backends inject platform pickers (GTK4 `GtkFileDialog`, WinUI `FileOpenPicker`/`FileSavePicker`),
/// and unit tests inject deterministic mock responses via `.environment(\.fileDialogHandler, ...)`.
@MainActor
public protocol FileDialogHandler: AnyObject {
    func present(_ request: FileDialogRequest) -> Result<URL, any Error>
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

public struct FileImporterModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let isPresented: Binding<Bool>
    let allowedContentTypes: [UTType]
    let onCompletion: @MainActor (Result<URL, any Error>) -> Void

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
        let nowPresented = isPresented.wrappedValue
        node.previousObservedValue = nowPresented

        if !wasPresented && nowPresented {
            let request = FileDialogRequest(mode: .open, allowedContentTypes: allowedContentTypes)
            let result: Result<URL, any Error>
            if let handler = environment.fileDialogHandler {
                result = handler.present(request)
            } else {
                result = .failure(FileDialogError.noHandlerConfigured)
            }
            isPresented.wrappedValue = false
            node.previousObservedValue = false
            onCompletion(result)
        }
    }
}

public struct FileExporterModifierView<Content: View, Document: FileDocument>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let isPresented: Binding<Bool>
    let document: Document?
    let contentTypes: [UTType]
    let defaultFilename: String?
    let onCompletion: @MainActor (Result<URL, any Error>) -> Void
    let onCancellation: (@MainActor () -> Void)?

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
        let nowPresented = isPresented.wrappedValue
        node.previousObservedValue = nowPresented

        if !wasPresented && nowPresented {
            let request = FileDialogRequest(
                mode: .save,
                allowedContentTypes: contentTypes,
                defaultFilename: defaultFilename
            )
            let result: Result<URL, any Error>
            var wasCancelled = false
            if let handler = environment.fileDialogHandler {
                switch handler.present(request) {
                case .success(let destinationURL):
                    if let document {
                        do {
                            let bytes = try document.encodeData()
                            try bytes.write(to: destinationURL, options: .atomic)
                            result = .success(destinationURL)
                        } catch {
                            result = .failure(error)
                        }
                    } else {
                        result = .success(destinationURL)
                    }
                case .failure(let error):
                    if let dialogError = error as? FileDialogError, dialogError == .cancelled {
                        wasCancelled = true
                    }
                    result = .failure(error)
                }
            } else {
                result = .failure(FileDialogError.noHandlerConfigured)
            }
            isPresented.wrappedValue = false
            node.previousObservedValue = false
            if wasCancelled, let onCancellation {
                onCancellation()
            } else {
                onCompletion(result)
            }
        }
    }
}

public extension View {
    func fileImporter(
        isPresented: Binding<Bool>,
        allowedContentTypes: [UTType],
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> FileImporterModifierView<Self> {
        FileImporterModifierView(
            content: self,
            isPresented: isPresented,
            allowedContentTypes: allowedContentTypes,
            onCompletion: onCompletion
        )
    }

    func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>,
        document: D?,
        contentType: UTType,
        defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> FileExporterModifierView<Self, D> {
        FileExporterModifierView(
            content: self,
            isPresented: isPresented,
            document: document,
            contentTypes: [contentType],
            defaultFilename: defaultFilename,
            onCompletion: onCompletion,
            onCancellation: nil
        )
    }

    func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>,
        document: D?,
        contentTypes: [UTType] = [],
        defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> FileExporterModifierView<Self, D> {
        FileExporterModifierView(
            content: self,
            isPresented: isPresented,
            document: document,
            contentTypes: contentTypes.isEmpty ? D.writableContentTypes : contentTypes,
            defaultFilename: defaultFilename,
            onCompletion: onCompletion,
            onCancellation: onCancellation
        )
    }
}
