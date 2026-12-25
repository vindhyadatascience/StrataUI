import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Layers of a canvas")
struct CanvasLayersTests {
    private let box = Path(CGRect(x: 0, y: 0, width: 10, height: 10))

    private func layers(_ commands: [CanvasDrawCommand]) -> [CanvasLayer] {
        commands.compactMap { if case .layer(let layer) = $0 { layer } else { nil } }
    }

    @Test("What needs no layer is drawn without one")
    func plain() {
        var context = GraphicsContext()
        context.opacity = 0.5
        context.fill(box, with: .color(.red))
        context.drawLayer { $0.fill(box, with: .color(.red)) }
        #expect(layers(context.commands).map(\.opacity) == [0.5])
        #expect(context.commands.filter { $0 == .endLayer }.count == 1)
    }

    @Test("Filters are in the coordinates they were added in, the last one first")
    func filters() {
        var context = GraphicsContext()
        context.scaleBy(x: 2, y: 2)
        context.rotate(by: .degrees(90))
        context.addFilter(.shadow(color: .red, radius: 3, x: 10, y: 0))
        context.addFilter(.blur(radius: 5))
        context.scaleBy(x: 4, y: 4)
        context.fill(box, with: .color(.red))
        let effects = layers(context.commands).first?.effects ?? []
        guard effects.count == 2, case .blur(let radius) = effects[0], case .shadow(let shadow) = effects[1] else {
            Issue.record("\(effects)")
            return
        }
        #expect(abs(radius - 10) < 1e-9)
        #expect(abs(shadow.radius - 6) < 1e-9 && abs(shadow.x) < 1e-9 && abs(shadow.y - 20) < 1e-9)
        #expect(abs(layers(context.commands)[0].margin - (30 + 18 + 20)) < 1e-6)
    }

    @Test("A copy of a context doesn't change the one it is of")
    func copies() {
        let context = GraphicsContext()
        var copy = context
        copy.blendMode = .multiply
        copy.addFilter(.grayscale(1))
        copy.fill(box, with: .color(.red))
        context.fill(box, with: .color(.red))
        #expect(layers(context.commands).map(\.blendMode) == ["multiply"])
        #expect(context.blendMode == .normal)
    }

    @Test("Clips tell what is left, in the coordinates of now")
    func bounds() {
        var context = GraphicsContext()
        context._bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        context.clip(to: Path(ellipseIn: CGRect(x: 30, y: 30, width: 40, height: 40)))
        context.translateBy(x: 5, y: 5)
        #expect(context.clipBoundingRect == CGRect(x: 25, y: 25, width: 40, height: 40))
        context.clip(to: box, options: .inverse)
        #expect(context.clipBoundingRect == CGRect(x: 25, y: 25, width: 40, height: 40))
    }

    @Test("A host without layers gets what it can draw, and no mask as a picture")
    func withoutLayers() {
        var context = GraphicsContext()
        context.clip(to: Path(ellipseIn: CGRect(x: 0, y: 0, width: 40, height: 40)))
        context.clipToLayer { $0.fill(box, with: .color(.green)) }
        context.fill(box, with: .color(.red))
        let left = CanvasDrawCommand.withoutLayers(context.commands)
        #expect(layers(left).isEmpty && !left.contains(.endLayer))
        #expect(left.contains { if case .clip = $0 { true } else { false } })
        #expect(left.filter { if case .fill = $0 { true } else if case .paint = $0 { true } else { false } }.count == 1)
    }

    @Test("The commands survive the way to another process")
    func coding() throws {
        var context = GraphicsContext()
        context.blendMode = .screen
        context.addFilter(.alphaThreshold(min: 0.5, color: .red))
        context.addFilter(.colorMatrix(ColorMatrix()))
        context.clip(to: Path(ellipseIn: CGRect(x: 0, y: 0, width: 4, height: 4)), options: .inverse)
        context.fill(box, with: .color(.red))
        let read = try JSONDecoder().decode([CanvasDrawCommand].self, from: JSONEncoder().encode(context.commands))
        #expect(read == context.commands)
    }
}
