import Foundation
import Testing
@testable import TepCore

@Suite("Scroll behaviors") @MainActor
struct ScrollBehaviorTests {
    private func scrollViews(_ view: some TepCore.View) -> [WidgetProperties] {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return backend.findWidgets { $0.descriptor.kind == .scrollView || $0.descriptor.kind == .list }.map(\.descriptor.properties)
    }

    @Test("scrollIndicators reaches scroll views and lists inside, for their own axis, and the nearest one counts")
    func indicators() {
        let hidden = scrollViews(TepCore.VStack {
            TepCore.ScrollView { TepCore.Text("a") }
            TepCore.ScrollView(.horizontal) { TepCore.Text("b") }
            TepCore.ScrollView { TepCore.Text("c") }.scrollIndicators(.visible)
            TepCore.List { TepCore.Text("d") }
        }
        .scrollIndicators(.never, axes: .vertical)).map { $0.scrollIndicatorsHidden == true }
        #expect(hidden.filter { $0 }.count == 2 && hidden.count == 4)
    }

    @Test("The environment tells about scroll bars and bouncing")
    func environment() {
        struct Reader: TepCore.View {
            @TepCore.Environment(\.verticalScrollIndicatorVisibility) var bar
            @TepCore.Environment(\.horizontalScrollIndicatorVisibility) var otherBar
            @TepCore.Environment(\.horizontalScrollBounceBehavior) var bounce
            var body: some TepCore.View { TepCore.Text("\(bar) \(otherBar) \(bounce)") }
        }
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Reader().scrollIndicators(.hidden, axes: .vertical).scrollBounceBehavior(.basedOnSize, axes: .horizontal))
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "hidden automatic basedOnSize")
    }

    @Test("Paging and aligned behaviors stay with the host, also when erased; the start can have an anchor")
    func hostBehaviors() {
        struct Own: TepCore.ScrollTargetBehavior {
            func updateTarget(_ target: inout TepCore.ScrollTarget, context: TargetContext) {}
        }
        func snap(_ behavior: some TepCore.ScrollTargetBehavior) -> String? {
            scrollViews(TepCore.ScrollView { TepCore.Text("a") }.scrollTargetBehavior(behavior)).first?.scrollSnap
        }
        #expect(snap(TepCore.PagingScrollTargetBehavior()) == "paging")
        #expect(snap(TepCore.AnyScrollTargetBehavior(TepCore.ViewAlignedScrollTargetBehavior())) == "aligned")
        #expect(snap(Own()) == nil)
        func locks(_ lock: TepCore.ScrollGestureAxisLock, _ axes: TepCore.Axis.Set) -> Bool? {
            scrollViews(TepCore.ScrollView(axes) { TepCore.Text("a") }.scrollGestureAxisLock(lock)).first?.scrollLocksAxis
        }
        #expect(locks(.directional, [.horizontal, .vertical]) == true)
        #expect(locks(.disabled, [.horizontal, .vertical]) == nil && locks(.directional, .vertical) == nil)
        let one = scrollViews(TepCore.ScrollView { TepCore.Text("a") }.scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne, anchor: .center))).first
        #expect(one?.scrollSnap == "aligned" && one?.scrollSnapAnchor == .center && one?.scrollSnapsByOne == true)
        let anchored = scrollViews(TepCore.ScrollView { TepCore.Text("a") }.defaultScrollAnchor(.bottom, for: .initialOffset))
        #expect(anchored.first?.scrollAnchor == .bottom)
    }

    @Test("Anchors for one role win over the one for all, in any order and from around the scroll view")
    func anchorRoles() throws {
        func anchors(_ view: some View) throws -> [UnitPoint?] {
            let properties = try #require(scrollViews(view).first)
            return [properties.scrollAnchor, properties.scrollSizeAnchor, properties.scrollAlignment]
        }
        let view = TepCore.ScrollView { TepCore.Text("a") }
        #expect(try anchors(view) == [nil, nil, nil])
        #expect(try anchors(view.defaultScrollAnchor(.bottom)) == [.bottom, nil, .bottom])
        #expect(try anchors(view.defaultScrollAnchor(.bottom).defaultScrollAnchor(.top, for: .alignment)) == [.bottom, nil, .top])
        #expect(try anchors(view.defaultScrollAnchor(.top, for: .alignment).defaultScrollAnchor(.bottom)) == [.bottom, nil, .top])
        #expect(try anchors(view.defaultScrollAnchor(.bottom, for: .sizeChanges)) == [nil, .bottom, nil])
        #expect(try anchors(view.defaultScrollAnchor(nil, for: .sizeChanges).defaultScrollAnchor(.bottom)) == [.bottom, .topLeading, .bottom])
        #expect(try anchors(view.defaultScrollAnchor(.top, for: .initialOffset).defaultScrollAnchor(.bottom)) == [.top, .bottom, .bottom])
        #expect(try anchors(TepCore.VStack { view }.defaultScrollAnchor(.bottom, for: .sizeChanges)) == [nil, .bottom, nil])
        #expect(try anchors(TepCore.VStack { view.defaultScrollAnchor(.center) }.defaultScrollAnchor(.bottom, for: .alignment)) == [.center, nil, .center])
    }

    @Test("A page is where most of it shows, and not beyond the end")
    func paging() {
        func page(_ y: CGFloat) -> CGFloat {
            var target = TepCore.ScrollTarget(rect: CGRect(x: 0, y: y, width: 100, height: 200))
            TepCore.PagingScrollTargetBehavior().updateTarget(&target, context: TepCore.ScrollTargetBehaviorContext(
                originalTarget: target, velocity: .zero, contentSize: CGSize(width: 100, height: 700),
                containerSize: CGSize(width: 100, height: 200), axes: .vertical, environment: TepCore.EnvironmentValues()
            ))
            return target.rect.minY
        }
        #expect([page(90), page(110), page(480)] == [0, 200, 400])
        #expect(page(505) == 500)
    }

    @Test("How much of a row shows")
    func shownPart() {
        let size = CGSize(width: 100, height: 200)
        func part(_ y: CGFloat, _ height: CGFloat = 100) -> Double {
            _TargetVisibility.shownPart(of: CGRect(x: 0, y: y, width: 10, height: height), in: size, isHorizontal: false)
        }
        #expect([part(0), part(-50), part(150), part(200), part(-100), part(-100, 400)] == [1, 0.5, 0.5, 0, 0, 0.5])
    }

    @Test("Lazy stacks and grids take pinned views")
    func pinned() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(TepCore.ScrollView {
            TepCore.LazyVStack(alignment: .leading, spacing: 4, pinnedViews: [.sectionHeaders]) { TepCore.Text("a") }
            TepCore.LazyVGrid(columns: [TepCore.GridItem()], pinnedViews: .sectionFooters) { TepCore.Text("b") }
        })
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.count == 2)
    }
}
