import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("Coalesced size events")
@MainActor
struct CoalescedSizeEventsTests {
    final class RenderCounter { var bodies = 0 }

    private struct SizedPair: View {
        let counter: RenderCounter
        @State private var left = 0.0
        @State private var right = 0.0

        var body: some View {
            counter.bodies += 1
            return HStack {
                Text("L:\(Int(left))").onGeometryChange(for: Double.self, of: { $0.size.width }) { left = $0 }
                Text("R:\(Int(right))").onGeometryChange(for: Double.self, of: { $0.size.width }) { right = $0 }
            }
        }
    }

    @Test("An array of size events is applied in order, and the app renders once for all of them")
    func arrayOfSizeEventsRendersOnce() throws {
        let backend = WinUI3Backend()
        let reconciler = Reconciler(backend: backend)
        let counter = RenderCounter()
        reconciler.mount(SizedPair(counter: counter))
        let batch = try JSONDecoder().decode(WinUIMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let hosts = batch.mutations.compactMap { $0.widget?.gestureKind == "geometry" ? $0.handle : nil }
        #expect(hosts.count == 2)

        let before = counter.bodies
        let events = [
            WinUIInboundEvent(type: .sizeChanged, handle: hosts[0], doubleValue: 13, heightValue: 1),
            WinUIInboundEvent(type: .sizeChanged, handle: hosts[1], doubleValue: 200, heightValue: 40),
            WinUIInboundEvent(type: .sizeChanged, handle: hosts[0], doubleValue: 300, heightValue: 40),
        ]
        try backend.applyInboundEventJSON(JSONEncoder().encode(events))
        reconciler.flushIfNeeded()

        #expect(counter.bodies == before + 1)
        let after = try JSONDecoder().decode(WinUIMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let texts = Set(after.mutations.compactMap { $0.widget?.text })
        #expect(texts.contains("L:300") && texts.contains("R:200"))
        #expect(!texts.contains("L:13"))
    }
}
