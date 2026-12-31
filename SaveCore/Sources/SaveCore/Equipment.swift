// PvZ-Portable 0.3.2: Zombie::DropHelm, SetupReanimLayers and
// SaveGame::SyncReanimTrackInstancePortable. Only patch existing links.
struct RemovableHelmet {
    let type, maximum: Int32
    let equipped: Bool
    let hairGroup, helmetGroup, image: Int

    func setEquipped(_ enabled: Bool, _ zombie: ObjectRecord, _ words: inout [Int: UInt32]) throws {
        words[try zombie.address("mHelmType")] = enabled ? UInt32(type) : 0
        words[try zombie.address("mHelmHealth")] = enabled ? UInt32(maximum) : 0
        words[hairGroup] = enabled ? .max : 0
        words[helmetGroup] = enabled ? 0 : .max
        words[image] = 879 // no damage image
    }
}

extension ObjectRecord {
    func removableHelmet(_ f: ActorAttributes) throws -> RemovableHelmet? {
        guard f["mHasHead"] == .flag(true), f["mZombiePhase"] == .signed(0),
              f["mZombatarHeadReanimID"] == .unsigned(0),
              case .signed(let zombie) = f["mZombieType"],
              case .signed(let max) = f["mHelmMaxHealth"],
              case .signed(let hp) = f["mHelmHealth"], hp >= 0, hp <= max,
              let base = try fields.unique(1),
              let group = Layouts.reanimTrackInstance.first(where: { $0.name == "mRenderGroup" }),
              let image = Layouts.reanimTrackInstance.first(where: { $0.name == "mImageOverride" })
        else { return nil }
        let type, size: Int32
        let index: Int
        switch zombie {
        case 2: (type, size, index) = (1, 370, 40)
        case 4: (type, size, index) = (2, 1100, 41)
        case 7: (type, size, index) = (3, 1400, 22)
        default: return nil
        }
        // The 25-track football body has a single hidden hair layer and
        // a visible helmet override at slot 22 in the damaged roof sample.
        let football = type == 3
        let hairIndex = football ? 16 : 39
        let definition: Int32 = football ? 29 : 21
        guard max == size || (max == size / 4 && f["mScaleZombie"] == .float(0.5)) else { return nil }
        let attrs = try attributes()
        let equipped = hp > 0
        guard base.range.count == 136 + (football ? 25 : 42) * 84,
              attrs["mDefinition"] == .signed(definition), attrs["mReanimationType"] == .signed(definition),
              f["mHelmType"] == .signed(equipped ? type : 0),
              let hair = try track(at: hairIndex), let gear = try track(at: index),
              hair["mRenderGroup"] == .signed(equipped ? -1 : 0),
              gear["mRenderGroup"] == .signed(equipped ? 0 : -1),
              hair["mAttachmentID"] == .signed(0), gear["mAttachmentID"] == .signed(0),
              case .signed(let override) = gear["mImageOverride"] else { return nil }
        if !football, try track(at: index == 40 ? 41 : 40)?["mRenderGroup"] != .signed(-1) { return nil }
        let start = base.range.lowerBound + 136
        let link = HelmetTrack(offset: start + index * 84 + image.offset,
                               maximum: max, damaged: football ? 280 : type == 1 ? 265 : 268)
        if equipped {
            guard override == Int32(link.image(for: hp)) else { return nil }
        } else if ![879, Int32(link.damaged), Int32(link.damaged + 1)].contains(override) { return nil }
        return RemovableHelmet(type: type, maximum: max, equipped: equipped,
            hairGroup: start + hairIndex * 84 + group.offset,
            helmetGroup: start + index * 84 + group.offset, image: link.offset)
    }
}

extension LevelSave {
    static func equipmentOptions(_ f: ActorAttributes, _ anim: ObjectRecord, _ add: AddActorField,
                                 current: Bool = true) throws {
        guard f["mHasHead"] == .flag(true), case .signed(let type) = f["mZombieType"],
              case .signed(let phase) = f["mZombiePhase"], let a = try? anim.attributes(),
              case .signed(let definition) = a["mReanimationType"] else { return }
        if current || type != 7, let helmet = try anim.removableHelmet(f) {
            try add(.helmetEquipped, helmet.equipped ? 1 : 0, 0...1, nil)
        }
        let small = f["mScaleZombie"] == .float(0.5)
        if type == 16, phase == 73, definition == 55, case .signed(let hp) = f["mFlyingHealth"],
           f["mFlyingMaxHealth"] == .signed(small ? 5 : 20) {
            try add(.flightHP, hp, 1...(small ? 5 : 20), "mFlyingHealth")
        }
        // No known track: allow changes that keep the same damage image.
        let shield: Bool
        let expected: Int32
        let code: Int32
        switch (type, phase, definition) {
        case (6,0,21): (shield,expected,code) = (true,1100,1)
        case (5,29,30): (shield,expected,code) = (true,150,2)
        case (21,76,68): (shield,expected,code) = (true,500,3)
        case (17,32,58), (17,37,58): (shield,expected,code) = (false,100,4)
        case (17,36,58), (17,38,58):
            guard current else { return }
            (shield,expected,code) = (false,100,4)
        case (27,0,21): (shield,expected,code) = (false,1100,8)
        case (31,0,21): (shield,expected,code) = (false,2200,9)
        default: return
        }
        let prefix = shield ? "mShield" : "mHelm"
        let maximum = small ? expected / 4 : expected
        guard f[prefix + "Type"] == .signed(code), f[prefix + "MaxHealth"] == .signed(maximum),
              case .signed(let hp) = f[prefix + "Health"], (1...maximum).contains(hp),
              try anim.damagedGear(f, shield: shield) == nil else { return }
        try add(shield ? .shieldHP : .helmetHP, hp, damageBand(hp, maximum), prefix + "Health")
    }
}
