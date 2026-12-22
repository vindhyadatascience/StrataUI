import Foundation

/// A small zero-dependency zlib (RFC 1950) compressor: LZ77 over a 32 KiB window, coded with
/// DEFLATE's fixed Huffman tables (RFC 1951 §3.2.6). It trades some ratio for simplicity, but
/// rendered UI rasters (flat fills, repeated rows) shrink by one to two orders of magnitude,
/// which keeps image payloads small on hosts that receive them as encoded bytes.
public enum TepDeflate {
    private static let lengthBase: [Int] = [
        3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
        35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258,
    ]
    private static let lengthExtra: [Int] = [
        0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2,
        3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0,
    ]
    private static let distanceBase: [Int] = [
        1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193,
        257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577,
    ]
    private static let distanceExtra: [Int] = [
        0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6,
        7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13,
    ]

    /// Fixed literal/length codes, bit-reversed for the LSB-first stream: (code, bit count).
    private static let literalCodes: [(UInt32, Int)] = (0..<288).map { symbol in
        let (code, bits): (Int, Int)
        switch symbol {
        case 0..<144: (code, bits) = (0x30 + symbol, 8)
        case 144..<256: (code, bits) = (0x190 + symbol - 144, 9)
        case 256..<280: (code, bits) = (symbol - 256, 7)
        default: (code, bits) = (0xC0 + symbol - 280, 8)
        }
        return (reversed(UInt32(code), bits), bits)
    }

    /// Length (3...258) → (symbol index into `lengthBase`).
    private static let lengthSymbol: [UInt8] = {
        var table = [UInt8](repeating: 0, count: 259)
        for index in 0..<lengthBase.count {
            let end = index + 1 < lengthBase.count ? lengthBase[index + 1] : 259
            for length in lengthBase[index]..<min(end, 259) { table[length] = UInt8(index) }
        }
        table[258] = 28
        return table
    }()

    private static func reversed(_ value: UInt32, _ bits: Int) -> UInt32 {
        var result: UInt32 = 0
        var v = value
        for _ in 0..<bits {
            result = (result << 1) | (v & 1)
            v >>= 1
        }
        return result
    }

    private struct BitWriter {
        var bytes: [UInt8] = []
        var buffer: UInt64 = 0
        var count = 0

        mutating func write(_ value: UInt32, _ bits: Int) {
            buffer |= UInt64(value) << UInt64(count)
            count += bits
            while count >= 8 {
                bytes.append(UInt8(truncatingIfNeeded: buffer))
                buffer >>= 8
                count -= 8
            }
        }

        mutating func flush() {
            if count > 0 { bytes.append(UInt8(truncatingIfNeeded: buffer)) }
            buffer = 0
            count = 0
        }
    }

    /// Compresses `input` into a complete zlib stream (header, one fixed-Huffman block, Adler-32).
    public static func zlibCompress(_ input: [UInt8]) -> [UInt8] {
        let windowSize = 32_768
        let hashSize = 1 << 15
        let maxChain = 16
        var writer = BitWriter()
        writer.bytes.reserveCapacity(input.count / 8 + 64)
        writer.bytes.append(0x78) // CMF: deflate, 32K window
        writer.bytes.append(0x01) // FLG: fastest compression level, check bits valid
        writer.write(1, 1) // BFINAL
        writer.write(1, 2) // BTYPE = 01, fixed Huffman

        var head = [Int32](repeating: -1, count: hashSize)
        var previous = [Int32](repeating: -1, count: windowSize)
        input.withUnsafeBufferPointer { data in
            let count = data.count
            guard count > 0 else { return }
            func hash(_ at: Int) -> Int {
                (Int(data[at]) << 10 ^ Int(data[at + 1]) << 5 ^ Int(data[at + 2])) & (hashSize - 1)
            }
            func insert(_ at: Int) {
                guard at + 2 < count else { return }
                let h = hash(at)
                previous[at & (windowSize - 1)] = head[h]
                head[h] = Int32(at)
            }
            let bytes = UnsafeRawPointer(data.baseAddress!)
            /// How many bytes at `a` and `b` are the same, up to `limit`: eight at a time.
            func matchLength(_ a: Int, _ b: Int, limit: Int) -> Int {
                var length = 0
                while length + 8 <= limit {
                    let difference = bytes.loadUnaligned(fromByteOffset: a + length, as: UInt64.self)
                        ^ bytes.loadUnaligned(fromByteOffset: b + length, as: UInt64.self)
                    if difference != 0 { return length + UInt64(littleEndian: difference).trailingZeroBitCount / 8 }
                    length += 8
                }
                while length < limit, data[a + length] == data[b + length] { length += 1 }
                return length
            }
            func literal(_ byte: UInt8) {
                let (code, bits) = literalCodes[Int(byte)]
                writer.write(code, bits)
            }

            var position = 0
            while position < count {
                // A long run of one value, as flat fills are once filtered, needs no search.
                if position > 0, count - position >= 258, data[position] == data[position - 1],
                   matchLength(position - 1, position, limit: 258) == 258 {
                    let (code, bits) = literalCodes[285]
                    writer.write(code, bits)
                    writer.write(0, 5) // distance 1
                    position += 258
                    continue
                }
                var bestLength = 0
                var bestDistance = 0
                if position + 2 < count {
                    var candidate = Int(head[hash(position)])
                    var chain = 0
                    let limit = min(258, count - position)
                    while candidate >= 0, position - candidate <= windowSize, chain < maxChain {
                        if data[candidate + bestLength] == data[position + bestLength] || bestLength == 0 {
                            let length = matchLength(candidate, position, limit: limit)
                            if length > bestLength {
                                bestLength = length
                                bestDistance = position - candidate
                                if length == limit { break }
                            }
                        }
                        let next = Int(previous[candidate & (windowSize - 1)])
                        if next >= candidate { break } // the slot was reused by a newer position
                        candidate = next
                        chain += 1
                    }
                }

                if bestLength >= 3 {
                    let lengthIndex = Int(lengthSymbol[bestLength])
                    let (code, bits) = literalCodes[257 + lengthIndex]
                    writer.write(code, bits)
                    if lengthExtra[lengthIndex] > 0 {
                        writer.write(UInt32(bestLength - lengthBase[lengthIndex]), lengthExtra[lengthIndex])
                    }
                    var distanceIndex = distanceBase.count - 1
                    while distanceBase[distanceIndex] > bestDistance { distanceIndex -= 1 }
                    writer.write(reversed(UInt32(distanceIndex), 5), 5)
                    if distanceExtra[distanceIndex] > 0 {
                        writer.write(UInt32(bestDistance - distanceBase[distanceIndex]), distanceExtra[distanceIndex])
                    }
                    // Index the start of the match densely, then sparsely: long runs need few entries.
                    let end = position + bestLength
                    var at = position
                    while at < end {
                        insert(at)
                        at += at - position < 8 ? 1 : 16
                    }
                    position = end
                } else {
                    literal(data[position])
                    insert(position)
                    position += 1
                }
            }
        }
        let (endCode, endBits) = literalCodes[256]
        writer.write(endCode, endBits)
        writer.flush()
        appendAdler32(of: input, to: &writer.bytes)
        return writer.bytes
    }

    /// A zlib stream of uncompressed stored blocks, for data the fixed codes would expand.
    public static func zlibStore(_ input: [UInt8]) -> [UInt8] {
        let maxBlock = 65_535
        var out = [UInt8]()
        out.reserveCapacity(2 + input.count + (input.count / maxBlock + 1) * 5 + 4)
        out.append(0x78)
        out.append(0x01)
        var offset = 0
        repeat {
            let length = min(maxBlock, input.count - offset)
            out.append(offset + length >= input.count ? 0x01 : 0x00)
            let len16 = UInt16(length)
            let nlen16 = ~len16
            out.append(UInt8(len16 & 0xFF))
            out.append(UInt8(len16 >> 8))
            out.append(UInt8(nlen16 & 0xFF))
            out.append(UInt8(nlen16 >> 8))
            out.append(contentsOf: input[offset..<(offset + length)])
            offset += length
        } while offset < input.count
        appendAdler32(of: input, to: &out)
        return out
    }

    /// The smaller of the compressed and stored encodings.
    public static func zlib(_ input: [UInt8]) -> [UInt8] {
        let compressed = zlibCompress(input)
        return compressed.count <= input.count + input.count / 65_535 * 5 + 11 ? compressed : zlibStore(input)
    }

    private static func appendAdler32(of input: [UInt8], to out: inout [UInt8]) {
        var s1: UInt32 = 1
        var s2: UInt32 = 0
        input.withUnsafeBufferPointer { data in
            var index = 0
            while index < data.count {
                // 5552 bytes is the most that can be summed before the 32-bit sums could overflow.
                let end = min(index + 5552, data.count)
                while index < end {
                    s1 &+= UInt32(data[index])
                    s2 &+= s1
                    index += 1
                }
                s1 %= 65_521
                s2 %= 65_521
            }
        }
        let adler = (s2 << 16) | s1
        out.append(UInt8(adler >> 24))
        out.append(UInt8((adler >> 16) & 0xFF))
        out.append(UInt8((adler >> 8) & 0xFF))
        out.append(UInt8(adler & 0xFF))
    }
}
