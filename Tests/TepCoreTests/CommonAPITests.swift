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

    private func mounted(_ view: some View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    @Test("Rows say whether they can be deleted, moved and selected")
    func rowEdits() throws {
        final class Model: TepCore.ObservableObject { @TepCore.Published var isLocked = true; var deleted: IndexSet? }
        struct Row: View {
            @ObservedObject var model: Model
            let number: Int
            var body: some View { Text(verbatim: "\(number)").deleteDisabled(number == 1 && model.isLocked).moveDisabled(number == 0) }
        }
        struct Screen: View {
            @ObservedObject var model: Model
            @State private var mode = EditMode.active
            var body: some View {
                List { ForEach(0..<3) { Row(model: model, number: $0) }.onDelete { model.deleted = $0 }.onMove { _, _ in } }
                    .environment(\.editMode, $mode)
            }
        }
        let model = Model()
        let (backend, reconciler) = mounted(Screen(model: model))
        func count(_ title: String) -> Int { backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title == title }.count }
        backend.drainFlushes()
        reconciler.flushIfNeeded()
        #expect(count("Delete") == 2 && count("↑") == 2 && count("↓") == 2)
        model.isLocked = false
        backend.drainFlushes()
        reconciler.flushIfNeeded()
        #expect(count("Delete") == 3)

        let (list, _) = mounted(List(0..<3, id: \.self, selection: .constant(Set<Int>())) { Text(verbatim: "\($0)").selectionDisabled($0 == 1) })
        #expect(list.findWidgets { $0.descriptor.kind == .text }.map { $0.descriptor.properties.listRowIndex != nil } == [true, false, true])
    }

    @Test("defaultFocus focuses when the view appears")
    func defaultFocus() {
        struct Screen: View {
            @FocusState var field: Int?
            var body: some View {
                VStack {
                    TextField("a", text: .constant("")).focused($field, equals: 1)
                    TextField("b", text: .constant("")).focused($field, equals: 2)
                }
                .defaultFocus($field, 2)
            }
        }
        let (backend, reconciler) = mounted(Screen())
        backend.drainFlushes()
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets { $0.descriptor.kind == .textField }.map { $0.descriptor.properties.isFocused == true } == [false, true])
    }

    @Test("Bars, sheets, lists and buttons are told their looks")
    func surfaces() throws {
        let (backend, _) = mounted(VStack {
            List { Text("row") }.scrollContentBackground(.hidden).navigationSubtitle("sub").toolbarBackground(Color.red, for: .navigationBar)
            VStack { Button("a") {}; Button("b") {}.buttonBorderShape(.roundedRectangle(radius: 3)) }.buttonBorderShape(.capsule)
            Text("c").presentationBackground(Color.blue).presentationCornerRadius(5).rotation3DEffect(.degrees(40), axis: (x: 0, y: 2, z: 0))
        })
        let list = try #require(backend.findFirst(kind: .list)).descriptor.properties
        #expect(list.hidesScrollBackground == true && list.navigationSubtitle == "sub" && list.barBackground == Color.red.value)
        #expect(backend.findWidgets { $0.descriptor.kind == .button }.map(\.descriptor.properties.buttonBorderShape) == ["capsule", "roundedRectangle(3.0)"])
        let text = try #require(backend.findWidgets { $0.descriptor.properties.text == "c" }.first).descriptor.properties
        #expect(text.sheetBackground == Color.blue.value && text.sheetCornerRadius == 5 && text.rotationY == 40 && text.rotationX == 0)
    }

    @Test("A representation is there for screen readers, instead of the view")
    func representation() throws {
        let (backend, _) = mounted(VStack { Text("stars").accessibilityRepresentation { Slider(value: .constant(0.5)) } })
        #expect(backend.findWidgets { $0.descriptor.properties.text == "stars" }.first?.descriptor.properties.accessibilityHidden == true)
        #expect(backend.findFirst(kind: .slider)?.descriptor.properties.accessibilityHidden != true)
    }

    @Test("Color effects add up, from the inside out")
    func colorEffects() throws {
        let (backend, _) = mounted(VStack {
            Text("a").brightness(0.25).colorInvert()
            Text("b").grayscale(1).background(Color.red)
        }.contrast(0.5))
        let text = try #require(backend.findFirst(kind: .text)).descriptor.properties
        let effects = try #require(text.colorEffects)
        #expect(effects.map(\.kind) == [.brightness, .invert])
        // 1 - (x + 0.25)
        let matrix = _ColorEffect.matrix(of: effects)
        #expect(matrix[0] == -1 && abs(matrix[4] - 0.75) < 1e-9 && matrix[18] == 1)
        let gray = _ColorEffect(kind: .saturation, amount: 0).matrix
        #expect(abs(gray[0] + gray[1] + gray[2] - 1) < 1e-9 && gray[0] == gray[5])
        let turned = _ColorEffect(kind: .hueRotation, amount: 360).matrix
        #expect(zip(turned, _ColorEffect.matrix(of: [])).allSatisfy { abs($0 - $1) < 1e-9 })
        let b = try #require(backend.findWidgets { $0.descriptor.properties.text == "b" }.first).descriptor.properties
        #expect(b.colorEffects != nil && b.backgroundColor == nil, "the background keeps its color")
        #expect(backend.findFirst(kind: .vStack)?.descriptor.properties.colorEffects?.map(\.kind) == [.contrast])
    }

    @Test("Redaction hides texts and pictures, and privacy only what is sensitive")
    func redaction() {
        struct Shown: View {
            @Environment(\.redactionReasons) var reasons
            var body: some View { Text(reasons.isEmpty ? "clear" : "hidden") }
        }
        func colors(_ view: some View) -> [String: Bool] {
            let (backend, reconciler) = mounted(view)
            defer { reconciler.unmount() }
            return Dictionary(uniqueKeysWithValues: backend.findWidgets { $0.descriptor.kind == .text }.map {
                ($0.descriptor.properties.text ?? "", $0.descriptor.properties.foregroundColor == .clear)
            })
        }
        #expect(colors(VStack { Shown(); Text("b").unredacted() }.redacted(reason: .placeholder)) == ["hidden": true, "b": false])
        #expect(colors(VStack { Text("a"); Text("b").privacySensitive() }.redacted(reason: .privacy)) == ["a": false, "b": true])
        #expect(colors(Shown()) == ["clear": false])
    }

    @Test("Symbols take a variant and a scale from around them")
    func symbols() {
        let (backend, _) = mounted(VStack {
            Image(systemName: "bell")
            Label("x", systemImage: "person.fill").symbolVariant(.circle)
            Image(systemName: "star").symbolVariant(.none).imageScale(.small)
        }.symbolVariant(.fill).imageScale(.large))
        let images = backend.findWidgets { $0.descriptor.properties.systemImage != nil }.map(\.descriptor.properties)
        #expect(images.map(\.systemImage) == ["bell.fill", "person.circle.fill", "star"])
        #expect(images.first?.imageScale == 1.28 && images.last?.imageScale == 0.79)
        #expect(SymbolVariants.slash.fill.applied(to: "bell") == "bell.slash.fill")
    }

    @Test("contentMargins are inside the scroll view, and grid cells keep their settings")
    func marginsAndCells() throws {
        let (backend, _) = mounted(VStack {
            ScrollView { Text("a") }
            Grid { GridRow { Text("wide").padding(4).gridCellColumns(2).gridColumnAlignment(.trailing) } }
        }.contentMargins(.horizontal, 20).contentMargins(.top, 5, for: .scrollContent).contentMargins(.all, 9, for: .scrollIndicators))
        let text = try #require(backend.findFirst(kind: .text)).descriptor.properties
        #expect(text.padding == EdgeInsets(top: 5, leading: 20, bottom: 0, trailing: 20))
        let cell = try #require(backend.findWidgets { $0.descriptor.properties.gridCellColumns == 2 }.first).descriptor.properties
        #expect(cell.gridColumnAlignment == .trailing)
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
