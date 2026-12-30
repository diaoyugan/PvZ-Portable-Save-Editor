import Foundation

public enum PlayerStat: Int, Sendable, CaseIterable {
    case playTimeActivePlayer = 0
    case playTimeInactivePlayer = 1
    case hasUsedCheatKeys = 2
    case hasWokenStinky = 3
    case didntPurchasePacketUpgrade = 4
    case lastStinkyChocolateTime = 5
    case stinkyPosX = 6
    case stinkyPosY = 7
    case hasUnlockedMinigames = 8
    case hasUnlockedPuzzleMode = 9
    case hasNewMiniGame = 10
    case hasNewScaryPotter = 11
    case hasNewIZombie = 12
    case hasNewSurvival = 13
    case hasUnlockedSurvivalMode = 14
    case needsMessageOnGameSelector = 15
    case needsMagicTacoReward = 16
    case hasSeenStinky = 17
    case hasSeenUpsell = 18
    case placeHolderPlayerStats = 19
}

public struct PottedPlant: Sendable {
    public let seed: GameValue<SeedType>
    public let garden: GameValue<GardenType>
    public let x, y: Int32
    public let facing: GameValue<FacingDirection>
    public let padding1: UInt32
    public let lastWatered: Int64
    public let variation: GameValue<DrawVariation>
    public let age: GameValue<PottedPlantAge>
    public let timesFed, feedingsPerGrow: Int32
    public let need: GameValue<PottedPlantNeed>
    public let padding2: UInt32
    public let lastNeedFulfilled, lastFertilized, lastChocolate, futureAttribute: Int64

    init(_ reader: inout BinaryReader) throws {
        seed = try GameValue(reader.read())
        garden = try GameValue(reader.read())
        x = try reader.read()
        y = try reader.read()
        facing = try GameValue(reader.read())
        padding1 = try reader.read()
        lastWatered = try reader.read()
        variation = try GameValue(reader.read())
        age = try GameValue(reader.read())
        timesFed = try reader.read()
        feedingsPerGrow = try reader.read()
        need = try GameValue(reader.read())
        padding2 = try reader.read()
        lastNeedFulfilled = try reader.read()
        lastFertilized = try reader.read()
        lastChocolate = try reader.read()
        futureAttribute = try reader.read()
    }
}

public struct AvatarSection: Sendable {
    public let accepted: UInt8
    public let heads: [Data]
    public let miniGameFlags: Data
    public let createdBefore: UInt8

    init(_ reader: inout BinaryReader) throws {
        accepted = try reader.read()
        let count = try reader.count(max: 100, stride: 72)
        heads = try (0..<count).map { _ in try reader.bytes(72) }
        miniGameFlags = try reader.bytes(20)
        createdBefore = try reader.read()
    }
}

// Shop thresholds and increments in StoreScreen.cpp 217–219, 994–1008.
// Chocolate drops are gated separately by ZenGarden.cpp 319.
public enum Consumable: Int, Sendable, CaseIterable {
    case fertilizer = 14, bugSpray = 15, chocolate = 26, treeFood = 28

    public var editMaximum: UInt32 {
        switch self {
        case .fertilizer, .bugSpray: 20
        case .chocolate, .treeFood: 10
        }
    }
}

public struct PlayerSave: Sendable {
    private var bytes: Data
    public let level: UInt32
    public private(set) var rawCoins: UInt32
    public var displayedCoins: UInt64 { UInt64(rawCoins) * 10 }
    public let completedAdventures: UInt32
    public let challenges: [UInt32]
    public private(set) var purchases: [UInt32]
    private let stats: [UInt32]
    public subscript(_ key: PlayerStat) -> UInt32 { stats[key.rawValue] }
    public let plants: [PottedPlant]
    public private(set) var achievements: [UInt16]
    public let avatar: AvatarSection?
    public let trailing: Data

    public init(_ data: Data) throws {
        var reader = try BinaryReader(data)
        try reader.version(12)
        bytes = reader.data
        level = try reader.read()
        rawCoins = try reader.read()
        completedAdventures = try reader.read()
        challenges = try (0..<100).map { _ in try reader.read(UInt32.self) }
        purchases = try (0..<80).map { _ in try reader.read(UInt32.self) }
        stats = try PlayerStat.allCases.map { _ in try reader.read(UInt32.self) }
        let count = try reader.count(max: 200, stride: 88)
        plants = try (0..<count).map { _ in try PottedPlant(&reader) }
        achievements = try (0..<20).map { _ in try reader.read(UInt16.self) }
        avatar = reader.remaining == 0 ? nil : try AvatarSection(&reader)
        trailing = try reader.bytes(reader.remaining)
    }

    public func serialized() -> Data { bytes }

    public mutating func setRawCoins(_ value: UInt32) throws {
        guard value <= 99_999 else { throw SaveError.outOfRange("coins") }
        try bytes.writeLE(value, at: 8)
        rawCoins = value
    }

    public mutating func setDisplayedCoins(_ value: UInt64) throws {
        guard value <= 999_990, value % 10 == 0 else { throw SaveError.outOfRange("displayedCoins") }
        try setRawCoins(UInt32(value / 10))
    }

    public func quantity(_ item: Consumable) -> UInt32 {
        let raw = purchases[item.rawValue]
        return raw > 1000 ? raw - 1000 : 0
    }

    public mutating func setQuantity(_ count: UInt32, of item: Consumable) throws {
        guard count <= item.editMaximum else { throw SaveError.outOfRange("quantity") }
        guard count != quantity(item) else { return } // Unowned and depleted are distinct.
        try bytes.writeLE(1000 + count, at: 416 + item.rawValue * 4)
        purchases[item.rawValue] = 1000 + count
    }

    public mutating func setAchievement(_ key: AchievementId, earned: Bool) throws {
        let i = Int(key.rawValue)
        guard achievements.indices.contains(i) else { throw SaveError.outOfRange("achievement") }
        guard (achievements[i] != 0) != earned else { return }
        let value: UInt16 = earned ? 1 : 0
        try bytes.writeLE(value, at: 820 + 88 * plants.count + 2 * i)
        achievements[i] = value
    }
}
