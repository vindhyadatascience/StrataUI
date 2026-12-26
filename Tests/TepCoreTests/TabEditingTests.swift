import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("People edit the tabs of a sidebar")
struct TabEditingTests {
    @Observable final class Model { var customization = TabViewCustomization() }

    struct Tabs: View {
        @Bindable var model: Model
        var body: some View {
            TabView {
                Tab("Home", systemImage: "house") { Text("home page") }
                TabSection("Lists") {
                    Tab("One", systemImage: "1.circle") { Text("page one") }.customizationID("one")
                    Tab("Fixed", systemImage: "lock") { Text("page fixed") }
                    Tab("Two", systemImage: "2.circle") { Text("page two") }.customizationID("two")
                    Tab("Three", systemImage: "3.circle") { Text("page three") }.customizationID("three")
                }
                .customizationID("lists")
                TabSection("Set") {
                    Tab("Four", systemImage: "4.circle") { Text("page four") }.customizationID("four")
                    Tab("Five", systemImage: "5.circle") { Text("page five") }.customizationID("five").customizationBehavior(.disabled, for: .sidebar)
                }
                .customizationID("set").customizationBehavior(.disabled)
            }
            .tabViewStyle(.sidebarAdaptable)
            .tabViewCustomization($model.customization)
        }
    }

    private func titles(_ backend: MockBackend) -> [String]? {
        backend.widgets.values.first { $0.descriptor.kind == .tabView }?.descriptor.properties.options
    }

    private func mounted(_ model: Model) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.setViewportSize(CGSize(width: 1000, height: 800))
        reconciler.mount(Tabs(model: model))
        return (backend, reconciler)
    }

    private struct Screen: View {
        @State private var customization = TabViewCustomization()
        var body: some View {
            TabView {
                TabSection("Shelves") { Tab("Apples", systemImage: "star") { Text("apples") }.customizationID("apples") }.customizationID("shelves")
            }
            .tabViewStyle(.sidebarAdaptable).defaultAdaptableTabBarPlacement(.sidebar).tabViewCustomization($customization)
        }
    }

    private struct Around: View {
        @Environment(\.horizontalSizeClass) private var width
        var body: some View { NavigationStack { AnyView(Screen()) } }
    }

    @Test("A window that grows gets the parts of a sidebar, and loses them when it shrinks", arguments: [false, true])
    func grows(_ sendsClass: Bool) {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.setViewportSize(CGSize(width: 390, height: 800))
        reconciler.mount(Around())
        func hasEdit() -> Bool { backend.widgets.values.contains { $0.descriptor.properties.title == "Edit" || $0.descriptor.properties.text == "Edit" } }
        #expect(!hasEdit())
        if sendsClass { reconciler.setSizeClasses(horizontal: .regular, vertical: .regular) }
        reconciler.setViewportSize(CGSize(width: 1067, height: 800))
        #expect(hasEdit())
        reconciler.setViewportSize(CGSize(width: 581, height: 436))
        #expect(!hasEdit())
        reconciler.setViewportSize(CGSize(width: 1067, height: 800))
        #expect(hasEdit())
    }

    @Test("The tabs of a section have the order that people gave them, and the same page stays")
    func order() throws {
        let model = Model(), (backend, reconciler) = mounted(model)
        defer { reconciler.unmount() }
        #expect(titles(backend) == ["Home", "One", "Fixed", "Two", "Three", "Four", "Five"])
        let tabs = try #require(backend.widgets.first { $0.value.descriptor.kind == .tabView }?.key)
        backend.selectOption(tabs, index: 1)
        reconciler.flushIfNeeded()
        model.customization[section: "lists"].tabOrder.map { _ in Issue.record("no order yet") }
        model.customization.setTabOrder(["three", "one", "two"], in: "lists")
        reconciler.flushIfNeeded()
        #expect(titles(backend) == ["Home", "Three", "Fixed", "One", "Two", "Four", "Five"])
        #expect(model.customization[section: "lists"].tabOrder == ["three", "one", "two"])
        #expect(backend.widgets[tabs]?.descriptor.properties.selectedIndex == 3)
        model.customization[section: "lists"].resetTabOrder()
        reconciler.flushIfNeeded()
        #expect(titles(backend)?[1] == "One" && model.customization == TabViewCustomization())
    }

    @Test("What was kept without an order can still be read, and an order is kept")
    func stored() throws {
        let old = try #require(TabViewCustomization(stored: #"{"sidebar":{"one":"hidden"}}"#))
        #expect(old[sidebarVisibility: "one"] == .hidden && old[section: "lists"].tabOrder == nil)
        var new = old
        new.setTabOrder(["two", "one"], in: "lists")
        #expect(TabViewCustomization(stored: new.stored) == new)
        new.resetSectionOrder()
        #expect(new == old)
    }

    @Test("The editor lists what can be changed, and hides and resets")
    func editor() throws {
        let model = Model(), (backend, reconciler) = mounted(model)
        defer { reconciler.unmount() }
        func button(_ title: String) throws -> WidgetHandle {
            try #require(backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title == title }.first, "\(title)").handle
        }
        func toggles() -> [MockBackend.WidgetRecord] { backend.findWidgets { $0.descriptor.kind == .toggle } }
        backend.tap(try button("Edit"))
        reconciler.flushIfNeeded()
        #expect(toggles().count == 4)
        backend.setToggle(try #require(toggles().first).handle, isOn: false)
        reconciler.flushIfNeeded()
        #expect(titles(backend)?.count == 6)
        #expect(toggles().count == 4, "what is hidden can be shown again")
        backend.tap(try button("Reset"))
        reconciler.flushIfNeeded()
        #expect(titles(backend)?.count == 7)
        backend.tap(try button("Done"))
        reconciler.flushIfNeeded()
        #expect(toggles().isEmpty)
    }

    @Test("Without a customization, or with nothing to change, there is no button for it")
    func noEditor() {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.setViewportSize(CGSize(width: 1000, height: 800))
        reconciler.mount(TabView {
            Tab("A", systemImage: "a.circle") { Text("a") }.customizationID("a")
            Tab("B", systemImage: "b.circle") { Text("b") }
        }.tabViewStyle(.sidebarAdaptable))
        defer { reconciler.unmount() }
        #expect(backend.findWidgets { $0.descriptor.properties.title == "Edit" }.isEmpty)
    }
}
