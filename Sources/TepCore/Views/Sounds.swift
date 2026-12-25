// Sounds, as an app plays them with NSSound on the Mac or with AVAudioPlayer.

import Foundation

/// What a host is asked to play.
public enum TepSound: Equatable, Sendable {
    /// A sound file of the app.
    case file(URL)
    /// One of the Mac's own sounds, such as "Tink": the host plays the nearest that its system has.
    case system(String)
}

/// What a host is asked to do about a sound.
public struct TepSoundRequest: Equatable, Sendable {
    public enum Action: String, Codable, Sendable {
        /// From the start, or from `position`, in place of what `id` played before.
        case play
        case stop
        /// Only the volume is another.
        case volume
    }

    public let id: UInt64
    public let action: Action
    public let sound: TepSound
    /// From 0 to 1.
    public let volume: Double
    /// How often it is played again; for ever below 0.
    public let loops: Int
    /// In seconds.
    public let position: Double
}

@MainActor
public enum TepPlatformSounds {
    /// Set by a host that can do all this, in place of `play` and `stop`. The answer is whether it has something to play.
    /// It calls `finished` for each sound that comes to its end.
    public static var perform: (@MainActor (TepSoundRequest) -> Bool)?
    private static var players: [UInt64: _SoundPlayer] = [:]

    /// `isWhole`: false if it couldn't be played.
    public static func finished(_ id: UInt64, isWhole: Bool) {
        players.removeValue(forKey: id)?.finish(isWhole)
    }

    /// Until it is over, something that plays stays, even if the app doesn't keep it.
    fileprivate static func keep(_ player: _SoundPlayer?, _ id: UInt64) { players[id] = player }

    /// Set by a host. The answer is whether it has something to play.
    public static var play: (@MainActor (TepSound) -> Bool)?
    public static var stop: (@MainActor (TepSound) -> Void)?
}

@MainActor
private final class _SoundPlayer {
    private static var lastID: UInt64 = 0
    let id: UInt64
    let sound: TepSound
    var volume = 1.0 { didSet { if isPlaying, volume != oldValue { _ = ask(.volume) } } }
    var loops = 0
    var onFinish: ((Bool) -> Void)?
    private(set) var isPlaying = false
    private var position = 0.0
    private var began = Date()

    init(_ sound: TepSound) {
        Self.lastID += 1
        (id, self.sound) = (Self.lastID, sound)
    }

    /// Going by the clock, as hosts don't tell.
    var time: Double {
        get { isPlaying ? position + Date().timeIntervalSince(began) : position }
        set {
            position = max(0, newValue)
            if isPlaying { play() }
        }
    }

    private func ask(_ action: TepSoundRequest.Action) -> Bool {
        TepPlatformSounds.perform?(TepSoundRequest(
            id: id, action: action, sound: sound, volume: min(max(volume, 0), 1), loops: loops, position: position
        )) ?? false
    }

    @discardableResult
    func play() -> Bool {
        if TepPlatformSounds.perform != nil {
            isPlaying = ask(.play)
        } else if let play = TepPlatformSounds.play {
            isPlaying = play(sound)
        } else {
            TepDiagnostics.report("Sounds have no effect yet in TepUI on this platform.")
            return false
        }
        began = Date()
        // Without `perform` a host doesn't tell of the end.
        TepPlatformSounds.keep(isPlaying && TepPlatformSounds.perform != nil ? self : nil, id)
        return isPlaying
    }

    /// Stays where it is.
    func pause() {
        guard isPlaying else { return }
        position = time
        isPlaying = false
        if TepPlatformSounds.perform != nil { _ = ask(.stop) } else { TepPlatformSounds.stop?(sound) }
        TepPlatformSounds.keep(nil, id)
    }

    func finish(_ isWhole: Bool) {
        (isPlaying, position) = (false, 0)
        onFinish?(isWhole)
    }
}

/// `AVAudioPlayer`: plays a sound file. Without the levels of its channels and its duration, which hosts don't tell.
@MainActor
public final class TepAudioPlayer {
    public let url: URL?
    public let data: Data?
    public weak var delegate: (any TepAudioPlayerDelegate)?
    private let player: _SoundPlayer
    /// Of `data`, which hosts read from a file.
    private let copy: URL?

    public init(contentsOf url: URL, fileTypeHint: String? = nil) throws {
        guard url.isFileURL, FileManager.default.isReadableFile(atPath: url.path) else {
            throw CocoaError(.fileReadNoSuchFile, userInfo: [NSURLErrorKey: url])
        }
        (self.url, data, copy) = (url, nil, nil)
        player = _SoundPlayer(.file(url))
        connect()
    }

    public init(data: Data, fileTypeHint: String? = nil) throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-sound-\(UUID().uuidString)")
        try data.write(to: file)
        (url, self.data, copy) = (nil, data, file)
        player = _SoundPlayer(.file(file))
        connect()
    }

    deinit {
        let (player, copy) = (player, copy)
        Task { @MainActor in
            player.pause()
            if let copy { try? FileManager.default.removeItem(at: copy) }
        }
    }

    private func connect() {
        player.onFinish = { [weak self] isWhole in
            guard let self else { return }
            delegate?.audioPlayerDidFinishPlaying(self, successfully: isWhole)
        }
    }

    public var isPlaying: Bool { player.isPlaying }
    public var volume: Float {
        get { Float(player.volume) }
        set { player.volume = Double(newValue) }
    }
    /// How often it is played again; for ever below 0. Takes effect with the next `play()`.
    public var numberOfLoops: Int {
        get { player.loops }
        set { player.loops = newValue }
    }
    public var currentTime: TimeInterval {
        get { player.time }
        set { player.time = newValue }
    }

    @discardableResult public func prepareToPlay() -> Bool { true }
    /// Whether something is played: false where the system has nothing to play it with.
    @discardableResult public func play() -> Bool {
        player.isPlaying && TepPlatformSounds.perform != nil || player.play()
    }
    public func pause() { player.pause() }
    public func stop() { player.pause() }
}

@MainActor
public protocol TepAudioPlayerDelegate: AnyObject {
    func audioPlayerDidFinishPlaying(_ player: TepAudioPlayer, successfully flag: Bool)
}

extension TepAudioPlayerDelegate {
    public func audioPlayerDidFinishPlaying(_ player: TepAudioPlayer, successfully flag: Bool) {}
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
    private let player: _SoundPlayer

    /// A sound file of the app by its name, with or without the ending, or a sound of the system; nil if there is neither.
    public init?(named name: Name) {
        self.name = name
        if let file = Self.file(named: name, in: .main) {
            player = _SoundPlayer(.file(file))
        } else if Self.systemNames.contains(name) {
            player = _SoundPlayer(.system(name))
        } else {
            return nil
        }
    }

    public init?(contentsOf url: URL, byReference: Bool) {
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path) else { return nil }
        name = nil
        player = _SoundPlayer(.file(url))
    }

    /// Whether something is played: false where the system has nothing to play it with.
    @discardableResult
    public func play() -> Bool {
        player.time = 0
        return player.isPlaying || player.play()
    }

    @discardableResult
    public func stop() -> Bool {
        guard player.isPlaying else { return false }
        player.pause()
        return true
    }

    public var isPlaying: Bool { player.isPlaying }
    public var volume: Float {
        get { Float(player.volume) }
        set { player.volume = Double(newValue) }
    }
    /// Whether it starts again at its end. Takes effect with the next `play()`.
    public var loops: Bool {
        get { player.loops != 0 }
        set { player.loops = newValue ? -1 : 0 }
    }

    static func file(named name: String, in bundle: Bundle) -> URL? {
        for ending in [nil, "wav", "aiff", "aif", "caf", "mp3", "m4a"] {
            if let url = bundle.url(forResource: name, withExtension: ending) { return url }
        }
        return nil
    }
}
#endif
