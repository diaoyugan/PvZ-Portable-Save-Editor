import Foundation

public struct FieldLayout: Sendable {
    public enum Format: Sendable {
        case bool, byte, i32, u32, i64, f32, rowWeights, matrix, effect, rect
        case magnet, plant, motion, transform, color, vector

        public var members: [FieldLayout] {
            switch self {
            case .magnet: Layouts.magnetItem
            case .plant: Layouts.pottedPlant
            case .motion: Layouts.motionTrailFrame
            case .effect: Layouts.attachEffect
            case .transform: Layouts.reanimTransform
            default: []
            }
        }
    }
    public let name: String
    public let offset: Int
    public let format: Format
    public let width: Int

    init(_ name: String, _ offset: Int, _ format: Format, _ width: Int) {
        self.name = name
        self.offset = offset
        self.format = format
        self.width = width
    }

    func decode(_ field: TLV) throws -> FieldValue {
        try decode(field.reader)
    }

    func decode(_ input: BinaryReader) throws -> FieldValue {
        var r = input
        _ = try r.take(offset)
        var body = try r.subreader(width)
        switch format {
        case .bool where width == 1: return .flag(try body.read(UInt8.self) != 0)
        case .i32 where width == 4: return .signed(try body.read())
        case .u32 where width == 4: return .unsigned(try body.read())
        case .i64 where width == 8: return .wide(try body.read())
        case .f32 where width == 4: return .float(Float(bitPattern: try body.read()))
        case .i32: return .integers(try (0..<(width / 4)).map { _ in try body.read(Int32.self) })
        case .u32: return .ids(try (0..<(width / 4)).map { _ in try body.read(UInt32.self) })
        default: return .bytes(try body.bytes(width))
        }
    }
}

public enum FieldValue: Sendable, Equatable {
    case signed(Int32), unsigned(UInt32), wide(Int64), float(Float), flag(Bool)
    case integers([Int32]), ids([UInt32]), bytes(Data)
}

extension ObjectRecord {
    public func attributes() throws -> [String: FieldValue] {
        var result = [String: FieldValue](minimumCapacity: kind.tailLayout.count + (kind.hasBase ? Layouts.gameObject.count : 0))
        if let base = try fields.unique(1) {
            let layout: [FieldLayout]
            switch kind {
            case .reanimations: layout = Layouts.reanimation
            case .trails: layout = Layouts.trail
            default: layout = kind.hasBase ? Layouts.gameObject : []
            }
            for member in layout { result[member.name] = try member.decode(base) }
        }
        if !kind.tailLayout.isEmpty, let tail = try fields.unique(100) {
            for member in kind.tailLayout { result[member.name] = try member.decode(tail) }
        }
        return result
    }

    public struct Actor: Sendable {
        public enum Species: Sendable {
            case plant(GameValue<SeedType>)
            case zombie(GameValue<ZombieType>)
        }
        public let id: UInt32
        public let species: Species
        public let row, health, maximum: Int32
    }

    public func actor() throws -> Actor? {
        guard isActive, kind == .plants || kind == .zombies else { return nil }
        return actor(from: try attributes())
    }

    func actor(from values: [String: FieldValue]) -> Actor? {
        guard isActive, let id, kind == .plants || kind == .zombies else { return nil }
        let plant = kind == .plants
        guard case .signed(let row) = values["mRow"],
              case .signed(let type) = values[plant ? "mSeedType" : "mZombieType"],
              case .signed(let health) = values[plant ? "mPlantHealth" : "mBodyHealth"],
              case .signed(let maximum) = values[plant ? "mPlantMaxHealth" : "mBodyMaxHealth"] else {
            return nil
        }
        return Actor(id: id, species: plant ? .plant(GameValue(type)) : .zombie(GameValue(type)),
                     row: row, health: health, maximum: maximum)
    }
}

extension LevelSave {
    public func body(_ kind: ChunkKind) throws -> ChunkBody? {
        var result: ChunkBody?
        for chunk in chunks where chunk.kind == kind {
            guard result == nil, chunk.bodies.count == 1 else { throw SaveError.ambiguous("chunk") }
            result = chunk.bodies[0]
        }
        return result
    }

    public func value(_ key: BoardKey) throws -> FieldValue? {
        guard let field = try body(.board)?.board.unique(key.rawValue) else { return nil }
        return try key.layout.decode(field)
    }

    public var sun: Int32? {
        get throws {
            if case .signed(let amount) = try value(.sunMoney) { return amount }
            return nil
        }
    }

    public mutating func setSun(_ amount: Int32) throws {
        guard (0...9990).contains(amount) else { throw SaveError.outOfRange("sun") }
        guard let field = try body(.board)?.board.unique(BoardKey.sunMoney.rawValue),
              field.range.count == 4 else { throw SaveError.invalid("sun field") }
        try patch(amount, at: field.range.lowerBound)
    }

    // Only adjust a living actor within its existing maximum. Never revive,
    // change species, remove objects or rebuild the ID/free-list graph.
    public mutating func setHealth(_ value: Int32, kind: ChunkKind, id: UInt32) throws {
        guard kind == .plants || kind == .zombies,
              let record = try body(kind)?.objects.first(where: { $0.id == id }),
              let field = try record.fields.unique(100),
              let member = kind.tailLayout.first(where: {
                  $0.name == (kind == .plants ? "mPlantHealth" : "mBodyHealth")
              }) else { throw SaveError.invalid("actor") }
        let values = try record.attributes()
        guard let actor = record.actor(from: values), actor.health > 0,
              values["mDead"] == .flag(false) else { throw SaveError.invalid("actor") }
        guard value > 0, value <= actor.maximum else { throw SaveError.outOfRange("health") }
        try patch(value, at: field.range.lowerBound + member.offset)
    }
}
