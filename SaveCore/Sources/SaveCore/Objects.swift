import Foundation

public enum ChunkKind: UInt32, Sendable, CaseIterable {
    case board = 1, zombies, plants, projectiles, coins, mowers, gridItems
    case emitters, particles, particleSystems, reanimations, trails, attachments
    case cursor, cursorPreview, advice, seedBank, seedPackets, challenge, music

    var hasBase: Bool {
        switch self {
        case .zombies, .plants, .projectiles, .coins, .cursor, .cursorPreview, .seedBank, .seedPackets: true
        default: false
        }
    }

    public var tailLayout: [FieldLayout] {
        switch self {
        case .zombies: Layouts.zombieTail
        case .plants: Layouts.plantTail
        case .projectiles: Layouts.projectileTail
        case .coins: Layouts.coinTail
        case .mowers: Layouts.lawnMowerTail
        case .gridItems: Layouts.gridItemTail
        case .attachments: Layouts.attachmentTail
        case .cursor: Layouts.cursorObjectTail
        case .cursorPreview: Layouts.cursorPreviewTail
        case .advice: Layouts.messageWidgetTail
        case .seedBank: Layouts.seedBankTail
        case .seedPackets: Layouts.seedPacketTail
        case .challenge: Layouts.challengeTail
        case .music: Layouts.musicTail
        default: []
        }
    }
}

public struct PoolHeader: Sendable {
    public let freeHead, highWater, activeCount, nextKey, capacity: UInt32

    init(_ r: inout BinaryReader, kind: ChunkKind) throws {
        freeHead = try r.read()
        highWater = try r.read()
        activeCount = try r.read()
        nextKey = try r.read()
        capacity = try r.read()
        let expected: UInt32 = kind == .mowers ? 32 : kind == .gridItems ? 128 : 1024
        guard capacity == expected, highWater <= capacity, freeHead <= highWater,
              activeCount <= highWater, (1...65535).contains(nextKey) else {
            throw SaveError.invalid("pool header \(kind)")
        }
    }

    func validate(_ slots: [ObjectRecord]) throws {
        var cursor = freeHead
        var seen = Set<UInt32>()
        while cursor != highWater {
            guard cursor < highWater, seen.insert(cursor).inserted,
                  let next = slots[Int(cursor)].id, next >> 16 == 0 else {
                throw SaveError.invalid("free list")
            }
            cursor = next
        }
        guard seen.count + Int(activeCount) == slots.count else { throw SaveError.invalid("pool size") }
        for (i, slot) in slots.enumerated() where !seen.contains(UInt32(i)) {
            guard let id = slot.id, id >> 16 != 0, Int(id & 65535) == i else {
                throw SaveError.invalid("slot ID")
            }
        }
    }
}

public struct ObjectRecord: Sendable {
    public let kind: ChunkKind
    public let id: UInt32?
    public var isActive: Bool { id.map { $0 >> 16 != 0 } ?? true }
    public let fields: [TLV]

    init(kind: ChunkKind, id: UInt32?, fields: [TLV]) throws {
        self.kind = kind
        self.id = id
        self.fields = fields
        for field in fields {
            var r = field.reader
            if field.id == 1 {
                switch kind {
                case .reanimations:
                    _ = try r.take(136)
                    guard r.remaining % 84 == 0 else { throw SaveError.invalid("animation tracks") }
                case .trails:
                    _ = try r.take(222)
                    try Self.validateCount(field, Layouts.trail, "mNumTrailPoints", 20)
                default:
                    if kind.hasBase { _ = try r.take(25) }
                }
            } else if field.id == 100, let last = kind.tailLayout.last {
                _ = try r.take(last.offset + last.width)
                switch kind {
                case .attachments: try Self.validateCount(field, kind.tailLayout, "mNumEffects", 16)
                case .gridItems: try Self.validateCount(field, kind.tailLayout, "mMotionTrailCount", 12)
                case .seedBank: try Self.validateCount(field, kind.tailLayout, "mNumPackets", 10)
                default: break
                }
            }
        }
    }

    private static func validateCount(_ field: TLV, _ layout: [FieldLayout], _ key: String, _ max: Int32) throws {
        guard let member = layout.first(where: { $0.name == key }),
              case .signed(let value) = try member.decode(field), (0...max).contains(value)
        else { throw SaveError.invalid(key) }
    }

    public func particleSystem() throws -> ParticleSystemRecord? {
        guard kind == .particleSystems, let field = try fields.unique(1) else { return nil }
        return try ParticleSystemRecord(field.reader)
    }

    public func track(at index: Int) throws -> [String: FieldValue]? {
        guard kind == .reanimations, let base = try fields.unique(1) else { return nil }
        var r = base.reader
        _ = try r.take(136)
        guard index >= 0, index < r.remaining / 84 else { throw SaveError.outOfRange("track") }
        _ = try r.take(index * 84)
        return try Layouts.reanimTrackInstance.values(in: r)
    }
}

public struct ChunkBody: Sendable {
    public let board: [TLV]
    public let pool: PoolHeader?
    public let objects: [ObjectRecord]
    public let trailing: Data

    init(_ kind: ChunkKind, _ input: BinaryReader, budget: inout Int) throws {
        var r = input
        var header: PoolHeader?
        var records = [ObjectRecord]()
        if kind == .board {
            board = try TLV.parse(r.blob(), budget: &budget)
            for field in board {
                if let key = BoardKey(rawValue: field.id), field.range.count < key.layout.width {
                    throw SaveError.invalid("short board field \(field.id)")
                }
                if field.id == BoardKey.numWaves.rawValue,
                   case .signed(let n) = try BoardKey.numWaves.layout.decode(field),
                   !(0...100).contains(n) { throw SaveError.invalid("wave count") }
            }
        } else {
            board = []
            let count: Int
            if (2...13).contains(kind.rawValue) {
                let h = try PoolHeader(&r, kind: kind)
                header = h
                count = Int(h.highWater)
            } else if kind == .seedPackets {
                count = try r.count(max: 10, stride: 4)
            } else {
                count = 1
            }
            guard budget >= count else { throw SaveError.limit("slots") }
            budget -= count
            for _ in 0..<count {
                let id = header == nil ? nil : try r.read(UInt32.self)
                let fields: [TLV]
                if kind == .emitters || kind == .particles {
                    fields = []
                } else {
                    fields = try TLV.parse(r.blob(), budget: &budget)
                }
                records.append(try ObjectRecord(kind: kind, id: id, fields: fields))
            }
            try header?.validate(records)
        }
        pool = header
        objects = records
        trailing = try r.bytes(r.remaining)
    }
}
