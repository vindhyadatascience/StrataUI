import Foundation
import Testing
@testable import TepCore

private struct Row: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: 50 * subviews.count, height: 20) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, subview) in subviews.enumerated() { subview.place(at: CGPoint(x: 50 * index, y: 0), proposal: .unspecified) }
    }
}

/// Several views, how many of them being its own state.
private struct Several: View {
    @State private var count = 2
    var body: some View {
        ForEach(0..<count, id: \.self) { index in Button("B\(index)") { count += 1 } }
    }
}

private struct Around: View { var body: some View { Several() } }

private struct One: View { var body: some View { VStack { Text("a"); Text("b") } } }

private struct Counted<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        Group(subviews: content) { subviews in
            Text("\(subviews.count) views")
            ForEach(subviews) { $0 }
        }
    }
}

private struct Parts: View {
    var body: some View {
        Section("One") { Text("a") }
        Section("Two") { Text("b"); Text("c") }
    }
}

private final class Found { var texts: [String] = [] }
private struct Asking<Content: View>: View {
    let content: Content, found: Found
    var body: some View {
        Group(sections: content) { sections in
            let _ = found.texts = sections.map { "\($0.header.count) \($0.content.count) \($0.footer.count)" }
            ForEach(sections) { section in
                VStack {
                    section.header
                    ForEach(section.content) { $0 }
                    section.footer
                }
            }
        }
    }
}

private struct Switching: View {
    @State private var isShown = true
    var body: some View {
        Button("Switch") { isShown.toggle() }
        Row { if isShown { Several() } }
    }
}

@Suite("Views whose body is several views")
@MainActor
final class SeveralViewsTests {
    private var padded: [String] = [], sheets = 0

    private func mount(_ view: some View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func texts(_ backend: MockBackend) -> [String] { backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text) }
    private func buttons(_ backend: MockBackend) -> [MockBackend.WidgetRecord] {
        backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title?.hasPrefix("B") == true }
            .sorted { $0.descriptor.properties.title! < $1.descriptor.properties.title! }
    }

    @Test("A layout places each of them, also after their number changed")
    func layout() throws {
        let (backend, reconciler) = mount(Row { Around(); One() })
        #expect(buttons(backend).map(\.descriptor.properties.offsetX) == [0, 50])
        backend.tap(try #require(buttons(backend).first).handle)
        reconciler.flushIfNeeded()
        #expect(buttons(backend).map(\.descriptor.properties.offsetX) == [0, 50, 100])
        backend.tap(try #require(buttons(backend).last).handle)
        reconciler.flushIfNeeded()
        #expect(buttons(backend).count == 4)
    }

    /// What each section has, with the size that a text in it says.
    private func sections(_ view: some View) -> [String] {
        let found = Found()
        let (backend, reconciler) = mount(Asking(content: view, found: found))
        defer { reconciler.unmount() }
        padded = backend.findWidgets { $0.descriptor.kind == .text }.filter { $0.descriptor.properties.padding != nil }.compactMap(\.descriptor.properties.text)
        sheets = backend.findWidgets { $0.descriptor.kind == .sheet }.count
        return found.texts
    }

    @Test("A modifier around sections is around the header, each row and the footer, as on macOS")
    func modifiersAroundSections() {
        @ViewBuilder var parts: some View {
            Section { Text("a"); Text("b") } header: { Text("h") } footer: { Text("f") }
            Section { Text("c") } header: { Text("i") }
        }
        let all = ["h", "a", "b", "f", "i", "c"]
        #expect(sections(parts) == ["1 2 1", "1 1 0"] && padded == [])
        #expect(sections(parts.padding(5)) == ["1 2 1", "1 1 0"] && padded == all)
        #expect(sections(Section { Text("a") } header: { Text("h") }.padding(5)) == ["1 1 0"] && padded == ["h", "a"])
        // Views before a section are one of their own, whichever of them the modifier is around.
        #expect(sections(Group { Text("x"); parts }.padding(5)) == ["0 1 0", "1 2 1", "1 1 0"] && padded == ["x"] + all)
        #expect(sections(Group { Text("x"); Group { Text("y"); parts }.padding(5) }) == ["0 2 0", "1 2 1", "1 1 0"] && padded == ["y"] + all)
        #expect(sections(parts.phaseAnimator([0]) { view, _ in view.padding(5) }) == ["1 2 1", "1 1 0"] && padded == all)
        #expect(sections(parts.onAppear {}.environment(\.lineLimit, 2)) == ["1 2 1", "1 1 0"])
        #expect(sections(parts.sheet(isPresented: .constant(true)) { Text("s") }) == ["1 2 1", "1 1 0"] && sheets == 1)
        #expect(sections(Section("none") {}) == ["1 0 0"] && sections(Section {} header: { EmptyView() }) == ["0 0 0"])
        // Asked for its views, a section stays one.
        #expect(texts(mount(Counted { parts.padding(5) }).0).first == "2 views")
    }

    @Test("Animators go around each of several views, as on macOS")
    func animatorsAroundEach() {
        @ViewBuilder var two: some View { Text("a"); Text("b") }
        func count(_ view: some View) -> String? { texts(mount(Counted { view }).0).first }
        #expect(count(two.phaseAnimator([0, 1]) { view, phase in view.opacity(Double(phase)) }) == "2 views")
        #expect(count(two.phaseAnimator([0, 1], trigger: 1) { view, _ in VStack { view } }) == "2 views")
        #expect(count(two.phaseAnimator([0, 1]) { view, _ in view; Text("x") }) == "2 views")
        #expect(count(two.keyframeAnimator(initialValue: 0.0, repeating: false) { view, x in view.opacity(x) } keyframes: { _ in LinearKeyframe(1, duration: 1) }) == "2 views")
        #expect(count(PhaseAnimator([0, 1]) { _ in two }) == "1 views")
        #expect(texts(mount(HStack { two.phaseAnimator([0]) { view, _ in view } }).0) == ["a", "b"])
    }

    @Test("Group(subviews:) and Group(sections:) find them")
    func groups() throws {
        let (backend, reconciler) = mount(Counted { Several(); One(); Text("c") })
        #expect(texts(backend).contains("4 views"))
        backend.tap(try #require(buttons(backend).first).handle)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("5 views") && buttons(backend).count == 3)

        struct Sections: View {
            var body: some View { Group(sections: Parts()) { Text(verbatim: $0.map { "\($0.content.count)" }.joined(separator: " ")) } }
        }
        let (other, kept) = mount(Sections())
        #expect(texts(other) == ["1 2"])
        withExtendedLifetime(kept) {}
    }

    @Test("Their state goes when they go")
    func state() throws {
        let (backend, reconciler) = mount(Switching())
        backend.tap(try #require(buttons(backend).first).handle)
        reconciler.flushIfNeeded()
        #expect(buttons(backend).count == 3)
        let button = backend.findWidgets { $0.descriptor.properties.title == "Switch" }
        for count in [0, 2] {
            backend.tap(try #require(button.first).handle)
            reconciler.flushIfNeeded()
            #expect(buttons(backend).count == count)
        }
    }

    // MARK: A modifier around them

    private struct Padded: ViewModifier { func body(content: Content) -> some View { content.padding(3) } }
    private struct Stacked: ViewModifier { func body(content: Content) -> some View { VStack { content } } }
    private struct Remembering: ViewModifier {
        @State private var count = 0
        func body(content: Content) -> some View { content.opacity(count == 0 ? 0.25 : 0.75).onAppear { count += 1 } }
    }
    private struct ByLevel: View {
        @Environment(\.self) private var environment
        var body: some View { ForEach(0..<environment.level, id: \.self) { Text("L\($0)") } }
    }

    private func count(_ view: some View) -> Int {
        let (backend, reconciler) = mount(Counted { view })
        return withExtendedLifetime(reconciler) { texts(backend).compactMap { $0.hasSuffix(" views") ? Int($0.dropLast(6)) : nil }.first ?? -1 }
    }

    @Test("A modifier around several views is around each of them, as measured on macOS")
    func modified() {
        #expect(count(Several().padding(1)) == 2 && count(Several().frame(width: 5)) == 2)
        #expect(count(Several().buttonStyle(.bordered)) == 2 && count(Several().environment(\.lineLimit, 1)) == 2 && count(Several().disabled(true)) == 2)
        #expect(count(Several().background { Color.red }) == 2 && count(Several().overlay { Text("x") }) == 2)
        #expect(count(Several().onTapGesture {}) == 2 && count(Several().gesture(DragGesture())) == 2 && count(Several().id(1)) == 2)
        #expect(count(Several().onAppear {}) == 2 && count(Several().task {}) == 2 && count(Several().sheet(isPresented: .constant(false)) { Text("x") }) == 2)
        #expect(count(Several().modifier(Padded())) == 2 && count(AnyView(Several())) == 2 && count(AnyView(Several()).padding(1).font(.title)) == 2)
        #expect(count(ForEach(0..<3) { Text("\($0)") }.padding(1)) == 3)
        // One each: they make one view of what is in them, or it is one.
        #expect(count(Several().modifier(Stacked())) == 1 && count(Several().onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in }) == 1)
        #expect(count(One().padding(1)) == 1 && count(Text("a").modifier(Padded())) == 1 && count(AnyView(Text("a"))) == 1)
    }

    private struct Total: PreferenceKey {
        static let defaultValue = 0
        static func reduce(value: inout Int, nextValue: () -> Int) { value += nextValue() }
    }
    private struct Place: PreferenceKey {
        static let defaultValue: Anchor<CGRect>? = nil
        static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
    }
    private struct Telling: View {
        var body: some View {
            Text("a").preference(key: Total.self, value: 1)
            Text("b").preference(key: Total.self, value: 2)
        }
    }

    @Test("The rest of the modifiers leave several views several too, as measured on macOS")
    func modifiedByTheRest() {
        @FocusState var one: Bool
        @FocusState var many: Int?
        @Namespace var space
        let view = Several()
        let counts: [(String, Int)] = [
            ("focused", count(view.focused($one))), ("focused equals", count(view.focused($many, equals: 1))),
            ("focusable", count(view.focusable())), ("help", count(view.help("x"))),
            ("draggable", count(view.draggable("x"))), ("draggable with a preview", count(view.draggable("x") { Text("p") })),
            ("onDrag", count(view.onDrag { NSItemProvider() })),
            ("onPreferenceChange", count(view.onPreferenceChange(Total.self) { _ in })),
            ("transformPreference", count(view.transformPreference(Total.self) { $0 += 1 })),
            ("anchorPreference", count(view.anchorPreference(key: Place.self, value: .bounds) { $0 })),
            ("backgroundPreferenceValue", count(view.backgroundPreferenceValue(Total.self) { _ in Color.red })),
            ("overlayPreferenceValue", count(view.overlayPreferenceValue(Total.self) { _ in Color.red })),
            ("safeAreaInset", count(view.safeAreaInset(edge: .bottom) { Text("x") })), ("safeAreaPadding", count(view.safeAreaPadding(3))),
            ("safeAreaBar", count(view.safeAreaBar(edge: .bottom) { Text("x") })),
            ("refreshable", count(view.refreshable {})), ("swipeActions", count(view.swipeActions { Button("x") {} })),
            ("onSubmit", count(view.onSubmit {})),
            ("alignmentGuide", count(view.alignmentGuide(.leading) { _ in 0 })),
            ("matchedGeometryEffect", count(view.matchedGeometryEffect(id: 1, in: space))),
            ("mask", count(view.mask { Color.red })), ("contentShape", count(view.contentShape(Rectangle()))),
            ("visualEffect", count(view.visualEffect { content, _ in content.opacity(0.5) })),
            ("scrollTransition", count(view.scrollTransition { content, _ in content.opacity(0.5) })),
            ("navigationTitle", count(view.navigationTitle("x"))), ("layoutPriority", count(view.layoutPriority(1))), ("zIndex", count(view.zIndex(1))),
            ("accessibilityElement", count(view.accessibilityElement())), ("accessibilityAction", count(view.accessibilityAction {})),
            ("sensoryFeedback", count(view.sensoryFeedback(.success, trigger: 1))), ("badge", count(view.badge(1))),
            ("onExitCommand", count(view.onExitCommand {})), ("keyboardShortcut", count(view.keyboardShortcut("x"))),
            ("dropDestination", count(view.dropDestination(for: String.self) { _, _ in true })),
            ("popover", count(view.popover(isPresented: .constant(false)) { Text("p") })),
            ("effects", count(view.blur(radius: 1).rotationEffect(.degrees(3)).scaleEffect(1.1).shadow(radius: 1))),
            ("groups", count(view.contentTransition(.opacity).geometryGroup().compositingGroup().drawingGroup())),
        ]
        let wrong = counts.filter { $0.1 != 2 }.map(\.0)
        #expect(wrong == [], "\(wrong)")
        #expect(count(view.inspector(isPresented: .constant(false)) { Text("i") }) == 1)
        #expect(count(view.onScrollVisibilityChange { _ in }) == 1)
    }

    @Test("What reads a preference around several views gets the value of each")
    func preferenceOfEach() {
        final class Told { var values: [Int] = [] }
        let told = Told()
        let (backend, reconciler) = mount(Row {
            Telling().overlayPreferenceValue(Total.self) { Text("over \($0)") }.onPreferenceChange(Total.self) { value in
                MainActor.assumeIsolated { told.values.append(value) }
            }
        })
        withExtendedLifetime(reconciler) {
            #expect(Set(texts(backend)) == ["a", "b", "over 1", "over 2"])
            #expect(told.values.sorted() == [1, 2])
        }
    }

    @Test("Each of them has the modifier")
    func each() {
        let (backend, reconciler) = mount(Row { Several().padding(4).disabled(true) })
        withExtendedLifetime(reconciler) {
            #expect(buttons(backend).count == 2 && buttons(backend).allSatisfy { $0.descriptor.properties.isDisabled == true })
            #expect(backend.findWidgets { $0.descriptor.properties.padding?.leading == 4 }.count == 2)
        }
        let (other, kept) = mount(Row { ByLevel().environment(\.level, 3) })
        withExtendedLifetime(kept) { #expect(texts(other) == ["L0", "L1", "L2"]) }
    }

    @Test("What a modifier does, it does once, and not again when there are more views")
    func once() throws {
        final class Runs { var appeared = 0, changed = 0, gone = 0 }
        let runs = Runs()
        let (backend, reconciler) = mount(Row {
            Several().onAppear { runs.appeared += 1 }.onDisappear { runs.gone += 1 }.onChange(of: 1, initial: true) { runs.changed += 1 }
        })
        #expect(runs.appeared == 1 && runs.changed == 1 && buttons(backend).count == 2)
        backend.tap(try #require(buttons(backend).first).handle)
        reconciler.flushIfNeeded()
        #expect(buttons(backend).count == 3 && runs.appeared == 1 && runs.changed == 1 && runs.gone == 0)
        reconciler.unmount()
        #expect(runs.gone == 1)
    }

    @Test("An app's own modifier has one state for all of them")
    func ownModifier() {
        let (backend, reconciler) = mount(Row { Several().modifier(Remembering()) })
        reconciler.flushIfNeeded()
        #expect(buttons(backend).count == 2 && backend.findWidgets { $0.descriptor.properties.opacity == 0.75 }.count == 2)
    }
}

private struct Level: EnvironmentKey { static let defaultValue = 0 }
private extension EnvironmentValues { var level: Int { get { self[Level.self] } set { self[Level.self] = newValue } } }
