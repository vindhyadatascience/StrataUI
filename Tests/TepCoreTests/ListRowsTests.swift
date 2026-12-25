import Foundation
import Testing
@testable import TepCore

/// Counts how often the bodies of these tests run.
@MainActor private var bodies: [String: Int] = [:]
@MainActor private func ran(_ name: String) { bodies[name, default: 0] += 1 }

private struct Row: View {
    let name: String
    var body: some View { ran(name); return Text(verbatim: name) }
}

/// A row in a view of the app, whose link asks the list itself.
private struct LinkRow: View {
    let value: Int
    var body: some View {
        ran("link \(value)")
        return NavigationLink(value: value) { Text(verbatim: "to \(value)") }
    }
}

@Suite("Rows of a selecting List that didn't change", .serialized) @MainActor
struct ListRowsTests {
    private func mounted(_ view: some View) -> (backend: MockBackend, reconciler: Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        bodies = [:]
        return (backend, reconciler)
    }

    private func press(_ title: String, _ backend: MockBackend) throws {
        backend.tap(try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first).handle)
    }

    private func row(_ text: String, _ backend: MockBackend) -> WidgetProperties? {
        backend.findWidgets { $0.descriptor.properties.text == text }.first?.descriptor.properties
    }

    private func selectedRows(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.properties.listRowIsSelected == true }.compactMap { $0.descriptor.properties.text }.sorted()
    }

    /// The links that show they are selected, by their text.
    private func selectedLinks(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .navigationLink && $0.descriptor.properties.isSelected == true }
            .flatMap { $0.children.compactMap { backend.widgets[$0]?.descriptor.properties.text } }.sorted()
    }

    private func choose(_ text: String, _ backend: MockBackend) throws {
        let index = try #require(row(text, backend)?.listRowIndex)
        backend.selectOption(try #require(backend.findWidgets { $0.descriptor.kind == .list }.first).handle, index: index)
    }

    @Test("Only the rows whose selection changed are evaluated, also beside a search and in a sidebar")
    func onlyWhatChanged() throws {
        struct Window: View {
            @State var selected: Int? = 1
            @State var count = 0
            @State var query = ""
            var body: some View {
                NavigationSplitView {
                    List(selection: $selected) { ForEach(1..<5, id: \.self) { Row(name: "row \($0)") } }
                        .searchable(text: $query)
                } detail: {
                    VStack {
                        Button("other") { count += 1 }
                        Button("none") { selected = nil }
                        Text(verbatim: "\(count) of \(selected ?? 0)")
                    }
                }
            }
        }
        let (backend, reconciler) = mounted(Window())
        defer { withExtendedLifetime(reconciler) {} }
        try press("other", backend)
        #expect(row("1 of 1", backend) != nil && bodies.isEmpty)
        try choose("row 3", backend)
        #expect(row("1 of 3", backend) != nil && selectedRows(backend) == ["row 3"])
        #expect(bodies == ["row 1": 1, "row 3": 1])
        bodies = [:]
        try press("none", backend)
        #expect(selectedRows(backend).isEmpty && bodies == ["row 3": 1])
    }

    @Test("Links in rows of the app show the selection, from wherever it changes, and set the current one")
    func links() throws {
        struct Rows: View {
            @State var first: Int? = 1
            @State var second: Int? = 2
            @State var usesSecond = false
            var body: some View {
                Button("two") { first = 2 }
                Button("none") { first = nil }
                Button("far") { first = 9 }
                Button("swap") { usesSecond = true }
                Text(verbatim: "\(first ?? 0) and \(second ?? 0)")
                // Not made for an id, so only the links themselves ask what is selected.
                List(selection: usesSecond ? $second : $first) {
                    LinkRow(value: 1)
                    LinkRow(value: 2)
                    LinkRow(value: 3)
                }
            }
        }
        let (backend, reconciler) = mounted(Rows())
        defer { withExtendedLifetime(reconciler) {} }
        #expect(selectedLinks(backend) == ["to 1"])
        try press("two", backend)
        #expect(selectedLinks(backend) == ["to 2"] && bodies["link 3"] == nil)
        try press("none", backend)
        #expect(selectedLinks(backend).isEmpty)
        try press("far", backend)
        #expect(selectedLinks(backend).isEmpty)
        try press("swap", backend)
        #expect(selectedLinks(backend) == ["to 2"])
        // The third row wasn't evaluated since, and still sets what the list selects now.
        #expect(bodies["link 3"] == nil)
        let link = backend.findWidgets { widget in
            widget.descriptor.kind == .navigationLink
                && widget.children.contains { backend.widgets[$0]?.descriptor.properties.text == "to 3" }
        }
        backend.tap(try #require(link.first).handle)
        #expect(row("9 and 3", backend) != nil && selectedLinks(backend) == ["to 3"])
    }

    @Test("After rows came, went and moved, the numbers still stand for the same values")
    func changedRows() throws {
        struct Rows: View {
            @State var rows = ["a", "b", "c"]
            @State var selected: String? = "b"
            var body: some View {
                Button("change") { rows = ["new", "c", "b"] }
                Button("select new") { selected = "new" }
                Text(verbatim: "is \(selected ?? "-")")
                List(selection: $selected) { ForEach(rows, id: \.self) { Row(name: $0) } }
            }
        }
        let (backend, reconciler) = mounted(Rows())
        defer { withExtendedLifetime(reconciler) {} }
        try press("change", backend)
        #expect(selectedRows(backend) == ["b"] && row("a", backend) == nil)
        #expect(bodies == ["new": 1])
        try choose("c", backend)
        #expect(row("is c", backend) != nil && selectedRows(backend) == ["c"])
        try choose("new", backend)
        #expect(row("is new", backend) != nil && selectedRows(backend) == ["new"])
        try choose("b", backend)
        try press("select new", backend)
        #expect(selectedRows(backend) == ["new"])
    }

    @Test("A Set of tags, and a list in a row of another one")
    func setsAndNestedLists() throws {
        struct Rows: View {
            @State var many: Set<Int> = [1]
            @State var outer: String? = "x"
            @State var inner: Int? = 7
            var body: some View {
                Button("more") { many = [2, 3] }
                Button("inner") { inner = 8 }
                Button("outer") { outer = "y" }
                List(selection: $many) {
                    Row(name: "one").tag(1)
                    Row(name: "two").tag(2)
                    Row(name: "three").tag(3)
                }
                List(selection: $outer) {
                    ForEach(["x", "y"], id: \.self) { Row(name: $0) }
                    List(selection: $inner) { ForEach([7, 8], id: \.self) { LinkRow(value: $0) } }
                }
            }
        }
        let (backend, reconciler) = mounted(Rows())
        defer { withExtendedLifetime(reconciler) {} }
        func shown(_ text: String) -> Bool {
            backend.findWidgets { widget in
                let properties = widget.descriptor.properties
                return (properties.listRowIsSelected == true && properties.text == text)
                    || (properties.isSelected == true && widget.children.contains { backend.widgets[$0]?.descriptor.properties.text == text })
            }.isEmpty == false
        }
        #expect(shown("one") && !shown("two") && shown("x") && shown("to 7"))
        try press("more", backend)
        #expect(!shown("one") && shown("two") && shown("three") && shown("x") && shown("to 7"))
        bodies = [:]
        try press("inner", backend)
        #expect(shown("to 8") && !shown("to 7") && shown("x") && bodies["x"] == nil && bodies["one"] == nil)
        try press("outer", backend)
        #expect(shown("y") && !shown("x") && shown("to 8"))
    }

    @Test("A row that shows the app's state is still brought up to date")
    func stateInRows() throws {
        struct Rows: View {
            @State var selected: Int? = 1
            var body: some View {
                Button("two") { selected = 2 }
                List(selection: $selected) { ForEach(1..<4, id: \.self) { Row(name: "\($0) of \(selected ?? 0)") } }
            }
        }
        let (backend, reconciler) = mounted(Rows())
        defer { withExtendedLifetime(reconciler) {} }
        try press("two", backend)
        #expect(row("3 of 2", backend) != nil && row("3 of 1", backend) == nil && selectedRows(backend) == ["2 of 2"])
    }

    @Test("A scroll view in a row doesn't report to what reads one around the list")
    func scrollViewsInRows() {
        struct Rows: View {
            var body: some View {
                List(selection: .constant(Int?.none)) { SinkReader() }
                    .onScrollGeometryChange(for: Double.self) { Double($0.contentOffset.y) } action: { _, _ in }
            }
        }
        struct SinkReader: View {
            @Environment(\.self) private var environment
            var body: some View { Text(verbatim: "\(environment.scrollGeometrySinks.count) sinks") }
        }
        let (backend, reconciler) = mounted(Rows())
        defer { withExtendedLifetime(reconciler) {} }
        #expect(row("0 sinks", backend) != nil)
    }
}
