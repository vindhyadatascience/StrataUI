import Foundation
import StrataWinUI
import Testing
@testable import StrataCore

@Suite("StrataUIThread non-trapping main-actor gate for C-ABI entry points")
struct StrataUIThreadTests {

    @Test("withUIThread runs the body inside a main-actor context")
    @MainActor
    func runsOnMainActor() {
        #expect(StrataUIThread.isMainActorContext)
        let value = StrataUIThread.withUIThread { 42 }
        #expect(value == 42)
    }

    @Test("withUIThread returns nil on a foreign OS thread instead of trapping")
    func rejectsForeignThread() async {
        let result: (isMainActor: Bool, value: Int?, drainWasNil: Bool) =
            await withCheckedContinuation { continuation in
                let thread = Thread {
                    // A raw OS thread, as a .NET thread-pool or JNI worker thread would be.
                    let isMainActor = StrataUIThread.isMainActorContext
                    let value = StrataUIThread.withUIThread { 42 }
                    let drained = strata_winui_drain_batch(1)
                    continuation.resume(returning: (isMainActor, value, drained == nil))
                }
                thread.start()
            }
        #expect(!result.isMainActor)
        #expect(result.value == nil)
        #expect(result.drainWasNil)
    }
}
