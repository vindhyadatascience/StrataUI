import Foundation
import Testing
@testable import TepCore

@Suite("Padding inside a frame leaves less room")
@MainActor
struct FrameRoomTests {
    private struct Fill: TepCore.Layout {
        let seen: Seen
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            seen.size = CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
            return seen.size
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {}
    }
    private final class Seen: @unchecked Sendable { var size = CGSize.zero }

    private func mount(_ view: some View) -> MockBackend {
        let backend = MockBackend(autoFlush: true)
        Reconciler(backend: backend).mount(view)
        return backend
    }

    @Test("A GeometryReader, a canvas and a layout know it")
    func room() {
        let seen = Seen(), padding = EdgeInsets(top: 10, leading: 40, bottom: 20, trailing: 30)
        let left = CGSize(width: 130, height: 70), whole = CGSize(width: 200, height: 100)
        _ = mount(GeometryReader { proxy in let _ = seen.size = proxy.size; Text("a") }.padding(padding).frame(width: 200, height: 100))
        #expect(seen.size == left)
        // Around the frame it takes nothing away.
        _ = mount(GeometryReader { proxy in let _ = seen.size = proxy.size; Text("a") }.frame(width: 200, height: 100).padding(padding))
        #expect(seen.size == whole)
        _ = mount(Canvas { _, size in seen.size = size }.padding(padding).frame(width: 200, height: 100))
        #expect(seen.size == left)
        _ = mount(Fill(seen: seen) { Text("a") }.padding(padding).frame(width: 200, height: 100))
        #expect(seen.size == left)
    }

    @Test("ViewThatFits takes what fits beside the padding")
    func choice() {
        func texts(_ padding: CGFloat) -> [String] {
            mount(ViewThatFits(in: .horizontal) { Text("long").frame(width: 150); Text("short") }.padding(padding).frame(width: 200, height: 50))
                .widgets.values.filter { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
        }
        #expect(texts(10) == ["long"] && texts(40) == ["short"])
    }
}
