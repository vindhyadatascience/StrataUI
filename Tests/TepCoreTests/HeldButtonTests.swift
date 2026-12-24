import Foundation
import Testing
@testable import TepCore

@Suite("Held buttons, image requests and other small things")
@MainActor
struct HeldButtonTests {
    @Observable
    final class Counter { var count = 0; var limit = Int.max }

    private struct Plus: View {
        let counter: Counter
        var body: some View {
            Button("More") { counter.count += 1 }.disabled(counter.count >= counter.limit).buttonRepeatBehavior(.enabled)
        }
    }

    @Test("A held button repeats, and the click at the end doesn't count again")
    func repeats() async throws {
        let counter = Counter(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        counter.limit = 4
        reconciler.mount(Plus(counter: counter))
        let button = try #require(backend.widgets.values.first { $0.descriptor.kind == .button }).handle
        backend.setToggle(button, isOn: true)
        backend.setToggle(button, isOn: false)
        backend.tap(button)
        #expect(counter.count == 1)
        backend.setToggle(button, isOn: true)
        for _ in 0..<500 where counter.count < 4 {
            try await Task.sleep(for: .milliseconds(10))
            reconciler.flushIfNeeded()
        }
        #expect(counter.count == 4)
        try await Task.sleep(for: .milliseconds(250))
        backend.setToggle(button, isOn: false)
        backend.tap(button)
        #expect(counter.count == 4)
    }

    @Test("Images load with the app's request and session")
    func imageRequest() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-image-\(UUID().uuidString)")
        try Data([1, 2, 3]).write(to: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(
            AsyncImage(request: URLRequest(url: folder, cachePolicy: .returnCacheDataElseLoad), scale: 2) { $0 } placeholder: { Text("wait") }
                .asyncImageURLSession(URLSession(configuration: .ephemeral))
        )
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "wait" })
        for _ in 0..<500 where !backend.widgets.values.contains(where: { $0.descriptor.kind == .image }) {
            try await Task.sleep(for: .milliseconds(10))
            reconciler.flushIfNeeded()
        }
        #expect(backend.widgets.values.contains { $0.descriptor.properties.imageData == Data([1, 2, 3]) })
    }

    @Test("Hidden menu indicators are inherited, pointers hide, and views mirror in the direction they ask for")
    func small() throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            VStack { Menu("More") { Button("One") {} } }.menuIndicator(.hidden)
            Text("quiet").pointerVisibility(.hidden)
            Text("left").layoutDirectionBehavior(.mirrors(in: .leftToRight))
            Text("right").layoutDirectionBehavior(.mirrors)
        })
        func properties(_ matches: (WidgetDescriptor) -> Bool) throws -> WidgetProperties {
            try #require(backend.widgets.values.first { matches($0.descriptor) }).descriptor.properties
        }
        #expect(try properties { $0.kind == .menu }.menuIndicatorHidden == true)
        #expect(try properties { $0.properties.text == "quiet" }.pointerStyle == "none")
        #expect(try properties { $0.properties.text == "left" }.scaleX == -1)
        #expect(try properties { $0.properties.text == "right" }.scaleX ?? 1 == 1)
    }
}
