import Foundation

// Imports only Foundation, which on Apple platforms brings in Observation, Combine and networking.

@Observable
final class Headlines {
    var titles: [String] = []

    func load(from url: URL) async throws {
        let (data, _) = try await URLSession.shared.data(for: URLRequest(url: url))
        titles = String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
    }
}

final class Bookmarks: ObservableObject {
    @Published var urls: [URL] = []
}
