// A model file that imports only Foundation and Combine, as SwiftUI apps commonly write them
// (strata-7f4.2). On non-Apple platforms `Combine` is StrataUI's shim.
#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
import Combine
import Foundation
import Testing

private final class CounterModel: ObservableObject {
    @Published var count = 0
}

@Suite("Combine shim")
struct CombineShimTests {
    @Test func observableObjectFromCombineOnlyFile() {
        let model = CounterModel()
        nonisolated(unsafe) var changes = 0
        model.objectWillChange.subscribe { changes += 1 }
        model.count += 1
        model.count = 5
        #expect(model.count == 5)
        #expect(changes == 2)
    }
}
#endif
