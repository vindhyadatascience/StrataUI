import Foundation
@testable import TepCore
import Testing

@Suite("ViewThatFits proposal")
@MainActor
struct ViewThatFitsProposalTests {
    private struct Figure: View {
        var body: some View {
            ViewThatFits(in: .horizontal) {
                Text("Wide figure").frame(width: 288, height: 100)
                ScrollView(.horizontal) { Text("Wide figure").frame(width: 288, height: 100) }
            }
        }
    }

    @Test("ViewThatFits decides from the width its host offers, not the window's")
    func decidesFromTheReportedProposal() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Figure())
        func showsScrollView() -> Bool { backend.widgets.values.contains { $0.descriptor.kind == .scrollView } }

        // Before any report the window decides: the figure fits it.
        #expect(!showsScrollView())
        let wrapper = try #require(backend.widgets.values.first { $0.descriptor.properties.gestureKind == "proposal" })

        // The host offers 267: the figure no longer fits, so the scrolling candidate is shown.
        backend.layOut(wrapper.handle, size: CGSize(width: 267, height: 0))
        reconciler.flushIfNeeded()
        #expect(showsScrollView())

        // Offered more again, the figure fits.
        backend.layOut(wrapper.handle, size: CGSize(width: 400, height: 0))
        reconciler.flushIfNeeded()
        #expect(!showsScrollView())
    }
}
