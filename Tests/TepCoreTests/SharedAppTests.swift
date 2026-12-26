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

// MARK: - Several windows

extension SharedAppTests {
    private struct Atlas: App {
        @State private var visits = 0
        var body: some Scene {
            WindowGroup("Maps", id: "maps", for: Int.self) { $map in
                MapPage(map: map, visits: $visits)
            } defaultValue: { 1 }
            Window("Legend", id: "legend") { MapPage(map: 0, visits: $visits) }
            WindowGroup("Notes", id: "notes") { MapPage(map: -1, visits: $visits) }
            Settings { Text("The settings") }
        }
    }

    private struct MapPage: View {
        let map: Int
        @Binding var visits: Int
        @Environment(\.openWindow) private var openWindow
        @Environment(\.dismissWindow) private var dismissWindow
        @Environment(\.openSettings) private var openSettings
        @Environment(\.dismiss) private var dismiss
        @Environment(\.supportsMultipleWindows) private var hasSeveral
        @Environment(\.appearsActive) private var isActive
        var body: some View {
            Text("map \(map) counted \(visits)\(hasSeveral ? ", several" : "")\(isActive ? "" : ", behind")")
            Button("Visit") { visits += 1 }
            Button("One") { openWindow(value: 1) }
            Button("Two") { openWindow(value: 2) }
            Button("Legend") { openWindow(id: "legend") }
            Button("Notes") { openWindow(id: "notes") }
            Button("Settings") { openSettings() }
            Button("Close two") { dismissWindow(id: "maps", value: 2) }
            Button("Close this") { dismiss() }
        }
    }

    private func start(_ scene: String? = nil, _ value: String? = nil, several: Bool = true) -> UInt64 {
        registry.prepareWindow(scene: scene, value: value, opensWindows: several)
        let session = registry.createAppSession(Atlas())
        _ = registry.drainBatchJSON(sessionID: session)
        return session
    }

    @Test("A window shows the scene and value it was opened for, and is opened once for each value")
    func windowsOfScenes() throws {
        _SharedApp.reset()
        var open: [UInt64] = []
        defer {
            open.forEach(registry.destroySession)
            TepPlatformWindowManager.shared.reset()
            _SharedApp.reset()
        }
        let first = start()
        open.append(first)
        #expect(shows(first) == "map 1 counted 0, several")
        var answer = try tap("Two", in: first)
        #expect(answer.contains(#""op":"openWindow""#) && answer.contains(#""payload":"2""#) && answer.contains(#""text":"maps""#))
        #expect(!answer.contains(#""boolValue":true"#))
        // The first window has the first value.
        #expect(try tap("One", in: first).contains(#""op":"present""#))
        #expect(try tap("Notes", in: first).contains(#""boolValue":true"#))
        #expect(try tap("Settings", in: first).contains("The settings"))

        let two = start("maps", "2"), legend = start("legend")
        open += [two, legend]
        #expect(shows(two) == "map 2 counted 0, several" && shows(legend) == "map 0 counted 0, several")
        _ = try tap("Visit", in: legend)
        _ = registry.drainBatchJSON(sessionID: two)
        #expect(shows(two) == "map 2 counted 1, several")
        // Those that are open come forward, also from another window.
        answer = try tap("Two", in: legend)
        #expect(!answer.contains("openWindow") && registry.drainBatchJSON(sessionID: two)?.contains(#""op":"present""#) == true)
        #expect(try !tap("Legend", in: two).contains("openWindow"))

        #expect(registry.dispatchEventJSON(sessionID: two, eventJSON: #"{"type":"windowActive","handle":0,"boolValue":false}"#)?.contains("behind") == true)
        #expect(try !tap("Close two", in: legend).contains(#""op":"finish""#))
        #expect(registry.drainBatchJSON(sessionID: two)?.contains(#""op":"finish""#) == true)
        #expect(try tap("Close this", in: legend).contains(#""op":"finish""#))
        registry.destroySession(id: two)
        #expect(try tap("Two", in: first).contains("openWindow"))
    }

    @Test("On a phone other scenes are sheets")
    func phone() throws {
        _SharedApp.reset()
        let session = start(several: false)
        defer {
            registry.destroySession(id: session)
            _SharedApp.reset()
        }
        #expect(shows(session) == "map 1 counted 0")
        let answer = try tap("Two", in: session)
        #expect(!answer.contains("openWindow") && answer.contains("map 2 counted 0"))
    }
}
