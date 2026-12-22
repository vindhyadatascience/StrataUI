import Foundation
import Testing
@testable import TepCore

@Suite("Coordinate spaces") @MainActor
struct CoordinateSpaceTests {
    final class Log: @unchecked Sendable { var values: [CGFloat] = [] }

    private func mount<V: View>(_ view: V) -> (Reconciler, MockBackend) {
        let backend = MockBackend(autoFlush: true)
        backend.reportsPositions = true
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (reconciler, backend)
    }

    private func widgets(_ reconciler: Reconciler, _ kind: WidgetKind) -> [WidgetHandle] {
        func visit(_ node: ViewNode) -> [WidgetHandle] {
            let own = node.lastDescriptor?.kind == kind ? [node.widgetHandle].compactMap { $0 } : []
            return own + node.children.flatMap(visit)
        }
        return reconciler.rootNode.map(visit) ?? []
    }

    private func reports(_ backend: MockBackend, _ handle: WidgetHandle) -> Bool {
        backend.widgets[handle]?.descriptor.properties.positionSources != nil
    }

    @Test("A reader's frame is where it is in the window and in named spaces, and follows both")
    func reader() throws {
        let (reconciler, backend) = mount(
            VStack {
                GeometryReader { proxy in
                    Text("\(proxy.frame(in: .global).minY) \(proxy.frame(in: .named("page")).minY) \(proxy.frame(in: .local).minY)")
                }
            }.coordinateSpace(name: "page")
        )
        func text() throws -> String? {
            reconciler.flushIfNeeded()
            return try #require(backend.findFirst(kind: .text)).descriptor.properties.text
        }
        let page = try #require(widgets(reconciler, .vStack).first)
        let inner = try #require(widgets(reconciler, .group).first)
        backend.place(page, at: CGPoint(x: 0, y: 100))
        backend.place(inner, at: CGPoint(x: 0, y: 140))
        let first = try text()
        #expect(first == "140.000000 40.000000 0.000000")
        backend.place(page, at: CGPoint(x: 0, y: 90))
        backend.place(inner, at: CGPoint(x: 0, y: 130))
        let second = try text()
        #expect(second == "130.000000 40.000000 0.000000")
    }

    @Test("Hosts report positions only for views that ask")
    func onDemand() throws {
        let (reconciler, backend) = mount(VStack {
            GeometryReader { proxy in Text("\(proxy.size.width)") }
            GeometryReader { proxy in Text("\(proxy.frame(in: .global).minX)") }
        })
        #expect(widgets(reconciler, .group).map { reports(backend, $0) } == [false, true])
    }

    @Test("onGeometryChange waits for the position and gives real values only")
    func change() throws {
        let log = Log()
        let (reconciler, backend) = mount(
            VStack {
                Text("A").onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("scroll")).minY } action: { log.values.append($0) }
            }.coordinateSpace(.named("scroll"))
        )
        let host = try #require(widgets(reconciler, .group).first)
        backend.layOut(host, size: CGSize(width: 50, height: 20))
        reconciler.flushIfNeeded()
        #expect(log.values.isEmpty && reports(backend, host))
        backend.place(host, at: CGPoint(x: 0, y: 30))
        #expect(log.values.isEmpty)
        backend.place(try #require(widgets(reconciler, .vStack).first), at: CGPoint(x: 0, y: 10))
        #expect(log.values == [20])
        backend.place(host, at: CGPoint(x: 0, y: 5))
        #expect(log.values == [20, -5])
    }

    @Test("A space around padding begins at the padding")
    func padding() throws {
        let (reconciler, backend) = mount(Text("A").padding(10).coordinateSpace(name: "outer"))
        #expect(!reports(backend, try #require(widgets(reconciler, .text).first)))
        #expect(reports(backend, try #require(widgets(reconciler, .group).first)))
    }

    @Test("A reader's content is at the top leading corner, also in a frame")
    func readerAlignment() throws {
        let (reconciler, backend) = mount(GeometryReader { _ in Text("A") }.frame(height: 40))
        let reader = try #require(widgets(reconciler, .group).first)
        #expect(backend.widgets[reader]?.descriptor.properties.frame?.alignment == .topLeading)
    }
}
