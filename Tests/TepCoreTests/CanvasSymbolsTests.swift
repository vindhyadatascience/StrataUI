import Foundation
import Observation
import Testing
@testable import TepCore

@Observable @MainActor
private final class Tint { var isBlue = false }

@Suite("Views as symbols of a Canvas")
@MainActor
struct CanvasSymbolsTests {
    /// Draws each view as 68 x 58 points: 20 x 10 with the room around it. Only that part has a color.
    private func withPictures(_ body: (_ count: () -> Int) throws -> Void) rethrows {
        let before = _ViewPictures.draw
        defer { _ViewPictures.draw = before }
        var count = 0
        _ViewPictures.draw = { view, _, scale in
            count += 1
            let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
            reconciler.mount(view)
            reconciler.unmount()
            let width = Int(68 * scale), height = Int(58 * scale), edge = Int(24 * scale)
            var rgba = Data(count: width * height * 4)
            for y in edge..<height - edge { for x in edge..<width - edge { rgba[(y * width + x) * 4 + 3] = 255 } }
            return _ViewPicture(rgba: rgba, width: width, height: height)
        }
        try body { count }
    }

    private struct Image {
        var name: String, at: LayoutPoint, size: LayoutSize?
    }

    private func images(_ backend: MockBackend) -> [Image] {
        backend.findWidgets { $0.descriptor.properties.canvasCommands != nil }.flatMap { $0.descriptor.properties.canvasCommands ?? [] }.compactMap {
            if case .drawImage(let name, let at, let size, anchor: _) = $0 { Image(name: name, at: at, size: size) } else { nil }
        }
    }

    @Test("A symbol is found by its tag, and drawn where the app puts it")
    func places() throws {
        try withPictures { count in
            var sizes: [CGSize?] = []
            let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.mount(Canvas { context, _ in
                sizes = [context.resolveSymbol(id: 1)?.size, context.resolveSymbol(id: 2)?.size, context.resolveSymbol(id: "a")?.size, context.resolveSymbol(id: 9)?.size]
                guard let symbol = context.resolveSymbol(id: 1) else { return }
                context.draw(symbol, at: CGPoint(x: 100, y: 50))
                context.draw(symbol, at: .zero, anchor: .topLeading)
                context.draw(symbol, in: CGRect(x: 10, y: 20, width: 40, height: 40))
            } symbols: {
                Text(verbatim: "one").tag(1)
                Text(verbatim: "two").tag(Optional(2)).padding(2)
                ForEach(["a"], id: \.self) { Text(verbatim: $0) }
            }.frame(width: 200, height: 100))
            let size = CGSize(width: 20, height: 10)
            #expect(sizes == [size, size, size, nil])
            let drawn = images(backend)
            #expect(drawn.map(\.at) == [LayoutPoint(x: 90, y: 45), LayoutPoint(x: 0, y: 0), LayoutPoint(x: 10, y: 20)])
            #expect(drawn.map(\.size) == [LayoutSize(width: 20, height: 10), LayoutSize(width: 20, height: 10), LayoutSize(width: 40, height: 40)])
            #expect(drawn.allSatisfy { FileManager.default.fileExists(atPath: $0.name) })
            #expect(drawn[0].name == drawn[1].name && drawn[2].name != drawn[0].name, "a larger one is as sharp")
            #expect(count() == 4)
            let files = Set(drawn.map(\.name))
            reconciler.unmount()
            #expect(!files.contains { FileManager.default.fileExists(atPath: $0) }, "the files are left behind")
        }
    }

    @Test("A symbol is drawn again only when it has changed")
    func changes() throws {
        struct Marker: View {
            let tint: Tint
            var body: some View { (tint.isBlue ? Color.blue : .red).frame(width: 20, height: 10) }
        }
        struct Root: View {
            let tint: Tint
            @State private var x = 0.0
            var body: some View {
                VStack {
                    Button("Move") { x += 1 }
                    let place = x
                    Canvas { context, _ in
                        if let symbol = context.resolveSymbol(id: 0) { context.draw(symbol, at: CGPoint(x: place, y: 0), anchor: .topLeading) }
                    } symbols: { Marker(tint: tint).tag(0) }.frame(width: 50, height: 50)
                }
            }
        }
        try withPictures { count in
            let tint = Tint(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.mount(Root(tint: tint))
            let first = try #require(images(backend).first)
            let button = try #require(backend.findWidgets { $0.descriptor.kind == .button }.first)
            backend.tap(button.handle)
            reconciler.flushIfNeeded()
            let moved = try #require(images(backend).first)
            #expect(moved.at.x == 1 && moved.name == first.name && count() == 1)
            tint.isBlue = true
            reconciler.flushIfNeeded()
            let blue = try #require(images(backend).first)
            #expect(blue.name != first.name && count() == 2)
            reconciler.unmount()
        }
    }

    @Test("Without a host that draws views there are no symbols, and an image made of data is a file")
    func otherPictures() throws {
        let before = _ViewPictures.draw
        defer { _ViewPictures.draw = before }
        _ViewPictures.draw = nil
        let data = Data([1, 2, 3])
        var hasSymbol = true
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Canvas { context, size in
            hasSymbol = context.resolveSymbol(id: 0) != nil
            context.draw(TepCore.Image(data: data), in: CGRect(origin: .zero, size: size))
        } symbols: { Text(verbatim: "x").tag(0) }.frame(width: 10, height: 10))
        #expect(!hasSymbol)
        let image = try #require(images(backend).first)
        #expect(try Data(contentsOf: URL(fileURLWithPath: image.name)) == data)
        reconciler.unmount()
        #expect(!FileManager.default.fileExists(atPath: image.name))
    }

    @Test("A layout is laid out again when an object that it reads changes")
    func layouts() throws {
        struct Diagonal: Layout {
            let tint: Tint
            func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize { CGSize(width: 100, height: 100) }
            func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
                let place = MainActor.assumeIsolated { tint.isBlue } ? 50.0 : 10.0
                for view in subviews { view.place(at: CGPoint(x: place, y: place), anchor: .topLeading, proposal: .unspecified) }
            }
        }
        let tint = Tint(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Diagonal(tint: tint) { Text(verbatim: "here") })
        reconciler.flushIfNeeded()
        func place() -> Double? { backend.findWidgets { $0.descriptor.properties.offsetY != nil }.first?.descriptor.properties.offsetY }
        #expect(place() == 10)
        tint.isBlue = true
        reconciler.flushIfNeeded()
        #expect(place() == 50)
        reconciler.unmount()
    }
}
