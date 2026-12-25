import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore
#if os(Linux) && canImport(CGTK4Adwaita)
@testable import TepGTK
#endif

@MainActor
@Suite("Sounds", .serialized)
struct SoundTests {
    private final class Listener: TepAudioPlayerDelegate {
        var ends: [Bool] = []
        func audioPlayerDidFinishPlaying(_ player: TepAudioPlayer, successfully flag: Bool) { ends.append(flag) }
    }

    /// A tenth of a second of a tone.
    static let tone: Data = {
        let samples = (0..<800).map { Int16(8000 * sin(Double($0) * 0.35)) }
        var data = Data("RIFF".utf8)
        func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        add(UInt32(36 + samples.count * 2))
        data.append(Data("WAVEfmt ".utf8))
        add(UInt32(16)); add(UInt16(1)); add(UInt16(1)); add(UInt32(8000)); add(UInt32(16000)); add(UInt16(2)); add(UInt16(16))
        data.append(Data("data".utf8))
        add(UInt32(samples.count * 2))
        samples.forEach { add($0) }
        return data
    }()

    @Test("A player plays, waits where it was, plays on, repeats and tells of its end")
    func player() async throws {
        let before = TepPlatformSounds.perform
        defer { TepPlatformSounds.perform = before }
        var asked: [TepSoundRequest] = []
        TepPlatformSounds.perform = { asked.append($0); return true }
        let listener = Listener()
        var player: TepAudioPlayer? = try TepAudioPlayer(data: Self.tone)
        player?.delegate = listener
        player?.volume = 0.5
        player?.numberOfLoops = 2
        #expect(player?.play() == true && player?.play() == true && player?.isPlaying == true)
        let first = try #require(asked.first)
        #expect(asked.count == 1 && first.action == .play && first.volume == 0.5 && first.loops == 2 && first.position == 0)
        guard case .file(let file) = first.sound else { return #expect(Bool(false)) }
        #expect(try Data(contentsOf: file) == Self.tone)
        player?.volume = 2
        #expect(asked.last?.action == .volume && asked.last?.volume == 1)
        player?.currentTime = 7
        #expect(asked.last?.action == .play && asked.last?.position == 7)
        player?.pause()
        #expect(asked.last?.action == .stop && player?.isPlaying == false && (player?.currentTime ?? 0) >= 7)
        player?.play()
        #expect((asked.last?.position ?? 0) >= 7)
        TepPlatformSounds.finished(first.id, isWhole: true)
        TepPlatformSounds.finished(first.id, isWhole: true)
        #expect(listener.ends == [true] && player?.isPlaying == false && player?.currentTime == 0)

        player?.play()
        player = nil
        for _ in 0..<500 where FileManager.default.fileExists(atPath: file.path) { try await Task.sleep(for: .milliseconds(10)) }
        #expect(asked.last?.action == .stop && !FileManager.default.fileExists(atPath: file.path), "nobody has it any more")
        #expect(throws: (any Error).self) { try TepAudioPlayer(contentsOf: file) }
    }

    @Test("Android gets the request, and its answer ends the sound")
    func android() throws {
        let before = TepPlatformSounds.perform
        defer { TepPlatformSounds.perform = before }
        let backend = ComposeBackend(), listener = Listener()
        TepPlatformSounds.perform = { backend.sound($0); return true }
        let player = try TepAudioPlayer(data: Self.tone)
        player.delegate = listener
        player.play()
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let sound = try #require(batch.mutations.first?.sound)
        #expect(batch.mutations.map(\.op) == ["sound"] && sound.action == .play && sound.path?.contains("tepui-sound-") == true)
        try backend.applyInboundEventJSON(Data(#"{"type":"soundFinished","handle":\#(sound.id),"boolValue":false}"#.utf8))
        #expect(listener.ends == [false] && !player.isPlaying)
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    @Test("Linux has a sound of its own for each of the Mac's, and tells of a sound's end")
    func linux() async throws {
        #expect(Set(GTK4Sounds.names.keys) == NSSound.systemNames && Set(GTK4Sounds.names.values).count == NSSound.systemNames.count)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sounds = folder.appendingPathComponent("sounds/freedesktop/stereo")
        try FileManager.default.createDirectory(at: sounds, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Self.tone.write(to: sounds.appendingPathComponent("bell.oga"))
        let environment = ["XDG_DATA_HOME": folder.path, "XDG_DATA_DIRS": "/nowhere"]
        #expect(GTK4Sounds.path(for: .system("Ping"), environment: environment) == sounds.appendingPathComponent("bell.oga").path)
        #expect(GTK4Sounds.path(for: .system("Tink"), environment: environment) == nil)

        guard GTK4AdwaitaBackend(enableLiveDisplay: true).isLiveDisplayActive else { return }
        let before = TepPlatformSounds.perform
        defer { TepPlatformSounds.perform = before }
        TepPlatformSounds.perform = { GTK4Sounds.perform($0) }
        let listener = Listener(), player = try TepAudioPlayer(data: Self.tone)
        player.delegate = listener
        #expect(player.play())
        // Whether it can be played depends on the computer's own plug-ins and its loudspeaker.
        for _ in 0..<1500 where listener.ends.isEmpty {
            GTK4MainQueueBridge.iteratePendingMainLoopEvents()
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(listener.ends.count == 1 && !player.isPlaying)
        TepPlatformSounds.perform = { GTK4Sounds.perform($0) } // Another suite may have had its own meanwhile.
        #expect(player.play())
        player.stop()
        #expect(listener.ends.count == 1)
    }
    #endif
}
