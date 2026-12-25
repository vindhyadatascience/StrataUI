import Foundation
import Testing
#if canImport(Darwin)
import CoreTransferable
import UniformTypeIdentifiers
#endif
@testable import TepCore

@Suite("Focus and commands", .serialized) @MainActor
struct FocusAndCommandsTests {
    @Observable @MainActor
    fileprivate final class Log { var lines: [String] = [] }

    /// The system's clipboard is shared with the tests that run at the same time.
    init() { _Clipboard.system = InMemoryClipboard() }

    private func press(_ key: Character, in backend: MockBackend, modifiers: EventModifiers = .control) -> KeyPressResult {
        for widget in backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "keyPress" }) {
            if backend.sendKeyPress(widget.handle, event: KeyPressEvent(key: KeyEquivalent(key), modifiers: modifiers)) == .handled { return .handled }
        }
        return .ignored
    }

    private func settle(until done: () -> Bool) async {
        for _ in 0..<200 where !done() { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("What is copied or cut is pasted, and other programs get its text")
    func copyAndPaste() async throws {
        struct Root: View {
            let log: Log
            @State var words = ["one", "two"]
            var body: some View {
                Text(verbatim: words.joined(separator: " "))
                    .copyable(words)
                    .cuttable(for: String.self) { defer { words = [] }; return words }
                    .pasteDestination(for: String.self) { log.lines += $0 } validator: { $0.filter { $0 != "two" } }
            }
        }
        let log = Log(), backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(log: log))
        #expect(press("c", in: backend, modifiers: []) == .ignored)
        #expect(press("c", in: backend) == .handled)
        await _Clipboard.finishCopying()
        #expect(_Clipboard.system.getString() == "one\ntwo")
        #expect(press("v", in: backend) == .handled)
        await settle { !log.lines.isEmpty }
        #expect(log.lines == ["one"])
        #expect(press("x", in: backend) == .handled)
        await _Clipboard.finishCopying()
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets { $0.descriptor.properties.text == "" }.count == 1)
        #expect(press("c", in: backend) == .ignored, "there is nothing to copy")
        // Another program copies something.
        _Clipboard.system.setString("three")
        #expect(press("v", in: backend) == .handled)
        await settle { log.lines.count > 1 }
        #expect(log.lines == ["one", "three"])
    }

    #if !canImport(Darwin)
    private struct Card: Codable, Equatable, Transferable {
        var name: String
        static var transferRepresentation: some TransferRepresentation {
            CodableRepresentation(contentType: .json)
            ProxyRepresentation(exporting: \.name)
        }
    }

    @Test("A type of the app's own comes back whole, and is text to others")
    func ownType() async throws {
        let item = await _Clipboard.item(of: Card(name: "Ada"))
        #expect(item.map(\.type) == [.json, .utf8PlainText])
        _Clipboard.write([item])
        let read = try #require(_Clipboard.read().first)
        #expect(await _Clipboard.value(Card.self, in: read) == Card(name: "Ada"))
        #expect(await _Clipboard.value(String.self, in: [(.utf8PlainText, Data("Ada".utf8))]) == "Ada")
    }
    #endif

    /// 8 by 4, red.
    nonisolated static let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAgAAAAECAIAAAA8r+mnAAAAEklEQVR4nGP4z8CAFWEXJUsCAFpeH+EeQoQoAAAAAElFTkSuQmCC")!

    @Test("An image is copied and pasted, with a text or alone")
    func images() async throws {
        let png = Self.png
        _Clipboard.write([[(.png, png), (.utf8PlainText, Data("a red one".utf8))]])
        #expect(_Clipboard.system.getImage() == png && _Clipboard.system.getString() == "a red one")
        _Clipboard.write([[(.png, png)]])
        #expect(_Clipboard.system.getString() == nil)
        #expect(_Clipboard.read().first?.map(\.type) == [.png])
        // From another program.
        _Clipboard.system.setImage(Data("GIF89a".utf8), text: "https://a.example")
        #expect(_Clipboard.read().first?.map(\.type) == [.gif, .utf8PlainText, .url])
        #expect(_Clipboard.mayHaveItems)
        // What isn't an image's file isn't offered as one.
        _Clipboard.write([[(.png, Data("no".utf8)), (.utf8PlainText, Data("words".utf8))]])
        #expect(_Clipboard.system.getImage() == nil && _Clipboard.system.getString() == "words")

        // PasteButton asks for the kinds that it takes.
        _Clipboard.system.setString("from elsewhere")
        let log = Log(), backend = MockBackend(autoFlush: true)
        Reconciler(backend: backend).mount(VStack {
            PasteButton(supportedContentTypes: [.image]) { log.lines.append("\($0.count) image") }
            PasteButton(payloadType: URL.self) { log.lines += $0.map(\.absoluteString) }
        })
        let buttons = backend.findWidgets(where: { $0.descriptor.kind == .button }).map(\.handle)
        for button in buttons { backend.tap(button) }
        try await Task.sleep(for: .milliseconds(100))
        #expect(log.lines.isEmpty, "neither is on the clipboard")
        _Clipboard.write([[(.png, png), (.url, Data("https://b.example".utf8))]])
        for button in buttons { backend.tap(button) }
        await settle { log.lines.count > 1 }
        #expect(log.lines.sorted() == ["1 image", "https://b.example"])
    }

    @Test("Item providers are copied and pasted")
    func providers() async throws {
        let log = Log(), backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Text(verbatim: "a")
            .onCopyCommand { [NSItemProvider(object: "given" as NSString)] }
            .onPasteCommand(of: [.image]) { _ in log.lines.append("image") }
            .onPasteCommand(of: [.plainText]) { log.lines.append("\($0.count) text") })
        #expect(press("c", in: backend) == .handled)
        await _Clipboard.finishCopying()
        for widget in backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "keyPress" }) {
            _ = backend.sendKeyPress(widget.handle, event: KeyPressEvent(key: "v", modifiers: .control))
        }
        await settle { !log.lines.isEmpty }
        #expect(log.lines == ["1 text"])
        withExtendedLifetime(reconciler) {}
    }

    @Test("The preferred view of a scope gets the focus, and gets it back")
    func defaultFocus() throws {
        struct Root: View {
            @Namespace var scope
            @Environment(\.resetFocus) var resetFocus
            @FocusState var second: Bool
            @State var text = ""
            var body: some View {
                VStack {
                    TextField("first", text: $text).prefersDefaultFocus(false, in: scope)
                    TextField("second", text: $text).focused($second).prefersDefaultFocus(in: scope)
                    Text(verbatim: "second \(second)")
                    Button("Reset") { resetFocus(in: scope) }
                    Button("Leave") { second = false }
                }.focusScope(scope)
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root())
        reconciler.flushIfNeeded()
        func field(_ name: String) throws -> MockBackend.WidgetRecord { try #require(backend.findWidgets { $0.descriptor.properties.placeholder == name }.first) }
        func isFocused(_ name: String) throws -> Bool? { try field(name).descriptor.properties.isFocused }
        func tap(_ title: String) throws {
            backend.tap(try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first?.handle))
            reconciler.flushIfNeeded()
        }
        #expect(try isFocused("second") == true && isFocused("first") == false)
        // The host tells that it has the focus now; the app's own state is told too.
        backend.setFocused(try field("second").handle, isFocused: true)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets { $0.descriptor.properties.text == "second true" }.count == 1)
        try tap("Leave")
        #expect(try isFocused("second") == false)
        backend.setFocused(try field("second").handle, isFocused: false)
        backend.setFocused(try field("first").handle, isFocused: true)
        reconciler.flushIfNeeded()
        #expect(try isFocused("first") == true)
        try tap("Reset")
        #expect(try isFocused("second") == true && isFocused("first") == false)
    }

    @Test("A search field's focus follows its state")
    func searchFocus() throws {
        struct Root: View {
            @FocusState var searching: Bool
            @State var text = ""
            var body: some View {
                VStack {
                    Button("Find") { searching = true }
                    Text(verbatim: "searching \(searching)")
                    Text(verbatim: "content").searchable(text: $text)
                }.searchFocused($searching)
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root())
        #expect(backend.findFirst(kind: .searchBar)?.descriptor.properties.isFocused == false)
        backend.tap(try #require(backend.findFirst(kind: .button)?.handle))
        reconciler.flushIfNeeded()
        let bar = try #require(backend.findFirst(kind: .searchBar))
        #expect(bar.descriptor.properties.isFocused == true)
        backend.setFocused(bar.handle, isFocused: false)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets { $0.descriptor.properties.text == "searching false" }.count == 1)
    }

    @Test("onSubmit reaches the fields inside a view, unless a scope keeps it")
    func submit() throws {
        let log = Log(), backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            TextField("open", text: .constant("")).onSubmit { log.lines.append("inner") }
            TextField("kept", text: .constant("")).submitScope()
            Text(verbatim: "content").searchable(text: .constant(""))
        }
        .onSubmit { log.lines.append("outer") }
        .onSubmit(of: .search) { log.lines.append("search") })
        for name in ["open", "kept"] { backend.tap(try #require(backend.findWidgets { $0.descriptor.properties.placeholder == name }.first?.handle)) }
        #expect(log.lines == ["inner", "outer"])
        backend.tap(try #require(backend.findFirst(kind: .searchBar)?.handle))
        #expect(log.lines == ["inner", "outer", "search"])
        withExtendedLifetime(reconciler) {}
    }

    fileprivate final class Player: TepCore.ObservableObject {
        @TepCore.Published var song: String
        init(song: String) { self.song = song }
    }

    @Test("A focused object is found, and its changes are seen")
    func focusedObject() throws {
        struct Title: View {
            @FocusedObject var player: Player?
            var body: some View { Text(verbatim: player?.song ?? "silence") }
        }
        struct Root: View {
            let player: Player
            @State var plays = true
            var body: some View {
                VStack {
                    Title()
                    Button("Stop") { plays = false }
                    if plays { Text(verbatim: "player").focusedSceneObject(player) }
                }
            }
        }
        let player = Player(song: "first"), backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(player: player))
        reconciler.flushIfNeeded()
        func shows(_ text: String) -> Bool { !backend.findWidgets { $0.descriptor.properties.text == text }.isEmpty }
        #expect(shows("first"))
        player.song = "next"
        reconciler.flushIfNeeded()
        #expect(shows("next"))
        backend.tap(try #require(backend.findFirst(kind: .button)?.handle))
        reconciler.flushIfNeeded()
        #expect(shows("silence"))
    }

    @Test("onKeyPress is told of the phases it asks for")
    func keyPhases() throws {
        @MainActor final class Log { var lines: [String] = [] }
        let log = Log(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Text(verbatim: "a").onKeyPress("x", phases: .up) { _ in log.lines.append("up"); return .handled }
            Text(verbatim: "b").onKeyPress(keys: ["x"]) { log.lines.append($0.phase == .repeat ? "repeat" : "down"); return .handled }
            Text(verbatim: "c").onKeyPress(characters: .decimalDigits, phases: .all) { log.lines.append($0.characters); return .handled }
        })
        let views = backend.findWidgets { $0.descriptor.properties.gestureKind == "keyPress" }
        #expect(views.count == 3)
        func send(_ key: KeyEquivalent, _ phase: KeyPress.Phases) -> Int {
            views.filter { backend.sendKeyPress($0.handle, event: KeyPressEvent(key: key, phase: phase)) == .handled }.count
        }
        #expect(send("x", .down) == 1 && send("x", .repeat) == 1 && send("x", .up) == 1 && send("7", .up) == 1)
        #expect(log.lines == ["down", "repeat", "up", "7"])
        withExtendedLifetime(reconciler) {}
    }

    @Test("Held modifier keys are told, and can show something else")
    func modifierKeys() {
        let log = Log(), backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { _HeldModifierKeys.shared.keys = [] }
        reconciler.mount(Text(verbatim: "Close")
            .modifierKeyAlternate(.option) { Text(verbatim: "Close All") }
            .onModifierKeysChanged(mask: [.shift, .option], initial: false) { log.lines.append("\($0.rawValue) \($1.rawValue)") })
        func shows(_ text: String) -> Bool { !backend.findWidgets { $0.descriptor.properties.text == text }.isEmpty }
        #expect(shows("Close"))
        _HeldModifierKeys.shared.keys = .option
        reconciler.flushIfNeeded()
        #expect(shows("Close All") && !shows("Close"))
        _HeldModifierKeys.shared.keys = [.option, .control]
        reconciler.flushIfNeeded()
        #expect(shows("Close"))
        #expect(log.lines == ["0 4"])
    }
}
