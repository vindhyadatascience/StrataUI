import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Symbol effects")
struct SymbolEffectTests {
    @Observable final class Model {
        var count = 0
        var isActive = false
    }

    /// A symbol whose frames come when the test asks for them.
    @MainActor private final class Scene {
        let backend = MockBackend(autoFlush: true), model = Model()
        let reconciler: Reconciler
        var time = 100.0

        init<V: View>(_ view: (Model) -> V) {
            reconciler = Reconciler(backend: backend)
            reconciler.animator.isAutomatic = false
            reconciler.animator.clock = { [unowned self] in self.time }
            reconciler.mount(view(model))
        }

        func at(_ seconds: Double) -> WidgetProperties? {
            time = 100 + seconds
            reconciler.animator.showFrame()
            return image
        }
        var image: WidgetProperties? { backend.findWidgets(where: { $0.descriptor.kind == .image }).first?.descriptor.properties }
        var isMoving: Bool { reconciler.animator.isRunning }
    }

    private struct Star<Effected: View>: View {
        let model: Model
        let effect: (Image, Model) -> Effected
        var body: some View { effect(Image(systemName: "star"), model) }
    }

    private func isNear(_ a: Double?, _ b: Double, _ way: Double = 0.02) -> Bool { a.map { abs($0 - b) <= way } ?? false }

    @Test("A bounce runs once when its value changes, not when it appears")
    func bounce() {
        let scene = Scene { Star(model: $0) { $0.symbolEffect(.bounce, value: $1.count) } }
        defer { scene.reconciler.unmount() }
        #expect(!scene.isMoving && isNear(scene.image?.scaleX ?? 1, 1))
        scene.model.count = 1
        scene.reconciler.flushIfNeeded()
        #expect(scene.isMoving)
        #expect(isNear(scene.at(0.16)?.scaleX, 1.18) && isNear(scene.at(0.43)?.scaleX, 0.91))
        #expect(isNear(scene.at(0.8)?.scaleX ?? 1, 1) && !scene.isMoving)
        scene.model.count = 2
        scene.reconciler.flushIfNeeded()
        #expect(isNear(scene.at(0.96)?.scaleX, 1.18), "again")
    }

    @Test("A pulse goes on while it is active, and ends without a jump")
    func pulse() {
        let scene = Scene { Star(model: $0) { $0.symbolEffect(.pulse, isActive: $1.isActive) } }
        defer { scene.reconciler.unmount() }
        #expect(!scene.isMoving)
        scene.model.isActive = true
        scene.reconciler.flushIfNeeded()
        #expect(isNear(scene.at(1)?.opacity, 0.25) && isNear(scene.at(2)?.opacity ?? 1, 1) && isNear(scene.at(3)?.opacity, 0.25))
        scene.model.isActive = false
        scene.reconciler.flushIfNeeded()
        #expect(isNear(scene.image?.opacity, 0.25) && isNear(scene.at(3.15)?.opacity, 0.625, 0.05))
        #expect(isNear(scene.at(3.4)?.opacity ?? 1, 1) && !scene.isMoving)
    }

    @Test("Active states stay, and disappear and appear both hide the symbol")
    func states() {
        for (effect, scale, opacity) in [(SymbolEffectDescriptor.scale.up, 1.26, 1.0), (.scale.down, 0.52, 1), (.scale, 1, 1), (.disappear, 0.85, 0), (.appear, 0.85, 0)] {
            let scene = Scene { Star(model: $0) { $0.symbolEffect(effect, isActive: $1.isActive) } }
            scene.model.isActive = true
            scene.reconciler.flushIfNeeded()
            let look = scene.at(0.3)
            #expect(isNear(look?.scaleX ?? 1, scale) && isNear(look?.opacity ?? 1, opacity) && !scene.isMoving)
            scene.model.isActive = false
            scene.reconciler.flushIfNeeded()
            #expect(isNear(scene.at(0.6)?.opacity ?? 1, 1) && isNear(scene.image?.scaleX ?? 1, 1))
            scene.reconciler.unmount()
        }
        let hidden = Scene { Star(model: $0) { image, _ in image.symbolEffect(.disappear) } }
        #expect(isNear(hidden.image?.opacity, 0) && !hidden.isMoving, "at once when it is there from the start")
        hidden.reconciler.unmount()
    }

    @Test("Rounds repeat as often, as fast and with the pauses that the options say")
    func options() {
        let turn = SymbolEffectDescriptor.rotate, wait = SymbolEffectOptions.repeat(.periodic(2, delay: 0.5))
        let scene = Scene { Star(model: $0) { $0.symbolEffect(turn.counterClockwise, options: wait.speed(2), value: $1.count) } }
        defer { scene.reconciler.unmount() }
        scene.model.count = 1
        scene.reconciler.flushIfNeeded()
        #expect(isNear(scene.at(0.26)?.rotationDegrees, -174, 1))
        #expect(isNear(scene.at(1.2)?.rotationDegrees ?? 0, 0) && scene.isMoving, "it waits")
        #expect(isNear(scene.at(1.76)?.rotationDegrees, -174, 1))
        _ = scene.at(3.1)
        #expect(!scene.isMoving)
    }

    @Test("Symbols anywhere inside move, by the size of their font, but texts and other images don't")
    func inside() {
        let scene = Scene { model in
            Star(model: model) { image, model in
                HStack {
                    image.font(.system(size: 100))
                    Text("Star")
                }
                .symbolEffect(.wiggle.up, value: model.count)
            }
        }
        defer { scene.reconciler.unmount() }
        scene.model.count = 1
        scene.reconciler.flushIfNeeded()
        #expect(isNear(scene.at(0.16)?.offsetY, -5.8, 0.4))
        let text = scene.backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties
        #expect(text?.offsetY ?? 0 == 0)
    }

    @Test("What is around the effect stays, and removed effects do nothing")
    func around() {
        let scene = Scene { Star(model: $0) { $0.symbolEffectsRemoved().symbolEffect(.pulse) .opacity($1.isActive ? 0.5 : 1) } }
        #expect(!scene.isMoving)
        scene.reconciler.unmount()
        let still = Scene { Star(model: $0) { $0.symbolEffect(.rotate).environment(\.accessibilityReduceMotion, $1.isActive == false) } }
        #expect(!still.isMoving, "with less motion")
        still.reconciler.unmount()
    }

    @Test("A symbol gives way to the next one, also without an animation")
    func replacement() {
        func name(_ scene: Scene) -> String? { scene.image?.systemImage }
        func swapped(_ transition: ContentTransition) -> Scene {
            let scene = Scene { Star(model: $0) { _, model in
                Image(systemName: model.isActive ? "pause" : "play").contentTransition(transition)
            } }
            #expect(name(scene) == "play" && !scene.isMoving)
            scene.model.isActive = true
            scene.reconciler.flushIfNeeded()
            return scene
        }
        let scene = swapped(.symbolEffect(.replace))
        #expect(name(scene) == "play")
        #expect(isNear(scene.at(0.19)?.scaleX, 0.72, 0.04) && name(scene) == "play")
        #expect(isNear(scene.at(0.35)?.scaleX, 0.86, 0.04) && name(scene) == "pause")
        #expect(isNear(scene.at(0.5)?.scaleX ?? 1, 1) && name(scene) == "pause" && !scene.isMoving)
        scene.reconciler.unmount()

        let up = swapped(.symbolEffect(.replace.upUp))
        #expect(isNear(up.at(0.23)?.opacity, 0.34, 0.05) && name(up) == "play")
        up.reconciler.unmount()
        let off = swapped(.symbolEffect(.replace.offUp, options: .speed(2)))
        #expect(name(off) == "pause" && isNear(off.at(0.06)?.opacity, 0.5))
        _ = off.at(0.13)
        #expect(!off.isMoving)
        off.reconciler.unmount()
        let plain = swapped(.identity)
        #expect(name(plain) == "pause" && !plain.isMoving)
        plain.reconciler.unmount()
    }
}
