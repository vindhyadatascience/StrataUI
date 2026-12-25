import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

@MainActor
@Suite("Frames of the Android display")
struct AndroidFramesTests {
    struct Mover: View {
        @State var isAway = false
        var body: some View {
            Button("go") { withAnimation(.linear(duration: 1)) { isAway = true } }
            Text("a").offset(x: isAway ? 100 : 0)
        }
    }

    @Test("A batch asks for frames while something moves, and each frame moves it on")
    func frames() throws {
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        var time = 0.0
        reconciler.animator.clock = { time }
        reconciler.animator.patience = .seconds(600)
        reconciler.mount(VStack { Mover() })
        func batch() throws -> WireMutationBatch {
            reconciler.flushIfNeeded()
            return try JSONDecoder().decode(WireMutationBatch.self, from: backend.drainEncodedBatchJSON())
        }
        func x() -> Double { backend.liveWidgets.values.first { $0.properties.text == "a" }?.properties.offsetX ?? -1 }
        let frame = Data(#"{"type": "frame", "handle": 0}"#.utf8)
        #expect(try batch().wantsFrames == nil)
        let button = try #require(backend.liveWidgets.first { $0.value.kind == .button }?.key)
        try backend.applyInboundEventJSON(Data(#"{"type": "click", "handle": \#(button.rawValue)}"#.utf8))
        #expect(try batch().wantsFrames == true)
        time = 0.5
        try backend.applyInboundEventJSON(frame)
        let half = try batch()
        #expect(abs(x() - 50) < 0.01 && !half.mutations.isEmpty && half.wantsFrames == true)
        time = 1
        try backend.applyInboundEventJSON(frame)
        try backend.applyInboundEventJSON(frame)
        #expect(x() == 100)
        #expect(try batch().wantsFrames == nil)
    }
}
