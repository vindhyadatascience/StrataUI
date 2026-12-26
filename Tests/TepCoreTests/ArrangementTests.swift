import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

@Suite("Arrangements, folds and hinges")
@MainActor
struct ArrangementTests {
    @Test("Two views share a length as in SwiftUI")
    func lengths() {
        func ratio(_ ideal: CGFloat? = nil, min: CGFloat? = nil, max: CGFloat? = nil) -> _SplitWish.Length? {
            _SplitWish.Length(min: min, ideal: ideal, max: max, isRatio: true)
        }
        func size(_ ideal: CGFloat? = nil, min: CGFloat? = nil, max: CGFloat? = nil) -> _SplitWish.Length? {
            _SplitWish.Length(min: min, ideal: ideal, max: max, isRatio: false)
        }
        func primary(_ first: _SplitWish.Length?, _ second: _SplitWish.Length? = nil) -> Int {
            Int(_SplitWish.lengths(of: 800, primary: first, secondary: second, measuredPrimary: 100, measuredSecondary: 100).primary.rounded())
        }
        // Each measured with SwiftUI at a width of 800.
        #expect(primary(nil) == 400)
        #expect(primary(ratio(0.3)) == 240 && primary(nil, ratio(0.3)) == 560 && primary(ratio(0.3), ratio(0.4)) == 480)
        #expect(primary(.fixed) == 100 && primary(nil, .fixed) == 700)
        #expect(primary(size(300)) == 300 && primary(nil, size(300)) == 500 && primary(size(300), size(200)) == 600)
        #expect(primary(size(max: 300)) == 300 && primary(size(min: 500)) == 500 && primary(size(min: 200)) == 400)
        #expect(primary(nil, size(min: 500)) == 300 && primary(size(min: 500), size(min: 500)) == 300)
        #expect(primary(size(1000)) == 800 && primary(ratio(1.5)) == 800)
        #expect(primary(ratio(max: 0.4)) == 320 && primary(ratio(min: 0.7)) == 560)
        #expect(primary(ratio(0.3), ratio(min: 0.8)) == 160 && primary(ratio(0.3), ratio(max: 0.5)) == 400)
        #expect(size() == nil)
    }

    @Test("The size classes and the shape of the room say how views are split")
    func axes() {
        func axis(
            _ width: CGFloat, _ height: CGFloat, _ axes: Axis.Set = [.horizontal, .vertical],
            _ horizontal: UserInterfaceSizeClass = .regular, _ vertical: UserInterfaceSizeClass = .regular
        ) -> Axis? {
            _SplitWish.axis(in: CGSize(width: width, height: height), axes: axes, horizontalSizeClass: horizontal, verticalSizeClass: vertical)
        }
        #expect(axis(800, 600) == .horizontal && axis(600, 800) == .vertical && axis(500, 500) == .vertical)
        #expect(axis(600, 800, .horizontal) == nil && axis(800, 600, .vertical) == nil && axis(800, 600, []) == nil)
        #expect(axis(800, 600, [.horizontal, .vertical], .compact) == .vertical && axis(800, 600, .horizontal, .compact) == nil)
        #expect(axis(600, 800, [.horizontal, .vertical], .regular, .compact) == .horizontal)
        #expect(axis(800, 400, [.horizontal, .vertical], .compact, .compact) == nil)
    }

    @MainActor private struct Stage {
        let backend = MockBackend(autoFlush: true)
        let reconciler: Reconciler

        init(_ view: some View, width: Double = 800, height: Double = 600) {
            reconciler = Reconciler(backend: backend)
            reconciler.setViewportSize(CGSize(width: width, height: height))
            reconciler.mount(view)
        }

        /// The frames around a text, from the outside in: width, height, and the paddings at the start and top.
        func place(_ text: String) -> [Double]? {
            guard var handle = backend.findWidgets(where: { $0.descriptor.properties.text == text }).first?.handle else { return nil }
            var place: [Double] = [0, 0, 0, 0]
            while let widget = backend.widgets[handle] {
                let props = widget.descriptor.properties
                if let width = props.frame?.width, let height = props.frame?.height { (place[2], place[3]) = (width, height) }
                place[0] += Double(props.padding?.leading ?? 0)
                place[1] += Double(props.padding?.top ?? 0)
                guard let parent = backend.widgets.values.first(where: { $0.children.contains(handle) }) else { return place }
                handle = parent.handle
            }
            return place
        }
    }

    @Test("Views tell an arrangement their size, through what is around them")
    func wishes() {
        struct Own: View {
            var body: some View { Text("list").splitArrangementLayoutSize(idealWidth: 300).splitArrangementLayoutRatio(0.7) }
        }
        let stage = Stage(ArrangementView { Text("map") } secondary: { Own().opacity(0.5) })
        #expect(stage.place("map") == [0, 0, 500, 600])
        #expect(stage.place("list") == [500, 0, 300, 600])

        let full = Stage(ArrangementView { Text("map").splitArrangementLayoutRatio(1) } secondary: { Text("list") })
        #expect(full.place("map") == [0, 0, 800, 600] && full.place("list") == nil)
    }

    @Test("A fold comes between the views, and an overlay parts at it")
    func folds() {
        let split = Stage(ArrangementView { Text("map").splitArrangementLayoutRatio(0.3) } secondary: { Text("list") })
        #expect(split.place("map") == [0, 0, 240, 600])
        split.reconciler.setFoldingFeature(TepFoldingFeature(posture: .book, hingeStart: 390, hingeEnd: 410))
        #expect(split.place("map") == [0, 0, 390, 600] && split.place("list") == [410, 0, 390, 600])
        split.reconciler.setFoldingFeature(TepFoldingFeature(posture: .tabletop, hingeStart: 300, hingeEnd: 300))
        #expect(split.place("map") == [0, 0, 800, 300] && split.place("list") == [0, 300, 800, 300])
        split.reconciler.setFoldingFeature(.flat)
        #expect(split.place("list") == [240, 0, 560, 600])

        let over = Stage(ArrangementView { Text("buttons") } secondary: { Text("film") }.arrangementViewStyle(.overlay))
        #expect(over.place("buttons") == [0, 0, 800, 600] && over.place("film") == [0, 0, 800, 600])
        over.reconciler.setFoldingFeature(TepFoldingFeature(posture: .book, hingeStart: 400, hingeEnd: 400))
        #expect(over.place("film") == [0, 0, 400, 600] && over.place("buttons") == [400, 0, 400, 600])
    }

    @Test("A view finds the fold that it overlaps")
    func regions() {
        struct Reader: View {
            var body: some View {
                GeometryReader { proxy in
                    let regions = proxy.reservedRegions(kind: .division)
                    let fixed = proxy.reservedRegions(kind: .division, layoutDirectionBehavior: .fixed)
                    Text(zip(regions, fixed).map { "\(Int($0.frame.minX)) \(Int($1.frame.minX)) \(Int($0.frame.width)) \($0.isActive)" }.joined() + ".")
                }
            }
        }
        let stage = Stage(Reader())
        func text() -> String? { stage.backend.findWidgets { $0.descriptor.properties.text != nil }.first?.descriptor.properties.text }
        #expect(text() == ".")
        stage.reconciler.setFoldingFeature(TepFoldingFeature(posture: .book, hingeStart: 300, hingeEnd: 310))
        #expect(text() == "300 300 10 true.")
        stage.reconciler.setFoldingFeature(TepFoldingFeature(posture: .book, hingeStart: 900, hingeEnd: 910))
        #expect(text() == ".")

        let mirrored = Stage(Reader().environment(\.layoutDirection, .rightToLeft))
        mirrored.reconciler.setFoldingFeature(TepFoldingFeature(posture: .book, hingeStart: 300, hingeEnd: 310))
        #expect(mirrored.backend.findWidgets { $0.descriptor.properties.text == "490 300 10 true." }.count == 1)
    }

    @Test("The angle of a hinge reaches the views that ask for it")
    func hinge() throws {
        final class Log { var lines: [String] = [] }
        struct Asks: View {
            let log: Log
            @State private var isEnabled = true
            var body: some View {
                VStack {
                    Button("switch") { isEnabled.toggle() }
                    Text("it").onHingeChange(isEnabled: isEnabled) { old, new in
                        log.lines.append("\(old.hinge.map { Int($0.angle.degrees) } ?? -1) \(new.hinge?.status.name ?? "none")")
                    }
                }
            }
        }
        let log = Log()
        let stage = Stage(Asks(log: log))
        #expect(log.lines.isEmpty)
        let backend = ComposeBackend()
        func send(_ degrees: Double) throws { try backend.applyInboundEventJSON(Data(#"{"type":"hinge","handle":0,"doubleValue":\#(degrees)}"#.utf8)) }
        defer { _Hinge.isAt(degrees: nil) }
        try send(0); try send(90); try send(90); try send(180)
        #expect(log.lines == ["-1 closed", "0 partiallyOpen", "90 fullyOpen"])
        let button = try #require(stage.backend.findWidgets { $0.descriptor.kind == .button }.first)
        stage.backend.tap(button.handle)
        #expect(log.lines.last == "180 none")
        try send(100)
        #expect(log.lines.count == 4)
        stage.backend.tap(button.handle)
        #expect(log.lines.last == "-1 partiallyOpen")
    }

    @Test("A layout can turn into a grid")
    func grid() throws {
        let stage = Stage(AnyLayout(GridLayout(alignment: .leading, horizontalSpacing: 3, verticalSpacing: 5)) {
            GridRow { Text("a"); Text("b") }
        })
        let grid = try #require(stage.backend.findWidgets { $0.descriptor.kind == .grid }.first?.descriptor.properties)
        #expect(grid.spacing == 5 && grid.gridHorizontalSpacing == 3 && grid.alignment == .leading)
        #expect(stage.backend.findWidgets { $0.descriptor.kind == .gridRow }.count == 1)
    }
}
