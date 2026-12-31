// PvZ-Portable 0.3.2 (Zhou Qiankang, LGPL-3.0-or-later).
// Plant.cpp, Zombie.cpp, System/SaveGame.cpp and Resources.h.
typealias ActorAttributes = [String: FieldValue]
typealias ActorProperty = LevelControl.Property
typealias AddActorField = (ActorProperty, Int32, ClosedRange<Int32>, String?) throws -> Void

extension LevelSave {
    // Never edit a stale generation or a body shared between actors.
    func uniqueBodies() throws -> [UInt32: ObjectRecord] {
        var ids = Set<UInt32>()
        var shared = Set<UInt32>()
        for kind in [ChunkKind.zombies, .plants] {
            for record in try body(kind)?.objects ?? [] where record.isActive {
                if case .unsigned(let id) = try record.attributes()["mBodyReanimID"], !ids.insert(id).inserted {
                    shared.insert(id)
                }
            }
        }
        var result = [UInt32: ObjectRecord]()
        for animation in try body(.reanimations)?.objects ?? [] where animation.isActive {
            guard let id = animation.id, ids.contains(id), !shared.contains(id),
                  try animation.attributes()["mDead"] == .flag(false) else { continue }
            result[id] = animation
        }
        return result
    }

    static func plantTimers(_ f: ActorAttributes, _ add: AddActorField) throws {
        guard case .signed(let seed) = f["mSeedType"], case .signed(let state) = f["mState"],
              f["mIsOnBoard"] == .flag(true), f["mSquished"] == .flag(false),
              f["mIsAsleep"] == .flag(false), f["mOnBungeeState"] == .signed(0),
              f["mPottedPlantIndex"] == .signed(-1) else { return }
        // Let UpdatePotato, UpdateSunShroom, etc. perform the transitions.
        if case .signed(let time) = f["mStateCountdown"] {
            switch (seed, state) {
            case (4, 0): try add(.armTimer, time, 1...1500, "mStateCountdown")
            case (9, 23): try add(.growthTimer, time, 1...12000, "mStateCountdown")
            case (6, 13): try add(.digestTimer, time, 1...4000, "mStateCountdown")
            case (31, 27): try add(.magnetTimer, time, 1...1500, "mStateCountdown")
            case (47, 35): try add(.reloadTimer, time, 1...3000, "mStateCountdown")
            default: break
            }
        }
        guard case .signed(let rate) = f["mLaunchRate"], case .signed(let n) = f["mLaunchCounter"],
              f["mShootingCounter"] == .signed(0) else { return }
        if rate == 2500 && (([1,41].contains(seed) && state == 0) || (seed == 9 && [23,25].contains(state))) {
            try add(.produceTimer, n, 1...rate, "mLaunchCounter")
        } else if state == 0 && ((rate == 300 && [32,34,39,44].contains(seed)) ||
                    (rate == 150 && [0,5,7,8,10,18,24,28,29,40].contains(seed)) ||
                    (rate == 200 && seed == 42)) {
            try add(.attackTimer, n, 1...rate, "mLaunchCounter")
        }
    }

    static func zombieOptions(_ f: ActorAttributes, _ animation: ObjectRecord, _ add: AddActorField) throws {
        guard case .signed(let type) = f["mZombieType"], case .signed(let phase) = f["mZombiePhase"],
              case .signed(let timer) = f["mPhaseCounter"], f["mHasHead"] == .flag(true) else { return }
        let a = try animation.attributes()
        if type == 11, phase == 64, a["mReanimationType"] == .signed(65),
           case .signed(let sun) = f["mSummonCounter"] {
            try add(.driftTimer, timer, 1...200, "mPhaseCounter")
            try add(.aquariumSun, sun, 1...1500, "mSummonCounter")
        }
        if type == 25, phase == 88, a["mReanimationType"] == .signed(74),
           case .signed(let head) = f["mBossHeadCounter"] {
            try add(.bossHead, head, 1...5000, "mBossHeadCounter")
            try add(.bossPause, timer, 1...300, "mPhaseCounter")
        }
        guard [0,2,4,7].contains(type), phase == 0, f["mZombieHeight"] == .signed(0),
              a["mReanimationType"] == .signed(type == 7 ? 29 : 21),
              f["mIsEating"] == .flag(false), f["mYuckyFace"] == .flag(false),
              f["mLastPortalX"] == .signed(-1), f["mInPool"] == .flag(false),
              f["mTargetPlantID"] == .unsigned(0), f["mRelatedZombieID"] == .unsigned(0),
              f["mFollowerZombieID"] == .ids([0,0,0,0]), f["mBlowingAway"] == .flag(false),
              case .flag(let mind) = f["mMindControlled"],
              case .signed(let chill) = f["mChilledCounter"], (0...2000).contains(chill),
              case .signed(let ice) = f["mIceTrapCounter"], (0...600).contains(ice),
              case .signed(let butter) = f["mButteredCounter"], (0...400).contains(butter),
              case .float(let speed) = a["mAnimRate"], speed.isFinite,
              (ice > 0 || butter > 0) ? speed == 0 : speed > 0 else { return }
        try add(.hypnotized, mind ? 1 : 0, 0...1, nil)
        try add(.chillTicks, chill, 0...2000, "mChilledCounter")
        // One tick lets the game run RemoveIceTrap/RemoveButter and restore the walk rate.
        try add(.iceTicks, ice, (ice > 0 ? 1 : 0)...600, "mIceTrapCounter")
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
        let attrs = try attributes()
        guard hp < maximum * 2 / 3, attrs["mDefinition"] == .signed(definition),
              attrs["mReanimationType"] == .signed(definition) else { return nil }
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
        if f["mHelmType"] == .signed(3) || f["mHelmType"] == .signed(4) {
            return try damagedGear(f, shield: false)
        }
        guard case .signed(let type) = f["mHelmType"], case .signed(let hp) = f["mHelmHealth"],
              case .signed(let max) = f["mHelmMaxHealth"], let base = try fields.unique(1),
              let member = Layouts.reanimTrackInstance.first(where: { $0.name == "mImageOverride" })
        else { return nil }
        // Standard 42-track Zombie definition. Slot visibility and the old
        // override must agree with the helmet before touching its image.
        let attrs = try attributes()
        guard base.range.count == 136 + 42 * 84, attrs["mDefinition"] == .signed(21),
              attrs["mReanimationType"] == .signed(21), type == 1 || type == 2 else { return nil }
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
