import Foundation

public func forecast(for place: String) -> String {
    URLRequest(url: URL(string: "https://example.org/\(place)")!).url!.lastPathComponent
}
