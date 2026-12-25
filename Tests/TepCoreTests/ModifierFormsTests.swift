import Foundation
import Observation
import Testing
@testable import TepCore

/// The forms of view modifiers that existing apps call, by what they do.
@MainActor
@Suite("Forms of the modifiers")
struct ModifierFormsTests {
    struct Thing: Identifiable, Hashable { var id = 0; var name = "" }
    enum Failure: LocalizedError { case full; var errorDescription: String? { "The disk is full" } }

    private func mounted(_ view: some View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func texts(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
    }

    @Test("An alert for an item or an error shows it, and takes it away when it closes")
    func alerts() throws {
        final class Box { var item: Thing? = Thing(id: 1, name: "one"); var error: Failure? = .full }
        let box = Box()
        let (backend, reconciler) = mounted(VStack {
            Text(verbatim: "a").alert("Open", item: Binding(get: { box.item }, set: { box.item = $0 })) { item in
                Button(item.name) {}
            } message: { Text(verbatim: "about \($0.name)") }
            Text(verbatim: "b").alert(error: Binding(get: { box.error }, set: { box.error = $0 })) { Button("OK") {} }
        })
        let alerts = backend.findWidgets { $0.descriptor.properties.alertTitle != nil }
        #expect(alerts.map(\.descriptor.properties.alertTitle) == ["Open", "The disk is full"])
        #expect(alerts.map(\.descriptor.properties.isPresented) == [true, true])
        #expect(alerts.first?.descriptor.properties.alertMessage == "about one")
        for title in ["one", "OK"] {
            let buttons = backend.findWidgets { $0.descriptor.properties.title == title }
            backend.tap(try #require(buttons.first).handle)
        }
        reconciler.flushIfNeeded()
        #expect(box.item == nil)
        #expect(box.error == nil)
    }

    @Test("A color is the view's own background, a gradient or an outline of the app a view behind it")
    func backgrounds() {
        let gradient = LinearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom)
        let (backend, reconciler) = mounted(VStack {
            Text(verbatim: "color").background(.red, in: RoundedRectangle(cornerRadius: 4))
            Text(verbatim: "gradient").background(gradient)
            Text(verbatim: "path").background(.red, in: Path { $0.addLines([.zero, CGPoint(x: 5, y: 5), CGPoint(x: 0, y: 5)]) })
        })
        _ = reconciler
        func properties(_ text: String) -> WidgetProperties? {
            backend.findWidgets { $0.descriptor.properties.text == text }.first?.descriptor.properties
        }
        #expect(properties("color")?.backgroundColor != nil)
        #expect(properties("color")?.cornerRadius == 4)
        #expect(properties("gradient")?.backgroundColor == nil)
        #expect(properties("path")?.backgroundColor == nil)
        #expect(backend.findWidgets { $0.descriptor.properties.stackSizedBy == "last" }.count == 2)
    }

    @Test("Insets for some edges of a row keep the others, and an outer one wins")
    func rowInsets() {
        let (backend, reconciler) = mounted(List {
            Text(verbatim: "row").listRowInsets(.all, 1).listRowInsets(.horizontal, 30)
        })
        _ = reconciler
        let insets = backend.findWidgets { $0.descriptor.properties.listRowInsets != nil }.first?.descriptor.properties.listRowInsets
        #expect(insets == EdgeInsets(top: 1, leading: 30, bottom: 1, trailing: 30))
    }

    @Test("A long press tells of the press itself")
    func pressing() throws {
        var log: [String] = []
        let (backend, reconciler) = mounted(Text(verbatim: "a").onLongPressGesture(minimumDuration: 1) { log.append("long") } onPressingChanged: { log.append("\($0)") })
        _ = reconciler
        let group = try #require(backend.findWidgets { $0.descriptor.properties.gestureKind == "longPress" }.first)
        #expect(group.descriptor.properties.tracksPresses == true)
        backend.setToggle(group.handle, isOn: true)
        backend.longPress(group.handle)
        backend.setToggle(group.handle, isOn: false)
        #expect(log == ["true", "long", "false"])
    }

    @Test("The color matrices multiply, and turn brightness into opacity")
    func colors() {
        let half = _ColorEffect.matrix(of: [_ColorEffect(kind: .multiply, factors: [0.5, 1, 0, 1])])
        #expect(half == [0.5, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0])
        let clear = _ColorEffect.matrix(of: [_ColorEffect(kind: .luminanceToAlpha)])
        #expect(clear[15...17].reduce(0, +) > 0.999 && clear[18] == 0)
    }

    struct Search: View {
        @State var text = ""
        @State var isPresented = false
        @State var tokens: [Thing] = []
        @State var offered = [Thing(id: 1, name: "red"), Thing(id: 2, name: "blue")]

        struct Inside: View {
            @Environment(\.isSearching) var isSearching
            @Environment(\.dismissSearch) var dismiss
            var body: some View {
                Text(verbatim: "searching \(isSearching)")
                Button("Dismiss") { dismiss() }
            }
        }

        var body: some View {
            VStack {
                Text(verbatim: "\(isPresented) '\(text)' \(tokens.map(\.name))")
                Button("Search") { isPresented = true }
                Inside().searchable(text: $text, tokens: $tokens, suggestedTokens: $offered, isPresented: $isPresented, prompt: "Find") { Text(verbatim: "token \($0.name)") }
            }
        }
    }

    @Test("The app shows a search and hears when it ends")
    func searching() throws {
        let (backend, reconciler) = mounted(Search())
        func bar() throws -> MockBackend.WidgetRecord { try #require(backend.findFirst(kind: .searchBar)) }
        func press(_ title: String) throws {
            let found = backend.findWidgets { $0.descriptor.properties.title == title }
            backend.tap(try #require(found.first).handle)
            reconciler.flushIfNeeded()
        }
        #expect(try bar().descriptor.properties.isFocused != true)
        #expect(try bar().descriptor.properties.placeholder == "Find")
        try press("Search")
        #expect(try bar().descriptor.properties.isFocused == true)
        #expect(texts(backend).contains("searching true"))
        backend.setFocused(try bar().handle, isFocused: true)
        backend.enterText(try bar().handle, text: "x")
        reconciler.flushIfNeeded()
        // Losing the focus doesn't end a search that has a text.
        backend.setFocused(try bar().handle, isFocused: false)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("true 'x' []"))
        backend.setFocused(try bar().handle, isFocused: true)
        reconciler.flushIfNeeded()
        try press("Dismiss")
        #expect(texts(backend).contains("false '' []"))
        #expect(texts(backend).contains("searching false"))
        #expect(try bar().descriptor.properties.isFocused == false)
    }

    @Test("Suggested tokens are chosen, and each has a button that removes it")
    func tokens() async throws {
        let (backend, reconciler) = mounted(Search())
        let bar = try #require(backend.findFirst(kind: .searchBar)).handle
        backend.setFocused(bar, isFocused: true)
        reconciler.flushIfNeeded()
        func button(with text: String) -> WidgetHandle? {
            func holds(_ handle: WidgetHandle) -> Bool {
                guard let widget = backend.widgets[handle] else { return false }
                return widget.descriptor.properties.text == text || widget.children.contains(where: holds)
            }
            return backend.findWidgets { $0.descriptor.kind == .button }.map(\.handle).first(where: holds)
        }
        #expect(button(with: "token red") != nil)
        backend.tap(try #require(button(with: "token blue")))
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("true '' [\"blue\"]"))
        #expect(button(with: "token blue") == nil) // not offered again
        #expect(texts(backend).contains("token blue"))
        let remove = backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.accessibilityLabel == "Remove" }
        backend.tap(try #require(remove.first).handle)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("true '' []"))
    }

    @Test("A transaction for a value is for the updates that change it")
    func transactions() {
        struct Root: View {
            @State var a = 0
            @State var b = 0
            let transformed: @MainActor () -> Void
            var body: some View {
                Button("A") { a += 1 }
                Button("B") { b += 1 }
                Text(verbatim: "\(a) \(b)").transaction(value: a) { $0.animation = .default; MainActor.assumeIsolated { transformed() } }
            }
        }
        var count = 0
        let (backend, reconciler) = mounted(Root { count += 1 })
        let buttons = backend.findWidgets { $0.descriptor.kind == .button }
        #expect(count == 0)
        backend.tap(buttons[1].handle)
        reconciler.flushIfNeeded()
        #expect(count == 0)
        backend.tap(buttons[0].handle)
        reconciler.flushIfNeeded()
        #expect(count == 1)
    }

    @Observable final class Model { var name = "model" }

    @Test("An observable object is offered to commands by its type")
    func focusedObject() {
        struct Reader: View {
            @FocusedValue(Model.self) var model
            var body: some View { Text(verbatim: model?.name ?? "none") }
        }
        let model = Model()
        let (backend, reconciler) = mounted(VStack {
            Reader()
            TextField("Field", text: .constant("")).focusedValue(model)
        })
        backend.setFocused(backend.findFirst(kind: .textField)!.handle, isFocused: true)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("model"))
    }
}
