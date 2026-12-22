import Foundation
@testable import TepCore
import Testing

/// Stacks its children in a column at the full offered width, the way page layouts do.
private struct ColumnLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? 100
        let height = subviews.reduce(CGFloat(0)) { $0 + $1.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var y = bounds.minY
        for subview in subviews {
            let offer = ProposedViewSize(width: bounds.width, height: nil)
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: offer)
            y += subview.sizeThatFits(offer).height
        }
    }
}

@Suite("Measured layout")
@MainActor
struct MeasuredLayoutTests {
    private struct Page: View {
        var body: some View {
            ColumnLayout {
                Text("Top")
                Text("Bottom")
            }
        }
    }

    @Test("A custom Layout's subview slots ask the host for their content's ideal height")
    func slotsMeasureIdealHeight() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        let slots = backend.widgets.values.filter {
            $0.descriptor.kind == .group && $0.descriptor.properties.gestureKind == "geometry"
        }
        #expect(slots.count == 2)
        #expect(slots.allSatisfy { $0.descriptor.properties.measuresIdealHeight == true })
        // The container is not a slot: it is laid out at the height the layout computed.
        let container = try #require(backend.widgets.values.first { $0.descriptor.kind == .zStack && $0.descriptor.properties.gestureKind == "geometry" })
        #expect(container.descriptor.properties.measuresIdealHeight == nil)
    }

    @Test("A custom Layout lays out again with the sizes its host reports")
    func layoutUsesReportedSizes() throws {
        let backend = MockBackend(autoFlush: true)
        backend.reportsLaidOutSizes = true
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())

        func record(_ text: String) throws -> MockBackend.WidgetRecord {
            try #require(backend.widgets.values.first { $0.descriptor.properties.text == text })
        }
        func slot(of text: String) throws -> MockBackend.WidgetRecord {
            let handle = try record(text).handle
            return try #require(backend.widgets.values.first {
                $0.descriptor.properties.gestureKind == "geometry" && $0.descriptor.kind == .group && $0.children.contains(handle)
            })
        }
        let container = try #require(backend.widgets.values.first { $0.descriptor.kind == .zStack && $0.descriptor.properties.gestureKind == "geometry" })

        // Before any report the container already fills the offered width (a width fixed from
        // the estimate would only be reported back).
        #expect(container.descriptor.properties.frame?.width == nil)
        #expect(container.descriptor.properties.frame?.maxWidth == .infinity)
        // Nor does it show, with its children only placed by guess.
        func containerOpacity() -> Double? { backend.widgets[container.handle]?.descriptor.properties.opacity }
        #expect(containerOpacity() == 0)

        // The host lays the container out 600 wide and the first child 90 tall at that width.
        backend.layOut(container.handle, size: CGSize(width: 600, height: 400))
        reconciler.flushIfNeeded()
        // A slot has no width until its child has reported its natural size.
        #expect(try slot(of: "Top").descriptor.properties.frame?.width == nil)
        backend.layOut(try slot(of: "Top").handle, size: CGSize(width: 40, height: 20))
        backend.layOut(try slot(of: "Bottom").handle, size: CGSize(width: 60, height: 20))
        reconciler.flushIfNeeded()
        #expect(try slot(of: "Top").descriptor.properties.frame?.width == 600)
        backend.layOut(try slot(of: "Top").handle, size: CGSize(width: 600, height: 90))
        backend.layOut(try slot(of: "Bottom").handle, size: CGSize(width: 600, height: 30))
        reconciler.flushIfNeeded()

        #expect(try record("Bottom").descriptor.properties.offsetY == 90)
        #expect(containerOpacity() != 0)
        let laidOut = try #require(backend.widgets[container.handle])
        #expect(laidOut.descriptor.properties.frame?.height == 120)
        #expect(laidOut.descriptor.properties.frame?.maxWidth == .infinity)
    }

    @Test("On a host that never reports sizes, slots take the proposed width at once")
    func slotsTakeProposedWidthWithoutReports() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        reconciler.flushIfNeeded()
        let slots = backend.widgets.values.filter { $0.descriptor.properties.measuresIdealHeight == true }
        #expect(slots.count == 2)
        #expect(slots.allSatisfy { $0.descriptor.properties.frame?.width != nil })
        // Nothing better is coming, so the layout shows from the start.
        #expect(backend.widgets.values.allSatisfy { $0.descriptor.properties.opacity != 0 })
    }

    /// Chips left to right, on a new row when the next does not fit.
    private struct FlowLayout: Layout {
        func rows(_ subviews: Subviews, _ width: CGFloat) -> [(index: Int, x: CGFloat, y: CGFloat, size: CGSize)] {
            var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
            return subviews.enumerated().map { index, subview in
                let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
                if x > 0, x + size.width > width { x = 0; y += height + 8; height = 0 }
                defer { x += size.width + 8; height = max(height, size.height) }
                return (index, x, y, size)
            }
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
            let placed = rows(subviews, proposal.width ?? 1_000)
            return CGSize(width: proposal.width ?? 1_000, height: placed.map { $0.y + $0.size.height }.max() ?? 0)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
            for chip in rows(subviews, bounds.width) {
                subviews[chip.index].place(at: CGPoint(x: chip.x, y: chip.y), anchor: .topLeading, proposal: ProposedViewSize(chip.size))
            }
        }
    }

    private struct Chips: View {
        @State var first = "One"
        var body: some View {
            FlowLayout {
                Text(first)
                Text("Two")
                Text("Three")
            }
            Button("Change") { first = "One, longer" }
        }
    }

    /// Plays the host: every slot takes its set width, or its text's natural one, until nothing changes.
    private func settle(_ backend: MockBackend, _ reconciler: Reconciler, container: CGFloat, natural: [String: CGFloat]) throws {
        let host = try #require(backend.widgets.values.first { $0.descriptor.kind == .zStack && $0.descriptor.properties.gestureKind == "geometry" })
        backend.layOut(host.handle, size: CGSize(width: container, height: 100))
        for _ in 0..<6 {
            for slot in backend.widgets.values where slot.descriptor.properties.measuresIdealHeight == true {
                let text = slot.children.compactMap { backend.widgets[$0]?.descriptor.properties.text }.first ?? ""
                let width = slot.descriptor.properties.frame?.width.map { CGFloat($0) } ?? min(natural[text] ?? 0, container)
                backend.layOut(slot.handle, size: CGSize(width: width, height: 30))
            }
            reconciler.flushIfNeeded()
        }
    }

    private func origin(_ text: String, _ backend: MockBackend) throws -> CGPoint {
        let properties = try #require(backend.widgets.values.first { $0.descriptor.properties.text == text }).descriptor.properties
        return CGPoint(x: properties.offsetX ?? 0, y: properties.offsetY ?? 0)
    }

    @Test("A wrapping Layout's subviews keep their natural widths, and share a row when they fit")
    func wrappingLayoutKeepsNaturalWidths() throws {
        let backend = MockBackend(autoFlush: true)
        backend.reportsLaidOutSizes = true
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Chips())
        let natural: [String: CGFloat] = ["One": 100, "One, longer": 190, "Two": 80, "Three": 120]

        try settle(backend, reconciler, container: 400, natural: natural)
        #expect(try origin("Two", backend) == CGPoint(x: 108, y: 0))
        #expect(try origin("Three", backend) == CGPoint(x: 196, y: 0))

        // Narrower, the last wraps; wide again, it returns.
        try settle(backend, reconciler, container: 250, natural: natural)
        #expect(try origin("Three", backend) == CGPoint(x: 0, y: 38))
        try settle(backend, reconciler, container: 400, natural: natural)
        #expect(try origin("Three", backend) == CGPoint(x: 196, y: 0))

        // New text is measured again rather than kept at the old width.
        let button = try #require(backend.widgets.values.first { $0.descriptor.kind == .button })
        backend.tap(button.handle)
        reconciler.flushIfNeeded()
        try settle(backend, reconciler, container: 400, natural: natural)
        #expect(try origin("Two", backend) == CGPoint(x: 198, y: 0))
        #expect(try origin("Three", backend) == CGPoint(x: 0, y: 38))
    }

    /// Children in a row at their ideal widths, squeezed evenly when those do not fit.
    private struct SqueezeRow: Layout {
        func widths(_ subviews: Subviews, _ width: CGFloat) -> [CGFloat] {
            let ideals = subviews.map { $0.sizeThatFits(.unspecified).width }
            let total = ideals.reduce(0, +)
            if total > width { return ideals.map { $0 * width / total } }
            return ideals.enumerated().map { $0.offset == 0 ? $0.element + width - total : $0.element }
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
            CGSize(width: proposal.width ?? 1_000, height: 40)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
            var x: CGFloat = 0
            for (subview, width) in zip(subviews, widths(subviews, bounds.width)) {
                subview.place(at: CGPoint(x: x, y: 0), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: 40))
                x += width
            }
        }
    }

    private struct SearchRow: View {
        var body: some View {
            SqueezeRow {
                HStack {
                    TextField("Name", text: .constant(""))
                    Text("Find")
                }
                Text("Choice")
            }
        }
    }

    @Test("A view that stretches leaves its neighbor in a custom Layout its natural width")
    func stretchingViewLeavesItsNeighborRoom() throws {
        let backend = MockBackend(autoFlush: true)
        backend.reportsLaidOutSizes = true
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SearchRow())
        for _ in 0..<6 {
            for widget in backend.widgets.values where widget.descriptor.properties.gestureKind == "geometry" {
                let properties = widget.descriptor.properties
                let natural: Double
                if properties.measuresIdealHeight != true {
                    natural = 600
                } else {
                    let inside = widget.children.first.flatMap { backend.widgets[$0] }
                    natural = inside?.descriptor.properties.text == "Choice" ? 90 : 600
                }
                backend.layOut(widget.handle, size: CGSize(width: properties.frame?.width ?? natural, height: 40))
            }
            reconciler.flushIfNeeded()
        }
        let widths = backend.widgets.values.filter { $0.descriptor.properties.measuresIdealHeight == true }
            .compactMap { $0.descriptor.properties.frame?.width }.sorted()
        #expect(widths == [90, 510])
    }

    @Test("GeometryReader reports the size it was laid out at, not the window's")
    func geometryReaderUsesReportedSize() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(GeometryReader { proxy in Text("Width \(Int(proxy.size.width))") })

        let reader = try #require(backend.widgets.values.first { $0.descriptor.kind == .group && $0.descriptor.properties.gestureKind == "geometry" })
        #expect(reader.descriptor.properties.frame?.maxWidth == .infinity)
        backend.layOut(reader.handle, size: CGSize(width: 939, height: 600))
        reconciler.flushIfNeeded()
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Width 939" })
    }
}
