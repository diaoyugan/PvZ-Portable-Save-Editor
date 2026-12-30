import Foundation

public enum SaveError: Error, Equatable, Sendable {
    case truncated(offset: Int, requested: Int)
    case unsupportedVersion(UInt32)
    case invalid(String)
    case limit(String)
    case checksum
    case ambiguous(String)
    case outOfRange(String)
    case invalidJSON
}

// Limits are editor resource budgets, not claims about game constants.
enum Limits {
    static let file = 32 * 1024 * 1024
    static let entries = 65536
}

struct BinaryReader: Sendable {
    let data: Data
    private(set) var offset: Int
    let end: Int
    var remaining: Int { end - offset }

    init(_ data: Data) throws {
        guard data.count <= Limits.file else { throw SaveError.limit("file") }
        self.data = Data(data)
        offset = 0
        end = data.count
    }

    private init(data: Data, range: Range<Int>) {
        self.data = data
        offset = range.lowerBound
        end = range.upperBound
    }

    mutating func take(_ length: Int) throws -> Range<Int> {
        guard length >= 0, length <= remaining else {
            throw SaveError.truncated(offset: offset, requested: length)
        }
        let start = offset
        offset += length
        return start..<offset
    }

    mutating func subreader(_ length: Int) throws -> BinaryReader {
        let range = try take(length)
        return BinaryReader(data: data, range: range)
    }

    mutating func read<T: FixedWidthInteger>(_ type: T.Type = T.self) throws -> T {
        let range = try take(MemoryLayout<T>.size)
        return data.withUnsafeBytes {
            T(littleEndian: $0.loadUnaligned(fromByteOffset: range.lowerBound, as: T.self))
        }
    }

    mutating func bytes(_ length: Int) throws -> Data {
        let range = try take(length)
        return data.subdata(in: range)
    }

    mutating func version(_ expected: UInt32) throws {
        let v = try read(UInt32.self)
        guard v == expected else { throw SaveError.unsupportedVersion(v) }
    }

    mutating func count(max: Int, stride: Int) throws -> Int {
        let n = Int(try read(UInt32.self))
        guard n <= max, n <= remaining / stride else { throw SaveError.invalid("count at \(offset - 4)") }
        return n
    }

    mutating func blob() throws -> BinaryReader {
        let length = try read(UInt32.self)
        return try subreader(Int(length))
    }
}

extension Data {
    mutating func writeLE<T: FixedWidthInteger>(_ value: T, at offset: Int) throws {
        let width = MemoryLayout<T>.size
        guard offset >= 0, offset <= count - width else {
            throw SaveError.truncated(offset: offset, requested: width)
        }
        let start = startIndex + offset
        Swift.withUnsafeBytes(of: value.littleEndian) {
            replaceSubrange(start..<(start + width), with: $0)
        }
    }

    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
