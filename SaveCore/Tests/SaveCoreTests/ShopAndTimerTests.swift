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
        (31,27,.magnetTimer,1500), (47,35,.reloadTimer,3000),
        (33,47,.potProtection,100), (16,48,.potProtection,100), (11,9,.graveTimer,400)]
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

private func animationFixture(_ definition: Int32) throws -> ObjectRecord {
    var bytes = Data(count: 136)
    try bytes.writeLE(definition, at: 0)
    try bytes.writeLE(definition, at: 4)
    try bytes.writeLE(Float(10).bitPattern, at: 12)
    var budget = 100
    let fields = try TLV.parse(BinaryReader(tlv(1, bytes)), budget: &budget)
    return try ObjectRecord(kind: .reanimations, id: 65536, fields: fields)
}

@Test func shotPreparationCannotSkipEvents() throws {
    let body = try animationFixture(21)
    for (type, head, threshold): (Int32, Int32, Int32) in [(26,4,35), (29,80,100)] {
        var f: ActorAttributes = ["mZombieType": .signed(type), "mZombiePhase": .signed(0), "mHasHead": .flag(true)]
        for ticks in [Int32.min, -1, 0, threshold, threshold + 1, 150, 151, Int32.max] {
            f["mPhaseCounter"] = .signed(ticks)
            var fields = [ActorProperty]()
            try LevelSave.actionDelays(f, body, head) { key, value, range, _ in
                if range.contains(value) { fields.append(key) }
            }
            let expected: [ActorProperty] = ticks > threshold && ticks <= 150 ? [.headAttack] : []
            #expect(fields == expected)
            for missing: Int32? in [nil, 99] {
                try LevelSave.actionDelays(f, body, missing) { _,_,_,_ in Issue.record("Invalid head") }
            }
        }
    }
}

@Test func specialPlantDelaysStayInPhase() throws {
    var f: ActorAttributes = ["mIsOnBoard": .flag(true), "mSquished": .flag(false),
        "mIsAsleep": .flag(false), "mOnBungeeState": .signed(0), "mPottedPlantIndex": .signed(-1),
        "mDoSpecialCountdown": .signed(40), "mStateCountdown": .signed(60), "mImitaterType": .signed(0)]
    let cases: [(Int32, Int32, ActorProperty, Int32)] = [
        (2,0,.specialDelay,40), (20,0,.specialDelay,40), (27,0,.specialDelay,40),
        (14,2,.specialDelay,40), (15,2,.specialDelay,40), (48,0,.imitateDelay,200), (38,46,.coinWindow,6000)]
    for (seed,state,key,max) in cases {
        f["mSeedType"] = .signed(seed)
        f["mState"] = .signed(state)
        var seen = [ActorProperty]()
        try LevelSave.plantDelays(f) { property,_,range,_ in
            #expect(range == 1...max)
            seen.append(property)
        }
        #expect(seen == [key])
        f["mState"] = .signed(-1)
        try LevelSave.plantDelays(f) { _,_,_,_ in Issue.record("Invalid state") }
    }
}

@Test func statusControlsRespectPoseAndLinks() throws {
    let body = try animationFixture(21)
    var f: ActorAttributes = [
        "mZombieType": .signed(6), "mZombiePhase": .signed(0), "mPhaseCounter": .signed(0),
        "mHasHead": .flag(true), "mZombieHeight": .signed(0), "mYuckyFace": .flag(false),
        "mIsEating": .flag(false), "mInPool": .flag(false), "mLastPortalX": .signed(-1),
        "mTargetPlantID": .unsigned(0), "mRelatedZombieID": .unsigned(0),
        "mFollowerZombieID": .ids([0,0,0,0]), "mBlowingAway": .flag(false),
        "mMindControlled": .flag(false), "mChilledCounter": .signed(0),
        "mIceTrapCounter": .signed(0), "mButteredCounter": .signed(0)]
    func options(_ expanded: Bool = true) throws -> [ActorProperty: ClosedRange<Int32>] {
        var options = [ActorProperty: ClosedRange<Int32>]()
        try LevelSave.zombieOptions(f, body, { k,_,r,_ in options[k] = r }, expanded: expanded)
        return options
    }
    #expect(try options(false).isEmpty)
    #expect(try options().count == 4)
    f["mIsEating"] = .flag(true)
    #expect(try options()[.hypnotized] == nil)
    f["mZombieType"] = .signed(10)
    f["mInPool"] = .flag(true)
    #expect(try options()[.iceTicks] == 0...300)
    f["mRelatedZombieID"] = .unsigned(65537)
    #expect(try options().isEmpty)
    f["mRelatedZombieID"] = .unsigned(0)
    f["mZombieType"] = .signed(8)
    #expect(try options().isEmpty)
}

@Test func equipmentBoundsWithoutImageEvidence() throws {
    let cases: [(Int32, Int32, Int32, String, Int32, Int32, ActorProperty)] = [
        (6,0,21,"mShield",1,1100,.shieldHP), (5,29,30,"mShield",2,150,.shieldHP),
        (21,76,68,"mShield",3,500,.shieldHP), (17,32,58,"mHelm",4,100,.helmetHP),
        (27,0,21,"mHelm",8,1100,.helmetHP), (31,0,21,"mHelm",9,2200,.helmetHP),
        (16,73,55,"mFlying",0,20,.flightHP)]
    for (species,phase,definition,prefix,code,max,key) in cases {
        let body = try animationFixture(definition)
        for hp in [max, max / 2, 1] {
            let f: ActorAttributes = ["mZombieType": .signed(species), "mZombiePhase": .signed(phase),
                "mHasHead": .flag(true), prefix + "Type": .signed(code), prefix + "Health": .signed(hp),
                prefix + "MaxHealth": .signed(max)]
            var seen = [ActorProperty]()
            try LevelSave.equipmentOptions(f, body) { property,n,range,_ in
                #expect(n == hp)
                let expected = key == .flightHP ? 1...max : LevelSave.damageBand(hp, max)
                #expect(range == expected)
                seen.append(property)
            }
            #expect(seen == [key])
        }
    }
}
