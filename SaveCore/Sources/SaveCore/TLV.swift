import Foundation

public struct TLV: Sendable {
    public let id: UInt32
    public let range: Range<Int>
    let reader: BinaryReader
    public var value: Data { reader.data.subdata(in: range) }
    public func serialized() -> Data { reader.data.subdata(in: (range.lowerBound - 8)..<range.upperBound) }

    static func parse(_ input: BinaryReader, budget: inout Int) throws -> [TLV] {
        var r = input
        var fields = [TLV]()
        while r.remaining > 0 {
            guard budget > 0 else { throw SaveError.limit("TLV count") }
            budget -= 1
            let id = try r.read(UInt32.self)
            let body = try r.blob()
            fields.append(TLV(id: id, range: body.offset..<body.end, reader: body))
        }
        return fields
    }
}

extension Array where Element == TLV {
    func unique(_ id: UInt32) throws -> TLV? {
        var match: TLV?
        for field in self where field.id == id {
            guard match == nil else { throw SaveError.ambiguous("field \(id)") }
            match = field
        }
        return match
    }
}
