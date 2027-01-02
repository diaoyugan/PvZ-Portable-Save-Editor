// PvZ-Portable 0.3.2 (Zhou Qiankang, LGPL-3.0-or-later).
// Plant.cpp, Zombie.cpp, System/SaveGame.cpp and Resources.h.
typealias ActorAttributes = [String: FieldValue]
typealias ActorProperty = LevelControl.Property
typealias AddActorField = (ActorProperty, Int32, ClosedRange<Int32>, String?) throws -> Void

extension LevelSave {
    // Never edit a stale generation or a body shared between actors.
    func uniqueBodies(includeHeads: Bool = true) throws -> [UInt32: ObjectRecord] {
        var ids = Set<UInt32>()
        var shared = Set<UInt32>()
        for kind in [ChunkKind.zombies, .plants] {
            let links = kind.tailLayout.filter {
                $0.name == "mBodyReanimID" || (includeHeads && $0.name == "mSpecialHeadReanimID")
            }
            for record in try body(kind)?.objects ?? [] where record.isActive {
                _ = try record.fields.unique(1)
                guard let tail = try record.fields.unique(100) else { continue }
                for link in links {
                    if case .unsigned(let id) = try link.decode(tail), id != 0, !ids.insert(id).inserted {
                        shared.insert(id)
                    }
                }
            }
        }
        var result = [UInt32: ObjectRecord]()
        for animation in try body(.reanimations)?.objects ?? [] where animation.isActive {
            guard let id = animation.id, ids.contains(id), !shared.contains(id),
                  try animation.animationValue("mDead") == .flag(false) else { continue }
            result[id] = animation
        }
        return result
    }

    static func plantTimers(_ f: ActorAttributes, _ add: AddActorField, expanded: Bool = true) throws {
        guard case .signed(let seed) = f["mSeedType"], case .signed(let state) = f["mState"],
              f["mIsOnBoard"] == .flag(true), f["mSquished"] == .flag(false),
              f["mOnBungeeState"] == .signed(0),
              f["mPottedPlantIndex"] == .signed(-1) else { return }
        if expanded, f["mIsAsleep"] == .flag(true), case .signed(let wake) = f["mWakeUpCounter"] {
            try add(.wakeTimer, wake, 1...100, "mWakeUpCounter")
        }
        guard f["mIsAsleep"] == .flag(false) else { return }
        // Let UpdatePotato, UpdateSunShroom, etc. perform the transitions.
        if case .signed(let time) = f["mStateCountdown"] {
            switch (seed, state) {
            case (4, 0): try add(.armTimer, time, 1...1500, "mStateCountdown")
            case (9, 23): try add(.growthTimer, time, 1...12000, "mStateCountdown")
            case (6, 13): try add(.digestTimer, time, 1...4000, "mStateCountdown")
            case (31, 27): try add(.magnetTimer, time, 1...1500, "mStateCountdown")
            case (47, 35): try add(.reloadTimer, time, 1...3000, "mStateCountdown")
            case (33,47), (16,48):
                if expanded { try add(.potProtection, time, 1...100, "mStateCountdown") }
            case (11,9):
                if expanded { try add(.graveTimer, time, 1...400, "mStateCountdown") }
            default: break
            }
        }
        guard case .signed(let rate) = f["mLaunchRate"], case .signed(let n) = f["mLaunchCounter"],
              f["mShootingCounter"] == .signed(0) else { return }
        if expanded && rate == 2500 && seed == 38 && state == 0 {
            try add(.coinTimer, n, 1...rate, "mLaunchCounter")
        } else if expanded && rate == 150 && ((seed == 26 && [30,32].contains(state)) ||
                    ([13,43].contains(seed) && state == 0)) {
            try add(.attackTimer, n, 1...rate, "mLaunchCounter")
        } else if rate == 2500 && (([1,41].contains(seed) && state == 0) || (seed == 9 && [23,25].contains(state))) {
            try add(.produceTimer, n, 1...rate, "mLaunchCounter")
        } else if state == 0 && ((rate == 300 && [32,34,39,44].contains(seed)) ||
                    (rate == 150 && [0,5,7,8,10,18,24,28,29,40].contains(seed)) ||
                    (rate == 200 && seed == 42)) {
            try add(.attackTimer, n, 1...rate, "mLaunchCounter")
        }
    }

    static func specialTimers(_ f: ActorAttributes, _ animation: ObjectRecord, _ add: AddActorField) throws {
        guard case .signed(let type) = f["mZombieType"], case .signed(let phase) = f["mZombiePhase"],
              case .signed(let def) = try animation.animationValue("mReanimationType"),
              f["mHasHead"] == .flag(true) else { return }
        func timer(_ property: ActorProperty, _ name: String, _ limit: Int32) throws {
            if case .signed(let n) = f[name] { try add(property, n, 1...limit, name) }
        }
        switch (type, phase, def) {
        case (25,79...89,74):
            try timer(.bossSpawn, "mSummonCounter", 550)
            try timer(.bossStomp, "mBossStompCounter", 6500)
            try timer(.bossBungee, "mBossBungeeCounter", 6500)
            if phase != 88 { try timer(.bossHead, "mBossHeadCounter", 5000) }
        case (11,63,65), (11,65,65), (11,66,65):
            try timer(.aquariumSun, "mSummonCounter", 1500)
            try timer(.aquariumPhase, "mPhaseCounter", phase == 66 ? 200 : 1000)
        case (19,0,94): try timer(.yetiTimer, "mPhaseCounter", 2000)
        case (15,15,64):
            // Spawn distance and speed determine this fuse. Only shorten it.
            if case .signed(let n) = f["mPhaseCounter"], n > 1 { try add(.boxTimer, n, 1...n, "mPhaseCounter") }
        case (22,68,67): try timer(.ballReload, "mPhaseCounter", 300)
        case (22,0,67):
            // The final four balls have separate visible tracks.
            if case .signed(let n) = f["mSummonCounter"] { try add(.ballCount, n, 5...20, "mSummonCounter") }
        default: break
        }
    }

    // Only change countdowns already running. Leave the actual action to the game.
    static func plantDelays(_ f: ActorAttributes, _ add: AddActorField) throws {
        guard case .signed(let seed) = f["mSeedType"], case .signed(let state) = f["mState"],
              f["mIsOnBoard"] == .flag(true), f["mSquished"] == .flag(false),
              f["mOnBungeeState"] == .signed(0), f["mIsAsleep"] == .flag(false),
              f["mPottedPlantIndex"] == .signed(-1) else { return }
        if case .signed(let time) = f["mStateCountdown"] {
            if seed == 48, state == 0, case .signed(let target) = f["mImitaterType"], (0..<40).contains(target) {
                try add(.imitateDelay, time, 1...200, "mStateCountdown")
            } else if seed == 38 && state == 46 {
                try add(.coinWindow, time, 1...6000, "mStateCountdown")
            }
        }
        guard case .signed(let delay) = f["mDoSpecialCountdown"], delay > 1 else { return }
        switch (seed, state) {
        case (2,0), (20,0), (14,2), (15,2), (27,0):
            if delay <= (seed == 27 ? 50 : 100) { try add(.specialDelay, delay, 1...delay, "mDoSpecialCountdown") }
        default: break
        }
    }

    static func actionDelays(_ f: ActorAttributes, _ body: ObjectRecord, _ head: Int32?, _ add: AddActorField) throws {
        guard case .signed(let type) = f["mZombieType"], case .signed(let phase) = f["mZombiePhase"],
              f["mHasHead"] == .flag(true), case .signed(let n) = f["mPhaseCounter"], n > 0,
              case .signed(let def) = try body.animationValue("mReanimationType") else { return }
        // UpdateZombiePeaHead and UpdateZombieGatlingHead begin their firing
        // sequences at 35 and 100. Never skip or replay a shot.
        switch (type, phase, def) {
        case (26,0,21) where head == 4: try add(.headAttack, n, 36...150, "mPhaseCounter")
        case (29,0,21) where head == 80: try add(.headAttack, n, 101...150, "mPhaseCounter")
        case (28,0,21) where head == 33 && n > 1: try add(.pepperFuse, n, 1...n, "mPhaseCounter")
        case (20,6,66):
            if case .signed(let col) = f["mTargetCol"], (0..<9).contains(col), f["mRelatedZombieID"] == .unsigned(0) {
                try add(.bungeeWait, n, 1...300, "mPhaseCounter")
            }
        case (25,87,74): try add(.bossSpit, n, 1...500, "mPhaseCounter")
        default: break
        }
    }

    static func zombieOptions(_ f: ActorAttributes, _ animation: ObjectRecord, _ add: AddActorField,
                              expanded: Bool = true, current: Bool = true, head: Int32? = nil) throws {
        guard case .signed(let type) = f["mZombieType"], case .signed(let phase) = f["mZombiePhase"],
              case .signed(let timer) = f["mPhaseCounter"], f["mHasHead"] == .flag(true) else { return }
        guard case .signed(let definition) = try animation.animationValue("mReanimationType") else { return }
        if type == 11, phase == 64, definition == 65,
           case .signed(let sun) = f["mSummonCounter"] {
            try add(.driftTimer, timer, 1...200, "mPhaseCounter")
            try add(.aquariumSun, sun, 1...1500, "mSummonCounter")
        }
        if type == 25, phase == 88, definition == 74,
           case .signed(let head) = f["mBossHeadCounter"] {
            try add(.bossHead, head, 1...5000, "mBossHeadCounter")
            try add(.bossPause, timer, 1...300, "mPhaseCounter")
        }
        let basic = [0,2,4,7].contains(type) && phase == 0 && definition == (type == 7 ? 29 : 21)
        if !basic {
            guard expanded else { return }
            // Stable on-board poses only. Omit shared dancer, vehicle, flight,
            // boss, vault and transformation states.
            switch (type, phase, definition) {
            case (1,0,21), (3,11,54), (3,13,54), (5,29,30), (5,31,30),
                 (6,0,21), (10,0,21), (11,57,65), (11,59,65), (11,61,65),
                 (14,51,60), (14,55,60), (14,56,60), (15,15,64), (16,75,55),
                 (17,37,58), (17,38,58), (18,0,61), (19,0,94), (19,91,94),
                 (21,76,68), (21,0,68), (23,0,56), (24,0,57), (32,0,56): break
            case (20,6,66), (17,36,58), (22,0,67), (22,68,67):
                guard current else { return }
            case (26...29,0,21), (31,0,21):
                guard current, let head, [26:4, 27:5, 28:33, 29:80, 31:16][type] == head else { return }
            default: return
            }
        }
        guard f["mZombieHeight"] == .signed(0), f["mYuckyFace"] == .flag(false),
              case .flag(let eating) = f["mIsEating"], case .flag(let pool) = f["mInPool"],
              expanded || (!eating && !pool && f["mLastPortalX"] == .signed(-1)),
              f["mTargetPlantID"] == .unsigned(0), f["mRelatedZombieID"] == .unsigned(0),
              f["mFollowerZombieID"] == .ids([0,0,0,0]), f["mBlowingAway"] == .flag(false),
              case .flag(let mind) = f["mMindControlled"],
              case .signed(let chill) = f["mChilledCounter"], (0...2000).contains(chill),
              case .signed(let ice) = f["mIceTrapCounter"], (0...600).contains(ice),
              case .signed(let butter) = f["mButteredCounter"], (0...400).contains(butter),
              case .float(let speed) = try animation.animationValue("mAnimRate"), speed.isFinite,
              (ice > 0 || butter > 0) ? speed == 0 : speed > 0 else { return }
        if !eating && f["mLastPortalX"] == .signed(-1) && ![19,20,22,23,32].contains(type) {
            try add(.hypnotized, mind ? 1 : 0, 0...1, nil)
        }
        try add(.chillTicks, chill, 0...2000, "mChilledCounter")
        // One tick lets the game run RemoveIceTrap/RemoveButter and restore the walk rate.
        if !pool || ice <= 300 {
            try add(.iceTicks, ice, (ice > 0 ? 1 : 0)...(pool ? 300 : 600), "mIceTrapCounter")
        }
        try add(.butterTicks, butter, (butter > 0 ? 1 : 0)...400, "mButteredCounter")
    }
}

struct HelmetTrack {
    let offset: Int
    let maximum: Int32
    let damaged: UInt32

    func image(for hp: Int32) -> UInt32 {
        if hp < maximum / 3 { return damaged + 1 }
        if hp < maximum * 2 / 3 { return damaged }
        return 879 // RESOURCE_ID_MAX, no image override
    }
}

extension ObjectRecord {
    func animationValue(_ name: String) throws -> FieldValue? {
        guard kind == .reanimations, let base = try fields.unique(1),
              let field = Layouts.reanimation.first(where: { $0.name == name }) else { return nil }
        return try field.decode(base)
    }

    // For layouts not pinned by standard tracks, require the damaged image
    // itself as evidence. Never infer a slot from a null override.
    func damagedGear(_ f: ActorAttributes, shield: Bool) throws -> HelmetTrack? {
        let prefix = shield ? "mShield" : "mHelm"
        guard case .signed(let type) = f[prefix + "Type"],
              case .signed(let hp) = f[prefix + "Health"], hp > 0,
              case .signed(let maximum) = f[prefix + "MaxHealth"],
              case .signed(let species) = f["mZombieType"], case .signed(let phase) = f["mZombiePhase"],
              f["mHasHead"] == .flag(true), let base = try fields.unique(1),
              let member = Layouts.reanimTrackInstance.first(where: { $0.name == "mImageOverride" }) else { return nil }
        let definition: Int32
        let damaged: UInt32
        switch (shield, species, phase, type, maximum) {
        case (false, 7, 0, 3, 1400): (definition, damaged) = (29, 280)
        case (false, 17, 32, 4, 100): (definition, damaged) = (58, 271)
        case (true, 6, 0, 1, 1100): (definition, damaged) = (21, 274)
        case (true, 5, 29, 2, 150): (definition, damaged) = (30, 286)
        case (true, 21, 76, 3, 500): (definition, damaged) = (68, 337)
        default: return nil
        }
        guard hp < maximum * 2 / 3, try animationValue("mDefinition") == .signed(definition),
              try animationValue("mReanimationType") == .signed(definition) else { return nil }
        let count = (base.range.count - 136) / 84
        guard (1...256).contains(count) else { return nil }
        var result: HelmetTrack?
        for index in 0..<count {
            let candidate = HelmetTrack(offset: base.range.lowerBound + 136 + index * 84 + member.offset,
                                        maximum: maximum, damaged: damaged)
            guard let track = try track(at: index),
                  track["mImageOverride"] == .signed(Int32(candidate.image(for: hp))) else { continue }
            guard result == nil, track["mRenderGroup"] == .signed(0) else { return nil }
            result = candidate
        }
        return result
    }

    func helmetTrack(_ f: ActorAttributes) throws -> HelmetTrack? {
        if f["mHelmType"] == .signed(3), let gear = try removableHelmet(f) {
            return HelmetTrack(offset: gear.image, maximum: gear.maximum, damaged: 280)
        }
        if f["mHelmType"] == .signed(3) || f["mHelmType"] == .signed(4) {
            return try damagedGear(f, shield: false)
        }
        guard case .signed(let type) = f["mHelmType"], case .signed(let hp) = f["mHelmHealth"],
              case .signed(let max) = f["mHelmMaxHealth"], let base = try fields.unique(1),
              let member = Layouts.reanimTrackInstance.first(where: { $0.name == "mImageOverride" })
        else { return nil }
        // Standard 42-track Zombie definition. Slot visibility and the old
        // override must agree with the helmet before touching its image.
        guard base.range.count == 136 + 42 * 84, try animationValue("mDefinition") == .signed(21),
              try animationValue("mReanimationType") == .signed(21), type == 1 || type == 2 else { return nil }
        let index = type == 1 ? 40 : 41
        let link = HelmetTrack(offset: base.range.lowerBound + 136 + index * 84 + member.offset,
                               maximum: max, damaged: type == 1 ? 265 : 268)
        guard let track = try track(at: index), track["mRenderGroup"] == .signed(0),
              track["mImageOverride"] == .signed(Int32(link.image(for: hp))) else { return nil }
        return link
    }

    func syncSpeed(_ f: ActorAttributes, _ edits: [ActorProperty: Int32], _ words: inout [Int: UInt32]) throws {
        guard edits[.iceTicks] != nil || edits[.butterTicks] != nil || edits[.chillTicks] != nil else { return }
        guard let base = try fields.unique(1), let rate = Layouts.reanimation.first(where: { $0.name == "mAnimRate" }),
              case .float(let old) = try rate.decode(base), case .signed(let ice) = f["mIceTrapCounter"],
              case .signed(let butter) = f["mButteredCounter"], case .signed(let chill) = f["mChilledCounter"]
        else { throw SaveError.invalid("status") }
        let stopped = (edits[.iceTicks] ?? ice) > 0 || (edits[.butterTicks] ?? butter) > 0
        let slowed = (edits[.chillTicks] ?? chill) > 0
        let speed = stopped ? 0 : (slowed == (chill > 0) ? old : old * (slowed ? 0.5 : 2))
        guard speed.isFinite, stopped || speed > 0 else { throw SaveError.invalid("speed") }
        words[base.range.lowerBound + rate.offset] = speed.bitPattern
    }
}
