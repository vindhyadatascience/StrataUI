import Foundation
import Testing
@testable import TepCore

/// Counts how often the bodies of these tests run.
@MainActor private var bodies: [String: Int] = [:]
@MainActor private func ran(_ name: String) { bodies[name, default: 0] += 1 }

/// strata-qoxa: a binding of a stored value is the same one while it is for the same key, store and default.
@Suite("Bindings of stored values", .serialized) @MainActor
struct StoredValueBindingTests {
    private typealias Mounted = (backend: MockBackend, reconciler: Reconciler)

    private func mounted(_ view: some View) -> Mounted {
        bodies = [:]
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func texts(_ test: Mounted) -> [String] {
        test.backend.findWidgets { $0.descriptor.kind == .text }.compactMap { $0.descriptor.properties.text }
    }

    private func press(_ title: String, _ test: Mounted) throws {
        let button = try #require(test.backend.findWidgets { $0.descriptor.properties.title == title }.first)
        test.backend.tap(button.handle)
        test.reconciler.flushIfNeeded()
    }

    private struct Leaf: View {
        @Binding var value: String
        var body: some View {
            ran("leaf")
            return VStack { Text(verbatim: value); Button("write") { value += "!" } }
        }
    }

    /// Only passes the binding on.
    private struct Middle: View {
        @Binding var value: String
        var body: some View { ran("middle"); return VStack { Leaf(value: $value) } }
    }

    private struct Owner: View {
        let count: Int
        @AppStorage private var stored: String
        init(count: Int, key: String = "key", fallback: String = "default") {
            self.count = count
            _stored = AppStorage(wrappedValue: fallback, key)
        }
        var body: some View { ran("owner"); return Middle(value: $stored) }
    }

    private struct SceneOwner: View {
        let count: Int
        @SceneStorage("key") private var stored = "default"
        var body: some View { ran("owner"); return Middle(value: $stored) }
    }

    private struct Top<Content: View>: View {
        @State private var count = 0
        @ViewBuilder let content: (Int) -> Content
        var body: some View { VStack { Button("next") { count += 1 }; content(count) } }
    }

    @Test("Views that get one are left alone, and those that read it are told of each change", arguments: [false, true])
    func passedOn(inScene: Bool) throws {
        let store = InMemoryPreferencesStore(initial: ["key": "a"])
        let test = mounted(Top { count in
            if inScene { SceneOwner(count: count).environment(\.sceneStorageStore, store) } else { Owner(count: count).environment(\.preferencesStore, store) }
        })
        // Each time the owner is made, it has another property for the same value.
        try press("next", test)
        try press("next", test)
        #expect(bodies == ["owner": 3, "middle": 1, "leaf": 1] && texts(test) == ["a"], "\(bodies)")
        // The leaf still has the binding of the first one.
        try press("write", test)
        #expect(texts(test) == ["a!"] && store.string(forKey: "key") == "a!" && bodies["middle"] == 1 && bodies["leaf"] == 2, "\(bodies)")
        try press("next", test)
        try press("write", test)
        #expect(texts(test) == ["a!!"] && store.string(forKey: "key") == "a!!" && bodies["middle"] == 1, "\(bodies)")
    }

    @Test("A write straight to UserDefaults reaches who reads it through one")
    func directWrite() throws {
        let defaults = try #require(UserDefaults(suiteName: "stored.value.binding"))
        defaults.set("a", forKey: "key")
        defer { defaults.removeObject(forKey: "key") }
        let test = mounted(Top { Owner(count: $0) }.defaultAppStorage(defaults))
        try press("next", test)
        defaults.set("b", forKey: "key")
        test.reconciler.flushIfNeeded()
        #expect(texts(test) == ["b"] && bodies["middle"] == 1, "\(bodies)")
    }

    @Test("Another store around the view is read and written", arguments: [false, true])
    func otherStore(inScene: Bool) throws {
        let stores = ["a", "b"].map { InMemoryPreferencesStore(initial: ["key": $0]) }
        let test = mounted(Top { count in
            if inScene { SceneOwner(count: 0).environment(\.sceneStorageStore, stores[count % 2]) } else { Owner(count: 0).environment(\.preferencesStore, stores[count % 2]) }
        })
        try press("next", test)
        #expect(texts(test) == ["b"])
        try press("write", test)
        #expect(texts(test) == ["b!"] && stores.map { $0.string(forKey: "key") } == ["a", "b!"])
        try press("next", test)
        try press("write", test)
        #expect(texts(test) == ["a!"] && stores.map { $0.string(forKey: "key") } == ["a!", "b!"])
    }

    @Test("Another key and another default value are shown")
    func otherKeyAndDefault() throws {
        let store = InMemoryPreferencesStore(initial: ["key0": "a", "key1": "b"])
        let keys = mounted(Top { Owner(count: 0, key: "key\($0)") }.environment(\.preferencesStore, store))
        try press("next", keys)
        try press("write", keys)
        #expect(texts(keys) == ["b!"] && store.string(forKey: "key0") == "a" && store.string(forKey: "key1") == "b!")

        let defaults = mounted(Top { Owner(count: 0, fallback: "default \($0)") }.environment(\.preferencesStore, InMemoryPreferencesStore()))
        try press("next", defaults)
        #expect(texts(defaults) == ["default 1"])
    }

    private struct Name: Hashable, RawRepresentable {
        var first = "a", last = "b"
        init() {}
        init?(rawValue: String) {
            let parts = rawValue.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2 else { return nil }
            (first, last) = (parts[0], parts[1])
        }
        var rawValue: String { first + " " + last }
    }

    @Test("Its members are bindings of the same kind")
    func members() throws {
        struct NameOwner: View {
            let count: Int
            @AppStorage("key") private var name = Name()
            var body: some View { HStack { Middle(value: $name.first); Text(verbatim: name.last) } }
        }
        let store = InMemoryPreferencesStore()
        let test = mounted(Top { NameOwner(count: $0) }.environment(\.preferencesStore, store))
        try press("next", test)
        #expect(bodies == ["middle": 1, "leaf": 1], "\(bodies)")
        try press("write", test)
        #expect(texts(test) == ["a!", "b"] && store.string(forKey: "key") == "a! b" && bodies["middle"] == 1, "\(bodies)")
    }

    @Test("An unwrapped one of an optional follows its value")
    func optional() throws {
        struct OptionalOwner: View {
            let count: Int
            @AppStorage("key") private var name: String?
            var body: some View { VStack { if let name = Binding($name) { Middle(value: name) } else { Text("none") } } }
        }
        let store = InMemoryPreferencesStore(initial: ["key": "a"])
        let test = mounted(Top { OptionalOwner(count: $0) }.environment(\.preferencesStore, store))
        try press("next", test)
        try press("write", test)
        #expect(texts(test) == ["a!"] && store.string(forKey: "key") == "a!")
        store.removeValue(forKey: "key")
        try press("next", test)
        #expect(texts(test) == ["none"])
    }
}
