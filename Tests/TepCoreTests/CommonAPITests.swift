import Foundation
import Testing
@testable import TepCore

private struct Places: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) { value += nextValue() }
}

private struct Total: PreferenceKey {
    static let defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) { value += nextValue() }
}

private struct NoteTitle: FocusedValueKey { typealias Value = String }

private extension FocusedValues {
    var noteTitle: String? {
        get { self[NoteTitle.self] }
        set { self[NoteTitle.self] = newValue }
    }
}

@Suite("Common APIs", .serialized) @MainActor
struct CommonAPITests {
    @Test("An anchor from one view is read in the space of another")
    func anchors() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        var seen: [CGRect] = []
        reconciler.mount(
            Text("chosen").anchorPreference(key: Places.self, value: .bounds) { [$0] }
                .overlayPreferenceValue(Places.self) { places in
                    GeometryReader { proxy in
                        let _ = seen = places.map { proxy[$0] }
                        Text("ring")
                    }
                }
        )
        let hosts = backend.findWidgets(where: { $0.descriptor.properties.positionSources != nil })
        let anchor = try #require(hosts.first { $0.children.contains { backend.widgets[$0]?.descriptor.properties.text == "chosen" } })
        let reader = try #require(hosts.first { $0.handle != anchor.handle })
        backend.layOut(anchor.handle, size: CGSize(width: 50, height: 20))
        anchor.descriptor.properties.positionSources?.forEach { $0.update(CGPoint(x: 110, y: 70)) }
        reader.descriptor.properties.positionSources?.forEach { $0.update(CGPoint(x: 100, y: 50)) }
        reconciler.flushIfNeeded()
        #expect(seen == [CGRect(x: 10, y: 20, width: 50, height: 20)])
        let stack = try #require(backend.findWidgets(where: { $0.descriptor.kind == .zStack }).first)
        #expect(stack.descriptor.properties.stackSizedBy == "first", "an overlay doesn't make the view larger")
        let frame = CGRect(x: 10, y: 10, width: 40, height: 20)
        #expect(Anchor<CGPoint>.Source.bottomTrailing.place(frame) == CGPoint(x: 50, y: 30))
        #expect(Anchor<CGPoint>.Source.point(CGPoint(x: 1, y: 2)).place(frame) == CGPoint(x: 11, y: 12))
    }

    @Test("transformPreference changes what is inside, and nothing beside it")
    func transformedPreference() {
        var total = 0
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
        reconciler.mount(
            HStack {
                VStack { Text("a").preference(key: Total.self, value: 2); Text("b").preference(key: Total.self, value: 3) }
                    .transformPreference(Total.self) { $0 *= 10 }
                Text("c").preference(key: Total.self, value: 1)
            }
            .onPreferenceChange(Total.self) { total = $0 }
        )
        #expect(total == 51)
        reconciler.unmount()
    }

    private struct ReadsText: View {
        @Environment(\.lineLimit) var lines
        @Environment(\.multilineTextAlignment) var alignment
        @Environment(\.minimumScaleFactor) var scale
        @Environment(\.lineSpacing) var spacing
        @Environment(\.truncationMode) var truncation
        @Environment(\.textCase) var textCase
        let report: (String) -> Void
        var body: some View {
            let _ = report("\(lines.map(String.init) ?? "-") \(alignment) \(scale) \(spacing) \(truncation) \(textCase.map(\.rawValue) ?? "-")")
            Text("t")
        }
    }

    @Test("The text settings of a container are environment values, and setting those sets them")
    func textSettings() {
        var seen: [String] = []
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            ReadsText { seen.append($0) }
            VStack { ReadsText { seen.append($0) } }
                .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.5).lineSpacing(3).truncationMode(.head).textCase(.uppercase)
            Text("limited").transformEnvironment(\.lineLimit) { $0 = $0.map { $0 + 1 } }.environment(\.lineLimit, 4)
        })
        #expect(seen == ["- leading 1.0 0.0 tail -", "2 center 0.5 3.0 head uppercase"])
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "limited" }).first?.descriptor.properties.lineLimit == 5)
        reconciler.unmount()
    }

    @Test("The view that last had the focus gives @FocusedValue its value, and views that read it follow")
    func focusedValue() throws {
        struct Reader: View {
            @FocusedValue(\.noteTitle) var title
            var body: some View { Text("title \(title ?? "none")") }
        }
        struct Editors: View {
            @State private var first = "one"
            @State private var shows = true
            var body: some View {
                Reader()
                TextField("a", text: $first).focusedValue(\.noteTitle, first)
                if shows { TextField("b", text: .constant("")).focusedValue(\.noteTitle, "two") }
                Button("Hide") { shows = false }
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { Editors() })
        func title() -> String? {
            backend.findWidgets(where: { $0.descriptor.properties.text?.hasPrefix("title") == true }).first?.descriptor.properties.text
        }
        let fields = backend.findWidgets(where: { $0.descriptor.kind == .textField }).sorted { $0.handle.rawValue < $1.handle.rawValue }
        #expect(title() == "title two", "nothing had the focus: the last one built")
        backend.setFocused(fields[0].handle, isFocused: true)
        #expect(title() == "title one")
        backend.enterText(fields[0].handle, text: "changed")
        #expect(title() == "title changed")
        backend.setFocused(fields[0].handle, isFocused: false)
        backend.setFocused(fields[1].handle, isFocused: true)
        #expect(title() == "title two")
        backend.tap(try #require(backend.findWidgets(where: { $0.descriptor.kind == .button }).first).handle)
        #expect(title() == "title changed", "the other one is gone")
        reconciler.unmount()
        #expect(FocusedValuesStore.shared.values.noteTitle == nil)
    }

    private struct Same: View, Equatable {
        var body: some View { Text("same") }
    }

    @Test("Equatable views and tasks with a priority")
    func small() async throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        var ran: [String] = []
        reconciler.mount(Same().equatable().task(priority: .high) { ran.append("a") }.task(id: 1, priority: .low) { ran.append("b") })
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "same" }).count == 1)
        for _ in 0..<200 where ran.count < 2 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(ran.sorted() == ["a", "b"])
        reconciler.unmount()
    }

    #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
    private struct Photo: Transferable {
        let bytes: Data
        static var transferRepresentation: some TransferRepresentation {
            DataRepresentation(importedContentType: .image) { Photo(bytes: $0) }
        }
    }

    private struct Movie: Transferable {
        let name: String
        let size: Int
        static var transferRepresentation: some TransferRepresentation {
            FileRepresentation(contentType: .movie) { _ in SentTransferredFile(URL(fileURLWithPath: "/")) } importing: {
                Movie(name: $0.file.pathExtension, size: try Data(contentsOf: $0.file).count)
            }
        }
    }

    private struct Note: Codable, Transferable {
        let text: String
        static var transferRepresentation: some TransferRepresentation {
            CodableRepresentation(contentType: .json)
            ProxyRepresentation(importing: { (text: String) in Note(text: text) })
        }
    }

    @Test("What people pick loads as the app's own types")
    func transferables() async throws {
        let photo = TepPhotosPickerItem(supportedContentTypes: [.png], data: Data([1, 2, 3]))
        #expect(try await photo.loadTransferable(type: Photo.self)?.bytes == Data([1, 2, 3]))
        #expect(try await photo.loadTransferable(type: Movie.self) == nil, "a picture isn't a movie")
        let movie = try await TepPhotosPickerItem(supportedContentTypes: [.mpeg4Movie], data: Data([1, 2])).loadTransferable(type: Movie.self)
        #expect(movie?.size == 2 && movie?.name == "mp4")
        let json = TepPhotosPickerItem(supportedContentTypes: [.json], data: Data(#"{"text":"hi"}"#.utf8))
        #expect(try await json.loadTransferable(type: Note.self)?.text == "hi")
        let text = TepPhotosPickerItem(supportedContentTypes: [.utf8PlainText], data: Data("plain".utf8))
        #expect(try await text.loadTransferable(type: Note.self)?.text == "plain")
    }
    #endif
}
