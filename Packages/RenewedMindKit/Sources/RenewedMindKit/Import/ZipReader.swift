import Foundation

/// Errors from reading a zip archive.
public enum ZipError: Error, Equatable, Sendable {
    case notAZip
    case truncated
    case unsupported(String)
    case corruptData
    case checksumMismatch
    case tooLarge
}

/// A minimal, read-only zip reader: central directory, stored and deflate entries, CRC-32 check.
/// Written in pure Swift because Foundation has no zip API on Linux or iOS.
public struct ZipReader: Sendable {
    /// Largest inflated size accepted for one entry (guards against zip bombs).
    public static let maxEntrySize = 64 * 1024 * 1024

    public struct Entry: Sendable, Equatable {
        public let name: String
        let method: UInt16
        let flags: UInt16
        let crc: UInt32
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    public let entries: [Entry]
    private let bytes: [UInt8]

    public static func isZip(_ data: Data) -> Bool {
        data.count >= 4 && data.prefix(4) == Data([0x50, 0x4B, 0x03, 0x04])
    }

    public init(data: Data) throws {
        let bytes = [UInt8](data)
        self.bytes = bytes
        guard bytes.count >= 22 else { throw ZipError.notAZip }
        // Find the end-of-central-directory record (it may be followed by a comment up to 65,535 bytes).
        var eocd = -1
        let lowest = max(0, bytes.count - 22 - 65_535)
        var i = bytes.count - 22
        while i >= lowest {
            if bytes[i] == 0x50, bytes[i + 1] == 0x4B, bytes[i + 2] == 0x05, bytes[i + 3] == 0x06 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else {
            throw Self.isZip(data) ? ZipError.truncated : ZipError.notAZip
        }
        let count = Int(Self.u16(bytes, eocd + 10))
        let cdSize = Int(Self.u32(bytes, eocd + 12))
        let cdOffset = Int(Self.u32(bytes, eocd + 16))
        if count == 0xFFFF || cdOffset == 0xFFFF_FFFF { throw ZipError.unsupported("zip64") }
        guard cdOffset + cdSize <= eocd else { throw ZipError.truncated }
        var entries: [Entry] = []
        var p = cdOffset
        for _ in 0..<count {
            guard p + 46 <= bytes.count, Self.u32(bytes, p) == 0x0201_4B50 else { throw ZipError.truncated }
            let flags = Self.u16(bytes, p + 8)
            let method = Self.u16(bytes, p + 10)
            let crc = Self.u32(bytes, p + 16)
            let compressed = Int(Self.u32(bytes, p + 20))
            let uncompressed = Int(Self.u32(bytes, p + 24))
            let nameLength = Int(Self.u16(bytes, p + 28))
            let extraLength = Int(Self.u16(bytes, p + 30))
            let commentLength = Int(Self.u16(bytes, p + 32))
            let local = Int(Self.u32(bytes, p + 42))
            guard p + 46 + nameLength <= bytes.count else { throw ZipError.truncated }
            let name = String(decoding: bytes[(p + 46)..<(p + 46 + nameLength)], as: UTF8.self)
            entries.append(Entry(name: name, method: method, flags: flags, crc: crc, compressedSize: compressed,
                                 uncompressedSize: uncompressed, localHeaderOffset: local))
            p += 46 + nameLength + extraLength + commentLength
        }
        self.entries = entries
    }

    public func entry(named name: String) -> Entry? { entries.first { $0.name == name } }

    /// The uncompressed bytes of an entry, checked against its CRC-32.
    public func contents(of entry: Entry) throws -> Data {
        if entry.flags & 0x1 != 0 { throw ZipError.unsupported("encrypted") }
        guard entry.uncompressedSize <= Self.maxEntrySize else { throw ZipError.tooLarge }
        let h = entry.localHeaderOffset
        guard h + 30 <= bytes.count, Self.u32(bytes, h) == 0x0403_4B50 else { throw ZipError.truncated }
        let start = h + 30 + Int(Self.u16(bytes, h + 26)) + Int(Self.u16(bytes, h + 28))
        guard start + entry.compressedSize <= bytes.count else { throw ZipError.truncated }
        let slice = Array(bytes[start..<(start + entry.compressedSize)])
        let output: [UInt8]
        switch entry.method {
        case 0: output = slice
        case 8: output = try Inflate.inflate(slice, limit: Self.maxEntrySize)
        default: throw ZipError.unsupported("method \(entry.method)")
        }
        guard output.count == entry.uncompressedSize else { throw ZipError.corruptData }
        guard CRC32.checksum(output) == entry.crc else { throw ZipError.checksumMismatch }
        return Data(output)
    }

    static func u16(_ b: [UInt8], _ i: Int) -> UInt16 { UInt16(b[i]) | UInt16(b[i + 1]) << 8 }
    static func u32(_ b: [UInt8], _ i: Int) -> UInt32 {
        UInt32(b[i]) | UInt32(b[i + 1]) << 8 | UInt32(b[i + 2]) << 16 | UInt32(b[i + 3]) << 24
    }
}

/// CRC-32 (IEEE 802.3), as used by zip.
public enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { n -> UInt32 in
        var c = UInt32(n)
        for _ in 0..<8 { c = (c & 1) != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        return c
    }

    public static func checksum(_ bytes: [UInt8]) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        for b in bytes { c = table[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFF_FFFF
    }
}

/// Raw DEFLATE decoder (RFC 1951): stored, fixed-Huffman and dynamic-Huffman blocks.
public enum Inflate {
    private struct Huffman {
        var counts = [Int](repeating: 0, count: 16)
        var symbols: [Int]

        init(lengths: [Int]) throws {
            symbols = [Int](repeating: 0, count: lengths.count)
            for l in lengths { counts[l] += 1 }
            counts[0] = 0
            var left = 1
            for len in 1..<16 {
                left <<= 1
                left -= counts[len]
                if left < 0 { throw ZipError.corruptData }
            }
            var offsets = [Int](repeating: 0, count: 16)
            for len in 1..<15 { offsets[len + 1] = offsets[len] + counts[len] }
            for (symbol, l) in lengths.enumerated() where l != 0 {
                symbols[offsets[l]] = symbol
                offsets[l] += 1
            }
        }
    }

    private struct BitReader {
        let input: [UInt8]
        var position = 0
        var bitBuffer = 0
        var bitCount = 0

        mutating func bits(_ need: Int) throws -> Int {
            var value = bitBuffer
            while bitCount < need {
                guard position < input.count else { throw ZipError.truncated }
                value |= Int(input[position]) << bitCount
                position += 1
                bitCount += 8
            }
            bitBuffer = value >> need
            bitCount -= need
            return value & ((1 << need) - 1)
        }

        mutating func decode(_ h: Huffman) throws -> Int {
            var code = 0, first = 0, index = 0
            for len in 1..<16 {
                code |= try bits(1)
                let count = h.counts[len]
                if code - count < first { return h.symbols[index + (code - first)] }
                index += count
                first += count
                first <<= 1
                code <<= 1
            }
            throw ZipError.corruptData
        }
    }

    private static let lengthBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59,
                                     67, 83, 99, 115, 131, 163, 195, 227, 258]
    private static let lengthExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    private static let distBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769,
                                   1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
    private static let distExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

    public static func inflate(_ input: [UInt8], limit: Int = ZipReader.maxEntrySize) throws -> [UInt8] {
        var reader = BitReader(input: input)
        var out: [UInt8] = []
        out.reserveCapacity(min(limit, input.count * 4))
        var last = 0
        repeat {
            last = try reader.bits(1)
            let type = try reader.bits(2)
            switch type {
            case 0:
                reader.bitBuffer = 0
                reader.bitCount = 0
                guard reader.position + 4 <= input.count else { throw ZipError.truncated }
                let len = Int(input[reader.position]) | Int(input[reader.position + 1]) << 8
                let nlen = Int(input[reader.position + 2]) | Int(input[reader.position + 3]) << 8
                guard len == (~nlen & 0xFFFF) else { throw ZipError.corruptData }
                reader.position += 4
                guard reader.position + len <= input.count else { throw ZipError.truncated }
                guard out.count + len <= limit else { throw ZipError.tooLarge }
                out.append(contentsOf: input[reader.position..<(reader.position + len)])
                reader.position += len
            case 1:
                var lengths = [Int](repeating: 8, count: 288)
                for i in 144..<256 { lengths[i] = 9 }
                for i in 256..<280 { lengths[i] = 7 }
                let lit = try Huffman(lengths: lengths)
                let dist = try Huffman(lengths: [Int](repeating: 5, count: 30))
                try codes(&reader, &out, lit, dist, limit)
            case 2:
                let nlen = try reader.bits(5) + 257
                let ndist = try reader.bits(5) + 1
                let ncode = try reader.bits(4) + 4
                guard nlen <= 286, ndist <= 30 else { throw ZipError.corruptData }
                let order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
                var codeLengths = [Int](repeating: 0, count: 19)
                for i in 0..<ncode { codeLengths[order[i]] = try reader.bits(3) }
                let lencode = try Huffman(lengths: codeLengths)
                var lengths: [Int] = []
                while lengths.count < nlen + ndist {
                    let symbol = try reader.decode(lencode)
                    switch symbol {
                    case 0..<16: lengths.append(symbol)
                    case 16:
                        guard let previous = lengths.last else { throw ZipError.corruptData }
                        lengths += [Int](repeating: previous, count: 3 + (try reader.bits(2)))
                    case 17: lengths += [Int](repeating: 0, count: 3 + (try reader.bits(3)))
                    default: lengths += [Int](repeating: 0, count: 11 + (try reader.bits(7)))
                    }
                }
                guard lengths.count == nlen + ndist, lengths[256] != 0 else { throw ZipError.corruptData }
                let lit = try Huffman(lengths: Array(lengths[0..<nlen]))
                let dist = try Huffman(lengths: Array(lengths[nlen...]))
                try codes(&reader, &out, lit, dist, limit)
            default:
                throw ZipError.corruptData
            }
        } while last == 0
        return out
    }

    private static func codes(_ reader: inout BitReader, _ out: inout [UInt8], _ lit: Huffman, _ dist: Huffman,
                              _ limit: Int) throws {
        while true {
            let symbol = try reader.decode(lit)
            if symbol < 256 {
                guard out.count < limit else { throw ZipError.tooLarge }
                out.append(UInt8(symbol))
            } else if symbol == 256 {
                return
            } else {
                let s = symbol - 257
                guard s < 29 else { throw ZipError.corruptData }
                let length = lengthBase[s] + (try reader.bits(lengthExtra[s]))
                let d = try reader.decode(dist)
                guard d < 30 else { throw ZipError.corruptData }
                let distance = distBase[d] + (try reader.bits(distExtra[d]))
                guard distance <= out.count else { throw ZipError.corruptData }
                guard out.count + length <= limit else { throw ZipError.tooLarge }
                var from = out.count - distance
                for _ in 0..<length {
                    out.append(out[from])
                    from += 1
                }
            }
        }
    }
}
