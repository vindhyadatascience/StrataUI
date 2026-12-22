import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("Section header properties")
@MainActor
struct SectionHeaderPropsTests {
    @Test("A section says whether it has a header view and can collapse")
    func sectionReportsHeaderAndCollapsibility() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let expanded = Binding<Bool>(get: { true }, set: { _ in })
        reconciler.mount(
            List {
                Section("Plain") { Text("a") }
                Section("Folding", isExpanded: expanded) { Text("b") }
                Section { Text("c") } header: { Text("Custom") }
            }
        )
        let sections = backend.widgets.values.filter { $0.descriptor.kind == .section }.map(\.descriptor.properties)
        #expect(sections.count == 3)
        let plain = try #require(sections.first { $0.title == "Plain" })
        let folding = try #require(sections.first { $0.title == "Folding" })
        let custom = try #require(sections.first { $0.title == nil })
        #expect(plain.sectionHasHeaderView == nil && plain.isCollapsible == nil)
        #expect(folding.isCollapsible == true && folding.sectionHasHeaderView == nil)
        #expect(custom.sectionHasHeaderView == true && custom.isCollapsible == nil)
        let payload = WinUIWidgetPayload(descriptor: WidgetDescriptor(kind: .section, properties: folding))
        #expect(payload.isCollapsible == true)
    }
}
