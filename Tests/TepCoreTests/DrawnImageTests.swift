import Foundation
import Testing
@testable import TepCore

// As measured on macOS.
@MainActor
@Suite("Images that the app draws")
struct DrawnImageTests {
    private static let bar = Image(size: CGSize(width: 40, height: 20), label: Text("Bar")) { context in
        context.fill(Path(CGRect(x: 0, y: 0, width: 60, height: 10)), with: .color(.red))
    }

    private func canvas(_ view: some View) throws -> WidgetProperties {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        return try #require(backend.findFirst(kind: .canvas)).descriptor.properties
    }

    @Test("It has its size, and is described as other images")
    func size() throws {
        let shown = try canvas(Self.bar)
        #expect(shown.frame?.width == 40 && shown.frame?.height == 20)
        #expect(shown.accessibilityLabel == "Bar")
        #expect(shown.canvasCommands?.isEmpty == false)
        #expect(try canvas(Image(size: CGSize(width: 4, height: 4)) { _ in }).accessibilityHidden == true)
        #expect(try canvas(Self.bar.frame(width: 80, height: 40)).frame?.width == 40, "a frame around it doesn't stretch it")
    }

    @Test("A resizable one is drawn at the size it is shown at")
    func resizable() throws {
        let shown = try canvas(Self.bar.resizable().frame(width: 80, height: 80))
        #expect(shown.frame?.width == 80 && shown.frame?.height == 80)
        #expect("\(shown.canvasCommands ?? [])" != "\(try canvas(Self.bar).canvasCommands ?? [])")
        for view in [AnyView(Self.bar.resizable().scaledToFit()), AnyView(Self.bar.resizable().aspectRatio(contentMode: .fit))] {
            let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
            #expect(backend.findWidgets { $0.descriptor.properties.aspectRatio == 2 }.count == 1)
            #expect(backend.findWidgets { $0.descriptor.properties.aspectRatioContentMode == "fit" }.count == 1)
            reconciler.unmount()
        }
    }

    @Test("On Android the frame around a fixed ratio is a widget of its own")
    func framedRatio() throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        backend.boxesFramesOfRatios = true
        reconciler.mount(Color.red.aspectRatio(2, contentMode: .fit).frame(width: 80, height: 80).background(.white))
        defer { reconciler.unmount() }
        let box = try #require(backend.findWidgets { $0.descriptor.properties.frame?.height == 80 }.first as MockBackend.WidgetRecord?).descriptor.properties
        #expect(box.aspectRatio == nil && box.backgroundColor != nil)
        let inside = try #require(backend.findWidgets { $0.descriptor.properties.aspectRatio == 2 }.first as MockBackend.WidgetRecord?).descriptor.properties
        #expect(inside.frame == nil)
        #expect(try canvas(Self.bar.accessibilityLabel("Mine")).accessibilityHidden != true)
    }

    @Test("A canvas draws it in its place, and knows its size")
    func inCanvas() {
        var context = GraphicsContext()
        #expect(context.resolve(Self.bar).size == CGSize(width: 40, height: 20))
        context.draw(Self.bar, at: CGPoint(x: 40, y: 40))
        #expect(!context.commands.isEmpty)
        var placed = GraphicsContext()
        placed.draw(Self.bar, in: CGRect(x: 20, y: 30, width: 40, height: 20))
        #expect("\(context.commands)" == "\(placed.commands)")
        let raster = Image(decorativeRGBA: Data(repeating: 255, count: 6 * 4 * 4), width: 6, height: 4, scale: 2)
        #expect(context.resolve(raster).size == CGSize(width: 3, height: 2))
    }
}
