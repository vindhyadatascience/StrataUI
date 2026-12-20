@_exported import Foundation

// Pure-Swift in-memory CoreGraphics raster image and color-space compatibility types for
// non-Apple platforms (Android, Linux, Windows). Re-exported by `CoreGraphics` shim and
// by `TepCore` when `!canImport(CoreGraphics)` so `CGImage`-based rendering compiles and
// displays live pixels natively across Android Compose, WinUI 3, and GTK4.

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
    public let dataProvider: CGDataProvider?
    public let rgbaData: Data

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
        _ = (decode, shouldInterpolate, intent)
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
