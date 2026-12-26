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

    @Test("ViewThatFits decides from the height its host offers, and doesn't go back and forth")
    func decidesFromTheReportedHeight() async throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ViewThatFits(in: .vertical) {
            Text("tall").frame(height: 300)
            Text("low").frame(height: 100)
        })
        func shown() -> [String] { backend.widgets.values.compactMap { $0.descriptor.properties.text } }
        let wrapper = try #require(backend.widgets.values.first { $0.descriptor.properties.gestureKind == "proposal" })
        func offer(_ height: CGFloat) {
            backend.layOut(wrapper.handle, size: CGSize(width: 200, height: height))
            reconciler.flushIfNeeded()
        }
        offer(200)
        #expect(shown() == ["low"])
        // A quick change back is as good as a slow one.
        offer(400)
        #expect(shown() == ["tall"])
        try await Task.sleep(for: .milliseconds(300))
        offer(200)
        #expect(shown() == ["low"])
        // A stack that has more room only because the view is low: the taller one comes once, and not again.
        offer(320)
        #expect(shown() == ["tall"])
        offer(200)
        #expect(shown() == ["low"])
        offer(320)
        #expect(shown() == ["low"])
        reconciler.setColorScheme(.dark)
        reconciler.flushIfNeeded()
        #expect(shown() == ["low"])
        offer(400)
        #expect(shown() == ["tall"])
        // Unlimited, as in a scroll view: the window decides.
        offer(0)
        #expect(shown() == ["tall"])
    }

    @Test("A height matters only to a ViewThatFits that asks for it")
    func ignoresTheOtherAxis() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ViewThatFits(in: .horizontal) {
            Text("tall").frame(width: 100, height: 300)
            Text("low")
        })
        let wrapper = try #require(backend.widgets.values.first { $0.descriptor.properties.gestureKind == "proposal" })
        backend.layOut(wrapper.handle, size: CGSize(width: 200, height: 400))
        reconciler.flushIfNeeded()
        let before = reconciler.renderPassCount
        backend.layOut(wrapper.handle, size: CGSize(width: 200, height: 50))
        reconciler.flushIfNeeded()
        #expect(reconciler.renderPassCount == before)
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "tall" })
    }

    private func isWide(_ row: some View, at width: CGFloat) throws -> Bool {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ViewThatFits(in: .horizontal) {
            row
            Text("narrow")
        })
        let wrapper = try #require(backend.widgets.values.first { $0.descriptor.properties.gestureKind == "proposal" })
        backend.layOut(wrapper.handle, size: CGSize(width: width, height: 0))
        reconciler.flushIfNeeded()
        return !backend.widgets.values.contains { $0.descriptor.properties.text == "narrow" }
    }

    @Test("a menu takes the room of its label, not of what it opens")
    func countsMenus() throws {
        let items = Button("An item much longer than the label of the menu that shows it") {}
        let titled = HStack { Menu("Sort: Date Modified") { items }; Menu("Box") { items } }
        #expect(try !isWide(titled, at: 200))
        #expect(try isWide(titled, at: 320))
        let labeled = HStack {
            Menu { items } label: { Text("Sort: Date Modified") }
            Menu { items } label: { Text("Box") }
        }
        #expect(try !isWide(labeled, at: 200))
        #expect(try isWide(labeled, at: 320))
    }

    @Test("a button takes the room of a label that is a view")
    func countsButtonLabels() throws {
        let row = Button {} label: { Text("Every option of this figure") }
        #expect(try !isWide(row, at: 120))
        #expect(try isWide(row, at: 300))
    }

    @Test("a link takes the room of a label that is a view")
    func countsLinkLabels() throws {
        let row = Link(destination: URL(string: "https://example.com")!) { Text("Every option of this figure") }
        #expect(try !isWide(row, at: 120))
        #expect(try isWide(row, at: 300))
    }
}
