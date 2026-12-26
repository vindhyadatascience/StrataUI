import Foundation
import Testing
@testable import TepCore

// Compiles only if Image and Text aren't tied to the main actor, as in SwiftUI.
private struct Flavor: Sendable {
    var symbol: Image { Image.symbol(for: self) }
    var name: Text { Text.name(of: self) }
}

extension Image {
    fileprivate static func symbol(for flavor: Flavor) -> Image { Image(systemName: "star") }
}

extension Text {
    fileprivate static func name(of flavor: Flavor) -> Text { Text(verbatim: "Star") }
}

@MainActor
@Suite("Tab customization")
struct TabCustomizationTests {
    @Observable final class Model {
        var customization = TabViewCustomization()
        var hidesFirst = false
        var selection = "b"
    }

    struct Tabs: View {
        @Bindable var model: Model
        var style = "sidebarAdaptable"

        var body: some View {
            let tabs = TabView(selection: $model.selection) {
                Tab("A", systemImage: "a.circle", value: "a") { Counter(name: "a") }
                    .hidden(model.hidesFirst)
                Tab("B", systemImage: "b.circle", value: "b") { Counter(name: "b") }
                    .customizationID("b")
                    .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                TabSection("More") {
                    Tab("C", systemImage: "c.circle", value: "c") { Text("c") }
                        .customizationID("c")
                }
                .defaultVisibility(.hidden, for: .tabBar)
            }
            .tabViewCustomization($model.customization)
            if style == "tabBarOnly" { tabs.tabViewStyle(.tabBarOnly) } else { tabs.tabViewStyle(.sidebarAdaptable) }
        }
    }

    struct Counter: View {
        let name: String
        @State private var count = 0
        var body: some View { Button("\(name) \(count)") { count += 1 } }
    }

    private func settle(_ reconciler: Reconciler) async throws {
        for _ in 0..<3 { await Task.yield(); try await Task.sleep(for: .milliseconds(5)); reconciler.flushIfNeeded() }
    }

    private func titles(_ backend: MockBackend) -> [String]? {
        backend.widgets.values.first { $0.descriptor.kind == .tabView }?.descriptor.properties.options
    }

    @Test("Tabs are shown and hidden as the app and the customization say, and keep their state")
    func visibility() async throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        let model = Model()
        reconciler.mount(Tabs(model: model))
        #expect(titles(backend) == ["A", "B", "C"])
        let button = try #require(backend.widgets.first { $0.value.descriptor.properties.title == "b 0" }?.key)
        backend.tap(button)
        try await settle(reconciler)

        model.hidesFirst = true
        try await settle(reconciler)
        #expect(titles(backend) == ["B", "C"])
        #expect(backend.widgets.values.contains { $0.descriptor.properties.title == "b 1" })

        model.customization[tab: "c"].sidebarVisibility = .hidden
        try await settle(reconciler)
        #expect(titles(backend) == ["B"])
        model.customization.resetVisibility()
        try await settle(reconciler)
        #expect(titles(backend) == ["B", "C"])
    }

    @Test("Tabs that belong in the sidebar are left out of a tab bar")
    func tabBar() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Tabs(model: Model(), style: "tabBarOnly"))
        #expect(titles(backend) == ["A", "B"])
    }

    @Test("A customization is kept in @AppStorage")
    func stored() throws {
        let name = "tepui-tabs-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let first = AppStorage<TabViewCustomization>("tabs", store: defaults)
        #expect(first.wrappedValue == TabViewCustomization())
        first.wrappedValue[sidebarVisibility: "c"] = .hidden
        let second = AppStorage<TabViewCustomization>("tabs", store: defaults)
        #expect(second.wrappedValue[tab: "c"].sidebarVisibility == .hidden)
    }
}
