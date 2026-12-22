import Foundation
@testable import TepCore
@testable import TepGTK
import Testing

@Suite("GridItem alignment")
@MainActor
struct GridItemAlignmentTests {
    @Test("A GridItem's alignment reaches the host in its column spec")
    func alignmentIsSent() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            LazyVGrid(columns: [
                GridItem(.flexible(), alignment: .top),
                GridItem(.fixed(90), alignment: .bottomTrailing),
                GridItem(.adaptive(minimum: 80), alignment: .leading),
                GridItem(.flexible()),
            ]) {
                Text("A")
            }
        )
        let grid = try #require(backend.widgets.values.first { $0.descriptor.kind == .lazyVGrid })
        #expect(grid.descriptor.properties.gridColumnSpecs == [
            "flexible:10.0:inf@center,top",
            "fixed:90.0@trailing,bottom",
            "adaptive:80.0:inf@leading,center",
            "flexible:10.0:inf",
        ])
    }

    @Test("GTK reads track sizes from aligned specs")
    func gtkIgnoresTheAlignmentSuffix() {
        let plan = GTK4StyleRenderer.lazyGridTrackPlan(
            specs: ["fixed:90.0@trailing,bottom", "flexible:10.0:inf@center,top"],
            fallbackCount: nil, availableSize: 300, spacing: 8
        )
        #expect(plan.fixedTrackSizes == [90, nil])
        let adaptive = GTK4StyleRenderer.lazyGridTrackPlan(
            specs: ["adaptive:80:160@leading,center"], fallbackCount: nil, availableSize: 300, spacing: 8
        )
        #expect(adaptive.trackCount == 3)
    }
}
