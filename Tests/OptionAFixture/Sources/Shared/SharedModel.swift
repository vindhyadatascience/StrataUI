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

struct Peak {
    static let title: LocalizedStringResource = "Peaks"
    var height: Measurement<UnitLength>
    var climber: PersonNameComponents

    var summary: String {
        "\(climber.formatted()), \(height.formatted(.measurement(width: .abbreviated, usage: .asProvided)))"
    }

    var itemProvider: NSItemProvider {
        let provider = NSItemProvider()
        let data = Data(summary.utf8)
        provider.registerDataRepresentation(forTypeIdentifier: "public.utf8-plain-text", visibility: .all) { $0(data, nil); return nil }
        return provider
    }
}
