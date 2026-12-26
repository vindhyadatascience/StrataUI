import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Content transitions of texts")
struct TextChangeTests {
    @Observable final class Model { var number = 1289 }

    /// A number whose frames come when the test asks for them.
    @MainActor private final class Scene {
        let backend = MockBackend(autoFlush: true), model = Model()
        let reconciler: Reconciler
        var time = 100.0

        init<V: View>(_ view: @escaping (Text, Model) -> V) {
            reconciler = Reconciler(backend: backend)
            reconciler.animator.isAutomatic = false
            reconciler.animator.clock = { [unowned self] in self.time }
            reconciler.mount(Number(model: model, changed: view))
        }

        func change(to number: Int, _ animation: Animation? = .linear(duration: 1)) {
            withAnimation(animation) { model.number = number }
            reconciler.flushIfNeeded()
        }

        /// What is drawn then, or nil when it is the platform's own text.
        func at(_ seconds: Double) -> [Drawn]? {
            time = 100 + seconds
            reconciler.animator.showFrame()
            return drawn
        }

        struct Drawn: Equatable { var text: String, x: Double, y: Double, opacity: Double }

        var drawn: [Drawn]? {
            guard let canvas = backend.findWidgets(where: { $0.descriptor.kind == .canvas }).first else { return nil }
            var place = CGPoint.zero, saved: [CGPoint] = [], drawn: [Drawn] = []
            for command in canvas.descriptor.properties.canvasCommands ?? [] {
                switch command {
                case .save: saved.append(place)
                case .restore: place = saved.popLast() ?? .zero
                case .translate(let x, let y): place = CGPoint(x: place.x + x, y: place.y + y)
                case .styledText(let text, let at, _):
                    drawn.append(Drawn(
                        text: text.string, x: Double(place.x + at.x), y: Double(place.y + at.y), opacity: text.runs.first?.color.opacity ?? 1))
                case .drawText(let text, let at, let color, _, _, _):
                    drawn.append(Drawn(text: text, x: Double(place.x + at.x), y: Double(place.y + at.y), opacity: color.opacity))
                default: break
                }
            }
            return drawn
        }
        var plain: String? { backend.findWidgets(where: { $0.descriptor.kind == .text && $0.descriptor.properties.opacity != 0 }).first?.descriptor.properties.text }
        var isMoving: Bool { reconciler.animator.isRunning }
    }

    private struct Number<Changed: View>: View {
        let model: Model
        let changed: (Text, Model) -> Changed
        var body: some View { changed(Text(verbatim: "\(model.number)"), model) }
    }

    private func opacity(_ drawn: [Scene.Drawn]?, _ text: String) -> [Double] {
        (drawn ?? []).filter { $0.text == text }.map { ($0.opacity * 100).rounded() / 100 }
    }

    @Test("Under an animation a text fades into the next one, and is the platform's own after it")
    func fades() {
        let scene = Scene { text, _ in text.contentTransition(.opacity) }
        defer { scene.reconciler.unmount() }
        #expect(scene.plain == "1289" && scene.drawn == nil && !scene.isMoving)
        scene.change(to: 1312)
        let early = scene.at(0.25)
        #expect(opacity(early, "8") == [0.75] && opacity(early, "3") == [0.25])
        #expect(opacity(early, "1") == [0.75, 0.25, 0.25], "also what both have")
        #expect(scene.at(1.1) == nil && scene.plain == "1312" && !scene.isMoving)
        scene.change(to: 5, nil)
        #expect(scene.drawn == nil && scene.plain == "5" && !scene.isMoving, "without an animation")
    }

    @Test("With interpolate, what both begin with stays")
    func interpolates() {
        let scene = Scene { text, _ in text.contentTransition(.interpolate) }
        defer { scene.reconciler.unmount() }
        scene.change(to: 1312)
        let half = scene.at(0.5)
        #expect(opacity(half, "1") == [1, 0.5] && opacity(half, "9") == [0.5])
    }

    @Test("Digits roll one after the other, upwards for a larger number")
    func rolls() throws {
        let scene = Scene { text, model in text.contentTransition(.numericText(value: Double(model.number))) }
        defer { scene.reconciler.unmount() }
        scene.change(to: 1312)
        let early = try #require(scene.at(0.15)), rest = try #require(early.first { $0.text == "1" }?.y)
        let (two, three) = (try #require(early.first { $0.text == "2" }), try #require(early.first { $0.text == "3" }))
        #expect(two.y < rest && three.y > rest, "2 goes up, and 3 comes from below")
        #expect(opacity(early, "2")[0] == 0.5 && opacity(early, "8")[0] > 0.5, "8 is later")
        #expect(scene.at(1.1) == nil && scene.plain == "1312")

        scene.change(to: 1200)
        let back = try #require(scene.at(1.25)), gone = try #require(back.first { $0.text == "3" })
        #expect(gone.y > rest, "down again")
    }

    @Test("The end that two numbers share slides, and the view grows with it")
    func slides() throws {
        let scene = Scene { text, _ in text.contentTransition(.numericText()) }
        defer { scene.reconciler.unmount() }
        scene.model.number = 1312
        scene.reconciler.flushIfNeeded()
        scene.change(to: 10312)
        func x(_ drawn: [Scene.Drawn]?) throws -> Double { try #require(drawn?.first { $0.text == "3" }?.x) }
        func width() -> Double? {
            scene.backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.frame?.width.map { Double($0) }
        }
        let (start, before) = (try x(scene.at(0)), width()), (half, middle) = (try x(scene.at(0.5)), width()), end = try x(scene.at(0.999))
        #expect(start < half && half < end && abs(half - (start + end) / 2) < 0.1)
        #expect(opacity(scene.drawn, "3") == [1])
        #expect(try #require(before) < #require(middle))
    }

    @Test("With less motion, or as identity, it changes at once, and the case of the old text stays")
    func still() {
        let calm = Scene { text, _ in text.contentTransition(.numericText()).environment(\.accessibilityReduceMotion, true) }
        calm.change(to: 7)
        #expect(calm.plain == "7" && !calm.isMoving)
        calm.reconciler.unmount()
        let plain = Scene { text, _ in text.contentTransition(.identity) }
        plain.change(to: 7)
        #expect(plain.plain == "7" && plain.drawn == nil)
        plain.reconciler.unmount()
        let cased = Scene { _, model in Text(verbatim: model.number == 7 ? "seven" : "none").textCase(.uppercase).contentTransition(.opacity) }
        cased.change(to: 7)
        #expect(opacity(cased.at(0.5), "S") == [0.5] && opacity(cased.at(0.5), "O") == [0.5])
        cased.reconciler.unmount()
    }
}
