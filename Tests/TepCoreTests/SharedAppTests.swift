import Foundation
import TepCombine
import Testing
@testable import TepAndroid
@testable import TepCore

/// One app for all activities of an Android process.
@MainActor
@Suite("One app for all windows", .serialized)
struct SharedAppTests {
    private final class Library: TepCore.ObservableObject {
        @MainActor static var made = 0
        @TepCombine.Published var books = 0
        init() { MainActor.assumeIsolated { Self.made += 1 } }
    }

    private struct LibraryApp: App {
        static var made = 0
        @State private var count = 0
        @StateObject private var library = Library()
        init() { Self.made += 1 }
        var body: some Scene {
            WindowGroup {
                Page(library: library, count: $count)
            }
        }
    }

    private struct Page: View {
        @ObservedObject var library: Library
        @Binding var count: Int
        @State private var own = 0
        var body: some View {
            Text("\(count) counted, \(library.books) books, \(own) own")
            Button("Count") { count += 1 }
            Button("Add") { library.books += 1 }
            Button("Own") { own += 1 }
        }
    }

    private let registry = TepAndroidSessionRegistry.shared

    private func shows(_ session: UInt64) -> String? {
        registry.session(id: session)?.backend.liveWidgets.values.compactMap(\.properties.text).first { $0.contains("counted") }
    }

    /// As the host does. The answer is what the window gets back at once.
    private func tap(_ title: String, in session: UInt64) throws -> String {
        let backend = try #require(registry.session(id: session)?.backend)
        let button = try #require(backend.liveWidgets.first { $0.value.properties.title == title }?.key)
        return registry.dispatchEventJSON(sessionID: session, eventJSON: #"{"type":"click","handle":\#(button.rawValue)}"#) ?? ""
    }

    @Test("Activities share the app and its state, which stays when they are closed")
    func sharedState() throws {
        _SharedApp.reset()
        (LibraryApp.made, Library.made) = (0, 0)
        defer { _SharedApp.reset() }
        let first = registry.createAppSession(LibraryApp()), second = registry.createAppSession(LibraryApp())
        for session in [first, second] { _ = registry.drainBatchJSON(sessionID: session) }
        #expect(LibraryApp.made == 1 && Library.made == 1)

        #expect(try tap("Count", in: first).contains("1 counted"))
        #expect(try tap("Add", in: first).contains("1 books"))
        #expect(try tap("Own", in: first).contains("1 own"))
        #expect(registry.drainBatchJSON(sessionID: second)?.contains("1 counted, 1 books, 0 own") == true)

        registry.destroySession(id: first)
        #expect(try tap("Count", in: second).contains("2 counted, 1 books, 0 own"))
        registry.destroySession(id: second)
        let third = registry.createAppSession(LibraryApp())
        defer { registry.destroySession(id: third) }
        #expect(shows(third) == "2 counted, 1 books, 0 own" && LibraryApp.made == 1 && Library.made == 1)
    }
}
