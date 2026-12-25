import Foundation
import Testing
@testable import TepCore

/// The initializers of controls that existing apps call, by what they do.
@MainActor
@Suite("Forms of the controls")
struct ControlFormsTests {
    struct Thing: Identifiable, Equatable {
        var id = 0
        var isOn = false
        var size = 1
    }

    @MainActor final class Log {
        var lines: [String] = []
        func add(_ line: String) -> @MainActor () -> Void { { self.lines.append(line) } }
    }

    private func mounted(_ view: some View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func texts(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
    }

    @Test("A picker or toggle for several things sets them all, and shows no choice while they differ")
    func sources() throws {
        struct Root: View {
            @State var things = [Thing(id: 1, isOn: true, size: 1), Thing(id: 2, isOn: false, size: 2)]
            var body: some View {
                Picker("Size", sources: $things, selection: \.size) {
                    Text(verbatim: "small").tag(1)
                    Text(verbatim: "large").tag(2)
                }
                Toggle("On", sources: $things, isOn: \.isOn)
                Text(verbatim: things.map { "\($0.size)\($0.isOn)" }.joined(separator: " "))
            }
        }
        let (backend, reconciler) = mounted(Root())
        func picker() throws -> MockBackend.WidgetRecord { try #require(backend.findFirst(kind: .picker)) }
        func toggle() throws -> MockBackend.WidgetRecord { try #require(backend.findFirst(kind: .toggle)) }
        #expect(try picker().descriptor.properties.selectedIndex == nil)
        #expect(try toggle().descriptor.properties.isOn == false)
        backend.selectOption(try picker().handle, index: 1)
        reconciler.flushIfNeeded()
        backend.setToggle(try toggle().handle, isOn: true)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("2true 2true"))
        #expect(try picker().descriptor.properties.selectedIndex == 1)
        #expect(try toggle().descriptor.properties.isOn == true)
    }

    @Test("A binding to a list is a list of bindings")
    func bindingCollection() {
        var things = [Thing(id: 1), Thing(id: 2)]
        let all = Binding(get: { things }, set: { things = $0 })
        #expect(all.count == 2)
        all[1].size.wrappedValue = 5
        for one in all { one.isOn.wrappedValue = true }
        #expect(things == [Thing(id: 1, isOn: true), Thing(id: 2, isOn: true, size: 5)])
    }

    @Test("A menu with a primary action does that on a click, and opens beside it")
    func menuAction() throws {
        let log = Log()
        let (backend, reconciler) = mounted(Menu("Save") { Button("Save As", action: log.add("as")) } primaryAction: { log.lines.append("save") })
        let menus = backend.findWidgets { $0.descriptor.kind == .menu }
        #expect(menus.count == 1)
        let saves = backend.findWidgets { widget in
            widget.descriptor.kind == .button && widget.children.contains { backend.widgets[$0]?.descriptor.properties.text == "Save" }
        }
        backend.tap(try #require(saves.first).handle)
        reconciler.flushIfNeeded()
        #expect(log.lines == ["save"])
    }

    @Test("A stepper without a value tells of its steps, and one that can't step is disabled")
    func steps() throws {
        let log = Log()
        let (backend, reconciler) = mounted(Stepper("Size", onIncrement: log.add("up"), onDecrement: nil) { log.lines.append("\($0)") })
        let buttons = backend.findWidgets { $0.descriptor.kind == .button }
        #expect(buttons.count == 2)
        #expect(buttons.map { $0.descriptor.properties.isDisabled == true } == [true, false])
        backend.tap(buttons[1].handle)
        reconciler.flushIfNeeded()
        #expect(log.lines == ["true", "up", "false"])
        #expect(texts(backend).contains("Size"))
    }

    @Test("A stepper steps any kind of number within its bounds")
    func strideable() throws {
        struct Root: View {
            @State var value: Float = 1
            @State var whole = 1
            var body: some View {
                Stepper("Any", value: $value, in: 0...2, step: 0.75)
                Stepper("Whole", value: $whole, in: 0...9, onEditingChanged: { _ in })
                Text(verbatim: "\(value) \(whole)")
            }
        }
        let (backend, reconciler) = mounted(Root())
        let buttons = backend.findWidgets { $0.descriptor.kind == .button }
        #expect(buttons.count == 2)
        backend.tap(buttons[1].handle)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("1.75 1"))
        backend.tap(buttons[1].handle)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("2.0 1"))
        // The native control for a number that it knows.
        backend.setDoubleValue(try #require(backend.findFirst(kind: .stepper)).handle, value: 4)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("2.0 4"))
    }

    @Test("Text fields tell of the focus and of Return as in SwiftUI's first versions")
    func commit() throws {
        let log = Log()
        let (backend, reconciler) = mounted(VStack {
            TextField("Name", text: .constant(""), onEditingChanged: { log.lines.append("\($0)") }, onCommit: log.add("name"))
            SecureField("Password", text: .constant(""), onCommit: log.add("password"))
        }.onSubmit(log.add("submit")))
        let name = try #require(backend.findFirst(kind: .textField)).handle
        backend.setFocused(name, isFocused: true)
        reconciler.flushIfNeeded()
        backend.tap(name)
        reconciler.flushIfNeeded()
        backend.setFocused(name, isFocused: false)
        reconciler.flushIfNeeded()
        backend.tap(try #require(backend.findFirst(kind: .secureField)).handle)
        reconciler.flushIfNeeded()
        #expect(log.lines == ["true", "name", "submit", "false", "password", "submit"])
    }

    @Test("A link with isActive or a selection opens when the app says so, and tells when it is left")
    func activeLinks() throws {
        struct Root: View {
            @State var isActive = false
            @State var choice: Int?
            var body: some View {
                NavigationStack {
                    VStack {
                        NavigationLink("First", destination: Text(verbatim: "first page"), isActive: $isActive)
                        NavigationLink(destination: Text(verbatim: "second page"), tag: 2, selection: $choice) { Text(verbatim: "Second") }
                        Button("Open") { choice = 2 }
                    }
                }
                Text(verbatim: "\(isActive) \(choice ?? 0)")
            }
        }
        let (backend, reconciler) = mounted(Root())
        func shows(_ text: String) -> Bool { texts(backend).contains(text) }
        let links = backend.findWidgets { $0.descriptor.kind == .navigationLink }
        #expect(links.count == 2)
        #expect(!shows("first page"))
        backend.tap(links[0].handle)
        reconciler.flushIfNeeded()
        #expect(shows("first page"))
        #expect(shows("true 0"))
        backend.tap(try #require(backend.findFirst(kind: .navigationStack)).handle) // back
        reconciler.flushIfNeeded()
        #expect(shows("false 0"))
        let open = backend.findWidgets { $0.descriptor.properties.title == "Open" }
        backend.tap(try #require(open.first).handle)
        reconciler.flushIfNeeded()
        #expect(shows("second page"))
        #expect(shows("false 2"))
    }

    @Test("A destination that a value shows is a page of the stack, also on a path of the app")
    func presentedPages() throws {
        struct Root: View {
            @State var path: [Int]
            @State var isShown = false
            @State var item: String?
            var body: some View {
                NavigationStack(path: $path) {
                    VStack {
                        Text(verbatim: "home \(isShown) \(item ?? "-") \(path)")
                        NavigationLink("Link", destination: Text(verbatim: "linked"))
                        Button("Show") { isShown = true }
                        Button("Reset") { path = [] }
                    }
                    .navigationDestination(isPresented: $isShown) {
                        VStack {
                            Text(verbatim: "shown")
                            Button("On") { path.append(7) }
                            Button("Hide") { isShown = false }
                        }
                    }
                    .navigationDestination(item: $item) { Text(verbatim: "item \($0)") }
                    .navigationDestination(for: Int.self) { number in
                        VStack {
                            Text(verbatim: "number \(number)")
                            Button("Item") { item = "a" }
                        }
                    }
                }
            }
        }
        let (backend, reconciler) = mounted(Root(path: []))
        func press(_ title: String) throws {
            let found = backend.findWidgets { $0.descriptor.properties.title == title }
            backend.tap(try #require(found.last).handle)
            reconciler.flushIfNeeded()
        }
        func stack() throws -> MockBackend.WidgetRecord { try #require(backend.findFirst(kind: .navigationStack)) }
        func back() throws {
            backend.tap(try stack().handle)
            reconciler.flushIfNeeded()
        }
        /// What the stack shows: its top page.
        func shown() throws -> [String] {
            func texts(_ handle: WidgetHandle) -> [String] {
                guard let widget = backend.widgets[handle] else { return [] }
                return (widget.descriptor.kind == .text ? [widget.descriptor.properties.text ?? ""] : []) + widget.children.flatMap(texts)
            }
            return try stack().children.flatMap(texts)
        }
        #expect(try stack().descriptor.properties.canGoBack == false)
        try press("Show")
        #expect(try shown() == ["shown"])
        #expect(try stack().descriptor.properties.navigationDepth == 1)
        try back()
        #expect(try shown() == ["home false - []"])
        #expect(try stack().descriptor.properties.canGoBack == false)
        // The app takes it away itself.
        try press("Show")
        try press("Hide")
        #expect(try shown() == ["home false - []"])
        // A value's page on it, and an item's on that.
        try press("Show")
        try press("On")
        #expect(try shown() == ["number 7"])
        try press("Item")
        #expect(try shown() == ["item a"])
        #expect(try stack().descriptor.properties.navigationDepth == 3)
        try back()
        try back()
        #expect(try shown() == ["shown"])
        try back()
        #expect(try shown() == ["home false - []"])
        // A link to a view works on a path too, though the path can't hold it.
        try press("Link")
        #expect(try shown() == ["linked"])
        try back()
        #expect(try stack().descriptor.properties.navigationDepth == 0)
    }

    @Test("Pages go with the values of the path that they were on")
    func pagesOnValues() throws {
        struct Root: View {
            @State var path = [1]
            @State var isShown = true
            var body: some View {
                Text(verbatim: "\(path) \(isShown)")
                Button("Reset") { path = [] }
                NavigationStack(path: $path) {
                    Text(verbatim: "home")
                        .navigationDestination(isPresented: $isShown) { Text(verbatim: "shown") }
                        .navigationDestination(for: Int.self) { Text(verbatim: "number \($0)") }
                }
            }
        }
        let (backend, reconciler) = mounted(Root())
        reconciler.flushIfNeeded()
        #expect(backend.findFirst(kind: .navigationStack)?.descriptor.properties.navigationDepth == 2)
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        reconciler.flushIfNeeded()
        #expect(backend.findFirst(kind: .navigationStack)?.descriptor.properties.navigationDepth == 0)
        #expect(texts(backend).contains("[] false"))
    }

    @Test("Several items are shared, after the message")
    func share() throws {
        final class Handler: ShareHandler {
            var shared: [String] = []
            func share(_ items: [String]) { shared = items }
        }
        let handler = Handler()
        let (backend, reconciler) = mounted(
            ShareLink("Send", items: ["a", "b"], message: Text(verbatim: "look")).environment(\.shareHandler, handler))
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        reconciler.flushIfNeeded()
        #expect(handler.shared == ["look", "a", "b"])
    }

    @Test("Values with a format, and labels of the asset catalog's images")
    func labels() {
        let (backend, _) = mounted(VStack {
            LabeledContent("Share", value: 0.5, format: .percent.locale(Locale(identifier: "en_US")))
            Button("Add", image: ImageResource(name: "plus", bundle: .main)) {}
            GroupBox(label: Text(verbatim: "box")) { Text(verbatim: "inside") }
            Section(footer: Text(verbatim: "foot")) { Text(verbatim: "row") }
        })
        #expect(Set(texts(backend)).isSuperset(of: ["Share", "50%", "Add", "box", "inside", "foot", "row"]), "\(texts(backend))")
    }
}
