// Short sounds, as an app plays them with NSSound on the Mac.

import Foundation

/// What a host is asked to play.
public enum TepSound: Equatable, Sendable {
    /// A sound file of the app.
    case file(URL)
    /// One of the Mac's own sounds, such as "Tink": the host plays the nearest that its system has.
    case system(String)
}

@MainActor
public enum TepPlatformSounds {
    /// Set by a host. The answer is whether it has something to play.
    public static var play: (@MainActor (TepSound) -> Bool)?
    public static var stop: (@MainActor (TepSound) -> Void)?
}

#if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
@MainActor
public final class NSSound {
    public typealias Name = String

    /// The sounds that come with the Mac.
    static let systemNames: Set<String> = [
        "Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero", "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink",
    ]

    public let name: Name?
    let sound: TepSound

    /// A sound file of the app by its name, with or without the ending, or a sound of the system; nil if there is neither.
    public init?(named name: Name) {
        self.name = name
        if let file = Self.file(named: name, in: .main) {
            sound = .file(file)
        } else if Self.systemNames.contains(name) {
            sound = .system(name)
        } else {
            return nil
        }
    }

    public init?(contentsOf url: URL, byReference: Bool) {
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path) else { return nil }
        name = nil
        sound = .file(url)
    }

    /// Whether something is played: false where the system has nothing to play it with.
    @discardableResult
    public func play() -> Bool {
        guard let play = TepPlatformSounds.play else {
            TepDiagnostics.report("NSSound.play() has no effect yet in TepUI on this platform.")
            return false
        }
        return play(sound)
    }

    @discardableResult
    public func stop() -> Bool {
        guard let stop = TepPlatformSounds.stop else { return false }
        stop(sound)
        return true
    }

    static func file(named name: String, in bundle: Bundle) -> URL? {
        for ending in [nil, "wav", "aiff", "aif", "caf", "mp3", "m4a"] {
            if let url = bundle.url(forResource: name, withExtension: ending) { return url }
        }
        return nil
    }
}
#endif
