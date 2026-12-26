import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Images without a file in a Text", .serialized)
struct TextPictureTests {
    private static let png = TepRasterImageEncoder.encodePNG(
        rgba: Data((0..<200).flatMap { _ in [255, 0, 0, 255] as [UInt8] }), width: 20, height: 10
    )!

    @Observable
    final class Model {
        var count = 0
        var isShown = true
    }

    struct Words: View {
        let model: Model
        var body: some View {
            if model.isShown { Text("\(model.count) of \(Image(data: TextPictureTests.png, scale: 2)) here") }
        }
    }

    private func path(_ backend: MockBackend) -> String? {
        backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.textRuns?.lazy.compactMap { run in
            if case .filePath(let path)? = run.image { path } else { nil }
        }.first
    }

    @Test("An image made from data has a file for as long as the text is shown")
    func data() throws {
        let model = Model(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Words(model: model))
        let first = try #require(path(backend))
        #expect(FileManager.default.contents(atPath: first) == Self.png)
        let size = backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.textRuns?.first(where: { $0.image != nil })?.imageSize
        #expect(size?.width == 10 && size?.height == 5)
        // A new text with the same picture keeps the file.
        model.count = 1
        reconciler.flushIfNeeded()
        #expect(path(backend) == first)
        model.isShown = false
        reconciler.flushIfNeeded()
        #expect(!FileManager.default.fileExists(atPath: first))
        reconciler.unmount()
    }

    @Test("It is shown alone too")
    func alone() {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Text(Image(data: Self.png, scale: 1)))
        #expect(path(backend) != nil)
        reconciler.unmount()
    }

    @Test("An image that the app draws is drawn for the text, and left out where views can't be drawn")
    func drawn() {
        let before = _ViewPictures.draw
        defer { _ViewPictures.draw = before }
        let bar = Image(size: CGSize(width: 40, height: 20)) { _ in }
        let words = Text("a \(bar) b")
        func shown() -> (String?, String?) {
            let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
            reconciler.mount(words)
            defer { reconciler.unmount() }
            return (self.path(backend), backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.text)
        }
        _ViewPictures.draw = { _, _, _ in _ViewPicture(rgba: Data(repeating: 255, count: 16), width: 2, height: 2) }
        #expect(shown().0 != nil)
        _ViewPictures.draw = nil
        let (path, text) = shown()
        #expect(path == nil && text == "a  b")
    }
}
