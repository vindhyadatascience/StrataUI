import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Accessibility settings", .serialized)
struct AccessibilitySettingsTests {
    struct Shown: View {
        @Environment(\.accessibilityVoiceOverEnabled) var reads
        @Environment(\.accessibilityReduceMotion) var isCalm
        @Environment(\.colorSchemeContrast) var contrast
        @Environment(\.legibilityWeight) var weight
        var body: some View {
            Text("\(reads) \(isCalm) \(contrast == .increased) \(weight == .bold)")
        }
    }

    @Test("Views and UIAccessibility hear of what the person has set up, at the start and later")
    func heard() {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Shown())
        defer {
            reconciler.setAccessibility([])
            reconciler.unmount()
        }
        func text() -> String? { backend.widgets.values.compactMap(\.descriptor.properties.text).first }
        #expect(text() == "false false false false")
        nonisolated(unsafe) var notes = 0
        let watcher = NotificationCenter.default.addObserver(
            forName: UIAccessibility.voiceOverStatusDidChangeNotification, object: nil, queue: nil
        ) { _ in notes += 1 }
        defer { NotificationCenter.default.removeObserver(watcher) }
        reconciler.setAccessibility([.screenReader, .reduceMotion])
        reconciler.setAccessibility([.screenReader, .reduceMotion])
        #expect(text() == "true true false false" && notes == 1)
        #expect(UIAccessibility.isVoiceOverRunning && UIAccessibility.isReduceMotionEnabled && !UIAccessibility.isBoldTextEnabled)
        reconciler.setAccessibility([.increaseContrast, .boldText])
        #expect(text() == "false false true true" && notes == 2)
        #expect(!UIAccessibility.isVoiceOverRunning && UIAccessibility.isBoldTextEnabled)
    }
}
