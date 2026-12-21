import Foundation
import TepCore
import Testing

@Suite("UserDefaults-backed AppStorage")
@MainActor
struct UserDefaultsPreferencesStoreTests {
    private struct Counter: View {
        @AppStorage("tep.tests.count") private var count = 0
        var body: some View {
            Button("Count \(count)") { count += 1 }
        }
    }

    @Test("@AppStorage defaults to UserDefaults, which persists values across views and launches")
    func appStorageDefaultsToUserDefaults() throws {
        #expect(EnvironmentValues().preferencesStore === UserDefaultsPreferencesStore.standard)

        let suite = "tep.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsPreferencesStore(defaults)
        #expect(store.integer(forKey: "tep.tests.count") == nil)

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Counter().environment(\.preferencesStore, store))
        let button = try #require(backend.findWidgets(where: { $0.descriptor.properties.title == "Count 0" }).first)
        backend.tap(button.handle)
        reconciler.flushIfNeeded()

        #expect(defaults.integer(forKey: "tep.tests.count") == 1)
        // A later launch reads it back through a fresh store over the same defaults.
        let relaunch = MockBackend()
        let reconciler2 = Reconciler(backend: relaunch)
        reconciler2.mount(Counter().environment(\.preferencesStore, UserDefaultsPreferencesStore(defaults)))
        #expect(relaunch.findWidgets(where: { $0.descriptor.properties.title == "Count 1" }).count == 1)

        store.removeValue(forKey: "tep.tests.count")
        #expect(store.integer(forKey: "tep.tests.count") == nil)
    }
}
