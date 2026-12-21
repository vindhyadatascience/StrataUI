import Foundation
@testable import TepCore
import Testing

@Suite("Nested padding")
@MainActor
struct NestedPaddingTests {
    @Test("Consecutive paddings add up, as nested paddings do in SwiftUI")
    func consecutivePaddingsAdd() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            VStack {
                Text("chip").padding(.horizontal, 12).padding(.vertical, 8).background(Color.red)
                Text("twice").padding(4).padding(.leading, 6)
            }
        )
        let texts = backend.widgets.values.filter { $0.descriptor.kind == .text }.map(\.descriptor.properties)
        let chip = try #require(texts.first { $0.text == "chip" })
        #expect(chip.padding == EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
        #expect(chip.paddingInsideBackground == true)
        let twice = try #require(texts.first { $0.text == "twice" })
        #expect(twice.padding == EdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 4))
    }
}
