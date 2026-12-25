// Pictures of views, which a backend draws off screen.

import Foundation

/// The pixels of a view: red, green, blue and alpha (not premultiplied), 4 bytes each.
public struct _ViewPicture: Sendable {
    public let rgba: Data
    public let width: Int
    public let height: Int

    public init(rgba: Data, width: Int, height: Int) {
        self.rgba = rgba
        self.width = width
        self.height = height
    }
}

/// How the running backend draws a view off screen. Nil if it can't.
@MainActor
public enum _ViewPictures {
    public static var draw: ((AnyView, _ proposedSize: ProposedViewSize, _ scale: Double) -> _ViewPicture?)?
}

/// Draws a view into an image. The images are nil on platforms that can't draw off screen yet,
/// and for a view without a size.
@MainActor
public final class ImageRenderer<Content: View>: ObservableObject {
    public var content: Content
    public var proposedSize: ProposedViewSize = .unspecified
    public var scale: CGFloat = 1.0
    public var isOpaque: Bool = false
    public var colorMode: ColorRenderingMode = .nonLinear

    public init(content: Content) {
        self.content = content
    }

    private var picture: _ViewPicture? {
        guard let draw = _ViewPictures.draw else {
            TepDiagnostics.report("ImageRenderer can't draw on this platform yet. Its images are nil.")
            return nil
        }
        guard let picture = draw(AnyView(content), proposedSize, max(Double(scale), 0.01)) else { return nil }
        guard isOpaque else { return picture }
        // On black, as Apple's.
        var rgba = [UInt8](picture.rgba)
        for pixel in stride(from: 0, to: rgba.count - 3, by: 4) where rgba[pixel + 3] != 255 {
            let alpha = Int(rgba[pixel + 3])
            for channel in pixel..<pixel + 3 { rgba[channel] = UInt8(Int(rgba[channel]) * alpha / 255) }
            rgba[pixel + 3] = 255
        }
        return _ViewPicture(rgba: Data(rgba), width: picture.width, height: picture.height)
    }

    /// The image as a PNG file, for `Image(data:)` or to export.
    public var pngData: Data? {
        picture.flatMap { TepRasterImageEncoder.encodePNG(rgba: $0.rgba, width: $0.width, height: $0.height) }
    }

    #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
    public var cgImage: CGImage? {
        guard let picture, let provider = CGDataProvider(data: picture.rgba) else { return nil }
        return CGImage(
            width: picture.width,
            height: picture.height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: picture.width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider
        )
    }

    /// The image with its size in points.
    public var uiImage: UIImage? { cgImage.map { UIImage(cgImage: $0, scale: scale) } }

    /// The image with its size in points.
    public var nsImage: NSImage? {
        cgImage.map { NSImage(cgImage: $0, size: CGSize(width: CGFloat($0.width) / scale, height: CGFloat($0.height) / scale)) }
    }

    /// Tells the view's size and what draws it into a context, as pixels and not as shapes that can be scaled.
    public func render(rasterizationScale: CGFloat = 1, renderer: (CGSize, (CGContext) -> Void) -> Void) {
        let before = scale
        scale = rasterizationScale
        let image = cgImage
        scale = before
        guard let image else { return }
        let size = CGSize(width: CGFloat(image.width) / rasterizationScale, height: CGFloat(image.height) / rasterizationScale)
        renderer(size) { $0.draw(image, in: CGRect(origin: .zero, size: size)) }
    }
    #endif
}
