import Foundation
@testable import TepCore
import Testing

/// Every expectation is what SwiftUI draws on macOS 27.
@Suite("Levels of a style")
@MainActor
struct StyleLevelsTests {
    /// The color that a host gets for the only shape or text in a view.
    private func color(_ view: some View) -> ColorValue? {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        for record in backend.widgets.values {
            if record.descriptor.kind == .shape { return record.descriptor.properties.color }
            if record.descriptor.kind == .text { return record.descriptor.properties.foregroundColor }
        }
        return nil
    }

    private func part(_ color: ColorValue, _ opacity: Double) -> ColorValue {
        var color = color
        color.opacity *= opacity
        return color
    }

    @Test("Without a style around, the levels are the label colors, and hosts don't see that they are levels")
    func plain() {
        #expect(color(Rectangle().foregroundStyle(.secondary)) == .secondary)
        #expect(color(Rectangle().foregroundStyle(.tertiary)) == .tertiary)
        #expect(color(Rectangle().fill(.primary)) == .primary)
        #expect(color(VStack { Rectangle().foregroundStyle(.primary) }.foregroundStyle(.secondary)) == .primary)
        #expect(color(VStack { Rectangle().foregroundStyle(.secondary) }.foregroundStyle(Color.secondary)) == .secondary)
        #expect(color(VStack { Rectangle().foregroundStyle(.secondary) }.tint(.red)) == .secondary)
        #expect(color(Text("a").foregroundStyle(.secondary)) == .secondary)
    }

    @Test("In one style, the levels are weaker ones of it")
    func ofOneStyle() {
        let levels: [(HierarchicalShapeStyle, Double)] = [(.primary, 1), (.secondary, 0.5), (.tertiary, 0.25), (.quaternary, 0.18), (.quinary, 0.18)]
        for (style, opacity) in levels {
            #expect(color(VStack { Rectangle().foregroundStyle(style) }.foregroundStyle(.red)) == part(.red, opacity))
            #expect(color(VStack { Rectangle().fill(style) }.foregroundColor(.red)) == part(.red, opacity))
            #expect(color(VStack { Text("a").foregroundStyle(style) }.foregroundStyle(.red)) == part(.red, opacity))
        }
        #expect(color(Rectangle().fill(.secondary).foregroundStyle(.red)) == part(.red, 0.5))
        let weaker = color(Text("a").foregroundStyle(.secondary.opacity(0.5)).foregroundStyle(.red))
        #expect(weaker?.semantic == .red && abs((weaker?.opacity ?? 0) - 0.25) < 1e-9)
        #expect(color(VStack { VStack { Rectangle().foregroundStyle(.secondary) }.foregroundStyle(.tint) }.tint(.red)) == part(.red, 0.5))
        #expect(color(Text("\(Text("a").foregroundStyle(.secondary))").foregroundStyle(.red)) == part(.red, 0.5))
        // A color isn't a level, even if it has the same name.
        #expect(color(VStack { Rectangle().foregroundStyle(Color.secondary) }.foregroundStyle(.red)) == .secondary)
    }

    @Test("A level around doesn't change what the levels inside are of")
    func levelsInLevels() {
        func inside(_ style: HierarchicalShapeStyle) -> ColorValue? {
            color(VStack { VStack { Rectangle().foregroundStyle(style) }.foregroundStyle(.secondary) }.foregroundStyle(.red))
        }
        #expect(inside(.primary) == .red && inside(.secondary) == part(.red, 0.5) && inside(.tertiary) == part(.red, 0.25))
        #expect(color(VStack { VStack { Rectangle() }.foregroundStyle(.secondary) }.foregroundStyle(.red)) == part(.red, 0.5))
    }

    @Test("Several styles are the levels, the last one also for those after it")
    func ofSeveralStyles() {
        func inTwo(_ style: HierarchicalShapeStyle) -> ColorValue? { color(VStack { Rectangle().foregroundStyle(style) }.foregroundStyle(.red, .blue)) }
        func inThree(_ style: HierarchicalShapeStyle) -> ColorValue? { color(VStack { Rectangle().foregroundStyle(style) }.foregroundStyle(.red, .blue, .green)) }
        #expect(inTwo(.primary) == .red && inTwo(.secondary) == .blue && inTwo(.tertiary) == .blue && inTwo(.quinary) == .blue)
        #expect(inThree(.primary) == .red && inThree(.secondary) == .blue && inThree(.tertiary) == .green && inThree(.quinary) == .green)
        #expect(color(Rectangle().fill(.secondary).foregroundStyle(.red, .blue)) == .blue)
        #expect(color(VStack { VStack { Rectangle().foregroundStyle(.secondary) }.foregroundStyle(.orange) }.foregroundStyle(.red, .blue)) == part(.orange, 0.5))
        // A text's own style is of the first.
        #expect(color(VStack { Text("a").foregroundStyle(.secondary) }.foregroundStyle(.red, .blue)) == part(.red, 0.5))
        // Styles that are levels themselves are those around.
        #expect(color(VStack { VStack { Rectangle() }.foregroundStyle(.secondary, .primary) }.foregroundStyle(.red)) == part(.red, 0.5))
        #expect(color(VStack { VStack { Rectangle().foregroundStyle(.secondary) }.foregroundStyle(.secondary, .primary) }.foregroundStyle(.red)) == .red)
    }
}
