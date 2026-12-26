import Foundation
import Testing
@testable import TepCore

@Suite("Images of asset catalogs")
@MainActor
struct AssetImageTests {
    /// A folder with a catalog, for the time of a test.
    final class Assets {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-assets-\(UUID().uuidString)")
        var bundle: Bundle { Bundle(path: folder.path)! }

        deinit { try? FileManager.default.removeItem(at: folder) }

        func picture(_ path: String, _ side: Int, _ color: [UInt8]) throws {
            let pixels = Data((0..<side * side).flatMap { _ in color })
            let file = folder.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try #require(TepRasterImageEncoder.encodePNG(rgba: pixels, width: side, height: side, premultiplied: false)).write(to: file)
        }

        func set(_ name: String, _ images: [[String: Any]], _ properties: [String: Any] = [:]) throws {
            let file = folder.appendingPathComponent("Assets.xcassets/\(name).imageset/Contents.json")
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: ["images": images, "properties": properties] as [String: Any]).write(to: file)
        }
    }

    private func shown(_ view: some View, _ scheme: ColorScheme = .light) -> WidgetProperties? {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        reconciler.setColorScheme(scheme)
        return backend.findWidgets { $0.descriptor.kind == .image }.first?.descriptor.properties
    }

    private func file(_ properties: WidgetProperties?) -> String? {
        if case .filePath(let path) = properties?.imageSource { URL(fileURLWithPath: path).lastPathComponent } else { nil }
    }

    @Test("An image is found again after its folder has moved, and not after it is gone")
    func moved() throws {
        let assets = Assets(), manager = FileManager.default
        try assets.picture("Assets.xcassets/logo.imageset/logo.png", 10, [255, 0, 0, 255])
        try assets.set("logo", [["idiom": "universal", "filename": "logo.png"]])
        func path() -> String? { TepAssetCatalog.image(named: "logo", bundle: assets.bundle)?.light.path }
        #expect(path()?.hasSuffix("Assets.xcassets/logo.imageset/logo.png") == true)
        let catalog = assets.folder.appendingPathComponent("Assets.xcassets/logo.imageset"), other = assets.folder.appendingPathComponent("Assets/logo.imageset")
        try manager.createDirectory(at: other.deletingLastPathComponent(), withIntermediateDirectories: true)
        try manager.moveItem(at: catalog, to: other)
        #expect(path()?.hasSuffix("Assets/logo.imageset/logo.png") == true)
        try manager.removeItem(at: other)
        #expect(path() == nil)
    }

    @Test("The sharpest file is used, in the size that its scale gives it")
    func scales() throws {
        let assets = Assets()
        for scale in 1...3 { try assets.picture("Assets.xcassets/logo.imageset/logo\(scale).png", 10 * scale, [255, 0, 0, 255]) }
        try assets.set("logo", (1...3).map { ["idiom": "universal", "scale": "\($0)x", "filename": "logo\($0).png"] })
        let image = Image("logo", bundle: assets.bundle), properties = shown(image)
        #expect(file(properties) == "logo3.png" && properties?.imagePointWidth == 10 && properties?.imagePointHeight == 10)

        // Not all scales need a file, and one without a scale has a point for each pixel.
        try assets.picture("Assets.xcassets/half.imageset/half.png", 10, [255, 0, 0, 255])
        try assets.set("half", [["idiom": "universal", "scale": "1x"], ["idiom": "universal", "scale": "2x", "filename": "half.png"]])
        #expect(shown(Image("half", bundle: assets.bundle))?.imagePointWidth == 5)
        try assets.set("half", [["idiom": "universal", "filename": "half.png"]])
        // What was read of the catalog is forgotten when it changes.
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: assets.folder.path + "/Assets.xcassets/half.imageset/Contents.json"
        )
        #expect(shown(Image("half", bundle: assets.bundle))?.imagePointWidth == nil)

        try assets.picture("flat@2x.png", 10, [255, 0, 0, 255])
        let flat = Image("flat", bundle: assets.bundle)
        #expect(shown(flat)?.imagePointWidth == 5)
        // Also where it isn't a view of its own.
        var context = GraphicsContext()
        context.draw(flat, at: CGPoint(x: 10, y: 10))
        guard case .drawImage(_, let at, let size, _)? = context.commands.first else { throw CancellationError() }
        #expect(at == LayoutPoint(x: 7.5, y: 7.5) && size == LayoutSize(width: 5, height: 5))
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Text(flat))
        defer { reconciler.unmount() }
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.first?.descriptor.properties.textRuns?.first?.imageSize == size)
    }

    @Test("An image has another file in the dark, and is a template if the catalog or the view says so")
    func appearances() throws {
        let assets = Assets()
        try assets.picture("Assets.xcassets/logo.imageset/light.png", 4, [255, 0, 0, 255])
        try assets.picture("Assets.xcassets/logo.imageset/dark.png", 4, [0, 0, 255, 255])
        try assets.set("logo", [
            ["idiom": "universal", "filename": "light.png"],
            ["idiom": "universal", "filename": "dark.png", "appearances": [["appearance": "luminosity", "value": "dark"]]],
        ], ["template-rendering-intent": "template"])
        let image = Image("logo", bundle: assets.bundle)
        #expect(file(shown(image)) == "light.png" && file(shown(image, .dark)) == "dark.png")
        #expect(file(shown(image.environment(\.colorScheme, .dark))) == "dark.png")
        #expect(shown(image)?.isTemplateImage == true && shown(image.renderingMode(.original))?.isTemplateImage == nil)

        // In a text and in a canvas too.
        for (scheme, name) in [(ColorScheme.light, "light.png"), (.dark, "dark.png")] {
            for text in [Text(image), Text("A \(Text(image))")] {
                let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
                reconciler.mount(text.environment(\.colorScheme, scheme))
                let runs = backend.findFirst(kind: .text)?.descriptor.properties.textRuns ?? []
                guard case .filePath(let path)? = runs.compactMap(\.image).first else { throw CancellationError() }
                #expect(path.hasSuffix(name))
                reconciler.unmount()
            }
            var context = GraphicsContext()
            context.environment.colorScheme = scheme
            context.draw(image, in: CGRect(x: 0, y: 0, width: 5, height: 5))
            guard case .drawImage(let drawn, _, _, _)? = context.commands.first else { throw CancellationError() }
            #expect(drawn.hasSuffix(name))
            #expect(context.resolve(image).size == CGSize(width: 4, height: 4))
        }

        let plain = Image(decorativeRGBA: Data(repeating: 255, count: 16), width: 2, height: 2)
        #expect(shown(plain)?.isTemplateImage == nil && shown(plain.renderingMode(.template))?.isTemplateImage == true)
        #expect(shown(Image(systemName: "star").renderingMode(.template))?.isTemplateImage == nil, "a symbol is one already")
    }
}
