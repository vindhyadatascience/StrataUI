// A model file that imports only Foundation and Combine, as SwiftUI apps commonly write them
// (strata-7f4.2, strata-7f4.15). On non-Apple platforms `Combine` is TepUI's unified TepCombine shim.
#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
import Combine
import Foundation
import Testing

private final class CounterModel: ObservableObject {
    @Published var count = 0
    @Published var query = ""
    @Published var debouncedUpper = ""
    var cancellables = Set<AnyCancellable>()

    init() {
        $query
            .dropFirst()
            .debounce(for: .milliseconds(30), scheduler: RunLoop.main)
            .removeDuplicates()
            .map { $0.uppercased() }
            .receive(on: DispatchQueue.main)
            .assign(to: &$debouncedUpper)
    }
}

@Suite("Combine shim")
struct CombineShimTests {
    @Test("Plain numbers are seconds")
    func numbers() {
        let stride: RunLoop.SchedulerTimeType.Stride = 2, half: DispatchQueue.SchedulerTimeType.Stride = 0.5
        #expect(stride.timeInterval == 2 && half.timeInterval == 0.5)
    }

    @Test func observableObjectAndPublisherChainsFromCombineOnlyFile() async throws {
        let model = CounterModel()
        nonisolated(unsafe) var changes = 0
        let sub = model.objectWillChange.sink { changes += 1 }
        defer { sub.cancel() }

        model.count += 1
        model.count = 5
        #expect(model.count == 5)
        #expect(changes == 2)

        // Debounced search pipeline using RunLoop.main + DispatchQueue.main + assign(to: &$)
        model.query = "s"
        model.query = "sw"
        model.query = "swift"
        // The main thread is shared with all the other tests, so this can take seconds.
        for _ in 0..<1500 {
            if model.debouncedUpper == "SWIFT" { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.debouncedUpper == "SWIFT")

        // Timer.publish + NotificationCenter.default.publisher + Sequence.publisher
        let timer = Timer.publish(every: 0.015, on: .main, in: .common).autoconnect()
        nonisolated(unsafe) var ticks = 0
        let timerSub = timer.sink { _ in ticks += 1 }
        for _ in 0..<1500 {
            if ticks >= 1 { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        timerSub.cancel()
        #expect(ticks >= 1)

        let noteName = Notification.Name("dev.tepui.combine.shim.note")
        let center = NotificationCenter()
        nonisolated(unsafe) var seenNote = false
        let noteSub = center.publisher(for: noteName).sink { _ in seenNote = true }
        center.post(name: noteName, object: nil)
        noteSub.cancel()
        #expect(seenNote)

        var doubled: [Int] = []
        let seqSub = [1, 2, 3].publisher.map { $0 * 2 }.sink { doubled.append($0) }
        seqSub.cancel()
        #expect(doubled == [2, 4, 6])
    }
}
#endif
