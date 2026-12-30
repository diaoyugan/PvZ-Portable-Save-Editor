import Foundation
import Testing
@testable import SaveCore

private let boardBlock = chunk(1, blob(tlv(30, word(70))))
private let actorID = UInt32(1001) << 16

@Test func particleOwnership() throws {
    let header = word(1) + word(1) + word(1) + word(1002) + word(1024)
    let ids = header + word(actorID)
    let pools = chunk(8, ids) + chunk(9, ids)
    func system(_ target: UInt32) -> Data {
        let emitter = word(0) + word(1) + word(target) + Data(count: 142 + 152)
        let fields = word(0) + word(1) + word(actorID) + emitter + Data(count: 11)
        return chunk(10, ids + blob(tlv(1, fields)))
    }
    let level = try LevelSave(levelFile(boardBlock + pools + system(actorID)))
    let slot = try #require(try level.body(.particleSystems)?.objects.first)
    let effect = try #require(try slot.particleSystem())
    let emitter = try #require(effect.emitters.first)
    #expect(emitter.particleIDs == [actorID])
    #expect(try emitter.particle(at: 0)["mParticleAge"] == .signed(0))
    #expect(throws: SaveError.self) { try emitter.particle(at: Int.max) }
    #expect(throws: SaveError.self) { try LevelSave(levelFile(boardBlock + pools + system(actorID + 65536))) }
    #expect(throws: SaveError.self) { try LevelSave(levelFile(boardBlock + system(actorID))) }
}

// One live slot followed by a free slot whose link is the high-water mark.
private func pool(_ id: UInt32, next: UInt32, body: Data) -> Data {
    var data = Data()
    for value: UInt32 in [1, 2, 1, 1002, 1024, id] { data.appendLE(value) }
    return data + blob(body) + word(next) + word(0)
}

@Test(arguments: [ChunkKind.plants, .zombies])
func editOnlyHealth(_ kind: ChunkKind) throws {
    let plant = kind == .plants
    func fixture(_ hp: Int32) throws -> Data {
        var tail = Data(count: plant ? 290 : 292)
        try tail.writeLE(hp, at: plant ? 28 : 153)
        try tail.writeLE(Int32(150), at: plant ? 32 : 157)
        let extra = tlv(1001, Data([7, 6, 5]))
        let fields = extra + tlv(100, tail) + tlv(1, Data(count: 25)) + extra
        return levelFile(boardBlock + chunk(kind.rawValue, pool(actorID, next: 2, body: fields)))
    }
    var level = try LevelSave(fixture(120))
    let body = try #require(try level.body(kind))
    #expect(body.objects.count == 2)
    #expect(!body.objects[1].isActive)
    #expect(try body.objects[0].actor()?.health == 120)
    for bad in [Int32.min, 0, 151, .max] {
        #expect(throws: SaveError.self) { try level.setHealth(bad, kind: kind, id: actorID) }
    }
    #expect(throws: SaveError.self) { try level.setHealth(1, kind: kind, id: actorID + 65536) }
    #expect(try level.serialized() == fixture(120))
    try level.setHealth(80, kind: kind, id: actorID)
    #expect(try level.serialized() == fixture(80))
    #expect(try level.body(kind)?.objects.first?.actor()?.health == 80)
}

@Test func rejectInvalidPoolOrCounts() throws {
    for p in [pool(actorID, next: 1, body: Data()), pool(actorID, next: 3, body: Data()),
              pool(actorID + 1, next: 2, body: Data()), pool(0, next: 2, body: Data()),
              pool(actorID, next: 2, body: tlv(100, Data(count: 289)))] {
        #expect(throws: SaveError.self) { try LevelSave(levelFile(boardBlock + chunk(3, p))) }
    }
    let packets = chunk(17, blob(tlv(100, word(11) + Data(count: 8))))
    #expect(throws: SaveError.self) { try LevelSave(levelFile(boardBlock + packets)) }
    #expect(throws: SaveError.self) { try LevelSave(levelFile(chunk(1, blob(tlv(31, word(101)))))) }
}

@Test func jsonPreservesWideIDsAndChecksReadOnlyFields() throws {
    var fields = tlv(90, word(.max) + word(0x7fffffff))
    fields.append(tlv(25, word(0xFFFFFFFF)))
    fields.append(tlv(30, word(17)))
    let input = levelFile(chunk(1, blob(fields))) + Data([0xFF, 0xFE])
    let json = try SaveFile(input).exportJSON()
    var object = try #require(JSONSerialization.jsonObject(with: json) as? [String: Any])
    let info = try #require(object["readOnly"] as? [String: String])
    #expect(info.values.contains(String(Int64.max)))
    object["editable"] = ["sun": "18"]
    let level = try LevelSave(SaveFile(json: JSONSerialization.data(withJSONObject: object)).serialized())
    #expect(try level.sun == 18)
    #expect(try level.value(.background) == .signed(-1))
    #expect(try level.value(.gameID) == .wide(.max))
    #expect(level.trailing == Data([0xFF, 0xFE]))
    object["readOnly"] = ["format": "level/1"]
    #expect(throws: SaveError.self) { try SaveFile(json: JSONSerialization.data(withJSONObject: object)) }
}
