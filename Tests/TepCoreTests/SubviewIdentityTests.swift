@testable import TepCore
import Testing

/// Shows the name that it had at first, which it keeps for as long as it keeps its state.
private struct FirstName: View {
    @State private var name: String
    init(_ name: String) { _name = State(initialValue: name) }
    var body: some View { Text(name) }
}

private struct RowLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize { CGSize(width: 100, height: 20) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for subview in subviews { subview.place(at: bounds.origin, proposal: proposal) }
    }
}

private struct Divided: _VariadicView_MultiViewRoot {
    @ViewBuilder func body(children: _VariadicView.Children) -> some View {
        let last = children.last?.id
        ForEach(children) { child in
            child
            if child.id != last { Divider() }
        }
    }
}

private struct ShoutKey: _ViewTraitKey { static var defaultValue: Bool { false } }

private struct Shouting: _VariadicView_UnaryViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        Text(children.map { "\($0.id(as: String.self) ?? "-")\($0[ShoutKey.self] ? "!" : "")" }.joined(separator: " "))
    }
}

@Suite("Identities of subviews")
@MainActor
struct SubviewIdentityTests {
    enum Container: CaseIterable { case layout, group, forEach, variadic }

    private struct Page: View {
        let container: Container
        @State private var names = ["a", "b", "c"]
        @State private var hasFirst = true

        @ViewBuilder private var rows: some View {
            if hasFirst { FirstName("first") }
            ForEach(names, id: \.self) { FirstName($0) }
            FirstName("last")
        }

        var body: some View {
            VStack {
                Button("remove") { names.removeFirst(); hasFirst = false }
                switch container {
                case .layout: RowLayout { rows }
                case .group: Group(subviews: rows) { $0 }
                case .forEach: ForEach(subviews: rows) { $0 }
                case .variadic: _VariadicView.Tree(Divided()) { rows }
                }
            }
        }
    }

    private func texts(_ backend: MockBackend) -> Set<String> {
        Set(backend.widgets.values.filter { $0.descriptor.kind == .text }.compactMap { $0.descriptor.properties.text })
    }

    @Test("A view keeps its state when others before it go", arguments: Container.allCases)
    func removal(container: Container) throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page(container: container))
        #expect(texts(backend).isSuperset(of: ["first", "a", "b", "c", "last"]))
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        reconciler.flushIfNeeded()
        #expect(texts(backend).subtracting(["remove"]) == ["b", "c", "last"])
        if container == .variadic { #expect(backend.findWidgets { $0.descriptor.kind == .divider }.count == 2) }
    }

    @Test("Elements with the same ID all show")
    func duplicates() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(RowLayout { ForEach(["a", "a", "b"], id: \.self) { Text($0) } })
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.count == 3)
    }

    @Test("Children of a variadic view tell their IDs and traits")
    func traits() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(_VariadicView.Tree(Shouting()) {
            Text("x")._trait(ShoutKey.self, true)
            ForEach(["a", "b"], id: \.self) { Text($0)._trait(ShoutKey.self, $0 == "b") }
        })
        #expect(texts(backend) == ["-! a b!"])
    }
}
