import Foundation

public struct LevelSave: Sendable {
    static let magic = Data("PVZP_SAVE4\0\0".utf8)
    private let bytes: Data
    public let payloadSize: Int
    public let checksum: UInt32
    public let chunks: [Chunk]
    public var trailing: Data { bytes.subdata(in: (24 + payloadSize)..<bytes.count) }

    public init(_ data: Data) throws {
        var input = try BinaryReader(data)
        guard try input.bytes(12) == Self.magic else { throw SaveError.invalid("V4 magic") }
        try input.version(1)
        payloadSize = Int(try input.read(UInt32.self))
        checksum = try input.read()
        bytes = input.data
        let payload = try input.subreader(payloadSize)
        guard CRC32.checksum(bytes[24..<payload.end]) == checksum else { throw SaveError.checksum }
        var budget = Limits.entries
        let blocks = try TLV.parse(payload, budget: &budget)
        guard blocks.contains(where: { $0.id == 1 }) else { throw SaveError.invalid("missing board") }
        chunks = try blocks.map { try Chunk($0, budget: &budget) }
        try validateParticleLinks()
    }

    // Only these ownership lists are dereferenced during particle decoding.
    // Ordinary target IDs can be stale during gameplay and are left untouched.
    private func validateParticleLinks() throws {
        guard chunks.contains(where: { $0.kind == .particleSystems }) else { return }
        var emitters = Set<UInt32>()
        var particles = Set<UInt32>()
        for chunk in chunks {
            switch chunk.kind {
            case .emitters, .particles:
                for body in chunk.bodies {
                    let ids = body.objects.filter(\.isActive).compactMap(\.id)
                    if chunk.kind == .emitters { emitters = Set(ids) }
                    else { particles = Set(ids) }
                }
            case .particleSystems:
                for body in chunk.bodies {
                    for slot in body.objects {
                        for field in slot.fields where field.id == 1 {
                            let system = try ParticleSystemRecord(field.reader)
                            for emitter in system.emitters {
                                guard emitters.contains(emitter.id),
                                      emitter.particleIDs.allSatisfy(particles.contains)
                                else { throw SaveError.invalid("particle references") }
                            }
                        }
                    }
                }
            default: break
            }
        }
    }

    public func serialized() -> Data { bytes }

    public struct Chunk: Sendable {
        public let record: TLV
        public let kind: ChunkKind?
        public let fields: [TLV]
        // Each occurrence of wrapper field 1 has its own body, in disk order.
        public let bodies: [ChunkBody]

        init(_ record: TLV, budget: inout Int) throws {
            self.record = record
            kind = ChunkKind(rawValue: record.id)
            guard let kind else {
                fields = []
                bodies = []
                return
            }
            var reader = record.reader
            try reader.version(1)
            fields = try TLV.parse(reader, budget: &budget)
            let contents = fields.filter { $0.id == 1 }
            guard !contents.isEmpty else { throw SaveError.invalid("missing chunk body") }
            bodies = try contents.map { try ChunkBody(kind, $0.reader, budget: &budget) }
        }
    }

    // All variable-size structures remain immutable. Reparse after a patch so no
    // decoded view can retain stale offsets, values or checksum information.
    mutating func patch(_ value: Int32, at offset: Int) throws {
        try patchWords([offset: UInt32(bitPattern: value)])
    }

    mutating func patchWords(_ words: [Int: UInt32], flags: [Int: UInt8] = [:]) throws {
        guard !words.isEmpty || !flags.isEmpty else { return }
        var result = bytes
        for (offset, flag) in flags {
            guard (24..<(24 + payloadSize)).contains(offset), flag <= 1 else { throw SaveError.invalid("flag") }
            result[offset] = flag
        }
        for (offset, value) in words {
            guard offset >= 24, offset <= 24 + payloadSize - 4 else {
                throw SaveError.invalid("payload offset")
            }
            try result.writeLE(value, at: offset)
        }
        let crc = CRC32.checksum(result[24..<(24 + payloadSize)])
        try result.writeLE(crc, at: 20)
        self = try LevelSave(result)
    }
}
