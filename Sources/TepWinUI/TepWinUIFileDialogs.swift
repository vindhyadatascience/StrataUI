import Foundation
import TepCore

/// What the host should ask the person for. It answers with `tepui_winui_answer_files` and the same `id`.
public struct WireWindowsFileRequest: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case open, folder, save
    }

    public let id: UInt64
    public let kind: Kind
    /// Windows knows which files are of a type, such as `image/*`, by the extensions registered for it.
    public var mimeTypes: [String] = []
    public var suffixes: [String] = []
    public var allowsMultiple = false
    /// Starts in the person's Pictures folder. Windows has no picker for photos that desktop apps can use.
    public var picksPhotos = false
    public var name: String?
    public var confirmationLabel: String?
    public var message: String?
}

/// What the person chose, or why the dialog failed. Nothing chosen means that they closed it.
struct WireWindowsFileAnswer: Decodable {
    let id: UInt64
    var paths: [String] = []
    var error: String?
}

/// Windows' own dialogs for opening and saving files, over the window of one session.
@MainActor
final class WinUIFileDialogs: FileDialogHandler {
    /// False if there is no host to ask.
    private let ask: @MainActor (WireWindowsFileRequest) -> Bool
    private var waiting: [UInt64: @MainActor (Result<[URL], any Error>) -> Void] = [:]
    private static var lastID: UInt64 = 0

    init(ask: @escaping @MainActor (WireWindowsFileRequest) -> Bool) {
        self.ask = ask
    }

    func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
        let types = request.allowedContentTypes
        let filter = request.typeFilter
        var kind = WireWindowsFileRequest.Kind.open
        if request.mode == .save {
            kind = .save
        } else if types.contains(where: { $0.conforms(to: .directory) }) {
            // The system has one dialog for folders and another for files.
            guard types.allSatisfy({ $0.conforms(to: .directory) }) else {
                return completion(.failure(Self.failure("Windows can't show files and folders in one dialog.")))
            }
            kind = .folder
        }
        Self.lastID += 1
        let id = Self.lastID
        waiting[id] = completion
        let asked = ask(WireWindowsFileRequest(
            id: id, kind: kind,
            mimeTypes: kind == .folder ? [] : filter.mimeTypes, suffixes: kind == .folder ? [] : filter.suffixes,
            allowsMultiple: request.allowsMultipleSelection, picksPhotos: request.picksPhotos,
            name: request.defaultFilename, confirmationLabel: request.confirmationLabel, message: request.message))
        if !asked { waiting.removeValue(forKey: id)?(.failure(FileDialogError.noHandlerConfigured)) }
    }

    /// Whether this handler asked for it.
    func answer(_ answer: WireWindowsFileAnswer) -> Bool {
        guard let completion = waiting.removeValue(forKey: answer.id) else { return false }
        if let error = answer.error {
            completion(.failure(Self.failure(error)))
        } else if answer.paths.isEmpty {
            completion(.failure(FileDialogError.cancelled))
        } else {
            completion(.success(answer.paths.map { URL(fileURLWithPath: $0) }))
        }
        return true
    }

    private static func failure(_ message: String) -> any Error {
        CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
