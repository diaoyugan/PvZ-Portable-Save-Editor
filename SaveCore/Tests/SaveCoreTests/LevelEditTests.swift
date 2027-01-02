import Foundation
import Testing
@testable import SaveCore

@Test func roofAndPoolUseDifferentLaneCounts() throws {
    for scene: UInt32 in [0, 1, 2, 3, 4, 5] {
        let pool = scene == 2 || scene == 3
        let lanes: [UInt32] = pool ? [1,1,2,2,1,1] : [1,1,1,1,1,0]
        var data = Data()
        for n in lanes { data.appendLE(n) }
        var board = tlv(25, word(scene)) + tlv(11, data)
        var tiles = Data()
        for i in 0..<54 { tiles.appendLE(UInt32(i)) }
        board += tlv(2, tiles)
        let level = try LevelSave(levelFile(chunk(1, blob(board))))
        let model = try BoardPreview(level)
        #expect(model.isRoof == (scene == 4 || scene == 5))
        #expect(model.rows == (pool ? 6 : 5))
        #expect(model.columns == 9)
        #expect(model.terrain(row: 4, column: 8) == 52)
    }
}

@Test func levelEditLimitsAndAtomicity() throws {
    let unknown = tlv(990, Data([1, 2, 3]))
    let extra = tlv(991, Data([0, 255]))
    func fixture(_ countdown: UInt32, _ count: UInt32) -> Data {
        var fields = tlv(25, word(0)) + unknown + tlv(20, word(countdown))
        fields += tlv(21, word(count)) + tlv(92, word(0)) + unknown
        return levelFile(extra + chunk(1, blob(fields))) + Data([7, 0, 3])
    }
    let initial = fixture(123, 4)
    var level = try LevelSave(initial)
    for invalid: Int32 in [.min, 0, 1225, .max] {
        #expect(throws: SaveError.self) {
            try level.applyLevelEdits(["sunsFallen": 5, "skyTimer": invalid])
        }
    }
    for key in ["plants.0.health", "currentWave", "level", "plants.65536.type", "add", "remove"] {
        #expect(throws: SaveError.self) { try level.applyLevelEdits(["plantsEaten": 2, key: 1]) }
    }
    #expect(level.serialized() == initial)
    try level.applyLevelEdits(["skyTimer": 1224, "sunsFallen": 0])
    #expect(level.serialized() == fixture(1224, 0))
    var inactive = try LevelSave(fixture(0, 0))
    #expect(throws: SaveError.self) { try inactive.applyLevelEdits(["skyTimer": 1]) }
}

@Test func legacyLevelAndReadOnlyControls() throws {
    let board = tlv(30, word(5)) + tlv(93, word(1))
    let source = levelFile(chunk(1, blob(board)))
    let file = try SaveFile(source)
    var root = try #require(JSONSerialization.jsonObject(with: file.exportJSON()) as? [String: Any])
    #expect(root["schema"] as? String == "SaveCore/9")
    root["schema"] = "SaveCore/8"
    #expect(try file.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == source)
    root["schema"] = "SaveCore/7"
    #expect(try file.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == source)
    root["schema"] = "SaveCore/6"
    #expect(try file.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == source)
    root["schema"] = "SaveCore/4"
    #expect(try file.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == source)
    root["schema"] = "SaveCore/1"
    #expect(throws: SaveError.self) { try file.applyingJSON(JSONSerialization.data(withJSONObject: root)) }
    root["editable"] = ["sun": "123"]
    let changed = try file.applyingJSON(JSONSerialization.data(withJSONObject: root))
    #expect(try LevelSave(changed.serialized()).sun == 123)
    let duplicate = try LevelSave(levelFile(chunk(1, blob(board + board))))
    #expect(try duplicate.controls().isEmpty)
}

@Test func pooledHealthBatchPreservesLinks() throws {
    let first = UInt32(6) << 16, second = UInt32(7) << 16 | 1
    func source(_ hp1: Int32, _ hp2: Int32) throws -> Data {
        var pool = word(2) + word(2) + word(2) + word(8) + word(1024)
        for (id, health) in [(first, hp1), (second, hp2)] {
            var tail = Data(count: 290)
            try tail.writeLE(health, at: 28)
            try tail.writeLE(Int32(300), at: 32)
            try tail.writeLE(UInt32(0x00060000), at: 264)
            var fields = tlv(1, Data(count: 25)) + tlv(777, word(123))
            fields += tlv(100, tail)
            pool += word(id) + blob(fields)
        }
        return levelFile(chunk(1, blob(Data())) + chunk(3, pool))
    }
    let data = try source(2, 3)
    var level = try LevelSave(data)
    let a = "plants.\(first).health", b = "plants.\(second).health"
    #expect(throws: SaveError.self) { try level.applyLevelEdits([a: 300, b: 301]) }
    #expect(level.serialized() == data)
    try level.applyLevelEdits([a: 300, b: 300])
    #expect(try level.serialized() == source(300, 300))
}
