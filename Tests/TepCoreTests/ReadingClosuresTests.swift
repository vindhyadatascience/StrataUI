import Foundation
import Observation
import Testing
@testable import TepCore

@Observable @MainActor
final class ObservedPoints { var points = 1 }

struct ObservedRow: Identifiable { let id = 1 }

struct AddedPreference: PreferenceKey {
    static let defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) { value += nextValue() }
}

private struct CounterKey: EnvironmentKey { static let defaultValue = 0 }

private extension EnvironmentValues {
    var counter: Int {
        get { self[CounterKey.self] }
        set { self[CounterKey.self] = newValue }
    }
}

@MainActor func drawingOfPoints(_ m: ObservedPoints) -> Canvas {
    Canvas { c, _ in c.fill(Path(CGRect(x: 0, y: 0, width: Double(m.points), height: 1)), with: .color(.red)) }
}

/// What an app's closure reads from an observable object when the view that it is in is shown, after the body that made it.
@Suite("Views follow what their closures read")
@MainActor
struct ReadingClosuresTests {
    struct Dots: Shape { var n: Int; func path(in r: CGRect) -> Path { Path(CGRect(x: 0, y: 0, width: Double(n), height: 1)) } }
    struct FramedCanvas: View { let m: ObservedPoints; var body: some View { drawingOfPoints(m).frame(width: 50, height: 50) } }
    struct FreeCanvas: View { let m: ObservedPoints; var body: some View { drawingOfPoints(m) } }
    struct EnvCanvas: View { @Environment(ObservedPoints.self) var m; var body: some View { drawingOfPoints(m).frame(width: 50, height: 50) } }
    struct ShapeView: View { @Environment(ObservedPoints.self) var m; var body: some View { Dots(n: m.points).fill(.red).frame(width: 50, height: 50) } }
    struct Geo: View { let m: ObservedPoints; var body: some View { GeometryReader { _ in Text(verbatim: "p\(m.points)") } } }
    struct Paused: View { let m: ObservedPoints; var body: some View { TimelineView(.animation(paused: true)) { _ in FramedCanvas(m: m) } } }
    struct PausedText: View { let m: ObservedPoints; var body: some View { TimelineView(.animation(paused: true)) { _ in Text(verbatim: "p\(m.points)") } } }
    struct TimelineCanvas: View { let m: ObservedPoints; var body: some View { TimelineView(.animation) { t in drawingOfPoints(m).frame(width: 50, height: 50) } } }
    struct Back: View { let m: ObservedPoints; var body: some View { Text(verbatim: "x").background { FramedCanvas(m: m) }.overlay { Geo(m: m) } } }
    struct Lazy: View { let m: ObservedPoints; var body: some View { ScrollView { LazyVStack { ForEach(0..<2, id: \.self) { _ in Text(verbatim: "p\(m.points)") } } } } }

    /// Made in a body, as in an app.
    struct Made: View {
        let m: ObservedPoints, make: @MainActor (ObservedPoints) -> AnyView
        var body: some View { make(m) }
    }

    struct Root: View {
        let m: ObservedPoints, make: @MainActor (ObservedPoints) -> AnyView
        @State private var counter = 0
        var body: some View {
            VStack {
                Button("environment") { counter += 1 }
                Button("change") { m.points += 1 }
                Made(m: m, make: make).environment(\.counter, counter)
            }
            .environment(m)
        }
    }

    @Test("Each change is shown at once, also the first one and after the environment changed", arguments: [0, 2])
    func changes(ofEnvironment count: Int) throws {
        let kinds: [(String, @MainActor (ObservedPoints) -> AnyView)] = [
            ("framed", { AnyView(FramedCanvas(m: $0)) }),
            ("free", { AnyView(FreeCanvas(m: $0)) }),
            ("env", { _ in AnyView(EnvCanvas()) }),
            ("shape", { _ in AnyView(ShapeView()) }),
            ("geo", { AnyView(Geo(m: $0)) }),
            ("paused", { AnyView(Paused(m: $0)) }),
            ("pausedText", { AnyView(PausedText(m: $0)) }),
            ("timelineCanvas", { AnyView(TimelineCanvas(m: $0)) }),
            ("alert", { m in AnyView(Text(verbatim: "x").alert("t", isPresented: .constant(true)) { Button("b\(m.points)") {} } message: { Text(verbatim: "m\(m.points)") }) }),
            ("dialog", { m in AnyView(Text(verbatim: "x").confirmationDialog("t", isPresented: .constant(true)) { Button("b\(m.points)") {} }) }),
            ("inspector", { m in AnyView(Text(verbatim: "x").inspector(isPresented: .constant(true)) { Text(verbatim: "p\(m.points)") }) }),
            ("sheet", { m in AnyView(Text(verbatim: "x").sheet(isPresented: .constant(true)) { Text(verbatim: "p\(m.points)") }) }),
            ("popover", { m in AnyView(Text(verbatim: "x").popover(isPresented: .constant(true)) { Text(verbatim: "p\(m.points)") }) }),
            ("phase", { m in AnyView(PhaseAnimator([0]) { _ in Text(verbatim: "p\(m.points)") }) }),
            ("keyframe", { m in AnyView(KeyframeAnimator(initialValue: 0.0, trigger: 0) { _ in Text(verbatim: "p\(m.points)") } keyframes: { _ in KeyframeTrack { LinearKeyframe(1.0, duration: 1) } }) }),
            ("overlayPref", { m in AnyView(Text(verbatim: "x").overlayPreferenceValue(AddedPreference.self) { v in Text(verbatim: "p\(m.points + v)") }) }),
            ("backPref", { m in AnyView(Text(verbatim: "x").backgroundPreferenceValue(AddedPreference.self) { v in Text(verbatim: "p\(m.points + v)") }) }),
            ("relative", { m in AnyView(Text(verbatim: "x").containerRelativeFrame(.horizontal) { w, _ in w / MainActor.assumeIsolated { Double(m.points + 1) } }) }),
            ("visual", { m in AnyView(Text(verbatim: "x").visualEffect { c, _ in c.opacity(MainActor.assumeIsolated { 1 / Double(m.points + 1) }) }) }),
            ("list", { m in AnyView(List(0..<2, id: \.self) { _ in Text(verbatim: "p\(m.points)") }) }),
            ("table", { m in AnyView(Table([ObservedRow()]) { TableColumn("c") { _ in Text(verbatim: "p\(m.points)") } }) }),
            ("menu", { m in AnyView(Menu("x") { Button("b\(m.points)") {} }) }),
            ("context", { m in AnyView(Text(verbatim: "x").contextMenu { Button("b\(m.points)") {} }) }),
            ("toolbar", { m in AnyView(NavigationStack { Text(verbatim: "x").toolbar { Button("b\(m.points)") {} } }) }),
            ("fits", { m in AnyView(ViewThatFits { Text(verbatim: "p\(m.points)") }) }),
            ("scrollReader", { m in AnyView(ScrollViewReader { _ in Text(verbatim: "p\(m.points)") }) }),
            ("everyMinute", { m in AnyView(TimelineView(.everyMinute) { _ in Text(verbatim: "p\(m.points)") }) }),
            ("back", { AnyView(Back(m: $0)) }),
            ("lazy", { AnyView(Lazy(m: $0)) }),
        ]
        for (name, make) in kinds {
            let backend = MockBackend(autoFlush: true), m = ObservedPoints()
            backend.hasDisplay = true
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(Root(m: m, make: make))
            func button(_ title: String) throws -> WidgetHandle { try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first).handle }
            func shown() -> [WidgetProperties] {
                backend.findWidgets { _ in true }.sorted { $0.handle.rawValue < $1.handle.rawValue }.map(\.descriptor.properties)
            }
            for _ in 0..<count { backend.tap(try button("environment")) }
            for change in 1...3 {
                let before = shown()
                backend.tap(try button("change"))
                reconciler.flushIfNeeded()
                #expect(shown() != before, "\(name): change \(change)")
            }
            reconciler.unmount()
        }
    }
}
