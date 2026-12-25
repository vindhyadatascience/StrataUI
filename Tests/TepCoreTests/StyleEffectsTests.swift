import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Shadows and gradients of a style, and sizes of a text")
struct StyleEffectsTests {
    private func shown(_ view: some View, _ kind: WidgetKind) -> [WidgetProperties] {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { view })
        return withExtendedLifetime(reconciler) { backend.findWidgets { $0.descriptor.kind == kind }.map(\.descriptor.properties) }
    }

    @Test("A color without a shadow stays a box of the host")
    func plain() {
        #expect(shown(Rectangle().fill(Color.blue), .shape).count == 1)
        #expect(shown(Rectangle().fill(Color.blue), .canvas).isEmpty)
    }

    @Test("A color's gradient is as macOS has it")
    func gradients() throws {
        func parts(_ color: Color) -> [[Double]] {
            (color.gradient.paint?.stops ?? []).map { [$0.color.red, $0.color.green, $0.color.blue] }
        }
        func isNear(_ a: [Double], _ b: [Double]) -> Bool { zip(a, b).allSatisfy { abs($0 - $1) < 0.03 } }
        let middle = parts(Color(red: 0.2, green: 0.4, blue: 0.6))
        try #require(middle.count == 4)
        #expect(isNear(middle[0], [0.376, 0.557, 0.729]) && isNear(middle[1], [0.298, 0.486, 0.675]))
        #expect(isNear(middle[2], [0.2, 0.4, 0.6]) && middle[2] == middle[3])
        let light = parts(Color(red: 0.7, green: 0.9, blue: 0.7))
        try #require(light.count == 4)
        #expect(light[0] == light[1] && isNear(light[3], [0.604, 0.82, 0.604]))
    }

    @Test("A color that only the host knows gets light on it")
    func sheen() {
        let paint = Color.accentColor.gradient.paint
        #expect(paint?.hasSheen == true && paint?.stops.count == 1)
        let outline = Path(CGRect(x: 0, y: 0, width: 10, height: 10)).elements
        #expect(paint?.commands(outline, placed: .color(.accentColor)).count == 2)
    }

    @Test("A text has the shadow of its style, unless it has one of its own")
    func texts() {
        let style = Color.white.shadow(.drop(color: .black, radius: 3, x: 1, y: 2))
        let plain = shown(Text("a").foregroundStyle(style), .text).first
        #expect(plain?.shadowRadius == 3 && plain?.shadowX == 1 && plain?.shadowY == 2 && plain?.foregroundColor == .white)
        #expect(shown(Text("a").foregroundStyle(style).shadow(radius: 7), .text).first?.shadowRadius == 7)
        #expect(shown(VStack { Text("a") }.foregroundStyle(style), .text).first?.shadowRadius == 3)
    }

    @Test("A secondary part of a text is smaller")
    func scale() {
        let whole = shown(Text("a").font(.system(size: 28)).textScale(.secondary), .text).first
        #expect(whole?.font?.pointSize == 21.55)
        #expect(shown(Text("a").font(.system(size: 28)).textScale(.secondary, isEnabled: false), .text).first?.font?.pointSize == 28)
        let parts = shown((Text("12") + Text("km").textScale(.secondary)).font(.system(size: 40)), .text).first
        #expect(parts?.font?.pointSize == 40)
        #expect(parts?.textRuns?.map(\.pointSize) == [nil, 27.28])
        let all = shown((Text("12").font(.system(size: 28)) + Text("km")).font(.system(size: 40)).textScale(.secondary), .text).first
        #expect(all?.font?.pointSize == 27.28)
        #expect(all?.textRuns?.map(\.pointSize) == [21.55, nil])
    }

    @Test("A host without layers draws the color, without the shadow")
    func withoutLayers() {
        let paint = Color(red: 0, green: 0, blue: 1).opacity(0.5).shadow(.drop(radius: 4)).shadow(.inner(radius: 4)).paint
        let outline = Path(CGRect(x: 0, y: 0, width: 10, height: 10)).elements
        let commands = paint?.commands(outline, placed: .color(paint?.stops.first?.color ?? .primary)) ?? []
        #expect(commands.count > 10)
        #expect(CanvasDrawCommand.withoutLayers(commands).count == 1)
    }

    @Test("A shadow in the tint of the app gets its real color")
    func tints() {
        let path = Path(CGRect(x: 0, y: 0, width: 10, height: 10)), red = Color(red: 1, green: 0, blue: 0)
        let shapes = shown(path.fill(Color.white.shadow(.drop(color: Color(ColorValue.tint), radius: 4))).tint(red), .canvas)
        let colors = shapes.flatMap { $0.canvasCommands ?? [] }.compactMap { command -> ColorValue? in
            if case .layer(let layer) = command { layer.effects?.first?.color } else { nil }
        }
        #expect(colors.map(\.red) == [1] && colors.map(\.blue) == [0] && colors.map(\.isTint) == [false])
    }
}
