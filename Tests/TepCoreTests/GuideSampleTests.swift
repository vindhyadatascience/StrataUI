import Foundation
import Testing
#if os(Linux) || os(Windows)
import DropInSwiftUISample
@testable import TepCore
#endif

@Suite("Guides")
struct GuideSampleTests {
    @Test("docs/AppleFrameworks.md shows the sample code that CI compiles")
    func appleFrameworksGuideMatchesItsSamples() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func read(_ path: String) throws -> String {
            try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
        }
        let guide = try read("docs/AppleFrameworks.md")
        let samples = try read("Examples/DropInSwiftUISample/AppleFrameworkAlternatives.swift")
            .components(separatedBy: "// [guide: ").dropFirst()

        #expect(samples.count == guide.components(separatedBy: "<!-- sample: ").count - 1)
        for sample in samples {
            let name = sample.prefix { $0 != "]" }
            let code = try #require(sample.dropFirst(name.count + 2).components(separatedBy: "// [end]").first)
            #expect(guide.contains("<!-- sample: \(name) -->\n```swift\n\(code)```"), "the guide's \(name) sample differs")
        }
    }

    #if os(Linux) || os(Windows)
    private struct FixedLocation: LocationProviding {
        func currentLocation() async throws -> Coordinate { Coordinate(latitude: 5.1, longitude: -60.8) }
    }

    @MainActor
    private func button(_ title: String, in backend: MockBackend) -> WidgetHandle? {
        backend.widgets.values.first { $0.descriptor.kind == .button && $0.descriptor.properties.title == title }?.handle
    }

    @Test("A feature is hidden without its service and works with it")
    @MainActor
    func featureFollowsItsService() async throws {
        let without = MockBackend(autoFlush: true)
        let empty = Reconciler(backend: without)
        empty.mount(NearbyButton { _ in })
        #expect(button("Find places near me", in: without) == nil)

        var found: Coordinate?
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(NearbyButton { found = $0 }.environment(\.locationProvider, FixedLocation()))
        backend.tap(try #require(button("Find places near me", in: backend)))
        for _ in 0..<200 where found == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(found == Coordinate(latitude: 5.1, longitude: -60.8))
    }

    @Test("A closed tip goes away and stays away")
    @MainActor
    func closedTipStaysAway() throws {
        let id = UUID().uuidString
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(TipCard(id: id, title: "Title", message: "Message"))
        backend.tap(try #require(button("Close", in: backend)))
        #expect(button("Close", in: backend) == nil)

        let later = MockBackend(autoFlush: true)
        let second = Reconciler(backend: later)
        second.mount(TipCard(id: id, title: "Title", message: "Message"))
        #expect(button("Close", in: later) == nil)
    }

    @Test("The email check accepts and refuses what the predicate did")
    func emailCheck() {
        #expect("ada@example.com".looksLikeEmail)
        #expect(!"ada@example".looksLikeEmail)
        #expect(!"see ada@example.com".looksLikeEmail)
    }
    #endif
}
