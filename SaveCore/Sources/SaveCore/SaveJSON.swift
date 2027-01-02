import Foundation

// A versioned, lossless snapshot plus an explicit whitelist of edits.
// Data uses Codable's base64 representation. Numeric strings never pass
// through a JSON floating-point number, including timestamps and game IDs.
private struct Snapshot: Codable {
    let schema: String
    let original: Data
    let originalCRC: String
    let readOnly: [String: String]
    let editable: [String: String]
    let gardenCommands: [[String: String]]?

    init(_ file: SaveFile, legacy: Bool = false, version2: Bool = false, extended: Bool = true,
         levelVersion: Int = LevelSave.controlVersion) throws {
        if case .player = file, !legacy {
            schema = version2 ? "SaveCore/2" : extended ? "SaveCore/5" : "SaveCore/3"
            gardenCommands = []
        } else if case .level = file, !legacy {
            schema = "SaveCore/\(levelVersion)"
            gardenCommands = nil
        } else {
            schema = "SaveCore/1"
            gardenCommands = nil
        }
        original = file.serialized()
        originalCRC = String(CRC32.checksum(original))
        var info = [String: String]()
        var edits = [String: String]()
        switch file {
        case .index(let index):
            info["format"] = "index/14"
            for (i, entry) in index.entries.enumerated() {
                info["profiles.\(i).id"] = String(entry.id)
                info["profiles.\(i).nameBytes"] = entry.nameBytes.base64EncodedString()
                info["profiles.\(i).useSequence"] = String(entry.useSequence)
            }
        case .player(let player):
            info["format"] = "player/12"
            info["level"] = String(player.level)
            info["completedAdventures"] = String(player.completedAdventures)
            info["rawCoins"] = String(player.rawCoins)
            edits["displayedCoins"] = String(player.displayedCoins)
            if !legacy {
                if version2 { edits["purchase.9"] = String(player.purchases[9]) }
                else { edits["snailAction"] = "" }
                if extended && !version2 {
                    if player.purchases[27] <= 1 {
                        edits["treeFeet"] = String(player.ownsTree ? player.treeHeight : 0)
                    }
                    for slot in 10...12 { edits["resetMarigold.\(slot)"] = "0" }
                }
                edits["level"] = String(player.level)
                edits["completedAdventures"] = String(player.completedAdventures)
                for key in PlayerSave.unlockFlags { edits["access.\(key)"] = String(player[key]) }
                for slot in PlayerSave.editablePurchases { edits["purchase.\(slot)"] = String(player.purchases[slot]) }
                for mode in PlayerSave.challengeModes { edits["mode.\(mode)"] = String(player.challenges[mode - 1]) }
            }
            for key in PlayerStat.allCases { info["stats.\(key)"] = String(player[key]) }
            for item in Consumable.allCases { edits["inventory.\(item)"] = String(player.quantity(item)) }
            for (i, value) in player.purchases.enumerated() { info["purchases.\(i)"] = String(value) }
            for (i, value) in player.challenges.enumerated() { info["challenges.\(i)"] = String(value) }
            for (i, value) in player.achievements.enumerated() {
                edits["achievements.\(i)"] = value == 0 ? "0" : "1"
            }
            for (i, plant) in player.plants.enumerated() {
                let prefix = "plants.\(i)."
                info[prefix + "seed"] = String(plant.seed.rawValue)
                info[prefix + "garden"] = String(plant.garden.rawValue)
                info[prefix + "lastWatered"] = String(plant.lastWatered)
                info[prefix + "lastNeedFulfilled"] = String(plant.lastNeedFulfilled)
                info[prefix + "lastFertilized"] = String(plant.lastFertilized)
                info[prefix + "lastChocolate"] = String(plant.lastChocolate)
                info[prefix + "futureAttribute"] = String(plant.futureAttribute)
                if !legacy {
                    for (key, value) in PotEdit(plant).fields { info[prefix + key] = value }
                }
            }
        case .level(let level):
            info["format"] = "level/1"
            if !legacy {
                for control in try level.controls(version: levelVersion) {
                    edits[control.id] = String(control.value)
                }
            }
            // Preserve duplicate fields and their order even if edits are ambiguous.
            for (i, chunk) in level.chunks.enumerated() where chunk.kind == .board {
                for (j, body) in chunk.bodies.enumerated() {
                    for (k, field) in body.board.enumerated() {
                        guard let key = BoardKey(rawValue: field.id) else { continue }
                        let path = "board.\(i).\(j).\(k).\(key)"
                        switch try key.layout.decode(field) {
                        case .signed(let v): info[path] = String(v)
                        case .unsigned(let v): info[path] = String(v)
                        case .wide(let v): info[path] = String(v)
                        case .float(let v): info[path] = String(v.bitPattern)
                        case .flag(let v): info[path] = v ? "1" : "0"
                        default: info[path] = field.value.base64EncodedString()
                        }
                    }
                }
            }
            if let board = try? level.body(.board),
               let field = try? board.board.unique(BoardKey.sunMoney.rawValue),
               field.range.count == 4, let sun = try level.sun {
                edits["sun"] = String(sun)
            }
        }
        readOnly = info
        editable = edits
    }

    func validated() throws -> SaveFile {
        guard original.count <= Limits.file,
              originalCRC == String(CRC32.checksum(original)) else { throw SaveError.invalidJSON }
        let file = try SaveFile(original)
        let reference = try Snapshot(file, legacy: schema == "SaveCore/1", version2: schema == "SaveCore/2",
                                     extended: schema == "SaveCore/5",
                                     levelVersion: ["SaveCore/4": 4, "SaveCore/6": 6, "SaveCore/7": 7,
                                                    "SaveCore/8": 8][schema] ?? LevelSave.controlVersion)
        guard schema == reference.schema, (gardenCommands == nil) == (reference.gardenCommands == nil),
              reference.readOnly == readOnly, reference.editable.keys == editable.keys else {
            throw SaveError.invalidJSON
        }
        let changes = editable.filter { reference.editable[$0.key] != $0.value }
        switch file {
        case .index: return file
        case .player(var player):
            guard changes["purchase.9"] == nil else { throw SaveError.invalidJSON }
            if let text = changes["treeFeet"] {
                guard let height = UInt32(text), String(height) == text else { throw SaveError.invalidJSON }
                try player.setTreeHeight(height)
            }
            for slot in 10...12 {
                if let reset = changes["resetMarigold.\(slot)"] {
                    guard reset == "1" else { throw SaveError.invalidJSON }
                    try player.resetMarigold(slot)
                }
            }
            if let command = changes["snailAction"] {
                guard let action = SnailAction(rawValue: command) else { throw SaveError.invalidJSON }
                try player.editSnail(action)
            }
            try player.applyProfileChanges(changes, commands: gardenCommands ?? [])
            if let value = changes["displayedCoins"] {
                guard let amount = UInt64(value) else { throw SaveError.invalidJSON }
                try player.setDisplayedCoins(amount)
            }
            for item in Consumable.allCases {
                if let value = changes["inventory.\(item)"] {
                    guard let count = UInt32(value) else { throw SaveError.invalidJSON }
                    try player.setQuantity(count, of: item)
                }
            }
            for i in player.achievements.indices {
                if let value = changes["achievements.\(i)"] {
                    guard let key = AchievementId(rawValue: Int32(i)), value == "0" || value == "1"
                    else { throw SaveError.invalidJSON }
                    try player.setAchievement(key, earned: value == "1")
                }
            }
            return .player(player)
        case .level(var level):
            let fields = try changes.filter { $0.key != "sun" }.mapValues { text in
                guard let n = Int32(text) else { throw SaveError.invalidJSON }
                return n
            }
            try level.applyLevelEdits(fields)
            if let value = changes["sun"] {
                guard let amount = Int32(value) else { throw SaveError.invalidJSON }
                try level.setSun(amount)
            }
            return .level(level)
        }
    }
}

extension SaveFile {
    public func exportJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        let result = try encoder.encode(Snapshot(self))
        guard result.count <= Limits.file * 3 else { throw SaveError.limit("JSON") }
        return result
    }

    public init(json: Data) throws {
        self = try Self.snapshot(json).validated()
    }

    public func applyingJSON(_ json: Data) throws -> SaveFile {
        let snapshot = try Self.snapshot(json)
        guard snapshot.original == serialized() else { throw SaveError.invalid("JSON source") }
        return try snapshot.validated()
    }

    private static func snapshot(_ json: Data) throws -> Snapshot {
        guard json.count <= Limits.file * 3 else { throw SaveError.limit("JSON") }
        return try JSONDecoder().decode(Snapshot.self, from: json)
    }
}
