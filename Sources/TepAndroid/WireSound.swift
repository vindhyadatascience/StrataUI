import TepCore

/// What the host is asked to do about a sound.
public struct WireSound: Codable, Equatable, Sendable {
    public let id: UInt64
    public let action: TepSoundRequest.Action
    /// Nil for a sound of the system.
    public let path: String?
    public let volume: Double
    public let loops: Int
    public let position: Double

    init(_ request: TepSoundRequest) {
        (id, action, volume, loops, position) = (request.id, request.action, request.volume, request.loops, request.position)
        if case .file(let url) = request.sound { path = url.path } else { path = nil }
    }
}
