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

        // The host lays the container out 600 wide and the first child 90 tall at that width.
        backend.layOut(container.handle, size: CGSize(width: 600, height: 400))
        reconciler.flushIfNeeded()
        #expect(try slot(of: "Top").descriptor.properties.frame?.width == 600)
        backend.layOut(try slot(of: "Top").handle, size: CGSize(width: 600, height: 90))
        backend.layOut(try slot(of: "Bottom").handle, size: CGSize(width: 600, height: 30))
        reconciler.flushIfNeeded()

        #expect(try record("Bottom").descriptor.properties.offsetY == 90)
        let laidOut = try #require(backend.widgets[container.handle])
        #expect(laidOut.descriptor.properties.frame?.height == 120)
        #expect(laidOut.descriptor.properties.frame?.maxWidth == .infinity)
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
