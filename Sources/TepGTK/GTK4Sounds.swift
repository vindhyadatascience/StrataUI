#if canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import TepCore

/// Plays sounds with GTK's media support, which on most systems is GStreamer.
@MainActor
enum GTK4Sounds {
    /// The sounds of the freedesktop theme that come nearest to those of the Mac.
    nonisolated static let names = [
        "Basso": "dialog-error", "Blow": "trash-empty", "Bottle": "message", "Frog": "suspend-error", "Funk": "dialog-warning",
        "Glass": "complete", "Hero": "service-login", "Morse": "window-attention", "Ping": "bell", "Pop": "audio-volume-change",
        "Purr": "dialog-information", "Sosumi": "network-connectivity-lost", "Submarine": "message-new-instant", "Tink": "window-question",
    ]

    private struct Playing {
        let request: TepSoundRequest
        let stream: UnsafeMutableRawPointer
        let token: UInt64
        var loops: Int
    }

    private static var playing: [UInt64: Playing] = [:]
    private static var lastToken: UInt64 = 0

    static func path(for sound: TepSound, environment: [String: String] = ProcessInfo.processInfo.environment) -> String? {
        switch sound {
        case .file(let url): return url.path
        case .system(let name):
            guard let file = names[name] else { return nil }
            let own = environment["XDG_DATA_HOME"].flatMap { $0.isEmpty ? nil : $0 } ?? "\(environment["HOME"] ?? "")/.local/share"
            let all = environment["XDG_DATA_DIRS"].flatMap { $0.isEmpty ? nil : $0 } ?? "/usr/local/share:/usr/share"
            return ([own] + all.split(separator: ":").map(String.init))
                .map { "\($0)/sounds/freedesktop/stereo/\(file).oga" }
                .first { FileManager.default.fileExists(atPath: $0) }
        }
    }

    static func perform(_ request: TepSoundRequest) -> Bool {
        switch request.action {
        case .play:
            end(request.id)
            return start(request, loops: request.loops, position: request.position)
        case .stop: end(request.id)
        case .volume:
            guard let now = playing[request.id] else { return false }
            tepui_sound_set_volume(now.stream, request.volume)
        }
        return true
    }

    private static func start(_ request: TepSoundRequest, loops: Int, position: Double) -> Bool {
        guard let path = path(for: request.sound), FileManager.default.fileExists(atPath: path) else { return false }
        lastToken += 1
        let stream = tepui_sound_play(path, request.volume, loops < 0 ? 1 : 0, position, lastToken) { token, failed in
            MainActor.assumeIsolated { GTK4Sounds.ended(token, failed: failed != 0) }
        }
        guard let stream else { return false }
        playing[request.id] = Playing(request: request, stream: stream, token: lastToken, loops: loops)
        return true
    }

    private static func end(_ id: UInt64) {
        if let old = playing.removeValue(forKey: id) { tepui_sound_stop(old.stream) }
    }

    private static func ended(_ token: UInt64, failed: Bool) {
        // It may be told twice, or be another one's turn by now.
        guard let (id, now) = playing.first(where: { $0.value.token == token }) else { return }
        end(id)
        if !failed, now.loops > 0, start(now.request, loops: now.loops - 1, position: 0) { return }
        TepPlatformSounds.finished(id, isWhole: !failed)
    }
}
#endif
