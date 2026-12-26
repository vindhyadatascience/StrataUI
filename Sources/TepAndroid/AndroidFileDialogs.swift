import Foundation
import TepCore

/// What the activity should do with files. It answers with a `filesChosen` event of the same `id`.
public struct WireFileRequest: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case open
        /// With the system's photo picker, which needs no permission.
        case photos
        /// A folder, of which the app gets a copy with all that is in it.
        case folder
        /// Asks where to put a copy of `path`.
        case save
        /// Copies `path` to `uri`, which an earlier answer gave.
        case write
    }

    public let id: UInt64
    public let kind: Kind
    public var mimeTypes: [String] = []
    /// Of types that TepUI knows no MIME type for; Android may.
    public var suffixes: [String] = []
    public var allowsMultiple = false
    public var name: String?
    public var path: String?
    public var uri: String?
}

/// A file that the person chose: the app's own copy, and where it came from or went.
public struct WireChosenFile: Codable, Equatable, Sendable {
    public let path: String
    public let uri: String
}

/// Android gives apps no paths to people's files, so the app gets copies, and what it saves is copied back.
@MainActor
final class AndroidFileDialogs: FileDialogHandler {
    private weak var backend: ComposeBackend?
    private var lastID: UInt64 = 0
    /// The `id` of files that nobody asked for: another app opened them with this one.
    private static let fromOtherApps: UInt64 = 0
    private var waiting: [UInt64: @MainActor (Result<[URL], any Error>) -> Void] = [:]
    /// Where the copies belong, by path.
    private var origins: [String: String] = [:]

    /// The app gets a copy of a folder.
    var movesIntoFolders: Bool { false }

    init(backend: ComposeBackend) {
        self.backend = backend
    }

    func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
        guard request.mode == .open else { return completion(.failure(CocoaError(.fileWriteUnknown))) }
        // The system has one dialog for folders and another for files.
        if request.asksForFolders { return ask(completion) { WireFileRequest(id: $0, kind: .folder) } }
        let filter = request.forFiles.typeFilter
        if request.picksPhotos {
            return ask(completion) {
                WireFileRequest(id: $0, kind: .photos, mimeTypes: filter.mimeTypes, allowsMultiple: request.allowsMultipleSelection)
            }
        }
        ask(completion) {
            WireFileRequest(id: $0, kind: .open, mimeTypes: filter.mimeTypes, suffixes: filter.suffixesWithoutMIMEType,
                            allowsMultiple: request.allowsMultipleSelection)
        }
    }

    func save(_ data: Data, _ request: FileDialogRequest, completion: @escaping @MainActor (Result<URL, any Error>) -> Void) {
        do {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-files/\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appendingPathComponent("file")
            try data.write(to: file)
            let type = request.allowedContentTypes.first
            ask({ completion($0.flatMap { urls in urls.first.map { .success($0) } ?? .failure(FileDialogError.cancelled) }) }) {
                WireFileRequest(id: $0, kind: .save, mimeTypes: (type?.preferredMIMEType).map { [$0] } ?? [],
                                suffixes: (type?.preferredFilenameExtension).map { [$0] } ?? [],
                                name: request.defaultFilename ?? "Untitled", path: file.path)
            }
        } catch {
            completion(.failure(error))
        }
    }

    func _origin(of url: URL) -> String? { origins[url.path] }
    func _setOrigin(_ origin: String, of url: URL) { origins[url.path] = origin }

    func write(_ data: Data, to url: URL, completion: @escaping @MainActor (Result<Void, any Error>) -> Void) {
        do {
            // Copies from earlier days are gone.
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            guard let origin = origins[url.path] else { return completion(.success(())) }
            ask({ completion($0.map { _ in }) }) { WireFileRequest(id: $0, kind: .write, path: url.path, uri: origin) }
        } catch {
            completion(.failure(error))
        }
    }

    func answer(_ id: UInt64, files: [WireChosenFile]?, error: String?) {
        if id == Self.fromOtherApps {
            for file in files ?? [] {
                origins[file.path] = file.uri
                TepPlatformIncomingURLCenter.shared.deliver(URL(fileURLWithPath: file.path))
            }
            return
        }
        guard let completion = waiting.removeValue(forKey: id) else { return }
        if let error {
            completion(.failure(Self.failure(error)))
        } else if let files, !files.isEmpty {
            for file in files { origins[file.path] = file.uri }
            completion(.success(files.map { URL(fileURLWithPath: $0.path) }))
        } else {
            completion(.failure(FileDialogError.cancelled))
        }
    }

    private func ask(
        _ completion: @escaping @MainActor (Result<[URL], any Error>) -> Void, _ request: (UInt64) -> WireFileRequest
    ) {
        guard let backend else { return completion(.failure(FileDialogError.noHandlerConfigured)) }
        lastID += 1
        waiting[lastID] = completion
        backend.requestFiles(request(lastID))
        TepAndroidSessionRegistry.shared.wakeHostsIfIdle()
    }

    private static func failure(_ message: String) -> any Error {
        CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
