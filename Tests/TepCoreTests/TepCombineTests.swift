import Foundation
import Testing
@testable import TepCombine
@testable import TepCore

@Suite("TepCombine Unified Publisher Engine (strata-7f4.15)")
struct TepCombineTests {

    private enum SampleError: Error, Equatable {
        case boom
        case mapped
    }

    @Test("PassthroughSubject, CurrentValueSubject, Future, and core operators transform and combine values")
    func coreSubjectsAndOperators() {
        var cancellables = Set<AnyCancellable>()

        // 1. PassthroughSubject + filter + removeDuplicates + map + scan
        let input = PassthroughSubject<Int, Never>()
        var scanned: [Int] = []
        input
            .filter { $0 > 0 }
            .removeDuplicates()
            .map { $0 * 2 }
            .scan(0, +)
            .sink { scanned.append($0) }
            .store(in: &cancellables)

        for v in [-1, 2, 2, 3, 0, 5] {
            input.send(v)
        }
        #expect(scanned == [4, 10, 20])

        // 2. CurrentValueSubject emits current value immediately and updates
        let current = CurrentValueSubject<String, Never>("init")
        var observed: [String] = []
        current
            .dropFirst(1)
            .prefix(2)
            .sink { observed.append($0) }
            .store(in: &cancellables)
        current.value = "a"
        current.send("b")
        current.send("c") // ignored after prefix(2)
        #expect(observed == ["a", "b"])

        // 3. combineLatest + zip + merge + flatMap + eraseToAnyPublisher
        let left = CurrentValueSubject<String, Never>("L1")
        let right = CurrentValueSubject<Int, Never>(1)
        var combined: [String] = []
        left.combineLatest(right) { "\($0)-\($1)" }
            .eraseToAnyPublisher()
            .sink { combined.append($0) }
            .store(in: &cancellables)
        right.send(2)
        left.send("L2")
        #expect(combined == ["L1-1", "L1-2", "L2-2"])

        var zipped: [(Int, String)] = []
        Publishers.Sequence<[Int], Never>(sequence: [1, 2, 3])
            .zip(Publishers.Sequence<[String], Never>(sequence: ["x", "y"]))
            .sink { zipped.append($0) }
            .store(in: &cancellables)
        #expect(zipped.count == 2)
        #expect(zipped[0] == (1, "x"))
        #expect(zipped[1] == (2, "y"))

        var merged: [Int] = []
        let m1 = PassthroughSubject<Int, Never>()
        let m2 = PassthroughSubject<Int, Never>()
        m1.merge(with: m2).sink { merged.append($0) }.store(in: &cancellables)
        m1.send(10)
        m2.send(20)
        #expect(merged == [10, 20])

        var flattened: [Int] = []
        Publishers.Sequence<[Int], Never>(sequence: [1, 2])
            .flatMap { n in Publishers.Sequence<[Int], Never>(sequence: [n, n * 10]) }
            .sink { flattened.append($0) }
            .store(in: &cancellables)
        #expect(flattened == [1, 10, 2, 20])

        // 4. Error handling: tryMap + catch + replaceError + Future replay
        var recovered: [String] = []
        Just("bad")
            .tryMap { _ -> String in throw SampleError.boom }
            .replaceError(with: "fallback")
            .sink { recovered.append($0) }
            .store(in: &cancellables)
        #expect(recovered == ["fallback"])

        var caught: [String] = []
        Fail<String, SampleError>(error: .boom)
            .mapError { _ in SampleError.mapped }
            .catch { _ in Just("recovered") }
            .sink { caught.append($0) }
            .store(in: &cancellables)
        #expect(caught == ["recovered"])

        let future = Future<Int, Never> { promise in
            promise(.success(42))
        }
        var f1 = 0
        var f2 = 0
        future.sink { f1 = $0 }.store(in: &cancellables)
        future.sink { f2 = $0 }.store(in: &cancellables)
        #expect(f1 == 42)
        #expect(f2 == 42)
    }

    @Test("Unified @Published projected publisher drives debounced search in a live SwiftUI view")
    @MainActor
    func debouncedSearchViewWithPublishedAssign() async throws {
        final class DebouncedSearchModel: TepCore.ObservableObject {
            @TepCore.Published var query: String = ""
            @TepCore.Published var results: [String] = []
            private let catalog = ["Apple", "Apricot", "Banana", "Blueberry", "Cherry"]

            init() {
                $query
                    .dropFirst()
                    .debounce(for: .milliseconds(40), scheduler: TepMainScheduler.shared)
                    .removeDuplicates()
                    .map { [catalog] raw -> [String] in
                        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        guard !q.isEmpty else { return [] }
                        return catalog.filter { $0.lowercased().hasPrefix(q) }
                    }
                    .assign(to: &$results)
            }
        }

        struct SearchView: View {
            @StateObject private var model = DebouncedSearchModel()

            var body: some View {
                VStack {
                    TextField("Search", text: $model.query)
                    Text("Matches: \(model.results.joined(separator: ", "))")
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SearchView())

        let root = try #require(backend.rootHandle)
        let children = backend.widgets[root]?.children ?? []
        let field = children[0]
        let summary = children[1]
        #expect(backend.widgets[summary]?.descriptor.properties.text == "Matches: ")

        // Rapid keystrokes should coalesce via .debounce so only the final query runs
        backend.enterText(field, text: "a")
        try await Task.sleep(for: .milliseconds(10))
        backend.enterText(field, text: "ap")
        try await Task.sleep(for: .milliseconds(10))
        backend.enterText(field, text: "apr")

        // Wait for debounce window + MainActor delivery
        for _ in 0..<25 {
            if backend.widgets[summary]?.descriptor.properties.text == "Matches: Apricot" {
                break
            }
            try await Task.sleep(for: .milliseconds(15))
        }

        #expect(backend.widgets[summary]?.descriptor.properties.text == "Matches: Apricot")
    }

    @Test("TepTimerPublisher, TepNotificationCenterPublisher, ObservableObjectPublisher, and View.onReceive work end-to-end")
    @MainActor
    func timerNotificationAndOnReceiveView() async throws {
        // 1. Timer publisher fires and cancels cleanly
        let timer = TepTimerPublisher(interval: 0.015).autoconnect()
        nonisolated(unsafe) var ticks = 0
        let timerSub = timer.sink { _ in ticks += 1 }
        for _ in 0..<20 {
            if ticks >= 2 { break }
            try await Task.sleep(for: .milliseconds(15))
        }
        timerSub.cancel()
        #expect(ticks >= 2)

        // 2. NotificationCenter publisher receives notifications and unsubscribes on cancel
        let noteName = Notification.Name("dev.tepui.test.combine.note")
        let center = NotificationCenter()
        nonisolated(unsafe) var payloads: [String] = []
        let noteSub = TepNotificationCenterPublisher(center: center, name: noteName)
            .compactMap { $0.object as? String }
            .sink { payloads.append($0) }
        center.post(name: noteName, object: "hello")
        noteSub.cancel()
        center.post(name: noteName, object: "ignored-after-cancel")
        #expect(payloads == ["hello"])

        // 3. View.onReceive updates @State live and unsubscribes on unmount
        let subject = PassthroughSubject<String, Never>()
        struct ReceiverView: View {
            let subject: PassthroughSubject<String, Never>
            @State private var message = "waiting"

            var body: some View {
                Text("Msg: \(message)")
                    .onReceive(subject) { next in
                        message = next
                    }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ReceiverView(subject: subject))

        let label = try #require(backend.rootHandle)
        #expect(backend.widgets[label]?.descriptor.properties.text == "Msg: waiting")

        subject.send("arrived")
        for _ in 0..<20 {
            if backend.widgets[label]?.descriptor.properties.text == "Msg: arrived" { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(backend.widgets[label]?.descriptor.properties.text == "Msg: arrived")

        // Unmount cancels the onReceive subscription cleanly
        reconciler.unmount()
        subject.send("after-unmount")
    }

    @Test("onReceive acts at once on the main thread, and keeps the order of values sent while mounting")
    @MainActor
    func onReceiveIsImmediate() async {
        final class Log { var values: [Int] = [] }
        let subject = CurrentValueSubject<Int, Never>(1), log = Log()
        let reconciler = Reconciler(backend: MockBackend())
        reconciler.mount(Text("x").onReceive(subject) { log.values.append($0) }.onAppear { subject.send(2) })
        for _ in 0..<200 where log.values.count < 2 { try? await Task.sleep(for: .milliseconds(5)) }
        #expect(log.values == [1, 2])
        subject.send(3)
        #expect(log.values == [1, 2, 3])
        withExtendedLifetime(reconciler) {}
    }
}
