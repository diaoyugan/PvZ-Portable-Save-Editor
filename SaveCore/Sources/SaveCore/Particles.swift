// SaveGame.cpp 1245–1338. Chunks 8 and 9 store IDs only, their
// corresponding records follow the ID lists in chunk 10.
extension Array where Element == FieldLayout {
    func values(in reader: BinaryReader) throws -> [String: FieldValue] {
        var result: [String: FieldValue] = [:]
        for member in self { result[member.name] = try member.decode(reader) }
        return result
    }
}

private extension BinaryReader {
    mutating func identifiers() throws -> [UInt32] {
        let n = try count(max: 1024, stride: 4)
        return try (0..<n).map { _ in try read(UInt32.self) }
    }
}

public struct ParticleSystemRecord: Sendable {
    public struct Emitter: Sendable {
        public let id: UInt32
        public let definitionIndex: Int32
        public let particleIDs: [UInt32]
        private let fixed, particles: BinaryReader

        init(id: UInt32, reader: inout BinaryReader) throws {
            self.id = id
            definitionIndex = try reader.read()
            guard definitionIndex >= 0 else { throw SaveError.invalid("emitter definition") }
            particleIDs = try reader.identifiers()
            fixed = try reader.subreader(142)
            particles = try reader.subreader(152 * particleIDs.count)
        }

        public func attributes() throws -> [String: FieldValue] {
            try Layouts.particleEmitter.values(in: fixed)
        }

        public func particle(at index: Int) throws -> [String: FieldValue] {
            guard particleIDs.indices.contains(index) else { throw SaveError.outOfRange("particle") }
            var r = particles
            _ = try r.take(index * 152)
            return try Layouts.particle.values(in: r)
        }
    }

    public let definition: GameValue<ParticleEffect>
    public let emitters: [Emitter]
    private let tail: BinaryReader

    init(_ input: BinaryReader) throws {
        var r = input
        definition = try GameValue(r.read())
        let ids = try r.identifiers()
        emitters = try ids.map { try Emitter(id: $0, reader: &r) }
        tail = try r.subreader(11)
    }

    public func attributes() throws -> [String: FieldValue] {
        try Layouts.particleSystem.values(in: tail)
    }
}
