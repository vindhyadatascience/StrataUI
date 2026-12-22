import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

@Suite("Links, copying and numbers JSON lacks", .serialized) @MainActor
struct LinksAndWireTests {
    @Test("A link goes through the environment's openURL")
    func link() throws {
        var opened: [URL] = []
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(
            Link("Item", destination: URL(string: "app://item/1")!)
                .environment(\.openURL, OpenURLAction { url in
                    opened.append(url)
                    return .handled
                })
        )
        backend.tap(try #require(reconciler.rootNode?.collectWidgetHandles().first))
        #expect(opened == [URL(string: "app://item/1")!])
    }

    @Test("openURL reports what became of the URL")
    func results() {
        let previous = TepPlatformURLOpener.handler
        defer { TepPlatformURLOpener.handler = previous }
        var system: [String] = []
        TepPlatformURLOpener.handler = { url in
            system.append(url.absoluteString)
            return true
        }
        let url = URL(string: "https://a.example")!, other = URL(string: "https://b.example")!
        var results: [Bool] = []
        for action in [
            OpenURLAction { _ in .handled }, OpenURLAction { _ in .discarded },
            OpenURLAction { _ in .systemAction }, OpenURLAction { _ in .systemAction(other) }, OpenURLAction(),
        ] {
            action(url) { results.append($0) }
        }
        #expect(results == [true, false, true, true, true])
        #expect(system == ["https://a.example", "https://b.example", "https://a.example"])
    }

    @Test("Android: links and copies leave with the window they happen in")
    func android() throws {
        let registry = TepAndroidSessionRegistry.shared
        let previous = TepPlatformURLOpener.handler
        registry.installHostCommands()
        struct Page: View {
            @Environment(\.openURL) var openURL
            @Environment(\.clipboard) var clipboard
            var body: some View {
                Button("Go") {
                    openURL(URL(string: "https://a.example")!)
                    clipboard.setString("one")
                    UIPasteboard.general.string = "two"
                }
            }
        }
        let first = registry.createSession { Page() }, second = registry.createSession { Text("Other") }
        defer {
            TepPlatformURLOpener.handler = previous
            UIPasteboard.general.onWriteString = nil
            registry.connectsToSystem = false
            registry.destroySession(id: first)
            registry.destroySession(id: second)
        }
        _ = registry.drainBatchJSON(sessionID: first)
        _ = registry.drainBatchJSON(sessionID: second)
        let button = try #require(registry.session(id: first)?.backend.currentRoot)
        let json = try #require(registry.dispatchEventJSON(
            sessionID: first, eventJSON: #"{"type":"click","handle":\#(button.rawValue)}"#))
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        #expect(batch.mutations.map(\.op) == ["openURL", "copyText", "copyText"])
        #expect(batch.mutations.map(\.text) == ["https://a.example", "one", "two"])
        #expect(registry.session(id: second)?.backend.hasPendingMutations == false)
    }

    @Test("A number that is not finite loses that number, not the batch")
    func notFinite() throws {
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            Text("Bad").opacity(.nan).offset(x: .infinity)
            Text("Good").opacity(0.5)
        })
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let texts = batch.mutations.filter { $0.op == "create" }.compactMap(\.widget).filter { $0.text != nil }
        #expect(texts.map(\.text) == ["Bad", "Good"])
        #expect(texts.last?.opacity == 0.5)
    }
}
