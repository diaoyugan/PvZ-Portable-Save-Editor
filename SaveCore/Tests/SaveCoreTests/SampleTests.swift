import Foundation
import Testing
@testable import SaveCore

private let samples = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Samples/0.3.2")
private let present = FileManager.default.fileExists(atPath: samples.path)
private let names = ["users.dat", "user1.dat", "game1_1.v4", "game1_26.v4", "game1_70.v4"]
private let extra = samples.deletingLastPathComponent().appendingPathComponent("Additional")
private let expandedSamples = samples.deletingLastPathComponent().appendingPathComponent("Expanded")
private let expandedNames = ["users.dat", "user1.dat", "user2.dat", "game1_1.v4.json",
    "game1_2.v4", "game1_3.v4", "game1_70.v4", "game2_17.v4", "game2_19.v4", "game2_20.v4",
    "game2_21.v4", "game2_23.v4", "game2_27.v4", "game2_30.v4", "game2_32.v4",
    "game2_35.v4", "game2_60.v4", "game2_70.v4"]

@Test(.enabled(if: FileManager.default.fileExists(atPath: expandedSamples.path), "Private fixtures not installed"),
      arguments: expandedNames)
func realRoundTripExpanded(_ name: String) throws {
    let bytes = try Data(contentsOf: expandedSamples.appendingPathComponent(name))
    let file = try name.hasSuffix(".json") ? SaveFile(json: bytes) : SaveFile(bytes)
    let raw = try file.serialized()
    if !name.hasSuffix(".json") { try check(raw == bytes, name) }
    let json = try file.exportJSON()
    try check(file.applyingJSON(json).serialized() == raw, name + " JSON")
    guard case .level(var level) = file else {
        try output(raw, "expanded-" + name)
        return
    }
    try output(level.comparisonData(), "expanded-fields-" + name)
    let fields = try level.controls()
    var changes = [String: Int32]()
    if ["game2_17.v4", "game2_20.v4", "game2_21.v4"].contains(name) {
        let wave = try #require(fields.first { $0.property == .waveTimer })
        #expect(throws: SaveError.self) { try level.applyLevelEdits([wave.id: 5]) }
        changes[wave.id] = 6
    }
    switch name {
    case "game2_60.v4":
        let seeds = fields.filter { $0.property == .vaseSeed }
        let zombies = fields.filter { $0.property == .vaseZombie }
        let sun = try #require(fields.first { $0.property == .vaseSun })
        #expect(seeds.count == 19)
        #expect(zombies.count == 15)
        let first = try #require(seeds.first)
        #expect(throws: SaveError.self) { try level.applyLevelEdits([first.id: 1, sun.id: 3]) }
        #expect(throws: SaveError.self) { try level.applyLevelEdits([sun.id: 4]) }
        var invalid = try #require(JSONSerialization.jsonObject(with: json) as? [String: Any])
        var edits = try #require(invalid["editable"] as? [String: String])
        edits[first.id] = "1"
        invalid["editable"] = edits
        #expect(throws: SaveError.self) { try file.applyingJSON(JSONSerialization.data(withJSONObject: invalid)) }
        try check(level.serialized() == raw, "vase rollback")
        for field in seeds { changes[field.id] = 17 }
        for field in zombies { changes[field.id] = 4 }
        changes[sun.id] = 3
    case "game2_30.v4":
        #expect(!fields.contains { $0.property == .waveTimer })
    case "game2_27.v4":
        var legacy = try #require(JSONSerialization.jsonObject(with: json) as? [String: Any])
        legacy["schema"] = "SaveCore/7"
        let previous = try level.controls(version: 7)
        var oldFields = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, String($0.value)) })
        oldFields["sun"] = (legacy["editable"] as? [String: String])?["sun"]
        legacy["editable"] = oldFields
        try check(file.applyingJSON(JSONSerialization.data(withJSONObject: legacy)).serialized() == raw, "v7")
        let helmets = fields.filter { $0.property == .helmetHP && $0.bounds == 1...1400 }
        #expect(helmets.count == 2)
        for h in helmets {
            let toggle = try #require(fields.first { $0.property == .helmetEquipped && $0.objectID == h.objectID })
            changes[toggle.id] = 0
        }
        var test = level
        try test.applyLevelEdits(changes)
        try output(test.serialized(), "football-off.v4")
        try test.applyLevelEdits(changes.mapValues { _ in 1 })
        try test.applyLevelEdits(Dictionary(uniqueKeysWithValues: helmets.map { ($0.id, $0.value) }))
        try check(test.serialized() == bytes, "restore football")
        changes = Dictionary(uniqueKeysWithValues: helmets.map { ($0.id, 600) })
    case "game2_32.v4":
        let timers = fields.filter { $0.property == .headAttack }
        #expect(timers.count == 5)
        let butter = fields.filter { $0.property == .butterTicks }
        #expect(butter.count == 5)
        var stopped = level
        try stopped.applyLevelEdits(Dictionary(uniqueKeysWithValues: butter.map { ($0.id, 400) }))
        let bodies = try stopped.uniqueBodies()
        for zombie in try stopped.body(.zombies)?.objects ?? [] where zombie.isActive {
            let f = try zombie.attributes()
            for key in ["mBodyReanimID", "mSpecialHeadReanimID"] {
                guard case .unsigned(let id) = f[key] else { throw SaveError.invalid(key) }
                #expect(try bodies[id]?.attributes()["mAnimRate"] == .float(0))
            }
        }
        for item in timers {
            #expect(throws: SaveError.self) { try level.applyLevelEdits([item.id: 35]) }
            changes[item.id] = 36
        }
    case "game2_70.v4":
        let drops = fields.filter { $0.property == .pickupTime }
        #expect(drops.count == 3)
        for drop in drops { changes[drop.id] = 750 }
        changes[try #require(fields.first { $0.property == .bungeeWait }).id] = 65
        changes[try #require(fields.first { $0.property == .helmetHP }).id] = 90
    case "game2_17.v4":
        changes[try #require(fields.first { $0.property == .shieldHP }).id] = 110
    default: break
    }
    if !changes.isEmpty {
        try level.applyLevelEdits(changes)
        var root = try #require(JSONSerialization.jsonObject(with: json) as? [String: Any])
        var edits = try #require(root["editable"] as? [String: String])
        for (key, value) in changes { edits[key] = String(value) }
        root["editable"] = edits
        try check(file.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == level.serialized(), name)
        let after = try LevelSave(level.serialized()).controls()
        for (key, value) in changes { #expect(after.first { $0.id == key }?.value == value) }
    }
    try output(level.serialized(), "expanded-" + name)
}
private let extraNames = ["users.dat", "user1.dat", "user2.dat", "game1_3.v4", "game1_70.v4",
                          "game2_23.v4", "game2_27.v4", "game2_30.v4", "game2_35.v4", "game1_1.v4.json"]

@Test(.enabled(if: FileManager.default.fileExists(atPath: extra.path), "Private fixtures not installed"),
      arguments: extraNames)
func realRoundTripAdditional(_ name: String) throws {
    let source = try Data(contentsOf: extra.appendingPathComponent(name))
    if name.hasSuffix(".json") {
        let old = try SaveFile(json: source)
        try check(old.applyingJSON(old.exportJSON()).serialized() == old.serialized(), "legacy export")
        let other = try SaveFile(Data(contentsOf: samples.appendingPathComponent("game1_1.v4")))
        #expect(throws: SaveError.invalid("JSON source")) { try other.applyingJSON(source) }
        return
    }
    let file = try SaveFile(source)
    try check(file.serialized() == source, "additional round trip")
    try check(file.applyingJSON(file.exportJSON()).serialized() == source, "additional JSON")
    guard case .level(var level) = file else {
        try output(file.serialized(), "extra-" + name)
        return
    }
    try output(try level.comparisonData(), "fields-" + name)
    let model = try BoardPreview(level)
    if name == "game2_27.v4" || name == "game2_35.v4" {
        #expect(model.isRoof)
        #expect(try level.visibleLanes() == [1,1,1,1,1])
        #expect(model.rows == 5 && model.columns == 9)
        #expect(model.terrain(row: 4, column: 8) == 1)
        #expect(model.terrain(row: 5, column: 0) == nil)
    } else if name == "game1_3.v4" {
        #expect(model.rows == 6 && !model.isRoof)
        #expect(model.terrain(row: 2, column: 5) == 3)
    }
    let fields = try level.controls()
    let helmets = fields.filter { $0.property == .helmetHP }
    if name == "game2_27.v4" {
        try verifyActorLinks(level, fields)
    }
    let count = name == "game2_27.v4" ? 8 : name == "game2_35.v4" ? 3 : 0
    #expect(helmets.count == count)
    var changes = [String: Int32]()
    if name == "game1_3.v4" {
        let packets = fields.filter { $0.property == .packetTicks }
        #expect(packets.count == 4)
        #expect(packets.first?.value == 3137)
        for packet in packets { changes[packet.id] = 1 }
        #expect(throws: SaveError.self) { try level.applyLevelEdits(["packets.0.remaining": 1]) }
    }
    if name == "game2_23.v4" {
        for key in [LevelControl.Property.driftTimer, .aquariumSun] {
            let options = fields.filter { $0.property == key }
            #expect(options.count == 2)
            for option in options { changes[option.id] = 45 }
        }
        #expect(!fields.contains { $0.property == .hypnotized })
    }
    if name == "game2_35.v4" {
        for key in [LevelControl.Property.bossPause, .bossHead] {
            let option = try #require(fields.first { $0.property == key })
            changes[option.id] = 75
        }
    }
    if name == "game2_27.v4" {
        let magnets = fields.filter { $0.property == .magnetTimer }
        #expect(magnets.count == 4)
        for item in magnets { changes[item.id] = 100 }
        let attack = try #require(fields.first { $0.property == .attackTimer })
        changes[attack.id] = 77
    }
    for helmet in helmets {
        for bad in [0, helmet.bounds.lowerBound - 1, helmet.bounds.upperBound + 1] {
            #expect(throws: SaveError.self) { try level.applyLevelEdits([helmet.id: bad]) }
        }
        changes[helmet.id] = helmet.value - 1
    }
    if name == "game1_3.v4" || name == "game2_27.v4" {
        let roof = name == "game2_27.v4"
        let pieces = try BoardPreview(level).pieces
        let target = try #require(pieces.first { piece in
            piece.kind == .plants && piece.actor.row == 0 && piece.column == (roof ? 1 : 0) &&
            fields.contains(where: { field in field.property == .lane && field.objectID == piece.actor.id })
        })
        let path = "plants.\(target.actor.id)."
        let invalid = roof ? [path + "column": Int32(7)] : [path + "lane": Int32(3)]
        #expect(throws: SaveError.self) { try level.applyLevelEdits(invalid) }
        changes[path + "lane"] = roof ? 2 : 6
        changes[path + "column"] = roof ? 4 : 2
    }
    try check(level.serialized() == source, "rejected changes")
    try level.applyLevelEdits(changes)
    let updated = try level.controls()
    for (key, n) in changes { #expect(updated.first { $0.id == key }?.value == n) }
    var root = try #require(JSONSerialization.jsonObject(with: file.exportJSON()) as? [String: Any])
    var edits = try #require(root["editable"] as? [String: String])
    for (key, n) in changes { edits[key] = String(n) }
    root["editable"] = edits
    try check(file.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == level.serialized(), "additional edits")
    try output(level.serialized(), "extra-" + name)
}

private func verifyActorLinks(_ original: LevelSave, _ fields: [LevelControl]) throws {
    let switches = fields.filter { $0.property == .helmetEquipped }
    let worn = switches.filter { $0.value == 1 }
    try check(worn.count == 8 && switches.count == 10, "helmet coverage \(worn.count)/\(switches.count)")
    let ids = Set(worn.compactMap(\.objectID))
    let durability = fields.filter { $0.property == .helmetHP && ids.contains($0.objectID ?? 0) }
    let first = try #require(worn.first)
    let hp = try #require(durability.first { $0.objectID == first.objectID })
    var copy = original
    #expect(throws: SaveError.self) { try copy.applyLevelEdits([first.id: 0, hp.id: 1]) }
    try check(copy.serialized() == original.serialized(), "conflict rollback")
    try copy.applyLevelEdits(Dictionary(uniqueKeysWithValues: worn.map { ($0.id, 0) }))
    try output(copy.serialized(), "stripped.v4")
    let removed = try copy.controls().filter { $0.property == .helmetEquipped }
    #expect(removed.count == switches.count)
    #expect(removed.allSatisfy { $0.value == 0 })
    try copy.applyLevelEdits(Dictionary(uniqueKeysWithValues: worn.map { ($0.id, 1) }))
    try copy.applyLevelEdits(Dictionary(uniqueKeysWithValues: durability.map { ($0.id, $0.value) }))
    try check(copy.serialized() == original.serialized(), "equipment reversal")
    for maximum: Int32 in [370, 1100] {
        var draft = original
        let helmet = try #require(fields.first { $0.property == .helmetHP && $0.bounds == 1...maximum })
        let id = try #require(helmet.objectID)
        let zombie = try #require(try draft.body(.zombies)?.objects.first { $0.id == id })
        guard case .unsigned(let body) = try zombie.attributes()["mBodyReanimID"] else {
            throw SaveError.invalid("body")
        }
        func animation(_ save: LevelSave) throws -> ObjectRecord {
            try #require(try save.body(.reanimations)?.objects.first { $0.id == body })
        }
        let damaged: Int32 = maximum == 370 ? 265 : 268
        for (hp, image) in [(maximum / 3 - 1, damaged + 1), (maximum / 3, damaged),
                            (maximum * 2 / 3, Int32(879))] {
            try draft.applyLevelEdits([helmet.id: hp])
            let t = try animation(draft).track(at: maximum == 370 ? 40 : 41)
            #expect(t?["mImageOverride"] == .signed(image))
        }
        try draft.applyLevelEdits([helmet.id: helmet.value])
        try check(draft.serialized() == original.serialized(), "helmet reversal")
        let path = "zombies.\(id)."
        guard case .float(let speed) = try animation(original).attributes()["mAnimRate"] else {
            throw SaveError.invalid("speed")
        }
        try draft.applyLevelEdits([path + "chillTicks": 700, path + "hypnotized": 1])
        #expect(try animation(draft).attributes()["mAnimRate"] == .float(speed / 2))
        try draft.applyLevelEdits([path + "chillTicks": 0, path + "hypnotized": 0])
        try check(draft.serialized() == original.serialized(), "chill reversal")
        try draft.applyLevelEdits([path + "iceTicks": 300, path + "butterTicks": 400,
                                   path + "chillTicks": 1900, path + "hypnotized": 1, helmet.id: 1])
        #expect(try animation(draft).attributes()["mAnimRate"] == .float(0))
        #expect(throws: SaveError.self) { try draft.applyLevelEdits([path + "iceTicks": 0]) }
        try output(draft.serialized(), "effects-\(maximum).v4")
    }
}

private func checkLevelEdits(_ original: LevelSave, _ name: String) throws {
    var level = original
    let kind: ChunkKind = name == "game1_1.v4" ? .plants : name == "game1_26.v4" ? .zombies : .gridItems
    let id = try #require(try level.body(kind)?.objects.first(where: \.isActive)?.id)
    let path = "\(kind).\(id)."
    var changes: [String: Int32] = ["plantsEaten": 4, "plantsShoveled": 8]
    switch kind {
    case .plants:
        changes["skyTimer"] = 200
        changes["sunsFallen"] = 18
        changes[path + "produceTimer"] = 80
        changes[path + "lane"] = 2
        changes[path + "column"] = 6
        #expect(throws: SaveError.self) { try level.applyLevelEdits([path + "lane": 2, "plantsEaten": 8]) }
    case .zombies:
        changes[path + "lane"] = 3
        changes[path + "pixelX"] = 600
        changes[path + "groanTimer"] = 100
        var rowOnly = original
        try rowOnly.applyLevelEdits([path + "lane": 3])
        #expect(try BoardPreview(rowOnly).pieces.first?.x == BoardPreview(original).pieces.first?.x)
        #expect(throws: SaveError.self) { try level.applyLevelEdits([path + "pixelX": 200]) }
    default:
        changes[path + "brainHealth"] = 12
        #expect(throws: SaveError.self) { try level.applyLevelEdits([path + "brainHealth": 0]) }
    }
    #expect(level.serialized() == original.serialized())
    try level.applyLevelEdits(changes)
    let result = try LevelSave(level.serialized())
    let fields = try result.controls()
    for (key, n) in changes { #expect(fields.first { $0.id == key }?.value == n) }
    let file = SaveFile.level(original)
    var root = try #require(JSONSerialization.jsonObject(with: file.exportJSON()) as? [String: Any])
    var editable = try #require(root["editable"] as? [String: String])
    for (key, n) in changes { editable[key] = String(n) }
    root["editable"] = editable
    try check(file.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == level.serialized(), "level JSON")
    editable[path + "type"] = "1"
    root["editable"] = editable
    #expect(throws: SaveError.self) { try file.applyingJSON(JSONSerialization.data(withJSONObject: root)) }
    try output(level.serialized(), "edit-" + name)
}

private func check(_ passed: Bool, _ context: String) throws {
    guard passed else { throw SaveError.invalid(context) }
}

// Only Tools/compare.py requests copies, inside a temporary private directory.
private func output(_ data: Data, _ name: String) throws {
    guard let path = ProcessInfo.processInfo.environment["SAVECORE_COMPARISON"] else { return }
    let url = URL(fileURLWithPath: path).appendingPathComponent(name)
    try data.write(to: url, options: .withoutOverwriting)
}

@Test(.enabled(if: present, "Private fixtures not installed"), arguments: names)
func realRoundTrip(_ name: String) throws {
    let source = try Data(contentsOf: samples.appendingPathComponent(name))
    let save = try SaveFile(source)
    try check(save.applyingJSON(save.exportJSON()).serialized() == source, "bound JSON")
    if case .level(let level) = save {
        let preview = try BoardPreview(level)
        #expect(preview.columns == 9)
        #expect((5...6).contains(preview.rows))
        #expect(preview.missing == 0)
        #expect(Set(preview.pieces.map(\.id)).count == preview.pieces.count)
    }
    try check(save.serialized() == source, "round trip")
    try check(SaveFile(json: save.exportJSON()).serialized() == source, "JSON round trip")
    #expect(throws: SaveError.self) { try SaveFile(source.dropLast()) }
    switch save {
    case .index(let index):
        try check(index.entries.contains { $0.id == 1 }, "index link")
        try output(index.serialized(), name)
    case .player(var player):
        var shop = player
        try shop.setTreeHeight(1000)
        try shop.resetMarigold(10)
        try output(shop.serialized(), "tree.dat")
        var profile = player
        var snail = player
        if snail.ownsSnail { try snail.editSnail(.remove) }
        try snail.editSnail(.purchase, now: 1700000000)
        try snail.editSnail(.chocolate, now: 1700000001)
        try output(snail.serialized(), "snail.dat")
        try profile.setProgress(level: 42, completions: 2)
        try profile.unlockAllPlants()
        try profile.setSeedSlots(9)
        for key in PlayerSave.unlockFlags { try profile.setModeAccess(key, enabled: true) }
        for slot in PlayerSave.shopFlags { try profile.setPurchase(slot, value: 1) }
        for item in Consumable.allCases { try profile.setQuantity(6, of: item) }
        try profile.setAllAchievements(true)
        for mode in PlayerSave.challengeModes {
            try profile.setChallenge(mode, value: RecordRule.forMode(mode)?.completion ?? 17)
        }
        let beforePlant = profile.serialized()
        var pot = PotEdit()
        pot.seed = 16
        pot.garden = 3
        let pos = try #require(profile.freePosition(in: 3))
        pot.x = pos
        try profile.putPlant(pot)
        let i = profile.plants.count - 1
        try profile.removePlant(at: i)
        try check(beforePlant == profile.serialized(), "real garden insert/remove")
        try profile.putPlant(pot)
        pot.garden = 1
        pot.x = try #require(profile.freePosition(in: 1))
        pot.seed = 8
        pot.facing = 1
        pot.watered = 1700000000
        try profile.putPlant(pot, at: i)
        try profile.tendGarden(stage: 3)
        try profile.tendGarden(fulfill: true)
        let editedProfile = SaveFile.player(profile)
        try check(editedProfile.applyingJSON(editedProfile.exportJSON()).serialized() == profile.serialized(), "profile JSON")
        try output(profile.serialized(), "profile-edits.dat")
        try output(player.decodedBytes(), "decoded-" + name)
        let target: UInt32 = player.rawCoins == 12345 ? 12346 : 12345
        try player.setRawCoins(target)
        var expected = source
        try expected.writeLE(target, at: 8)
        try check(expected != source && player.serialized() == expected, "coin diff")
        try check(PlayerSave(expected).rawCoins == target, "coin reload")
        try output(player.serialized(), name)
    case .level(var level):
        try checkLevelEdits(level, name)
        try check(level.chunks.count == 20, "chunk count")
        let board = try #require(try level.body(.board))
        try check(board.board.count == 103, "board count")
        let field = try #require(try board.board.unique(30))
        let target: Int32 = try level.sun == 987 ? 988 : 987
        var expected = source
        try expected.writeLE(target, at: field.range.lowerBound)
        let crc = CRC32.checksum(expected[24..<(24 + level.payloadSize)])
        try expected.writeLE(crc, at: 20)
        try output(try level.comparisonData(), "decoded-" + name)
        try level.setSun(target)
        try check(expected != source && level.serialized() == expected, "sun diff")
        try check(LevelSave(expected).sun == target, "sun reload")
        try output(level.serialized(), name)
        let suffix = Data([0xDE, 0xAD, 0xBE, 0xEF])
        var extended = try LevelSave(source + suffix)
        try extended.setSun(target)
        try check(extended.serialized() == expected + suffix, "suffix after edit")
        try output(extended.serialized(), "extended-" + name)
        for kind in [ChunkKind.plants, .zombies] {
            for record in try level.body(kind)?.objects ?? [] where record.isActive {
                _ = try #require(try record.actor())
            }
        }
        let kind: ChunkKind = name == "game1_26.v4" ? .zombies : .plants
        let records = try #require(try level.body(kind)).objects
        let record = try #require(records.first(where: { $0.isActive }))
        let actor = try #require(try record.actor())
        let newHealth: Int32 = actor.health == 1 ? 2 : 1
        try level.setHealth(newHealth, kind: kind, id: actor.id)
        let tail = try #require(try record.fields.unique(100))
        try expected.writeLE(newHealth, at: tail.range.lowerBound + (kind == .plants ? 28 : 153))
        try expected.writeLE(CRC32.checksum(expected[24..<(24 + level.payloadSize)]), at: 20)
        try check(level.serialized() == expected, "actor diff")
        try output(level.serialized(), "actor-" + name)
    }
}

// Encode the interpreted Swift values independently of SaveFile.serialized().
// Avoid printing names, personal progress or save content in test failures.
private extension PlayerSave {
    func decodedBytes() -> Data {
        var d = word(12) + word(level) + word(rawCoins) + word(completedAdventures)
        for value in challenges + purchases { d.appendLE(value) }
        for key in PlayerStat.allCases { d.appendLE(self[key]) }
        d.appendLE(UInt32(plants.count))
        for p in plants {
            for v in [p.seed.rawValue, p.garden.rawValue, p.x, p.y, p.facing.rawValue] { d.appendLE(v) }
            d.appendLE(p.padding1)
            d.appendLE(p.lastWatered)
            for v in [p.variation.rawValue, p.age.rawValue, p.timesFed, p.feedingsPerGrow, p.need.rawValue] {
                d.appendLE(v)
            }
            d.appendLE(p.padding2)
            for v in [p.lastNeedFulfilled, p.lastFertilized, p.lastChocolate, p.futureAttribute] { d.appendLE(v) }
        }
        for v in achievements { d.appendLE(v) }
        if let avatar {
            d.append(avatar.accepted)
            d.appendLE(UInt32(avatar.heads.count))
            for head in avatar.heads { d.append(head) }
            d.append(avatar.miniGameFlags)
            d.append(avatar.createdBefore)
        }
        d.append(trailing)
        return d
    }
}

private extension FieldValue {
    var comparable: Data {
        var d = Data()
        switch self {
        case .signed(let v): d.appendLE(v)
        case .unsigned(let v): d.appendLE(v)
        case .wide(let v): d.appendLE(v)
        case .float(let v): d.appendLE(v.bitPattern)
        case .flag(let v): d.append(v ? 1 : 0)
        case .integers(let values): for v in values { d.appendLE(v) }
        case .ids(let values): for v in values { d.appendLE(v) }
        case .bytes(let bytes): d.append(bytes)
        }
        return d
    }
}

private extension LevelSave {
    func comparisonData() throws -> Data {
        var result = [String: Data]()
        for key in BoardKey.allCases {
            let decoded = try #require(try value(key))
            result["board/\(key.rawValue)"] = decoded.comparable
        }
        for kind in ChunkKind.allCases where [2,3,4,5,6,7,14,15,17,18,19,20].contains(kind.rawValue) {
            let body = try #require(try body(kind))
            if let pool = body.pool {
                var data = Data()
                for v in [pool.freeHead, pool.highWater, pool.activeCount, pool.nextKey, pool.capacity] {
                    data.appendLE(v)
                }
                for record in body.objects { data.appendLE(try #require(record.id)) }
                result["pool/\(kind.rawValue)"] = data
            }
            for (i, record) in body.objects.filter(\.isActive).enumerated() {
                let values = try record.attributes()
                let layouts = (kind.hasBase ? Layouts.gameObject : []) + kind.tailLayout
                for (j, member) in layouts.enumerated() {
                    let field = try #require(values[member.name])
                    result["\(kind.rawValue)/\(i)/\(j)"] = field.comparable
                }
            }
        }
        return try JSONEncoder().encode(result)
    }
}
