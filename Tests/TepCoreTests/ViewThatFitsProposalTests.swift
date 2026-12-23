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

    @Test("ViewThatFits measures custom Menu and Button labels when deciding narrow vs wide layouts")
    func measuresMenuAndButtonCustomLabels() throws {
        struct ControlBar: View {
            var body: some View {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Menu {
                            Button("Option A") {}
                        } label: {
                            HStack(spacing: 4) {
                                Text("Category: Primary (High/Low)")
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                Image(systemName: "chevron.down")
                            }
                        }
                        Spacer(minLength: 0)
                        Button {} label: {
                            Text("Options…").lineLimit(1)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Menu {
                            Button("Option A") {}
                        } label: {
                            Text("Category: Primary (High/Low)")
                        }
                        Button {} label: {
                            Text("Options…")
                        }
                    }
                }
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ControlBar())
        func isStacked() -> Bool { backend.widgets.values.contains { $0.descriptor.kind == .vStack } }

        let wrapper = try #require(backend.widgets.values.first { $0.descriptor.properties.gestureKind == "proposal" })
        // Narrow inspector column (~240 pt): side-by-side menu + button (~330 pt) must stack.
        backend.layOut(wrapper.handle, size: CGSize(width: 240, height: 0))
        reconciler.flushIfNeeded()
        #expect(isStacked())

        // Wide container (~460 pt): side-by-side row fits cleanly.
        backend.layOut(wrapper.handle, size: CGSize(width: 460, height: 0))
        reconciler.flushIfNeeded()
        #expect(!isStacked())
    }
}
