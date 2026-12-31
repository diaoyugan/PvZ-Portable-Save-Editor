import Foundation

// PlayerInfo.h PottedPlant, PlayerInfo.cpp 316–331, ZenGarden.cpp 40–105,
// 322–398, 533–586, 649–668, 802–910 and 1924–1958 (PvZ-Portable 0.3.2).
public struct PotEdit: Sendable, Equatable {
    public var seed, garden, x, y, facing, age, need, fed, threshold: Int32
    public var watered, fulfilled, fertilized, chocolate: Int64

    public init() {
        seed = 0; garden = 0; x = 0; y = 0; facing = 0; age = 0
        need = 0; fed = 0; threshold = 3
        watered = 0; fulfilled = 0; fertilized = 0; chocolate = 0
    }

    public init(_ plant: PottedPlant) {
        seed = plant.seed.rawValue; garden = plant.garden.rawValue
        x = plant.x; y = plant.y; facing = plant.facing.rawValue
        age = plant.age.rawValue; need = plant.need.rawValue
        fed = plant.timesFed; threshold = plant.feedingsPerGrow
        watered = plant.lastWatered; fulfilled = plant.lastNeedFulfilled
        fertilized = plant.lastFertilized; chocolate = plant.lastChocolate
    }

    public static let seeds: [Int32] = (0...39).filter { $0 != 33 }
    public static func slots(_ garden: Int32) -> Int32 {
        switch garden {
        case 0: 32
        case 1, 3: 8
        case 2: 1
        default: 0
        }
    }

    public var aquatic: Bool { [16, 19, 24].contains(seed) }

    public mutating func grow(to stage: Int32) {
        guard stage != age else { return }
        age = stage
        need = 0
        fed = 0
    }

    public mutating func satisfy(at time: Int64) {
        need = 0
        fed = 0
        fulfilled = time
    }

    fileprivate func validate(in player: PlayerSave, previous: Self?) throws {
        guard Self.seeds.contains(seed), (0...1).contains(facing), (0...3).contains(age),
              (3...5).contains(threshold), (0...threshold).contains(fed),
              need == 0 || (age == 3 && (need == 3 || need == 4)) else {
            throw SaveError.invalid("plant")
        }
        guard (0..<8).contains(x), (0..<4).contains(y), y * 8 + x < Self.slots(garden),
              player.ownsGarden(garden), garden != 3 || aquatic else {
            throw SaveError.invalid("garden")
        }
        let now = Int64(Date().timeIntervalSince1970)
        for key in [\Self.watered, \Self.fulfilled, \Self.fertilized, \Self.chocolate] {
            let time = self[keyPath: key]
            if previous?[keyPath: key] != time && !(0...now).contains(time) {
                throw SaveError.outOfRange("timestamp")
            }
        }
    }

    fileprivate func record(replacing old: PottedPlant?) throws -> Data {
        var record = Data()
        let variation: Int32
        if let old, old.seed.rawValue == seed {
            variation = old.variation.rawValue
        } else {
            guard old == nil || old?.variation.rawValue == 0 ||
                (old?.seed.rawValue == 38 && (2...12).contains(old?.variation.rawValue ?? -1))
            else { throw SaveError.invalid("plant") }
            variation = seed == 38 ? 2 : 0
        }
        for value in [seed, garden, x, y, facing] { record.appendLE(value) }
        record.appendLE(old?.padding1 ?? 0)
        record.appendLE(watered)
        for value in [variation, age, fed, threshold, need] { record.appendLE(value) }
        record.appendLE(old?.padding2 ?? 0)
        for value in [fulfilled, fertilized, chocolate, old?.futureAttribute ?? 0] { record.appendLE(value) }
        return record
    }
}

extension PlayerSave {
    public func ownsGarden(_ garden: Int32) -> Bool {
        switch garden {
        case 0: true
        case 1: purchases[18] > 0
        case 2: purchases[19] > 0
        case 3: purchases[25] > 0
        default: false
        }
    }

    public func freePosition(in garden: Int32, excluding index: Int? = nil) -> Int32? {
        guard ownsGarden(garden) else { return nil }
        return (0..<PotEdit.slots(garden)).first { position in
            !plants.indices.contains { i in
                let p = plants[i]
                return i != index && p.garden.rawValue == garden && p.x == position % 8 && p.y == position / 8
            }
        }
    }

    public mutating func putPlant(_ edit: PotEdit, at index: Int? = nil) throws {
        if let index, !plants.indices.contains(index) { throw SaveError.outOfRange("index") }
        let count = plants.count
        guard index != nil || count < 200 else { throw SaveError.limit("garden") }
        let old = index.map { plants[$0] }
        let previous = old.map(PotEdit.init)
        if let previous { try previous.validate(in: self, previous: previous) }
        try edit.validate(in: self, previous: previous)
        let bytes = try edit.record(replacing: old)
        let start = 820 + (index ?? count) * 88
        var updated = self
        try updated.editBytes {
            $0.replaceSubrange(start..<(start + (index == nil ? 0 : 88)), with: bytes)
            if index == nil { try $0.writeLE(UInt32(count + 1), at: 816) }
        }
        try updated.checkGarden()
        self = updated
    }

    public mutating func removePlant(at index: Int) throws {
        guard plants.indices.contains(index) else { throw SaveError.outOfRange("index") }
        try checkGarden()
        let start = 820 + index * 88
        let count = UInt32(plants.count - 1)
        try editBytes {
            $0.removeSubrange(start..<(start + 88))
            try $0.writeLE(count, at: 816)
        }
    }

    private func checkGarden() throws {
        var positions = Set<Int32>()
        for plant in plants {
            let p = PotEdit(plant)
            try p.validate(in: self, previous: p)
            guard positions.insert(p.garden * 32 + p.y * 8 + p.x).inserted else {
                throw SaveError.invalid("occupied")
            }
        }
    }

    public mutating func tendGarden(stage: Int32? = nil, fulfill: Bool = false) throws {
        var draft = self
        let now = Int64(Date().timeIntervalSince1970)
        for (i, plant) in plants.enumerated() {
            var edit = PotEdit(plant)
            if let stage { edit.grow(to: stage) }
            if fulfill && edit.age == 3 && edit.garden != 2 { edit.satisfy(at: now) }
            if edit != PotEdit(plant) { try draft.putPlant(edit, at: i) }
        }
        self = draft
    }
}
