import Foundation
import Testing
@testable import TepCore
@testable import TepWinUI

@Suite("Links from other programs on Windows", .serialized) @MainActor
struct WinUIIncomingLinkTests {
    private struct Page: View {
        let opened: @MainActor (URL) -> Void
        var body: some View { Text("Page").onOpenURL(perform: opened) }
    }

    @Test("A link waits for the first view that takes links, and wakes the windows")
    func deliver() throws {
        TepPlatformIncomingURLCenter.shared.reset()
        let registry = TepWinUISessionRegistry.shared
        let previous = registry.wakeHosts
        var wakes = 0, opened: [String] = []
        registry.wakeHosts = { wakes += 1 }
        defer {
            registry.wakeHosts = previous
            TepPlatformIncomingURLCenter.shared.reset()
        }
        registry.deliverOpenURL(try #require(URL(string: "sample://early")))
        let session = registry.createSession { Page { opened.append($0.absoluteString) } }
        defer { registry.destroySession(id: session) }
        #expect(opened == ["sample://early"])
        registry.deliverOpenURL(try #require(URL(string: "sample://late")))
        #expect(opened == ["sample://early", "sample://late"])
        #expect(wakes == 2)
    }
}
