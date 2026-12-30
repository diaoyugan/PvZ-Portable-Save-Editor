import Foundation

public struct ProfileIndex: Sendable {
    public struct Entry: Sendable {
        public let nameBytes: Data
        public var name: String? { String(data: nameBytes, encoding: .utf8) }
        public let useSequence: UInt32
        public let id: UInt32
    }

    public let entries: [Entry]
    public let trailing: Data

    public init(_ data: Data) throws {
        var reader = try BinaryReader(data)
        try reader.version(14)
        let count = Int(try reader.read(UInt16.self))
        guard count <= reader.remaining / 10 else { throw SaveError.invalid("profile count") }
        var ids = Set<UInt32>()
        var names = Set<Data>()
        var records = [Entry]()
        for _ in 0..<count {
            let length = Int(try reader.read(UInt16.self))
            let name = try reader.bytes(length)
            let sequence = try reader.read(UInt32.self)
            let id = try reader.read(UInt32.self)
            guard ids.insert(id).inserted, names.insert(name).inserted,
                  id != .max, sequence != .max else { throw SaveError.invalid("profile identity") }
            records.append(Entry(nameBytes: name, useSequence: sequence, id: id))
        }
        entries = records
        trailing = try reader.bytes(reader.remaining)
    }

    public func serialized() -> Data {
        var data = Data()
        data.appendLE(UInt32(14))
        data.appendLE(UInt16(entries.count))
        for record in entries {
            data.appendLE(UInt16(record.nameBytes.count))
            data.append(record.nameBytes)
            data.appendLE(record.useSequence)
            data.appendLE(record.id)
        }
        data.append(trailing)
        return data
    }
}
