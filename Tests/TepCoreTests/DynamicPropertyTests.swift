import Foundation
import Testing
@testable import TepCore

private struct HeightKey: PreferenceKey {
    static let defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) { value = max(value, nextValue()) }
}

@propertyWrapper
private struct Counter: DynamicProperty {
    @State private var count = 0
    var wrappedValue: Int {
        get { count }
        nonmutating set { count = newValue }
    }
}

private struct Child: View {
    @State private var height = 1
    var body: some View {
        Button("Grow \(height)") { height += 1 }.preference(key: HeightKey.self, value: height)
    }
}

private struct Parent: View {
    @State private var seen = 0
    var body: some View {
        VStack {
            Text("seen \(seen)")
            VStack { Child() }
        }
        .onPreferenceChange(HeightKey.self) { seen = $0 }
    }
}

private struct CounterView: View {
    @Counter private var counter
    var body: some View { Button("Count \(counter)") { counter += 1 } }
}

@propertyWrapper
private struct Scheme: DynamicProperty {
    @Environment(\.colorScheme) private var scheme
    var wrappedValue: String { scheme == .dark ? "dark" : "light" }
}

private struct SchemeView: View {
    @Scheme private var scheme
    var body: some View { Text(scheme) }
}

@propertyWrapper
private struct Updated: DynamicProperty {
    final class Box { var updates = 0 }
    let box = Box()
    var wrappedValue: Int { box.updates }
    mutating func update() { box.updates += 1 }
}

private struct UpdatedView: View {
    @Updated private var updates
    var body: some View { Text("updates \(updates)") }
}

@Suite("Preferences and dynamic properties") @MainActor
struct DynamicPropertyTests {
    private func mount<V: View>(_ view: V) -> (Reconciler, MockBackend) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (reconciler, backend)
    }

    @Test("A preference changed by a descendant's own state reaches the ancestor")
    func descendantPreference() throws {
        let (reconciler, backend) = mount(Parent())
        reconciler.flushIfNeeded()
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "seen 1")
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        reconciler.flushIfNeeded()
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "seen 2")
    }

    @Test("State inside a custom property wrapper updates the view and survives")
    func wrapperState() throws {
        let (reconciler, backend) = mount(CounterView())
        for expected in ["Count 1", "Count 2"] {
            backend.tap(try #require(backend.findFirst(kind: .button)).handle)
            reconciler.flushIfNeeded()
            #expect(backend.findFirst(kind: .button)?.descriptor.properties.title == expected)
        }
    }

    @Test("Environment inside a custom property wrapper is the view's")
    func wrapperEnvironment() {
        let (_, backend) = mount(SchemeView().environment(\.colorScheme, .dark))
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "dark")
    }

    @Test("A wrapper's own update() runs before the body")
    func wrapperUpdate() {
        let (_, backend) = mount(UpdatedView())
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "updates 1")
    }

    @Test("An overlay made from a preference follows a descendant's own state")
    func overlayPreference() throws {
        let (reconciler, backend) = mount(
            VStack { Child() }.overlayPreferenceValue(HeightKey.self) { Text("over \($0)") }
        )
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        reconciler.flushIfNeeded()
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "over 2")
    }
}
