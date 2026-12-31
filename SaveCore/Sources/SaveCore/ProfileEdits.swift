import Foundation

// PvZ-Portable 0.3.2, LawnApp.cpp 1301–1378, 2432–2446 and Board.cpp 5039–5066.
public enum RecordRule: Sendable, Equatable {
    case flags(UInt32), wins, endlessFlags, streak

    public static func forMode(_ mode: Int) -> Self? {
        switch mode {
        case 1...5: .flags(5)
        case 6...10: .flags(10)
        case 11...15: .endlessFlags
        case 16...35, 51...59, 61...69: .wins
        case 60, 70: .streak
        default: nil
        }
    }

    public var completion: UInt32? {
        switch self {
        case .flags(let n): n
        case .wins: 1
        default: nil
        }
    }

    public var maximum: UInt32 {
        if case .flags(let n) = self { return n }
        return PlayerSave.countLimit
    }
}

extension PlayerSave {
    // Conservative edit limit. Leave room for the next increment in signed game counters.
    public static let countLimit = UInt32(Int32.max) - 1
    public static let unlockFlags: [PlayerStat] = [
        .hasUnlockedMinigames, .hasUnlockedPuzzleMode, .hasUnlockedSurvivalMode
    ]
    // SeedChooserScreen.cpp 688–695. Imitater has no fixed base plant.
    public static let prerequisites = [7, 1, 10, 16, 39, 31, 21, 34]
    public static let shopFlags = [13, 16, 17, 18, 19, 22, 23, 25, 29]
    public static let shopCounts: [Int: UInt32] = [21: 4, 24: 3]
    public static let editablePurchases = Array(0...8) + shopFlags + shopCounts.keys.sorted()
    public static let challengeModes = (1...70).filter { RecordRule.forMode($0) != nil }

    // StoreScreen::PurchaseItem, Challenge::TreeOfWisdomGetSize (mode 50).
    // Leave room for subsequent in-game growth in the signed counter.
    public static let treeLimit = countLimit
    public var treeHeight: UInt32 { challenges[49] }
    public var ownsTree: Bool { purchases[27] != 0 }

    public mutating func setTreeHeight(_ feet: UInt32) throws {
        guard feet <= Self.treeLimit, purchases[27] <= 1 else { throw SaveError.outOfRange("tree") }
        try editBytes {
            try $0.writeLE(UInt32(feet == 0 ? 0 : 1), at: 416 + 27 * 4)
            try $0.writeLE(feet, at: 16 + 49 * 4)
        }
    }

    public mutating func resetMarigold(_ slot: Int) throws {
        guard (10...12).contains(slot) else { throw SaveError.invalid("marigold") }
        try editBytes { try $0.writeLE(UInt32(0), at: 416 + slot * 4) }
    }

    mutating func editBytes(_ edit: (inout Data) throws -> Void) throws {
        var data = serialized()
        try edit(&data)
        self = try PlayerSave(data)
    }

    public mutating func setProgress(level: UInt32, completions: UInt32) throws {
        guard (1...50).contains(level), completions <= Self.countLimit else {
            throw SaveError.outOfRange("adventure")
        }
        var draft = self
        try draft.editBytes {
            try $0.writeLE(level, at: 4)
            try $0.writeLE(completions, at: 12)
        }
        for (slot, seed) in Self.prerequisites.enumerated() where purchases[slot] > 0 {
            if unlocked(seed) == true && draft.unlocked(seed) != true {
                throw SaveError.invalid("prerequisite")
            }
        }
        self = draft
    }

    public mutating func setModeAccess(_ key: PlayerStat, enabled: Bool) throws {
        guard Self.unlockFlags.contains(key) else { throw SaveError.invalid("access") }
        try editBytes { try $0.writeLE(UInt32(enabled ? 1 : 0), at: 736 + key.rawValue * 4) }
    }

    // StoreScreen.cpp 965–1046. Timestamp, calendar-day, tree and consumable
    // slots must never be treated as boolean purchases.
    public mutating func setPurchase(_ slot: Int, value: UInt32) throws {
        guard Self.editablePurchases.contains(slot), value <= (Self.shopCounts[slot] ?? 1) else {
            throw SaveError.outOfRange("purchase")
        }
        if value == purchases[slot] { return }
        if Self.prerequisites.indices.contains(slot), value > 0,
           unlocked(Self.prerequisites[slot]) != true { throw SaveError.invalid("prerequisite") }
        if let garden = [18: Int32(1), 19: 2, 25: 3][slot], value == 0,
           plants.contains(where: { $0.garden.rawValue == garden }) {
            throw SaveError.invalid("occupied")
        }
        if slot == 19 && value > 0 && purchases[18] == 0 && purchases[25] == 0 {
            throw SaveError.invalid("wheelbarrow")
        }
        if (slot == 18 || slot == 25) && value == 0 && purchases[19] > 0 &&
            purchases[slot == 18 ? 25 : 18] == 0 { throw SaveError.invalid("wheelbarrow") }
        try editBytes { try $0.writeLE(value, at: 416 + slot * 4) }
    }

    public mutating func setSeedSlots(_ slots: UInt32) throws {
        guard (6...10).contains(slots) else { throw SaveError.outOfRange("slots") }
        try setPurchase(21, value: slots - 6)
    }

    public mutating func unlockAllPlants() throws {
        var draft = self
        if draft.unlocked(39) != true, let target = Self.firstLevel(for: 39) {
            try draft.setProgress(level: UInt32(target), completions: 0)
        }
        for slot in 0...8 where draft.purchases[slot] == 0 { try draft.setPurchase(slot, value: 1) }
        self = draft
    }

    public mutating func setChallenge(_ mode: Int, value: UInt32) throws {
        guard let rule = RecordRule.forMode(mode), value <= rule.maximum else {
            throw SaveError.outOfRange("challenge")
        }
        guard value != challenges[mode - 1] else { return }
        // PlayerInfo.cpp 204–209. Optional avatar trailer follows the 20 achievements.
        let flagOffset = avatar.map { 860 + plants.count * 88 + 5 + $0.heads.count * 72 + mode - 16 }
        try editBytes {
            try $0.writeLE(value, at: 16 + 4 * (mode - 1))
            if (16...35).contains(mode), let flagOffset { $0[flagOffset] = value == 0 ? 0 : 1 }
        }
    }

    public mutating func setChallenges(_ modes: [Int], completed: Bool) throws {
        var draft = self
        for mode in modes {
            guard let rule = RecordRule.forMode(mode) else { throw SaveError.invalid("mode") }
            if completed {
                if let n = rule.completion, draft.challenges[mode - 1] < n {
                    try draft.setChallenge(mode, value: n)
                }
            } else { try draft.setChallenge(mode, value: 0) }
        }
        self = draft
    }

    public mutating func setAllAchievements(_ earned: Bool) throws {
        var draft = self
        for i in achievements.indices {
            guard let key = AchievementId(rawValue: Int32(i)) else { throw SaveError.invalid("achievement") }
            try draft.setAchievement(key, earned: earned)
        }
        self = draft
    }
}
