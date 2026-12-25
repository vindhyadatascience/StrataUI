import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Colors that are others in a dark theme")
struct DynamicColorTests {
    private let light = ColorValue.rgba(red: 1, green: 0, blue: 0), dark = ColorValue.rgba(red: 0, green: 0, blue: 1)
    private var both: Color { Color(light.inDarkTheme(dark)) }

    @Test("A color resolves to its dark one in a dark environment, with its opacity")
    func resolves() {
        var environment = EnvironmentValues()
        environment.colorScheme = .light
        #expect(both.resolve(in: environment).red == 1)
        environment.colorScheme = .dark
        #expect(both.resolve(in: environment).blue == 1 && both.resolve(in: environment).red == 0)
        #expect(both.opacity(0.5).opacity(0.5).resolve(in: environment).opacity == 0.25)
        #expect(both.mix(with: .white, by: 0.5).resolve(in: environment) == Color(red: 0.5, green: 0.5, blue: 1).resolve(in: environment))
        #expect(both != Color(light) && Color(light.inDarkTheme(light)) == Color(light))
    }

    @Test("Text, parts of text, backgrounds, shapes, gradients, canvases and tints change with the theme")
    func follows() throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        let color = both
        reconciler.mount(
            VStack {
                Text("one").foregroundStyle(color).background(color)
                Text("two \(Text("part").foregroundStyle(color))").foregroundStyle(.green)
                Rectangle().fill(color)
                Circle().fill(LinearGradient(colors: [color, .green], startPoint: .top, endPoint: .bottom))
                Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color)) }.frame(width: 10, height: 10)
                Button("three") {}.tint(color)
                Text("four").shadow(color: color, radius: 2)
                Text("five").foregroundStyle(.tint).tint(color)
            }
        )
        defer { reconciler.unmount() }
        /// All that the host was told, in which the other theme's color may not be.
        func colors() throws -> (reds: Int, blues: Int) {
            func count(_ value: ColorValue) -> Int {
                backend.widgets.values.reduce(0) { sum, widget in
                    let p = widget.descriptor.properties
                    let runs = (p.textRuns ?? []).flatMap { [$0.foregroundColor, $0.backgroundColor] }
                    let stops = (p.canvasCommands ?? []).flatMap { command -> [ColorValue?] in
                        switch command {
                        case .fill(_, let color): [color]
                        case .paint(_, let paint, _, _): paint.stops.map(\.color)
                        default: []
                        }
                    }
                    let own = [p.color, p.foregroundColor, p.backgroundColor, p.tintColor, p.shadowColor]
                    #expect((own + runs + stops).allSatisfy { $0?.needsPlace != true })
                    return sum + (own + runs + stops).filter { $0 == value }.count
                }
            }
            return (count(light), count(dark))
        }
        let before = try colors()
        #expect(before.reds >= 8 && before.blues == 0, "\(before)")
        reconciler.setColorScheme(.dark)
        let after = try colors()
        #expect(after.blues == before.reds && after.reds == 0, "\(after)")
        reconciler.setColorScheme(.light)
        #expect(try colors() == before)
    }

    @Test("A color of the asset catalog has its dark variant")
    func assets() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-colors-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let set = folder.appendingPathComponent("Assets.xcassets/Brand.colorset")
        try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
        try Data("""
            {"colors": [
              {"idiom": "universal", "color": {"color-space": "srgb", "components": {"red": "1.000", "green": "0.000", "blue": "0.000", "alpha": "1.000"}}},
              {"idiom": "universal", "appearances": [{"appearance": "luminosity", "value": "dark"}],
               "color": {"color-space": "srgb", "components": {"red": "0.000", "green": "0.000", "blue": "1.000", "alpha": "1.000"}}}
            ]}
            """.utf8).write(to: set.appendingPathComponent("Contents.json"))
        #expect(Color("Brand", bundle: try #require(Bundle(path: folder.path))) == both)
    }

    #if !canImport(AppKit) && !canImport(UIKit)
    @Test("UIColor and NSColor keep both colors on the way to a Color and back")
    func shims() {
        let ui = UIColor { $0.userInterfaceStyle == .dark ? .blue : .red }
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        #expect(Color(uiColor: ui).resolve(in: environment) == Color.blue.resolve(in: environment))
        #expect(Color(ui.withAlphaComponent(0.5)).resolve(in: environment).opacity == 0.5)
        #expect(UIColor(Color(uiColor: ui)) == ui)
        let ns = NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .systemBlue : .systemRed }
        #expect(Color(nsColor: ns).resolve(in: environment) == Color.blue.resolve(in: environment))
        #expect(NSColor(Color(nsColor: ns)) == ns)
        environment.colorScheme = .light
        #expect(Color(uiColor: ui).resolve(in: environment) == Color.red.resolve(in: environment))
    }
    #endif
}
