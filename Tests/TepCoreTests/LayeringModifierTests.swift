import Foundation
import Testing
@testable import TepCore

@Suite("zIndex, position, clipping and hit testing") @MainActor
final class LayeringModifierTests {
    private var live: [Reconciler] = []

    private func mount<V: View>(_ view: V) -> MockBackend {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        live.append(reconciler)
        reconciler.mount(view)
        return backend
    }

    private func texts(in kind: WidgetKind, _ backend: MockBackend) throws -> [String?] {
        let stack = try #require(backend.findFirst(kind: kind))
        return stack.children.map { backend.widgets[$0]?.descriptor.properties.text }
    }

    private struct Cards: View {
        @State private var top = "A"
        var body: some View {
            VStack {
                Button("Raise B") { top = "B" }
                ZStack {
                    ForEach(["A", "B", "C"], id: \.self) { Text($0).zIndex($0 == top ? 1 : 0) }
                }
            }
        }
    }

    @Test("A ZStack draws its views by zIndex, then in order, and follows changes")
    func zIndexOrder() throws {
        let backend = mount(Cards())
        #expect(try texts(in: .zStack, backend) == ["B", "C", "A"])
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        #expect(try texts(in: .zStack, backend) == ["A", "C", "B"])
    }

    @Test("zIndex does not reorder a VStack")
    func zIndexInVStack() throws {
        let backend = mount(VStack { Text("A").zIndex(5); Text("B") })
        #expect(try texts(in: .vStack, backend) == ["A", "B"])
    }

    @Test("position puts the center at the point given, whatever the view's size")
    func position() throws {
        let backend = mount(Color.red.frame(width: 40, height: 20).position(x: 100, y: 50))
        let placed = try #require(backend.widgets.values.first { $0.descriptor.properties.offsetX != nil })
        #expect(placed.descriptor.properties.offsetX == 80)
        #expect(placed.descriptor.properties.offsetY == 40)
        let space = try #require(backend.findFirst(kind: .zStack)).descriptor.properties.frame
        #expect(space?.height == nil && space?.maxHeight == .infinity && space?.maxWidth == .infinity)
    }

    @Test("allowsHitTesting(false) holds for everything inside, and true does not undo it")
    func hitTesting() throws {
        let backend = mount(VStack {
            VStack { Button("Off") {}.allowsHitTesting(true) }.allowsHitTesting(false)
            Button("On") {}.allowsHitTesting(true)
        })
        let buttons = backend.findWidgets { $0.descriptor.kind == .button }
        let states = Dictionary(uniqueKeysWithValues: buttons.map { ($0.descriptor.properties.title ?? "", $0.descriptor.properties.allowsHitTesting) })
        #expect(states == ["Off": false, "On": nil])
    }

    @Test("Padding outside clipped() is not clipped with it")
    func clipping() throws {
        let one = mount(Text("Hi").frame(width: 50, height: 10).clipped())
        #expect(one.widgets.count == 1)
        let two = mount(Text("Hi").clipped().padding(8))
        let text = try #require(two.findFirst(kind: .text))
        #expect(text.descriptor.properties.isClipped == true)
        #expect(text.descriptor.properties.padding == nil)
    }

    @Test("autocorrectionDisabled reaches the fields inside")
    func autocorrection() throws {
        let backend = mount(VStack { TextField("Name", text: .constant("")) }.autocorrectionDisabled())
        #expect(try #require(backend.findFirst(kind: .textField)).descriptor.properties.autocorrectionDisabled == true)
    }
}
