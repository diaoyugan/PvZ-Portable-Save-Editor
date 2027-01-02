import Foundation
import Testing
@testable import SaveCore

@Test func waveWarningAndSpecialModesAreProtected() throws {
    func sample(_ ticks: UInt32, start: UInt32 = 3000, wave: UInt32 = 2,
                warning: UInt32 = 0, duplicate: Bool = false) throws -> LevelSave {
        var fields = tlv(31, word(10)) + tlv(37, word(wave)) + tlv(39, word(0))
        fields += tlv(45, word(ticks)) + tlv(46, word(start)) + tlv(47, word(warning))
        fields += tlv(54, Data([0])) + tlv(55, word(.max)) + tlv(58, Data([0]))
        if duplicate { fields += tlv(45, word(ticks)) }
        return try LevelSave(levelFile(chunk(1, blob(fields))))
    }
    var level = try sample(200)
    for n: Int32 in [.min, 0, 5, 3001, .max] {
        #expect(throws: SaveError.self) { try level.applyLevelEdits(["waveTimer": n]) }
    }
    try level.applyLevelEdits(["waveTimer": 6])
    #expect(try level.serialized() == sample(6).serialized())
    for blocked in try [sample(5), sample(30, start: 2000), sample(100, wave: 0),
                        sample(60, wave: 10), sample(75, warning: 20), sample(90, duplicate: true)] {
        #expect(try !blocked.controls().contains { $0.property == .waveTimer })
    }
}

private func fixture(_ kind: ChunkKind, _ values: [String: Int32], extra: Data = Data()) throws -> LevelSave {
    let layout = kind.tailLayout
    let last = try #require(layout.last)
    var tail = Data(count: last.offset + last.width)
    for (key,n) in values {
        let member = try #require(layout.first { $0.name == key })
        if member.width == 1 { tail[member.offset] = UInt8(n) }
        else { try tail.writeLE(n, at: member.offset) }
    }
    let count: UInt32 = kind == .mowers ? 32 : kind == .gridItems ? 128 : 1024
    let header = word(1) + word(1) + word(1) + word(2) + word(count) + word(65536)
    let board = chunk(1, blob(tlv(25, word(0))))
    let base = kind.hasBase ? tlv(1, Data(count: 25)) : Data()
    let slot = blob(base + tlv(100, tail + extra) + tlv(987, word(88)))
    return try LevelSave(levelFile(board + chunk(kind.rawValue, header + slot)))
}

@Test func fixtureCountersPreserveUnrelatedBytes() throws {
    let cases: [(ChunkKind, [String: Int32], String, Int32, Int32, Int32)] = [
        (.gridItems, ["mGridItemType": 2], "mGridItemCounter", 17500, 1, 1),
        (.gridItems, ["mGridItemType": 1], "mGridItemCounter", 20, 100, 100),
        (.mowers, ["mMowerState": 2], "mChompCounter", 17, 50, 50),
        (.mowers, ["mMowerState": 3], "mSquishedCounter", 129, 1, 1),
        (.coins, ["mType": 3, "mHitGround": 1], "mDisappearCounter", 125, 1500, 0)]
    for (kind,initial,key,old,desired,stored) in cases {
        var fields = initial
        fields[key] = old
        var level = try fixture(kind, fields)
        let c = try #require(try level.controls().first)
        #expect(throws: SaveError.self) { try level.applyLevelEdits([c.id: c.bounds.upperBound + 1]) }
        let extended = try fixture(kind, fields, extra: Data([1]))
        #expect(try extended.controls().isEmpty)
        try level.applyLevelEdits([c.id: desired])
        fields[key] = stored
        #expect(try level.serialized() == fixture(kind, fields).serialized())
    }
}

@Test func inconsistentFixturesAreReadOnly() throws {
    let vase: [String: Int32] = ["mGridItemType": 7, "mGridItemState": 3,
        "mScaryPotType": 2, "mSeedType": -1, "mZombieType": 4]
    let source = try fixture(.gridItems, vase)
    var level = source
    let field = try #require(try source.controls().first)
    #expect(throws: SaveError.self) { try level.applyLevelEdits([field.id: 1]) }
    #expect(level.serialized() == source.serialized())
    for (key,value): (String, Int32) in [("mSeedType", 0), ("mGridItemState", 5), ("mZombieType", 9),
                                       ("mGridX", 9), ("mSunCount", 2), ("mDead", 1)] {
        var invalid = vase
        invalid[key] = value
        #expect(try fixture(.gridItems, invalid).controls().isEmpty)
    }
    for key in ["mFadeCount", "mIsBeingCollected", "mHasBouncyArrow", "mDead"] {
        let coin = try fixture(.coins, ["mType": 4, "mHitGround": 1, key: 1])
        #expect(try coin.controls().isEmpty)
    }
}
