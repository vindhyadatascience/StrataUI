@_exported import Foundation

// Pure-Swift in-memory CoreGraphics raster image and color-space compatibility types for
// non-Apple platforms (Android, Linux, Windows). Re-exported by `CoreGraphics` shim and
// by `TepCore` when `!canImport(CoreGraphics)` so `CGImage`-based rendering compiles and
// displays live pixels natively across Android Compose, WinUI 3, and GTK4.

public struct CGVector: Hashable, Codable, Sendable {
    public var dx: CGFloat
    public var dy: CGFloat

    public static let zero = CGVector(dx: 0, dy: 0)

    public init() { self.init(dx: 0, dy: 0) }
    public init(dx: CGFloat, dy: CGFloat) {
        self.dx = dx
        self.dy = dy
    }
    public init(dx: Double, dy: Double) { self.init(dx: CGFloat(dx), dy: CGFloat(dy)) }
    public init(dx: Int, dy: Int) { self.init(dx: CGFloat(dx), dy: CGFloat(dy)) }
}

public enum CGColorSpaceModel: Int32, Equatable, Hashable, Sendable {
    case unknown = -1
    case monochrome = 0
    case rgb = 1
    case cmyk = 2
    case lab = 3
    case deviceN = 4
    case indexed = 5
    case pattern = 6
}

public final class CGColorSpace: Equatable, Hashable, Sendable {
    public static let sRGB = "kCGColorSpaceSRGB"
    public static let linearSRGB = "kCGColorSpaceLinearSRGB"
    public static let extendedSRGB = "kCGColorSpaceExtendedSRGB"
    public static let displayP3 = "kCGColorSpaceDisplayP3"
    public static let genericGrayGamma2_2 = "kCGColorSpaceGenericGrayGamma2_2"

    public let name: String?
    public let model: CGColorSpaceModel
    public let numberOfComponents: Int

    nonisolated public init(name: String? = nil, model: CGColorSpaceModel = .rgb, numberOfComponents: Int = 3) {
        self.name = name
        self.model = model
        self.numberOfComponents = numberOfComponents
    }

    nonisolated public convenience init?(name: String) {
        if name == Self.genericGrayGamma2_2 {
            self.init(name: name, model: .monochrome, numberOfComponents: 1)
        } else {
            self.init(name: name, model: .rgb, numberOfComponents: 3)
        }
    }

    nonisolated public static func == (lhs: CGColorSpace, rhs: CGColorSpace) -> Bool {
        lhs.name == rhs.name && lhs.model == rhs.model && lhs.numberOfComponents == rhs.numberOfComponents
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
        hasher.combine(model)
        hasher.combine(numberOfComponents)
    }
}

nonisolated public func CGColorSpaceCreateDeviceRGB() -> CGColorSpace {
    CGColorSpace(name: CGColorSpace.sRGB, model: .rgb, numberOfComponents: 3)
}

nonisolated public func CGColorSpaceCreateDeviceGray() -> CGColorSpace {
    CGColorSpace(name: CGColorSpace.genericGrayGamma2_2, model: .monochrome, numberOfComponents: 1)
}

public enum CGImageAlphaInfo: UInt32, Equatable, Hashable, Sendable {
    case none = 0
    case premultipliedLast = 1
    case premultipliedFirst = 2
    case last = 3
    case first = 4
    case noneSkipLast = 5
    case noneSkipFirst = 6
    case alphaOnly = 7
}

public enum CGImageByteOrderInfo: UInt32, Equatable, Hashable, Sendable {
    case orderMask = 0x7000
    case orderDefault = 0
    case order16Little = 0x1000
    case order32Little = 0x2000
    case order16Big = 0x3000
    case order32Big = 0x4000
}

public struct CGBitmapInfo: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: UInt32

    nonisolated public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let alphaInfoMask = CGBitmapInfo(rawValue: 0x1F)
    public static let floatInfoMask = CGBitmapInfo(rawValue: 0xF00)
    public static let floatComponents = CGBitmapInfo(rawValue: 1 << 8)
    public static let byteOrderMask = CGBitmapInfo(rawValue: CGImageByteOrderInfo.orderMask.rawValue)
    public static let byteOrderDefault = CGBitmapInfo(rawValue: CGImageByteOrderInfo.orderDefault.rawValue)
    public static let byteOrder16Little = CGBitmapInfo(rawValue: CGImageByteOrderInfo.order16Little.rawValue)
    public static let byteOrder32Little = CGBitmapInfo(rawValue: CGImageByteOrderInfo.order32Little.rawValue)
    public static let byteOrder16Big = CGBitmapInfo(rawValue: CGImageByteOrderInfo.order16Big.rawValue)
    public static let byteOrder32Big = CGBitmapInfo(rawValue: CGImageByteOrderInfo.order32Big.rawValue)
}

public enum CGColorRenderingIntent: Int32, Equatable, Hashable, Sendable {
    case defaultIntent = 0
    case absoluteColorimetric = 1
    case relativeColorimetric = 2
    case perceptual = 3
    case saturation = 4
}

/// Off Apple, `CFData` is `Data`: `Data(bytes) as CFData` and `provider.data as Data?` compile as on
/// Apple, where the two bridge toll-free. Read the bytes through `Data` (`withUnsafeBytes`), not
/// `CFDataGetBytePtr`, which has no safe equivalent over a Swift value.
public typealias CFData = Data

public final class CGDataProvider: Equatable, Hashable, Sendable {
    public let data: Data?

    nonisolated public init?(data: Data) {
        self.data = data
    }

    nonisolated public static func == (lhs: CGDataProvider, rhs: CGDataProvider) -> Bool {
        lhs.data == rhs.data
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(data)
    }
}

/// Holds a `CGImage`'s encoded form (for example its PNG) once it has been made.
public final class CGImageEncodingCache: @unchecked Sendable {
    private let lock = NSLock()
    private var png: Data?

    nonisolated public init() {}

    /// The PNG made earlier, if any.
    nonisolated public var cachedPNG: Data? {
        lock.lock()
        defer { lock.unlock() }
        return png
    }

    /// Returns the cached PNG, or runs `encode` once and keeps a non-nil result.
    nonisolated public func png(orEncode encode: () -> Data?) -> Data? {
        if let cached = cachedPNG { return cached }
        let made = encode()
        lock.lock()
        if png == nil { png = made }
        let result = png ?? made
        lock.unlock()
        return result
    }
}

public final class CGImage: Equatable, Hashable, Sendable {
    public let width: Int
    public let height: Int
    public let bitsPerComponent: Int
    public let bitsPerPixel: Int
    public let bytesPerRow: Int
    public let colorSpace: CGColorSpace?
    public let bitmapInfo: CGBitmapInfo
    public let alphaInfo: CGImageAlphaInfo
    public let byteOrderInfo: CGImageByteOrderInfo
    public let shouldInterpolate: Bool
    public let dataProvider: CGDataProvider?
    public let rgbaData: Data
    /// Encodings derived from the pixels, made at most once: the image is immutable, and views
    /// that show it are rebuilt whenever their parent's body runs.
    public let encodingCache = CGImageEncodingCache()

    public var isPremultipliedAlpha: Bool {
        alphaInfo == .premultipliedLast || alphaInfo == .premultipliedFirst
    }

    nonisolated public init?(
        width: Int,
        height: Int,
        bitsPerComponent: Int,
        bitsPerPixel: Int,
        bytesPerRow: Int,
        space: CGColorSpace,
        bitmapInfo: CGBitmapInfo,
        provider: CGDataProvider,
        decode: UnsafePointer<Double>? = nil,
        shouldInterpolate: Bool = true,
        intent: CGColorRenderingIntent = .defaultIntent
    ) {
        _ = (decode, intent)
        guard width > 0, height > 0, bitsPerComponent == 8, let raw = provider.data else {
            return nil
        }
        let minRowBytes = max(1, (width * bitsPerPixel) / 8)
        let stride = bytesPerRow > 0 ? bytesPerRow : minRowBytes
        guard stride >= minRowBytes, raw.count >= (height - 1) * stride + minRowBytes else {
            return nil
        }

        let alpha = CGImageAlphaInfo(rawValue: bitmapInfo.rawValue & CGBitmapInfo.alphaInfoMask.rawValue) ?? .last
        let order = CGImageByteOrderInfo(rawValue: bitmapInfo.rawValue & CGBitmapInfo.byteOrderMask.rawValue) ?? .orderDefault

        self.width = width
        self.height = height
        self.bitsPerComponent = bitsPerComponent
        self.bitsPerPixel = bitsPerPixel
        self.bytesPerRow = stride
        self.colorSpace = space
        self.bitmapInfo = bitmapInfo
        self.alphaInfo = alpha
        self.byteOrderInfo = order
        self.shouldInterpolate = shouldInterpolate
        self.dataProvider = provider
        self.rgbaData = Self.normalizeToRGBA(
            raw: raw,
            width: width,
            height: height,
            bitsPerPixel: bitsPerPixel,
            bytesPerRow: stride,
            alphaInfo: alpha,
            byteOrderInfo: order
        )
    }

    nonisolated private static func normalizeToRGBA(
        raw: Data,
        width: Int,
        height: Int,
        bitsPerPixel: Int,
        bytesPerRow: Int,
        alphaInfo: CGImageAlphaInfo,
        byteOrderInfo: CGImageByteOrderInfo
    ) -> Data {
        var out = [UInt8](repeating: 255, count: width * height * 4)
        let bppBytes = max(1, bitsPerPixel / 8)
        let isLittle32 = byteOrderInfo == .order32Little

        raw.withUnsafeBytes { rawBuf in
            guard let src = rawBuf.bindMemory(to: UInt8.self).baseAddress else { return }
            for y in 0..<height {
                let rowOff = y * bytesPerRow
                let dstRowOff = y * width * 4
                for x in 0..<width {
                    let s = rowOff + x * bppBytes
                    let d = dstRowOff + x * 4
                    if bppBytes == 1 {
                        let v = src[s]
                        out[d] = v; out[d + 1] = v; out[d + 2] = v; out[d + 3] = 255
                    } else if bppBytes == 3 {
                        out[d] = src[s]; out[d + 1] = src[s + 1]; out[d + 2] = src[s + 2]; out[d + 3] = 255
                    } else if bppBytes >= 4 {
                        let b0 = src[s]
                        let b1 = src[s + 1]
                        let b2 = src[s + 2]
                        let b3 = src[s + 3]
                        if isLittle32 {
                            // 32-bit little-endian: memory order is reversed vs logical MSB->LSB.
                            switch alphaInfo {
                            case .premultipliedFirst, .first:
                                // Logical ARGB -> memory BGRA
                                out[d] = b2; out[d + 1] = b1; out[d + 2] = b0; out[d + 3] = b3
                            case .noneSkipFirst:
                                // Logical XRGB -> memory BGRX
                                out[d] = b2; out[d + 1] = b1; out[d + 2] = b0; out[d + 3] = 255
                            case .premultipliedLast, .last:
                                // Logical RGBA -> memory ABGR
                                out[d] = b3; out[d + 1] = b2; out[d + 2] = b1; out[d + 3] = b0
                            case .noneSkipLast, .none:
                                out[d] = b3; out[d + 1] = b2; out[d + 2] = b1; out[d + 3] = 255
                            case .alphaOnly:
                                out[d] = 0; out[d + 1] = 0; out[d + 2] = 0; out[d + 3] = b0
                            }
                        } else {
                            switch alphaInfo {
                            case .premultipliedFirst, .first:
                                // Memory ARGB
                                out[d] = b1; out[d + 1] = b2; out[d + 2] = b3; out[d + 3] = b0
                            case .noneSkipFirst:
                                // Memory XRGB
                                out[d] = b1; out[d + 1] = b2; out[d + 2] = b3; out[d + 3] = 255
                            case .premultipliedLast, .last:
                                // Memory RGBA
                                out[d] = b0; out[d + 1] = b1; out[d + 2] = b2; out[d + 3] = b3
                            case .noneSkipLast, .none:
                                // Memory RGBX
                                out[d] = b0; out[d + 1] = b1; out[d + 2] = b2; out[d + 3] = 255
                            case .alphaOnly:
                                out[d] = 0; out[d + 1] = 0; out[d + 2] = 0; out[d + 3] = b0
                            }
                        }
                    }
                }
            }
        }
        return Data(out)
    }

    nonisolated public static func == (lhs: CGImage, rhs: CGImage) -> Bool {
        lhs.width == rhs.width && lhs.height == rhs.height && lhs.rgbaData == rhs.rgbaData
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(width)
        hasher.combine(height)
        hasher.combine(rgbaData.count)
    }
}

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
public struct CGAffineTransform: Equatable, Hashable, Sendable {
    public var a: CGFloat
    public var b: CGFloat
    public var c: CGFloat
    public var d: CGFloat
    public var tx: CGFloat
    public var ty: CGFloat

    public static let identity = CGAffineTransform(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)

    nonisolated public init(a: CGFloat = 1, b: CGFloat = 0, c: CGFloat = 0, d: CGFloat = 1, tx: CGFloat = 0, ty: CGFloat = 0) {
        self.a = a
        self.b = b
        self.c = c
        self.d = d
        self.tx = tx
        self.ty = ty
    }

    nonisolated public init(translationX tx: CGFloat, y ty: CGFloat) {
        self.init(a: 1, b: 0, c: 0, d: 1, tx: tx, ty: ty)
    }

    nonisolated public init(scaleX sx: CGFloat, y sy: CGFloat) {
        self.init(a: sx, b: 0, c: 0, d: sy, tx: 0, ty: 0)
    }

    nonisolated public init(rotationAngle angle: CGFloat) {
        let cosA = CGFloat(cos(Double(angle)))
        let sinA = CGFloat(sin(Double(angle)))
        self.init(a: cosA, b: sinA, c: -sinA, d: cosA, tx: 0, ty: 0)
    }

    nonisolated public func concatenating(_ t2: CGAffineTransform) -> CGAffineTransform {
        CGAffineTransform(
            a: a * t2.a + b * t2.c,
            b: a * t2.b + b * t2.d,
            c: c * t2.a + d * t2.c,
            d: c * t2.b + d * t2.d,
            tx: tx * t2.a + ty * t2.c + t2.tx,
            ty: tx * t2.b + ty * t2.d + t2.ty
        )
    }

    nonisolated public func translatedBy(x tx: CGFloat, y ty: CGFloat) -> CGAffineTransform {
        CGAffineTransform(translationX: tx, y: ty).concatenating(self)
    }

    nonisolated public func scaledBy(x sx: CGFloat, y sy: CGFloat) -> CGAffineTransform {
        CGAffineTransform(scaleX: sx, y: sy).concatenating(self)
    }

    nonisolated public func rotated(by angle: CGFloat) -> CGAffineTransform {
        CGAffineTransform(rotationAngle: angle).concatenating(self)
    }

    nonisolated public func inverted() -> CGAffineTransform {
        let det = a * d - b * c
        guard abs(det) > 1e-12 else { return self }
        return CGAffineTransform(
            a: d / det,
            b: -b / det,
            c: -c / det,
            d: a / det,
            tx: (c * ty - d * tx) / det,
            ty: (b * tx - a * ty) / det
        )
    }
}

public extension CGPoint {
    nonisolated func applying(_ t: CGAffineTransform) -> CGPoint {
        CGPoint(x: x * t.a + y * t.c + t.tx, y: x * t.b + y * t.d + t.ty)
    }
}

public extension CGSize {
    nonisolated func applying(_ t: CGAffineTransform) -> CGSize {
        CGSize(width: width * t.a + height * t.c, height: width * t.b + height * t.d)
    }
}

public extension CGRect {
    nonisolated func applying(_ t: CGAffineTransform) -> CGRect {
        let p1 = CGPoint(x: minX, y: minY).applying(t)
        let p2 = CGPoint(x: maxX, y: minY).applying(t)
        let p3 = CGPoint(x: minX, y: maxY).applying(t)
        let p4 = CGPoint(x: maxX, y: maxY).applying(t)
        let loX = min(min(p1.x, p2.x), min(p3.x, p4.x))
        let hiX = max(max(p1.x, p2.x), max(p3.x, p4.x))
        let loY = min(min(p1.y, p2.y), min(p3.y, p4.y))
        let hiY = max(max(p1.y, p2.y), max(p3.y, p4.y))
        return CGRect(x: loX, y: loY, width: hiX - loX, height: hiY - loY)
    }
}
#endif

// MARK: - Pure-Swift CGColor & Bitmap CGContext

public final class CGColor: Equatable, Hashable, Sendable {
    public let colorSpace: CGColorSpace?
    public let components: [CGFloat]?
    public let alpha: CGFloat

    public var numberOfComponents: Int {
        components?.count ?? 0
    }

    nonisolated public init(
        colorSpace: CGColorSpace,
        components: [CGFloat]
    ) {
        self.colorSpace = colorSpace
        self.components = components
        self.alpha = components.last ?? 1.0
    }

    nonisolated public init(
        red: CGFloat,
        green: CGFloat,
        blue: CGFloat,
        alpha: CGFloat
    ) {
        self.colorSpace = CGColorSpaceCreateDeviceRGB()
        self.components = [red, green, blue, alpha]
        self.alpha = alpha
    }

    nonisolated public init(gray: CGFloat, alpha: CGFloat) {
        self.colorSpace = CGColorSpaceCreateDeviceGray()
        self.components = [gray, alpha]
        self.alpha = alpha
    }

    nonisolated public func copy(alpha: CGFloat) -> CGColor? {
        guard var comps = components, !comps.isEmpty else {
            return CGColor(red: 0, green: 0, blue: 0, alpha: alpha)
        }
        comps[comps.count - 1] = alpha
        return CGColor(colorSpace: colorSpace ?? CGColorSpaceCreateDeviceRGB(), components: comps)
    }

    public static var black: CGColor { CGColor(red: 0, green: 0, blue: 0, alpha: 1) }
    public static var white: CGColor { CGColor(red: 1, green: 1, blue: 1, alpha: 1) }
    public static var clear: CGColor { CGColor(red: 0, green: 0, blue: 0, alpha: 0) }

    nonisolated public static func == (lhs: CGColor, rhs: CGColor) -> Bool {
        lhs.colorSpace == rhs.colorSpace && lhs.components == rhs.components
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(colorSpace)
        hasher.combine(components)
    }
}

public enum CGLineCap: Int32, Equatable, Hashable, Sendable {
    case butt = 0
    case round = 1
    case square = 2
}

public enum CGLineJoin: Int32, Equatable, Hashable, Sendable {
    case miter = 0
    case round = 1
    case bevel = 2
}

/// Pure-Swift RGBA8888 offscreen bitmap `CGContext` enabling CoreGraphics raster rendering
/// (`CGContext(data:width:height:...)` -> `fill`/`stroke`/`draw` -> `makeImage()`) on Linux,
/// Windows, and Android.
public final class CGContext: @unchecked Sendable {
    public let width: Int
    public let height: Int
    public let bitsPerComponent: Int
    public let bytesPerRow: Int
    public let colorSpace: CGColorSpace?
    public let bitmapInfo: CGBitmapInfo

    private var pixels: [UInt8]
    private var externalBuffer: UnsafeMutableRawPointer?

    private struct GState {
        var fillRGBA: (Double, Double, Double, Double) = (0, 0, 0, 1)
        var strokeRGBA: (Double, Double, Double, Double) = (0, 0, 0, 1)
        var alpha: Double = 1.0
        var lineWidth: Double = 1.0
        var tx: Double = 0
        var ty: Double = 0
        var sx: Double = 1
        var sy: Double = 1
    }

    private var state = GState()
    private var stateStack: [GState] = []
    private var pathRects: [CGRect] = []
    private var pathEllipses: [CGRect] = []
    private var pathSegments: [(CGPoint, CGPoint)] = []
    private var currentPoint: CGPoint?

    public var data: UnsafeMutableRawPointer? {
        externalBuffer
    }

    nonisolated public init?(
        data: UnsafeMutableRawPointer?,
        width: Int,
        height: Int,
        bitsPerComponent: Int,
        bytesPerRow: Int,
        space: CGColorSpace,
        bitmapInfo: UInt32
    ) {
        guard width > 0, height > 0 else { return nil }
        self.width = width
        self.height = height
        self.bitsPerComponent = bitsPerComponent > 0 ? bitsPerComponent : 8
        let stride = bytesPerRow > 0 ? bytesPerRow : width * 4
        self.bytesPerRow = stride
        self.colorSpace = space
        self.bitmapInfo = CGBitmapInfo(rawValue: bitmapInfo)
        self.externalBuffer = data
        self.pixels = [UInt8](repeating: 0, count: width * height * 4)
        if let data {
            let src = UnsafeRawBufferPointer(start: data, count: min(stride * height, pixels.count))
            for i in 0..<src.count { pixels[i] = src[i] }
        }
    }

    nonisolated public convenience init?(
        data: UnsafeMutableRawPointer?,
        width: Int,
        height: Int,
        bitsPerComponent: Int,
        bytesPerRow: Int,
        space: CGColorSpace,
        bitmapInfo: CGBitmapInfo
    ) {
        self.init(
            data: data,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: space,
            bitmapInfo: bitmapInfo.rawValue
        )
    }

    nonisolated public func saveGState() { stateStack.append(state) }
    nonisolated public func restoreGState() {
        if let last = stateStack.popLast() { state = last }
    }

    nonisolated public func translateBy(x tx: CGFloat, y ty: CGFloat) {
        state.tx += Double(tx) * state.sx
        state.ty += Double(ty) * state.sy
    }

    nonisolated public func scaleBy(x sx: CGFloat, y sy: CGFloat) {
        state.sx *= Double(sx)
        state.sy *= Double(sy)
    }

    nonisolated public func rotate(by angle: CGFloat) { _ = angle }
    nonisolated public func setAlpha(_ alpha: CGFloat) { state.alpha = Double(alpha) }
    nonisolated public func setLineWidth(_ width: CGFloat) { state.lineWidth = max(1.0, Double(width)) }
    nonisolated public func setLineCap(_ cap: CGLineCap) { _ = cap }
    nonisolated public func setLineJoin(_ join: CGLineJoin) { _ = join }
    nonisolated public func setShouldAntialias(_ shouldAntialias: Bool) { _ = shouldAntialias }
    nonisolated public func clip(to rect: CGRect) { _ = rect }

    nonisolated public func setFillColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        state.fillRGBA = (Double(red), Double(green), Double(blue), Double(alpha))
    }

    nonisolated public func setFillColor(_ color: CGColor) {
        let comps = color.components ?? [0, 0, 0, 1]
        if comps.count >= 4 {
            state.fillRGBA = (Double(comps[0]), Double(comps[1]), Double(comps[2]), Double(comps[3]))
        } else if comps.count == 2 {
            state.fillRGBA = (Double(comps[0]), Double(comps[0]), Double(comps[0]), Double(comps[1]))
        }
    }

    nonisolated public func setStrokeColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        state.strokeRGBA = (Double(red), Double(green), Double(blue), Double(alpha))
    }

    nonisolated public func setStrokeColor(_ color: CGColor) {
        let comps = color.components ?? [0, 0, 0, 1]
        if comps.count >= 4 {
            state.strokeRGBA = (Double(comps[0]), Double(comps[1]), Double(comps[2]), Double(comps[3]))
        } else if comps.count == 2 {
            state.strokeRGBA = (Double(comps[0]), Double(comps[0]), Double(comps[0]), Double(comps[1]))
        }
    }

    nonisolated private func blendPixel(x: Int, y: Int, rgba: (Double, Double, Double, Double)) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        let a = max(0.0, min(1.0, rgba.3 * state.alpha))
        let offset = (y * width + x) * 4
        let dstR = Double(pixels[offset]) / 255.0
        let dstG = Double(pixels[offset + 1]) / 255.0
        let dstB = Double(pixels[offset + 2]) / 255.0
        let dstA = Double(pixels[offset + 3]) / 255.0
        let outA = a + dstA * (1.0 - a)
        let outR = outA > 0 ? (rgba.0 * a + dstR * dstA * (1.0 - a)) / outA : 0
        let outG = outA > 0 ? (rgba.1 * a + dstG * dstA * (1.0 - a)) / outA : 0
        let outB = outA > 0 ? (rgba.2 * a + dstB * dstA * (1.0 - a)) / outA : 0
        pixels[offset] = UInt8(max(0, min(255, Int((outR * 255.0).rounded()))))
        pixels[offset + 1] = UInt8(max(0, min(255, Int((outG * 255.0).rounded()))))
        pixels[offset + 2] = UInt8(max(0, min(255, Int((outB * 255.0).rounded()))))
        pixels[offset + 3] = UInt8(max(0, min(255, Int((outA * 255.0).rounded()))))
    }

    nonisolated private func transformed(_ rect: CGRect) -> (Int, Int, Int, Int) {
        let minX = min(Double(rect.origin.x), Double(rect.origin.x + rect.size.width))
        let maxX = max(Double(rect.origin.x), Double(rect.origin.x + rect.size.width))
        let minY = min(Double(rect.origin.y), Double(rect.origin.y + rect.size.height))
        let maxY = max(Double(rect.origin.y), Double(rect.origin.y + rect.size.height))
        let x0 = Int((minX * state.sx + state.tx).rounded(.down))
        let y0 = Int((minY * state.sy + state.ty).rounded(.down))
        let x1 = Int((maxX * state.sx + state.tx).rounded(.up))
        let y1 = Int((maxY * state.sy + state.ty).rounded(.up))
        return (max(0, min(x0, x1)), max(0, min(y0, y1)), min(width, max(x0, x1)), min(height, max(y0, y1)))
    }

    nonisolated public func clear(_ rect: CGRect) {
        let (x0, y0, x1, y1) = transformed(rect)
        for y in y0..<y1 {
            for x in x0..<x1 {
                let offset = (y * width + x) * 4
                pixels[offset] = 0
                pixels[offset + 1] = 0
                pixels[offset + 2] = 0
                pixels[offset + 3] = 0
            }
        }
    }

    nonisolated public func fill(_ rect: CGRect) {
        let (x0, y0, x1, y1) = transformed(rect)
        for y in y0..<y1 {
            for x in x0..<x1 {
                blendPixel(x: x, y: y, rgba: state.fillRGBA)
            }
        }
    }

    nonisolated public func stroke(_ rect: CGRect) {
        let (x0, y0, x1, y1) = transformed(rect)
        let lw = max(1, Int(state.lineWidth.rounded()))
        for y in y0..<y1 {
            for x in x0..<x1 {
                if x - x0 < lw || x1 - 1 - x < lw || y - y0 < lw || y1 - 1 - y < lw {
                    blendPixel(x: x, y: y, rgba: state.strokeRGBA)
                }
            }
        }
    }

    nonisolated public func fillEllipse(in rect: CGRect) {
        let (x0, y0, x1, y1) = transformed(rect)
        let cx = Double(x0 + x1) * 0.5
        let cy = Double(y0 + y1) * 0.5
        let rx = max(0.5, Double(x1 - x0) * 0.5)
        let ry = max(0.5, Double(y1 - y0) * 0.5)
        for y in y0..<y1 {
            for x in x0..<x1 {
                let dx = (Double(x) + 0.5 - cx) / rx
                let dy = (Double(y) + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1.0 {
                    blendPixel(x: x, y: y, rgba: state.fillRGBA)
                }
            }
        }
    }

    nonisolated public func strokeEllipse(in rect: CGRect) {
        let (x0, y0, x1, y1) = transformed(rect)
        let cx = Double(x0 + x1) * 0.5
        let cy = Double(y0 + y1) * 0.5
        let rx = max(0.5, Double(x1 - x0) * 0.5)
        let ry = max(0.5, Double(y1 - y0) * 0.5)
        let irx = max(0.0, rx - state.lineWidth)
        let iry = max(0.0, ry - state.lineWidth)
        for y in y0..<y1 {
            for x in x0..<x1 {
                let dx = (Double(x) + 0.5 - cx) / rx
                let dy = (Double(y) + 0.5 - cy) / ry
                let outer = dx * dx + dy * dy
                let inner: Double
                if irx > 0 && iry > 0 {
                    let idx = (Double(x) + 0.5 - cx) / irx
                    let idy = (Double(y) + 0.5 - cy) / iry
                    inner = idx * idx + idy * idy
                } else {
                    inner = 2.0
                }
                if outer <= 1.0 && inner >= 1.0 {
                    blendPixel(x: x, y: y, rgba: state.strokeRGBA)
                }
            }
        }
    }

    nonisolated public func move(to point: CGPoint) { currentPoint = point }

    nonisolated public func addLine(to point: CGPoint) {
        if let start = currentPoint {
            pathSegments.append((start, point))
        }
        currentPoint = point
    }

    nonisolated public func addRect(_ rect: CGRect) { pathRects.append(rect) }
    nonisolated public func addEllipse(in rect: CGRect) { pathEllipses.append(rect) }
    nonisolated public func closePath() { currentPoint = nil }

    nonisolated public func fillPath() {
        for r in pathRects { fill(r) }
        for e in pathEllipses { fillEllipse(in: e) }
        pathRects.removeAll()
        pathEllipses.removeAll()
        pathSegments.removeAll()
    }

    nonisolated public func strokePath() {
        for r in pathRects { stroke(r) }
        for e in pathEllipses { strokeEllipse(in: e) }
        for (p0, p1) in pathSegments {
            let x0 = Double(p0.x) * state.sx + state.tx
            let y0 = Double(p0.y) * state.sy + state.ty
            let x1 = Double(p1.x) * state.sx + state.tx
            let y1 = Double(p1.y) * state.sy + state.ty
            let steps = max(1, Int(max(abs(x1 - x0), abs(y1 - y0)).rounded(.up)))
            for s in 0...steps {
                let t = Double(s) / Double(steps)
                blendPixel(x: Int((x0 + (x1 - x0) * t).rounded()), y: Int((y0 + (y1 - y0) * t).rounded()), rgba: state.strokeRGBA)
            }
        }
        pathRects.removeAll()
        pathEllipses.removeAll()
        pathSegments.removeAll()
    }

    nonisolated public func draw(_ image: CGImage, in rect: CGRect) {
        let (x0, y0, x1, y1) = transformed(rect)
        let dstW = max(1, x1 - x0)
        let dstH = max(1, y1 - y0)
        let src = [UInt8](image.rgbaData)
        for y in y0..<y1 {
            let sy = min(image.height - 1, max(0, (y - y0) * image.height / dstH))
            for x in x0..<x1 {
                let sx = min(image.width - 1, max(0, (x - x0) * image.width / dstW))
                let off = (sy * image.width + sx) * 4
                guard off + 3 < src.count else { continue }
                blendPixel(
                    x: x,
                    y: y,
                    rgba: (
                        Double(src[off]) / 255.0,
                        Double(src[off + 1]) / 255.0,
                        Double(src[off + 2]) / 255.0,
                        Double(src[off + 3]) / 255.0
                    )
                )
            }
        }
    }

    nonisolated public func makeImage() -> CGImage? {
        if let externalBuffer {
            pixels.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    externalBuffer.copyMemory(from: base, byteCount: min(bytesPerRow * height, raw.count))
                }
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels)) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider
        )
    }
}
