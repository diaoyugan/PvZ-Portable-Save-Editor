import Foundation
import Testing
@testable import SaveCore

@Test func gearTracksRequireUniqueEvidence() throws {
    let cases: [(Int32, Int32, Int32, Int32, Int32, UInt32, Bool)] = [
        (7,0,3,1400,29,280,false), (17,32,4,100,58,271,false),
        (6,0,1,1100,21,274,true), (5,29,2,150,30,286,true), (21,76,3,500,68,337,true)]
    for (type, phase, gear, maximum, definition, damaged, shield) in cases {
        let prefix = shield ? "mShield" : "mHelm"
        let attrs: ActorAttributes = ["mZombieType": .signed(type), "mZombiePhase": .signed(phase),
            "mHasHead": .flag(true), prefix + "Type": .signed(gear),
            prefix + "Health": .signed(maximum / 2), prefix + "MaxHealth": .signed(maximum)]
        func find(_ images: [UInt32]) throws -> HelmetTrack? {
            var bytes = Data(count: 136)
            try bytes.writeLE(definition, at: 0)
            try bytes.writeLE(definition, at: 4)
            for image in images {
                var track = Data(count: 84)
                try track.writeLE(image, at: 56)
                bytes.append(track)
            }
            var budget = 100
            let fields = try TLV.parse(BinaryReader(tlv(1, bytes)), budget: &budget)
            let record = try ObjectRecord(kind: .reanimations, id: 65536, fields: fields)
            return try record.damagedGear(attrs, shield: shield)
        }
        let track = try #require(try find([879,damaged,879]))
        #expect(track.image(for: 1) == damaged + 1)
        #expect(track.image(for: maximum) == 879)
        #expect(try find([damaged,damaged]) == nil)
        #expect(try find([879,damaged + 1]) == nil)
    }
}

@Test func treeAndMarigolds() throws {
    var bytes = playerFile(plants: 1)
    for i in 10...12 { try bytes.writeLE(UInt32(9858), at: 416 + i * 4) }
    let save = try SaveFile(bytes)
    var player = try PlayerSave(bytes)
    try player.setTreeHeight(PlayerSave.treeLimit)
    #expect(player.ownsTree && player.treeHeight == PlayerSave.treeLimit)
    #expect(throws: SaveError.self) { try player.setTreeHeight(.max) }
    try player.setTreeHeight(0)
    #expect(player.serialized() == bytes)
    #expect(throws: SaveError.self) { try player.resetMarigold(Int.max) }
    try player.resetMarigold(11)
    try player.setTreeHeight(500)
    #expect(Array(player.purchases[10...12]) == [9858,0,9858])
    var root = try #require(JSONSerialization.jsonObject(with: save.exportJSON()) as? [String: Any])
    var edits = try #require(root["editable"] as? [String: String])
    edits["treeFeet"] = "500"
    edits["resetMarigold.11"] = "1"
    root["editable"] = edits
    #expect(try save.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == player.serialized())
    edits["resetMarigold.11"] = "9859"
    root["editable"] = edits
    #expect(throws: SaveError.self) { try save.applyingJSON(JSONSerialization.data(withJSONObject: root)) }
}

@Test func growthControlsRespectCurrentState() throws {
    var f: ActorAttributes = ["mIsOnBoard": .flag(true), "mSquished": .flag(false),
        "mIsAsleep": .flag(false), "mOnBungeeState": .signed(0), "mPottedPlantIndex": .signed(-1),
        "mStateCountdown": .signed(90)]
    let choices: [(Int32, Int32, ActorProperty, Int32)] = [
        (9,23,.growthTimer,12000), (4,0,.armTimer,1500), (6,13,.digestTimer,4000),
        (31,27,.magnetTimer,1500), (47,35,.reloadTimer,3000)]
    for (seed,state,key,limit) in choices {
        f["mSeedType"] = .signed(seed)
        f["mState"] = .signed(state)
        var fields = [ActorProperty]()
        try LevelSave.plantTimers(f) { field, n, range, name in
            #expect(n == 90 && range == 1...limit && name == "mStateCountdown")
            fields.append(field)
        }
        #expect(fields == [key])
        f["mState"] = .signed(-1)
        try LevelSave.plantTimers(f) { _,_,_,_ in Issue.record("Unexpected state") }
    }
}
