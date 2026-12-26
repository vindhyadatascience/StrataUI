import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore
@testable import TepGTK

@MainActor
@Suite("Narrow and wide letters")
struct FontWidthTests {
    private func text(_ view: some View) throws -> WidgetProperties {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return try #require(backend.findFirst(kind: .text)).descriptor.properties
    }

    // As measured on macOS.
    @Test("The nearest fontWidth counts, more than the font's own, and also for fonts set inside")
    func widths() throws {
        func width(_ view: some View) throws -> Font.Width? { try text(view).font?.fontWidth }
        let title = Text("a").font(.title)
        #expect(try width(title) == nil && width(title.fontWidth(.condensed)) == .condensed)
        #expect(try width(Text("a").font(.title.width(.condensed))) == .condensed)
        #expect(try width(VStack { title }.fontWidth(.expanded)) == .expanded)
        #expect(try text(VStack { title }.fontWidth(.expanded)).font?.style == .title)
        #expect(try width(VStack { Text("a").font(.title.width(.condensed)) }.fontWidth(.expanded)) == .expanded)
        #expect(try width(VStack { title.fontWidth(.condensed) }.fontWidth(.expanded)) == .condensed)
        #expect(try width(VStack { VStack { title }.fontWidth(nil) }.fontWidth(.expanded)) == nil)
        #expect(try width(title.fontWidth(.condensed).fontWidth(.expanded)) == .condensed)
        #expect(try width(VStack { Text("a") }.fontWidth(.expanded).font(.title)) == .expanded)
    }

    @Test("fontDesign is for the fonts set inside too, but not for one with a design")
    func designs() throws {
        func design(_ view: some View) throws -> Font.Design? { try text(view).font?.design }
        #expect(try design(VStack { Text("a").font(.title) }.fontDesign(.serif)) == .serif)
        #expect(try design(VStack { Text("a").font(.title.monospaced()) }.fontDesign(.serif)) == .monospaced)
        #expect(try design(VStack { Text("a").fontDesign(.default) }.fontDesign(.serif)) == .default)
        #expect(try design(Text("a").font(.title).fontDesign(.serif)) == .serif)
        #expect(try design(HStack { Text("a") }.monospaced()) == .monospaced)
    }

    @Test("Parts of a text have their own, and hosts are told")
    func hosts() throws {
        let runs = try #require(try text(Text("a \(Text("b").fontWidth(.condensed)) \(Text("c").fontDesign(.serif))")).textRuns)
        #expect(runs.first { $0.text == "b" }?.fontWidth == .condensed && runs.first { $0.text == "c" }?.isSerif == true)
        #expect(runs.first?.fontWidth == nil && runs.first?.isSerif == nil)
        let wire = WireTextRun(runs.first { $0.text == "b" }!)
        #expect(wire.fontWidth == -0.25 && wire.isSerif == nil)
        for (width, name) in [(Font.Width.compressed, "extra-condensed"), (.condensed, "condensed"), (.standard, "normal"), (.expanded, "expanded")] {
            let css = GTK4StyleRenderer.cssRules(for: try text(Text("a").fontWidth(width)), handle: WidgetHandle(rawValue: 1), kind: .text)
            #expect(css.contains("font-stretch: \(name);"), "\(css)")
        }
        #expect(CanvasText([TextPiece(text: "a", style: TextStyle())], in: TextStyle()).isPlain)
        var narrow = TextStyle()
        narrow.width = .condensed
        #expect(!CanvasText([TextPiece(text: "a", style: narrow)], in: TextStyle()).isPlain)
    }
}
