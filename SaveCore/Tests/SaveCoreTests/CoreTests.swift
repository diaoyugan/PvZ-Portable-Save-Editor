import Foundation
import Testing
@testable import SaveCore

func word(_ x: UInt32) -> Data {
    var d = Data()
    d.appendLE(x)
    return d
}

func blob(_ value: Data) -> Data { word(UInt32(value.count)) + value }
func tlv(_ id: UInt32, _ value: Data) -> Data { word(id) + blob(value) }

func chunk(_ id: UInt32, _ body: Data) -> Data {
    tlv(id, word(1) + tlv(1, body))
}

func levelFile(_ payload: Data) -> Data {
    LevelSave.magic + word(1) + word(UInt32(payload.count)) + word(CRC32.checksum(payload)) + payload
}

func playerFile(plants: Int = 0) -> Data {
    word(12) + word(1) + Data(count: 808) + word(UInt32(plants)) + Data(count: 88 * plants + 40)
}

@Test func binaryBoundsAndByteOrder() throws {
    var bytes = Data([7, 7, 7, 7, 7, 7])[1...]
    try bytes.writeLE(UInt32(0x12345678), at: 1)
    #expect(Array(bytes) == [7, 120, 86, 52, 18])
    bytes.appendLE(Int64.min)
    bytes.appendLE(UInt64.max)
    var reader = try BinaryReader(bytes)
    #expect(try reader.read(UInt8.self) == 7)
    #expect(try reader.read(UInt32.self) == 0x12345678)
    #expect(try reader.read(Int64.self) == .min)
    #expect(try reader.read(UInt64.self) == .max)
    #expect(throws: SaveError.self) { try reader.take(Int.max) }
    #expect(throws: SaveError.self) { try reader.take(-1) }
    #expect(throws: SaveError.self) { try bytes.writeLE(UInt32(1), at: Int.max) }
    #expect(throws: SaveError.self) { try bytes.writeLE(UInt32(1), at: -1) }
    #expect(CRC32.checksum(Data("123456789".utf8)) == 0xCBF43926)
    #expect(CRC32.checksum(Data()) == 0)
}

@Test func indexRawNamesAndConflicts() throws {
    let entry = Data([2, 0, 255, 0]) + word(1) + word(2)
    let input = word(14) + Data([1, 0]) + entry + Data([9])
    let index = try ProfileIndex(input)
    #expect(index.entries.first?.name == nil)
    #expect(index.trailing == Data([9]))
    #expect(index.serialized() == input)
    #expect(throws: SaveError.self) { try ProfileIndex(word(14) + Data([2, 0]) + entry + entry) }
    #expect(throws: SaveError.self) { try ProfileIndex(input.dropLast(2)) }
}

@Test func playerBoundariesAndTimestamps() throws {
    var input = playerFile(plants: 1)
    try input.writeLE(UInt32.max, at: 8)
    try input.writeLE(Int32(-999), at: 820)
    try input.writeLE(UInt32.max, at: 840)
    try input.writeLE(Int64.min, at: 844)
    try input.writeLE(Int64.max, at: 876)
    try input.writeLE(UInt32.max, at: 756)
    try input.writeLE(UInt16(9), at: 908)
    input.append(Data(count: 26))
    input.append(Data([33, 44]))
    var player = try PlayerSave(input)
    #expect(player.displayedCoins == 42_949_672_950)
    #expect(player.plants[0].lastWatered == .min)
    #expect(player.plants[0].lastNeedFulfilled == .max)
    #expect(player.plants[0].seed.known == nil)
    #expect(player.plants[0].seed.rawValue == -999)
    #expect(player[.lastStinkyChocolateTime] == .max)
    #expect(player.trailing == Data([33, 44]))
    try player.setQuantity(0, of: .fertilizer)
    try player.setAchievement(.HomeSecurity, earned: true)
    #expect(player.serialized() == input)
    #expect(throws: SaveError.self) { try player.setDisplayedCoins(11) }
    #expect(throws: SaveError.self) { try player.setRawCoins(100_000) }
    #expect(throws: SaveError.self) { try player.setDisplayedCoins(.max) }
    #expect(throws: SaveError.self) { try player.setAchievement(.MAX_ACHIEVEMENTS, earned: true) }
    #expect(player.serialized() == input)
    try player.setDisplayedCoins(999_990)
    #expect(player.rawCoins == 99_999)
    for item in Consumable.allCases {
        try player.setQuantity(item.editMaximum, of: item)
        #expect(player.purchases[item.rawValue] == 1000 + item.editMaximum)
        #expect(throws: SaveError.self) { try player.setQuantity(.max, of: item) }
        try player.setQuantity(0, of: item)
        #expect(player.purchases[item.rawValue] == 1000)
    }
    let json = try SaveFile(input).exportJSON()
    #expect(String(decoding: json, as: UTF8.self).contains("\"9223372036854775807\""))
    #expect(try SaveFile(json: json).serialized() == input)
}

@Test func unknownBytesAndDuplicateTLV() throws {
    let unknown = tlv(777, Data([11, 22, 33]))
    let extra = Data([0, 1, 255])
    func file(_ sun: UInt32) -> Data {
        let board = blob(unknown + tlv(30, word(sun)) + unknown) + extra
        let block = tlv(1, word(1) + unknown + tlv(1, board) + unknown)
        return levelFile(unknown + block + unknown) + extra
    }
    var level = try LevelSave(file(7))
    #expect(level.chunks.map(\.record.id) == [777, 1, 777])
    #expect(level.chunks[0].record.serialized() == unknown)
    #expect(try level.body(.board)?.board.map(\.id) == [777, 30, 777])
    #expect(try level.body(.board)?.trailing == extra)
    #expect(level.trailing == extra)
    try level.setSun(9990)
    #expect(level.serialized() == file(9990))
    #expect(throws: SaveError.self) { try level.setSun(-1) }
    #expect(throws: SaveError.self) { try level.setSun(9991) }
    let twice = levelFile(chunk(1, blob(tlv(30, word(1)) + tlv(30, word(2)))))
    var ambiguous = try LevelSave(twice)
    #expect(throws: SaveError.self) { try ambiguous.setSun(0) }
    #expect(try SaveFile(json: SaveFile(twice).exportJSON()).serialized() == twice)
}

@Test func invalidInputs() throws {
    let board = chunk(1, blob(tlv(30, word(10))))
    let valid = levelFile(board)
    for i in valid.indices {
        #expect(throws: SaveError.self) { try SaveFile(valid.prefix(i)) }
    }
    var bad = valid
    bad[24] ^= 1
    #expect(throws: SaveError.checksum) { try LevelSave(bad) }
    var version = valid
    try version.writeLE(UInt32(2), at: 12)
    #expect(throws: SaveError.unsupportedVersion(2)) { try LevelSave(version) }
    for payload in [Data(), tlv(77, Data()), word(1) + word(.max), tlv(1, word(2)),
                    chunk(1, word(.max)), chunk(1, blob(word(30) + word(.max))),
                    chunk(1, blob(tlv(30, Data([1])))), board + Data([1]),
                    board + chunk(18, word(11)), board + chunk(3, Data(count: 20))] {
        #expect(throws: SaveError.self) { try LevelSave(levelFile(payload)) }
    }
    let player = playerFile()
    for i in player.indices {
        guard (try? PlayerSave(player.prefix(i))) == nil else {
            Issue.record("Accepted a truncated required profile section")
            return
        }
    }
    let manyFields = Data(repeating: 0, count: (Limits.entries + 1) * 8)
    #expect(throws: SaveError.limit("TLV count")) { try LevelSave(levelFile(manyFields)) }
    var huge = valid
    try huge.writeLE(UInt32.max, at: 16)
    #expect(throws: SaveError.self) { try LevelSave(huge) }
    for data in [word(13), word(0xFEEDDEAD), player.dropLast(), player + Data([1]),
                 player + Data([1]) + word(101), playerFile(plants: 201)] {
        #expect(throws: SaveError.self) { try SaveFile(data) }
    }
}

@Test func jsonValidatedEdits() throws {
    let json = try SaveFile(playerFile()).exportJSON()
    var root = try #require(JSONSerialization.jsonObject(with: json) as? [String: Any])
    var edits = try #require(root["editable"] as? [String: String])
    edits["displayedCoins"] = "250"
    root["editable"] = edits
    let data = try SaveFile(json: JSONSerialization.data(withJSONObject: root)).serialized()
    let edit = try JSONSerialization.data(withJSONObject: root)
    #expect(try SaveFile(playerFile()).applyingJSON(edit).serialized() == data)
    #expect(throws: SaveError.invalid("JSON source")) { try SaveFile(data).applyingJSON(edit) }
    #expect(try PlayerSave(data).rawCoins == 25)
    for bad in ["-1", "1.5", "18446744073709551615", "251"] {
        edits["displayedCoins"] = bad
        root["editable"] = edits
        #expect(throws: (any Error).self) { try SaveFile(json: JSONSerialization.data(withJSONObject: root)) }
    }
    #expect(throws: (any Error).self) { try SaveFile(json: Data("{}".utf8)) }
}
