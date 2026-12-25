import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

@Suite("Links, copying and numbers JSON lacks", .serialized) @MainActor
struct LinksAndWireTests {
    @Test("A link goes through the environment's openURL")
    func link() throws {
        var opened: [URL] = []
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(
            Link("Item", destination: URL(string: "app://item/1")!)
                .environment(\.openURL, OpenURLAction { url in
                    opened.append(url)
                    return .handled
                })
        )
        backend.tap(try #require(reconciler.rootNode?.collectWidgetHandles().first))
        #expect(opened == [URL(string: "app://item/1")!])
    }

    @Test("A link is a button in a button style with a bezel or of the app's own, and stays a link in the others")
    func buttonStyles() throws {
        struct Boxed: ButtonStyle {
            func makeBody(configuration: Configuration) -> some View { configuration.label.padding(4) }
        }
        struct Doubled: PrimitiveButtonStyle {
            func makeBody(configuration: Configuration) -> some View { Button("Twice") { configuration.trigger(); configuration.trigger() } }
        }
        final class Opened { var urls: [URL] = [] }
        /// The kind and style of the link's widget, the texts, and how often a tap opened the URL.
        func shown(_ view: some View) throws -> (kind: WidgetKind, style: String?, texts: [String], opened: Int) {
            let opened = Opened(), backend = MockBackend(autoFlush: true)
            let reconciler = Reconciler(backend: backend)
            defer { reconciler.unmount() }
            reconciler.mount(view.environment(\.openURL, OpenURLAction { opened.urls.append($0); return .handled }))
            let link = try #require(backend.findWidgets { $0.descriptor.kind == .link || $0.descriptor.kind == .button }.first)
            backend.tap(link.handle)
            #expect(Set(opened.urls.map(\.absoluteString)).isSubset(of: ["https://a.example"]))
            let texts = [link.descriptor.properties.title].compactMap { $0 } + backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
            return (link.descriptor.kind, link.descriptor.properties.buttonStyleName, texts, opened.urls.count)
        }
        let url = URL(string: "https://a.example")!
        let link = Link("Item", destination: url)

        for isAround in [false, true] {
            func styled(_ style: some PrimitiveButtonStyle) throws -> (kind: WidgetKind, style: String?, texts: [String], opened: Int) {
                try isAround ? shown(VStack { link }.buttonStyle(style)) : shown(link.buttonStyle(style))
            }
            #expect(try styled(.bordered) == (.button, "bordered", ["Item"], 1))
            #expect(try styled(.borderedProminent) == (.button, "borderedProminent", ["Item"], 1))
            #expect(try styled(.glass(.regular)) == (.button, "glass", ["Item"], 1))
            let doubled = try styled(Doubled())
            #expect(doubled.kind == .button && doubled.texts == ["Twice"] && doubled.opened == 2)
            for bare in [try styled(.automatic), try styled(.plain), try styled(.borderless), try styled(.link)] {
                #expect(bare.kind == .link && bare.texts == ["Item"] && bare.opened == 1)
            }
        }
        #expect(try shown(link.buttonStyle(Boxed())) == (.button, "plain", ["Item"], 1))
        let custom = Link(destination: url) { HStack { Text(verbatim: "Our"); Text(verbatim: "site") } }
        #expect(try shown(custom.buttonStyle(.bordered)) == (.button, "bordered", ["Our", "site"], 1))
        #expect(try shown(link.buttonStyle(.bordered).disabled(true)).opened == 0)
    }

    @Test("A link that gets a bezel and loses it again leaves nothing behind")
    func changingButtonStyle() throws {
        struct Page: View {
            @State private var isBordered = false
            var body: some View {
                let link = Link(destination: URL(string: "https://a.example")!) { Text(verbatim: "Our site") }
                Toggle("Bordered", isOn: $isBordered)
                HStack { link }.buttonStyle(isBordered ? ButtonStyleDescriptor.bordered : .automatic)
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack { Page() })
        let toggle = try #require(backend.findFirst(kind: .toggle)).handle, atFirst = backend.widgets.count
        for isBordered in [false, true, false] {
            backend.setToggle(toggle, isOn: isBordered)
            let (links, buttons, labels) = (backend.findWidgets { $0.descriptor.kind == .link }, backend.findWidgets { $0.descriptor.kind == .button }, backend.findWidgets { $0.descriptor.properties.text == "Our site" })
            #expect(links.count == (isBordered ? 0 : 1) && buttons.count == (isBordered ? 1 : 0) && labels.count == 1)
            #expect((links + buttons).first?.children == labels.map(\.handle) && backend.widgets.count == atFirst)
            let row = try #require(backend.findFirst(kind: .hStack))
            #expect(row.children == (links + buttons).map(\.handle))
        }
    }

    @Test("openURL reports what became of the URL")
    func results() {
        let previous = TepPlatformURLOpener.handler
        defer { TepPlatformURLOpener.handler = previous }
        var system: [String] = []
        TepPlatformURLOpener.handler = { url in
            system.append(url.absoluteString)
            return true
        }
        let url = URL(string: "https://a.example")!, other = URL(string: "https://b.example")!
        var results: [Bool] = []
        for action in [
            OpenURLAction { _ in .handled }, OpenURLAction { _ in .discarded },
            OpenURLAction { _ in .systemAction }, OpenURLAction { _ in .systemAction(other) }, OpenURLAction(),
        ] {
            action(url) { results.append($0) }
        }
        #expect(results == [true, false, true, true, true])
        #expect(system == ["https://a.example", "https://b.example", "https://a.example"])
    }

    @Test("Android: links and copies leave with the window they happen in")
    func android() throws {
        let registry = TepAndroidSessionRegistry.shared
        let previous = TepPlatformURLOpener.handler
        registry.installHostCommands()
        struct Page: View {
            @Environment(\.openURL) var openURL
            @Environment(\.clipboard) var clipboard
            var body: some View {
                Button("Go") {
                    openURL(URL(string: "https://a.example")!)
                    clipboard.setString("one")
                    UIPasteboard.general.string = "two"
                }
            }
        }
        let first = registry.createSession { Page() }, second = registry.createSession { Text("Other") }
        defer {
            TepPlatformURLOpener.handler = previous
            UIPasteboard.general.onWriteString = nil
            registry.connectsToSystem = false
            registry.destroySession(id: first)
            registry.destroySession(id: second)
        }
        _ = registry.drainBatchJSON(sessionID: first)
        _ = registry.drainBatchJSON(sessionID: second)
        let button = try #require(registry.session(id: first)?.backend.currentRoot)
        let json = try #require(registry.dispatchEventJSON(
            sessionID: first, eventJSON: #"{"type":"click","handle":\#(button.rawValue)}"#))
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        #expect(batch.mutations.map(\.op) == ["openURL", "copyText", "copyText"])
        #expect(batch.mutations.map(\.text) == ["https://a.example", "one", "two"])
        #expect(registry.session(id: second)?.backend.hasPendingMutations == false)

        // An app that opens links itself gets them instead of the system.
        tepui_android_set_open_url_callback({ _, _ in }, nil)
        defer { tepui_android_set_open_url_callback(nil, nil) }
        let own = try #require(registry.dispatchEventJSON(
            sessionID: first, eventJSON: #"{"type":"click","handle":\#(button.rawValue)}"#))
        #expect(try JSONDecoder().decode(WireMutationBatch.self, from: Data(own.utf8)).mutations.map(\.op) == ["copyText", "copyText"])
    }

    @Test("Android: ShareLink asks for the share sheet, and a key that was handled goes no further")
    func androidShareAndKeys() throws {
        let registry = TepAndroidSessionRegistry.shared
        let previous = TepPlatformURLOpener.handler
        registry.installHostCommands()
        let id = registry.createSession {
            VStack {
                ShareLink("Send", item: "words")
                Text("keys").onKeyPress(.downArrow) { .handled }
            }
        }
        defer {
            TepPlatformURLOpener.handler = previous
            UIPasteboard.general.onWriteString = nil
            registry.connectsToSystem = false
            registry.destroySession(id: id)
        }
        let batch = try #require(registry.drainBatchJSON(sessionID: id))
        let created = try JSONDecoder().decode(WireMutationBatch.self, from: Data(batch.utf8)).mutations
        func ops(_ event: String) throws -> [WireMutationOp] {
            guard let json = registry.dispatchEventJSON(sessionID: id, eventJSON: event) else { return [] }
            return try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8)).mutations
        }
        let share = try #require(created.first { $0.widget?.title == "Send" }?.handle)
        let shared = try ops(#"{"type":"click","handle":\#(share)}"#)
        #expect(shared.map(\.op) == ["shareText"] && shared.first?.text == "words")
        let keys = try #require(created.first { $0.widget?.gestureKind == "keyPress" }?.handle)
        #expect(try ops(#"{"type":"keyPress","handle":\#(keys),"textValue":"downArrow","intValue":0}"#).map(\.op) == ["keyHandled"])
        #expect(try ops(#"{"type":"keyPress","handle":\#(keys),"textValue":"upArrow","intValue":0}"#).isEmpty)
    }

    @Test("Android: text copied in other apps can be pasted")
    func androidPaste() throws {
        let registry = TepAndroidSessionRegistry.shared
        let previous = TepPlatformURLOpener.handler
        registry.clipboardReader = { onlyCheck in strdup(onlyCheck != 0 ? "" : "from elsewhere") }
        registry.installHostCommands()
        final class Pasted { var texts: [String] = [] }
        let pasted = Pasted()
        let id = registry.createSession { PasteButton(payloadType: String.self) { pasted.texts += $0 } }
        defer {
            TepPlatformURLOpener.handler = previous
            UIPasteboard.general.onWriteString = nil
            UIPasteboard.general.onReadString = nil
            UIPasteboard.general.onCheckString = nil
            UIPasteboard.general.onWriteImage = nil
            UIPasteboard.general.onWriteLocalString = nil
            UIPasteboard.general.onExpire = nil
            UIPasteboard.general.onReadImage = nil
            UIPasteboard.general.onCheckImage = nil
            registry.clipboardReader = nil
            registry.connectsToSystem = false
            registry.destroySession(id: id)
        }
        let button = try #require(registry.session(id: id)?.backend.currentRoot)
        _ = registry.dispatchEventJSON(sessionID: id, eventJSON: #"{"type":"click","handle":\#(button.rawValue)}"#)
        #expect(pasted.texts == ["from elsewhere"])
        #expect(UIPasteboard.general.hasStrings)
        UIPasteboard.general.string = "ours"
        #expect(UIPasteboard.general.string == "ours", "before Android has it")
        _ = registry.drainBatchJSON(sessionID: id)
        #expect(UIPasteboard.general.string == "from elsewhere")
        registry.clipboardReader = { _ in nil }
        #expect(UIPasteboard.general.string == nil)
        #expect(!UIPasteboard.general.hasStrings)

        // A secret is marked as one, and Android takes it away again.
        UIPasteboard.general.setItems([["public.plain-text": "pin"]], options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(60)])
        #expect(UIPasteboard.general.string == "pin")
        let secret = try JSONDecoder().decode(WireMutationBatch.self, from: Data(try #require(registry.drainBatchJSON(sessionID: id)).utf8)).mutations
        #expect(secret.map(\.op).filter { $0 == "copyLocalText" || $0 == "expireClipboard" } == ["copyLocalText", "expireClipboard"])
        #expect(secret.last { $0.op == "expireClipboard" }?.text.flatMap(Int.init).map { (50_000...60_000).contains($0) } == true)

        // An image goes to Android as a file, and comes from there as one.
        let png = FocusAndCommandsTests.png
        UIPasteboard.general.setImage(png, text: "red")
        #expect(UIPasteboard.general.image?.size == CGSize(width: 8, height: 4), "before Android has it")
        #expect(UIPasteboard.general.hasImages && UIPasteboard.general.string == "red")
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(try #require(registry.drainBatchJSON(sessionID: id)).utf8))
        let copy = try #require(batch.mutations.first { $0.op == "copyText" })
        #expect(copy.text == "red")
        let file = URL(fileURLWithPath: try #require(copy.payload))
        #expect(try file.pathExtension == "png" && Data(contentsOf: file) == png)
        #expect(!UIPasteboard.general.hasImages, "Android says so")
        registry.clipboardReader = { what in
            if what == 3 { return strdup("") }
            guard what == 2 else { return nil }
            let theirs = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-test-\(UUID().uuidString)")
            try? FocusAndCommandsTests.png.write(to: theirs)
            return strdup(theirs.path)
        }
        #expect(UIPasteboard.general.hasImages && UIPasteboard.general.imageData == png)
    }

    @Test("Android: files are asked for, and saving again goes back to where they came from")
    func androidFiles() throws {
        let backend = ComposeBackend()
        let dialogs = AndroidFileDialogs(backend: backend)
        backend.fileDialogs = dialogs
        func asked() throws -> WireFileRequest {
            let batch = try JSONDecoder().decode(WireMutationBatch.self, from: backend.drainEncodedBatchJSON())
            #expect(batch.mutations.map(\.op) == ["requestFiles"])
            return try #require(batch.mutations.first?.files)
        }
        func answer(_ json: String) throws { try backend.applyInboundEventJSON(Data(json.utf8)) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let copy = folder.appendingPathComponent("a.txt")

        // Android has no dialog for both files and folders: files come first.
        dialogs.present(FileDialogRequest(mode: .open, allowedContentTypes: [.folder, .json])) { _ in }
        let both = try asked()
        #expect(both.kind == .open && both.mimeTypes == ["application/json"])
        dialogs.present(FileDialogRequest(mode: .open, allowedContentTypes: [.folder])) { _ in }
        #expect(try asked().kind == .folder)

        var opened: [Result<[URL], any Error>] = []
        dialogs.present(FileDialogRequest(mode: .open, allowedContentTypes: [.plainText, .image], allowsMultipleSelection: true)) {
            opened.append($0)
        }
        let open = try asked()
        #expect(open.kind == .open && open.allowsMultiple && open.mimeTypes == ["text/plain", "image/*"])
        try answer(#"{"type":"filesChosen","handle":\#(open.id),"files":[{"path":"\#(copy.path)","uri":"content://a/1"}]}"#)
        try answer(#"{"type":"filesChosen","handle":\#(open.id)}"#)
        #expect(opened.count == 1)
        #expect(try opened[0].get().map(\.path) == [copy.path])

        var written: [Result<Void, any Error>] = []
        dialogs.write(Data("new".utf8), to: copy) { written.append($0) }
        let write = try asked()
        #expect(write.kind == .write && write.path == copy.path && write.uri == "content://a/1")
        #expect(try String(contentsOf: copy, encoding: .utf8) == "new")
        #expect(written.isEmpty, "not before it is there")
        try answer(#"{"type":"filesChosen","handle":\#(write.id),"textValue":"No space"}"#)
        #expect(throws: (any Error).self) { try written[0].get() }

        // Another app opens a file with this one. Nobody asked for it, and saving takes it back there.
        TepPlatformIncomingURLCenter.shared.reset()
        defer { TepPlatformIncomingURLCenter.shared.reset() }
        var received: [URL] = []
        TepPlatformIncomingURLCenter.shared.setHandler(forKey: 1) { received.append($0) }
        let mail = folder.appendingPathComponent("mail.txt")
        try answer(#"{"type":"filesChosen","handle":0,"files":[{"path":"\#(mail.path)","uri":"content://mail/1"}]}"#)
        #expect(received.map(\.path) == [mail.path])
        dialogs.write(Data("back".utf8), to: mail) { _ in }
        #expect(try asked().uri == "content://mail/1")

        var saved: [Result<URL, any Error>] = []
        dialogs.save(Data("x".utf8), FileDialogRequest(mode: .save, allowedContentTypes: [.json], defaultFilename: "D.json")) {
            saved.append($0)
        }
        let save = try asked()
        #expect(save.kind == .save && save.name == "D.json" && save.mimeTypes == ["application/json"])
        #expect(try String(contentsOfFile: #require(save.path), encoding: .utf8) == "x")
        try answer(#"{"type":"filesChosen","handle":\#(save.id)}"#)
        #expect(throws: FileDialogError.cancelled) { try saved[0].get() }
    }

    @Test("A number that is not finite loses that number, not the batch")
    func notFinite() throws {
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            Text("Bad").opacity(.nan).offset(x: .infinity)
            Text("Good").opacity(0.5)
        })
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: backend.drainEncodedBatchJSON())
        let texts = batch.mutations.filter { $0.op == "create" }.compactMap(\.widget).filter { $0.text != nil }
        #expect(texts.map(\.text) == ["Bad", "Good"])
        #expect(texts.last?.opacity == 0.5)
    }
}
