import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

private struct InsetRowsApp: App {
    init() {}
    var body: some Scene {
        WindowGroup("Rows") {
            List {
                Text("Inset").listRowInsets(EdgeInsets(top: 1, leading: 40, bottom: 2, trailing: 3))
                Text("Default").listRowInsets(nil)
            }
        }
    }
}

@Suite("List row insets")
@MainActor
struct ListRowInsetsTests {
    @Test("listRowInsets reaches the WinUI host; nil leaves the host's own insets")
    func insetsReachTheHost() throws {
        let backend = WinUI3Backend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: InsetRowsApp())
        let json = String(decoding: try backend.drainEncodedBatchJSON(), as: UTF8.self)
        #expect(json.components(separatedBy: "\"listRowInsets\":{").count == 2)
        #expect(json.contains("\"left\":40"))
    }
}
