import Foundation
import Testing
@testable import SaveCore

@Test func progressAndUpgradeConstraints() throws {
    var p = try PlayerSave(playerFile())
    #expect(throws: SaveError.self) { try p.setProgress(level: 0, completions: 0) }
    #expect(throws: SaveError.self) { try p.setProgress(level: 51, completions: 0) }
    #expect(throws: SaveError.self) { try p.setProgress(level: 1, completions: .max) }
    #expect(throws: SaveError.self) { try p.setPurchase(0, value: 1) }
    try p.unlockAllPlants()
    #expect((0...48).allSatisfy { p.unlocked($0) == true })
    #expect(throws: SaveError.self) { try p.setProgress(level: 1, completions: 0) }
    try p.setProgress(level: 1, completions: 1)
    try p.setSeedSlots(10)
    #expect(p.purchases[21] == 4)
    for i: UInt32 in [0, 5, 11, .max] {
        #expect(throws: SaveError.self) { try p.setSeedSlots(i) }
    }
    for slot in [-1, 10, 14, 20, 26, 27, 30, 80] {
        #expect(throws: SaveError.self) { try p.setPurchase(slot, value: 1) }
    }
    for (slot, limit) in PlayerSave.shopCounts {
        try p.setPurchase(slot, value: limit)
        #expect(throws: SaveError.self) { try p.setPurchase(slot, value: limit + 1) }
    }
    #expect(throws: SaveError.self) { try p.setModeAccess(.hasUsedCheatKeys, enabled: true) }
    try p.setModeAccess(.hasUnlockedPuzzleMode, enabled: true)
    #expect(try PlayerSave(p.serialized())[.hasUnlockedPuzzleMode] == 1)
}

@Test func scoresAndDerivedFlags() throws {
    let source = playerFile() + Data([1]) + word(1) + Data(count: 72) + Data(repeating: 9, count: 20) + Data([1, 99])
    var p = try PlayerSave(source)
    try p.setChallenge(35, value: 4)
    var expected = source
    expected[16 + 4 * 34] = 4
    expected[expected.count - 3] = 1
    #expect(p.serialized() == expected)
    try p.setChallenge(70, value: 12)
    try p.setChallenges(PlayerSave.challengeModes, completed: true)
    #expect(p.challenges[0] == 5 && p.challenges[5] == 10)
    #expect(p.challenges[34] == 4 && p.challenges[69] == 12 && p.challenges[12] == 0)
    let before = p.serialized()
    #expect(throws: SaveError.self) { try p.setChallenges([1, 50], completed: false) }
    #expect(throws: SaveError.self) { try p.setChallenge(6, value: 11) }
    #expect(throws: SaveError.self) { try p.setChallenge(1, value: 6) }
    #expect(p.serialized() == before)
    try p.setChallenges(PlayerSave.challengeModes, completed: false)
    #expect(p.avatar?.miniGameFlags == Data(count: 20))
    #expect(p.trailing == Data([99]))
    try p.setAllAchievements(true)
    #expect(p.achievements == Array(repeating: 1, count: 20))
    try p.setAllAchievements(false)
    #expect(p.achievements == Array(repeating: 0, count: 20))
}

@Test func gardenRulesAndTail() throws {
    let source = playerFile() + Data(count: 26) + Data([11, 22])
    var p = try PlayerSave(source)
    var edit = PotEdit()
    try p.putPlant(edit)
    #expect(throws: SaveError.self) { try p.putPlant(edit) }
    edit.garden = 3
    #expect(throws: SaveError.self) { try p.putPlant(edit, at: 0) }
    try p.setPurchase(25, value: 1)
    #expect(throws: SaveError.self) { try p.putPlant(edit, at: 0) }
    edit.seed = 16
    try p.putPlant(edit, at: 0)
    #expect(throws: SaveError.self) { try p.setPurchase(25, value: 0) }
    edit.need = 4
    #expect(throws: SaveError.self) { try p.putPlant(edit, at: 0) }
    edit.age = 3
    try p.putPlant(edit, at: 0)
    edit.watered = Int64.max
    #expect(throws: SaveError.self) { try p.putPlant(edit, at: 0) }
    try p.removePlant(at: 0)
    try p.setPurchase(25, value: 0)
    #expect(p.serialized() == source)
    for i: Int32 in 0..<32 {
        var pot = PotEdit()
        pot.x = i % 8; pot.y = i / 8
        try p.putPlant(pot)
    }
    #expect(p.freePosition(in: 0) == nil)
    #expect(throws: SaveError.self) { try p.putPlant(PotEdit()) }
    #expect(throws: SaveError.self) { try p.removePlant(at: -1) }
}

@Test func preservePotExtensions() throws {
    var source = playerFile(plants: 1)
    for offset in [20, 52, 80, 87] { source[820 + offset] = 55 }
    source[820 + 44] = 3
    var p = try PlayerSave(source)
    var edit = PotEdit(p.plants[0])
    edit.facing = 1
    try p.putPlant(edit, at: 0)
    source[820 + 16] = 1
    #expect(p.serialized() == source)
}

@Test func validatedProfileJSON() throws {
    let file = try SaveFile(playerFile())
    var root = try #require(JSONSerialization.jsonObject(with: file.exportJSON()) as? [String: Any])
    var values = try #require(root["editable"] as? [String: String])
    values["level"] = "49"
    values["purchase.0"] = "1"
    values["mode.60"] = "9"
    root["editable"] = values
    let add = ["action": "add", "seed": "1", "x": "0", "y": "0"]
    root["gardenCommands"] = [add, ["action": "update", "index": "0", "age": "3", "lastWatered": "345"]]
    let updated = try file.applyingJSON(JSONSerialization.data(withJSONObject: root))
    let p = try PlayerSave(updated.serialized())
    #expect(p.unlocked(40) == true && p.challenges[59] == 9)
    #expect(p.plants.first?.lastWatered == 345)
    for command in [add, ["action": "remove", "index": "1"],
                    ["action": "update", "index": "0", "futureAttribute": "0"]] {
        root["gardenCommands"] = [add, command]
        #expect(throws: SaveError.self) { try file.applyingJSON(JSONSerialization.data(withJSONObject: root)) }
    }
    root["gardenCommands"] = [add, ["action": "remove", "index": "0"]]
    values["purchase.21"] = "5"
    root["editable"] = values
    #expect(throws: SaveError.self) { try file.applyingJSON(JSONSerialization.data(withJSONObject: root)) }
    #expect(file.serialized() == playerFile())
}
