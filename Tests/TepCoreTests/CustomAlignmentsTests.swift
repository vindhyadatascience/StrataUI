import Foundation
import Testing
@testable import TepCore

@Suite("Custom alignments") @MainActor
struct CustomAlignmentsTests {
    private enum Third: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context.width / 3 }
    }
    private enum End: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[HorizontalAlignment.trailing] }
    }

    @Test("Alignments of the app's have a guide of their own")
    func guides() {
        let third = HorizontalAlignment(Third.self), end = HorizontalAlignment(End.self)
        let view = ViewDimensions(width: 90, height: 30)
        #expect(view[third] == 30 && view[end] == 90 && view[HorizontalAlignment.center] == 45)
        #expect(third == HorizontalAlignment(Third.self) && third != end && end != .trailing)
        // Where a host has to place something by it, it gets the nearest of its own.
        #expect(end.rawValue == "trailing" && third.rawValue == "center" && !HorizontalAlignment.leading.isCustom)
    }

    @Test("A stack moves its children by what their guides are short of the longest")
    func stack() throws {
        let backend = MockBackend(autoFlush: true)
        backend.reportsLaidOutSizes = true
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack(alignment: HorizontalAlignment(Third.self)) {
            Text(verbatim: "wide")
            Text(verbatim: "narrow")
            Spacer()
        })
        func measured() -> [(handle: WidgetHandle, padding: Double)] {
            backend.findWidgets { $0.descriptor.properties.gestureKind == "geometry" }
                .map { ($0.handle, Double($0.descriptor.properties.padding?.leading ?? 0)) }
        }
        #expect(backend.findFirst(kind: .vStack)?.descriptor.properties.horizontalAlignment == .leading)
        try #require(measured().count == 2)
        let handles = measured().map(\.handle).sorted { $0.rawValue < $1.rawValue }
        backend.layOut(handles[0], size: CGSize(width: 300, height: 20))
        backend.layOut(handles[1], size: CGSize(width: 90, height: 20))
        reconciler.flushIfNeeded()
        // A third of 300 is 100, and a third of 90 is 30.
        #expect(Set(measured().map(\.padding)) == [0, 70])
    }
}
