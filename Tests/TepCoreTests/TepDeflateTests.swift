import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

/// Decodes the subset of zlib that `TepDeflate` writes (stored and fixed-Huffman blocks).
private struct TestInflater {
    let bytes: [UInt8]
    var position = 2 // past the zlib header
    var bitBuffer: UInt32 = 0
    var bitCount = 0

    init(_ bytes: [UInt8]) { self.bytes = bytes }

    mutating func bits(_ count: Int) -> Int {
        while bitCount < count {
            bitBuffer |= UInt32(bytes[position]) << UInt32(bitCount)
            position += 1
            bitCount += 8
        }
        let value = Int(bitBuffer & ((1 << UInt32(count)) - 1))
        bitBuffer >>= UInt32(count)
        bitCount -= count
        return value
    }

    /// Reads a Huffman code MSB-first, one bit at a time.
    mutating func code(_ count: Int) -> Int {
        var value = 0
        for _ in 0..<count { value = value << 1 | bits(1) }
        return value
    }

    mutating func literalLength() -> Int {
        var value = code(7)
        if value <= 0b0010111 { return value + 256 }
        value = value << 1 | bits(1)
        if value >= 0x30, value <= 0xBF { return value - 0x30 }
        if value >= 0xC0, value <= 0xC7 { return value - 0xC0 + 280 }
        value = value << 1 | bits(1)
        return value - 0x190 + 144
    }

    mutating func inflate() -> [UInt8] {
        let lengthBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
        let lengthExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
        let distanceBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
        let distanceExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
        var out: [UInt8] = []
        var final = false
        while !final {
            final = bits(1) == 1
            switch bits(2) {
            case 0:
                bitBuffer = 0
                bitCount = 0
                let length = Int(bytes[position]) | Int(bytes[position + 1]) << 8
                position += 4
                out.append(contentsOf: bytes[position..<(position + length)])
                position += length
            case 1:
                while true {
                    let symbol = literalLength()
                    if symbol < 256 {
                        out.append(UInt8(symbol))
                    } else if symbol == 256 {
                        break
                    } else {
                        let index = symbol - 257
                        let length = lengthBase[index] + bits(lengthExtra[index])
                        let distanceIndex = code(5)
                        let distance = distanceBase[distanceIndex] + bits(distanceExtra[distanceIndex])
                        for _ in 0..<length { out.append(out[out.count - distance]) }
                    }
                }
            default:
                Issue.record("unexpected block type")
                return out
            }
        }
        return out
    }
}

private func adler32(_ data: [UInt8]) -> UInt32 {
    var s1: UInt32 = 1
    var s2: UInt32 = 0
    for byte in data {
        s1 = (s1 + UInt32(byte)) % 65_521
        s2 = (s2 + s1) % 65_521
    }
    return s2 << 16 | s1
}

private func readBE32(_ bytes: [UInt8], _ at: Int) -> Int {
    Int(bytes[at]) << 24 | Int(bytes[at + 1]) << 16 | Int(bytes[at + 2]) << 8 | Int(bytes[at + 3])
}

/// Decodes an RGBA PNG made by `TepRasterImageEncoder` back to pixels.
private func decodePNG(_ png: [UInt8]) -> (width: Int, height: Int, rgba: [UInt8])? {
    var at = 8
    var width = 0
    var height = 0
    var idat: [UInt8] = []
    while at < png.count {
        let length = readBE32(png, at)
        let type = String(decoding: png[(at + 4)..<(at + 8)], as: UTF8.self)
        let payload = Array(png[(at + 8)..<(at + 8 + length)])
        if type == "IHDR" {
            width = readBE32(payload, 0)
            height = readBE32(payload, 4)
        } else if type == "IDAT" {
            idat += payload
        }
        at += 12 + length
    }
    var inflater = TestInflater(idat)
    let raw = inflater.inflate()
    let trailer = Array(idat.suffix(4))
    guard readBE32(trailer, 0) == Int(adler32(raw)) else { return nil }
    let rowBytes = width * 4
    guard raw.count == height * (rowBytes + 1) else { return nil }
    var pixels = [UInt8](repeating: 0, count: rowBytes * height)
    for y in 0..<height {
        let filter = raw[y * (rowBytes + 1)]
        for i in 0..<rowBytes {
            let value = Int(raw[y * (rowBytes + 1) + 1 + i])
            let left = i >= 4 ? Int(pixels[y * rowBytes + i - 4]) : 0
            let up = y > 0 ? Int(pixels[(y - 1) * rowBytes + i]) : 0
            let upLeft = i >= 4 && y > 0 ? Int(pixels[(y - 1) * rowBytes + i - 4]) : 0
            let predictor: Int
            switch filter {
            case 0: predictor = 0
            case 1: predictor = left
            case 2: predictor = up
            case 3: predictor = (left + up) / 2
            default:
                let p = left + up - upLeft
                let pa = abs(p - left), pb = abs(p - up), pc = abs(p - upLeft)
                predictor = pa <= pb && pa <= pc ? left : (pb <= pc ? up : upLeft)
            }
            pixels[y * rowBytes + i] = UInt8(truncatingIfNeeded: value + predictor)
        }
    }
    return (width, height, pixels)
}

@Suite("Raster PNG compression")
struct TepDeflateTests {
    /// A chart-like raster: a flat background, gridlines, a filled bar and a diagonal ramp.
    private static func chartPixels(width: Int, height: Int) -> [UInt8] {
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                var pixel: (UInt8, UInt8, UInt8, UInt8) = (24, 26, 32, 255)
                if y % 40 == 0 { pixel = (60, 62, 70, 255) }
                if x > 100, x < 160, y > height / 3 { pixel = (200, 120, 180, 255) }
                if abs(x - y) < 2 { pixel = (UInt8(x % 256), UInt8(y % 256), 90, 160) }
                rgba[i] = pixel.0
                rgba[i + 1] = pixel.1
                rgba[i + 2] = pixel.2
                rgba[i + 3] = pixel.3
            }
        }
        return rgba
    }

    @Test("Runs of one value round-trip at every length around the longest match")
    func runsRoundTrip() {
        for length in [1, 2, 3, 8, 9, 257, 258, 259, 260, 515, 516, 517, 70_000] {
            let input: [UInt8] = [7] + [UInt8](repeating: 0, count: length) + [9, 0, 0, 5]
            var inflater = TestInflater(TepDeflate.zlibCompress(input))
            #expect(inflater.inflate() == input, "a run of \(length)")
        }
        #expect(TepDeflate.zlibCompress([UInt8](repeating: 0, count: 1_000_000)).count < 8_000)
        var empty = TestInflater(TepDeflate.zlibCompress([]))
        #expect(empty.inflate().isEmpty)
    }

    @Test("A rendered raster round-trips and compresses")
    func chartRasterRoundTripsCompressed() throws {
        let width = 320, height = 200
        let rgba = Self.chartPixels(width: width, height: height)
        let png = try #require(TepRasterImageEncoder.encodePNG(rgba: Data(rgba), width: width, height: height))
        let decoded = try #require(decodePNG(Array(png)))
        #expect(decoded.width == width && decoded.height == height)
        #expect(decoded.rgba == rgba)
        // Stored blocks would be larger than the raw pixels; a flat chart shrinks by far more than 10x.
        #expect(png.count * 10 < rgba.count)
    }

    #if !canImport(CoreGraphics)
    @Test("A CGImage is encoded once however many views show it")
    func cgImageEncodesOnce() throws {
        let width = 64, height = 48
        let rgba = Self.chartPixels(width: width, height: height)
        let provider = try #require(CGDataProvider(data: Data(rgba) as CFData))
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let image = try #require(CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider
        ))
        #expect(image.encodingCache.cachedPNG == nil)
        let first = Image(decorative: image, scale: 1)
        let cached = try #require(image.encodingCache.cachedPNG)
        let second = Image(image, scale: 1, label: Text("Chart"))
        #expect(first.rawData == cached)
        #expect(second.rawData == cached)
        #expect(decodePNG(Array(cached))?.rgba == rgba)
    }
    #endif

    @Test("Incompressible data round-trips through stored blocks")
    func noiseFallsBackToStoredBlocks() {
        var state: UInt32 = 0x1234_5678
        let noise = (0..<70_000).map { _ -> UInt8 in
            state = state &* 1_664_525 &+ 1_013_904_223
            return UInt8(truncatingIfNeeded: state >> 24)
        }
        let stream = TepDeflate.zlib(noise)
        var inflater = TestInflater(stream)
        #expect(inflater.inflate() == noise)
        #expect(stream.count <= noise.count + 2 * 5 + 6)
        var compressed = TestInflater(TepDeflate.zlibCompress(noise))
        #expect(compressed.inflate() == noise)
    }

    @Test("Long runs and repeats use matches up to the maximum length")
    func longRunsRoundTrip() {
        let input = [UInt8](repeating: 7, count: 100_000) + Array("abcabcabcabd".utf8) + [UInt8](repeating: 1, count: 40_000)
        let stream = TepDeflate.zlibCompress(input)
        var inflater = TestInflater(stream)
        #expect(inflater.inflate() == input)
        #expect(stream.count < 2_000)
        #expect(readBE32(Array(stream.suffix(4)), 0) == Int(adler32(input)))
    }
}

@Suite("Scaled raster images")
@MainActor
struct ScaledRasterImageTests {
    @Test("A 3x raster is drawn at its point size")
    func scaledImageReportsPointSize() throws {
        let rgba = [UInt8](repeating: 200, count: 90 * 30 * 4)
        let png = try #require(TepRasterImageEncoder.encodePNG(rgba: Data(rgba), width: 90, height: 30))
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Image(data: png, scale: 3)
            Image(data: png)
        })
        let images = backend.widgets.values.filter { $0.descriptor.kind == .image }.map(\.descriptor.properties)
        #expect(images.count == 2)
        let scaled = try #require(images.first { $0.imagePointWidth != nil })
        #expect(scaled.imagePointWidth == 30 && scaled.imagePointHeight == 10)
        #expect(images.filter { $0.imagePointWidth == nil }.count == 1)
        let payload = WinUIWidgetPayload(descriptor: WidgetDescriptor(kind: .image, properties: scaled))
        #expect(payload.imagePointWidth == 30 && payload.imagePointHeight == 10)
    }
}
