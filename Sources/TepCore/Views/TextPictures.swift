// Images without a file of their own in a Text. Hosts show images among words from files.

import Foundation

/// An image made from data, or one that the app draws. A class, because each style of a text has room for one.
final class TextPicture: Hashable, @unchecked Sendable {
    private let data: Data?
    private let drawn: Image?
    let size: LayoutSize?

    init?(_ image: Image) {
        if let drawing = image.drawing {
            guard drawing.size.width > 0, drawing.size.height > 0 else { return nil }
            (data, drawn, size) = (nil, image, LayoutSize(width: Double(drawing.size.width), height: Double(drawing.size.height)))
        } else {
            guard case .data = image.source, let data = image.rawData, !data.isEmpty else { return nil }
            (self.data, drawn) = (data, nil)
            size = image.naturalSize.map { LayoutSize(width: Double($0.width), height: Double($0.height)) }
        }
    }

    static func == (one: TextPicture, other: TextPicture) -> Bool {
        one === other || one.data == other.data && one.size == other.size && one.drawn?.drawing === other.drawn?.drawing
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(data)
        hasher.combine(size?.width)
        hasher.combine(size?.height)
        hasher.combine(drawn?.drawing.map(ObjectIdentifier.init))
    }

    /// Nil if the platform can't draw a view, or nothing can be written.
    @MainActor
    func file(_ environment: EnvironmentValues) -> CanvasPictureFile? {
        if let data { return Self.file(of: data) }
        guard let drawn else { return nil }
        guard let draw = _ViewPictures.draw else {
            TepDiagnostics.report("A Text can't show an image that the app draws (Image(size:renderer:)) on this platform yet. It is left out.")
            return nil
        }
        // Twice as fine as the screen, for texts that are enlarged.
        let scale = max(Double(environment.displayScale), 2) * 2
        let content = AnyView(EnvironmentModifierView(content: drawn) { $0 = environment })
        guard let picture = draw(content, .unspecified, scale),
              let png = TepRasterImageEncoder.encodePNG(rgba: picture.rgba, width: picture.width, height: picture.height)
        else { return nil }
        return Self.file(of: png)
    }

    private final class Kept {
        weak var file: CanvasPictureFile?
        init(_ file: CanvasPictureFile) { self.file = file }
    }

    @MainActor private static var files: [Data: Kept] = [:]

    /// One file for the same picture, for as long as a text shows it.
    @MainActor
    private static func file(of data: Data) -> CanvasPictureFile? {
        if let file = files[data]?.file { return file }
        files = files.filter { $0.value.file != nil }
        guard let file = CanvasPictureFile(data) else { return nil }
        files[data] = Kept(file)
        return file
    }
}

extension TextPiece {
    /// Puts files in the place of pictures. The node keeps them for as long as it shows them.
    @MainActor
    static func resolvePictures(in pieces: inout [TextPiece], for node: ViewNode, _ environment: EnvironmentValues) {
        guard node.stateBackings[slot] != nil || pieces.contains(where: { $0.style.picture != nil }) else { return }
        var files: [CanvasPictureFile] = []
        for index in pieces.indices {
            guard let picture = pieces[index].style.picture else { continue }
            pieces[index].style.picture = nil
            if let file = picture.file(environment) {
                files.append(file)
                pieces[index].style.image = .filePath(file.path)
            } else {
                pieces[index].style.image = nil
                pieces[index].text = ""
            }
        }
        node.stateBackings[slot] = files.isEmpty ? nil : Files(files)
    }

    private static let slot = 113

    private final class Files {
        let files: [CanvasPictureFile]
        init(_ files: [CanvasPictureFile]) { self.files = files }
    }
}
