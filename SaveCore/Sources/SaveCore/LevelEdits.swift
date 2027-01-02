// PvZ-Portable 0.3.2, Zhou Qiankang, LGPL-3.0-or-later.
// Board::GridToPixelX/Y, Plant::CalcRenderOrder, Zombie::SetRow/GetPosYBasedOnRow.

public struct LevelControl: Identifiable, Sendable {
    public enum Property: String, Sendable {
        case skyTimer, sunsFallen, plantsEaten, plantsShoveled
        case health, lane, column, pixelX, produceTimer, groanTimer, brainHealth, helmetHP
        case attackTimer, magnetTimer, growthTimer, digestTimer, armTimer, reloadTimer
        case chillTicks, iceTicks, butterTicks, hypnotized
        case aquariumSun, driftTimer, bossHead, bossPause, shieldHP
        case packetTicks, coinTimer, aquariumPhase
        case helmetEquipped, flightHP, bossSpawn, bossStomp, bossBungee
        case wakeTimer, potProtection, graveTimer, yetiTimer, boxTimer, ballCount, ballReload
        case headAttack, pepperFuse, bungeeWait, bossSpit, specialDelay, imitateDelay, coinWindow
        case waveTimer, graveSpawn, graveRise, craterTime, vaseSeed, vaseZombie, vaseSun
        case mowerChomp, mowerFade, pickupTime
    }
    public let id: String
    public let property: Property
    public let kind: ChunkKind
    public let objectID: UInt32?
    public let value: Int32
    public let bounds: ClosedRange<Int32>
    fileprivate let offset: Int?
    public fileprivate(set) var packetSeed: Int32? = nil
}

extension ObjectRecord {
    func address(_ name: String) throws -> Int {
        let base = Layouts.gameObject.first { $0.name == name }
        guard let member = base ?? kind.tailLayout.first(where: { $0.name == name }),
              member.width == 4, let field = try fields.unique(base == nil ? 100 : 1),
              field.range.count >= member.offset + 4 else { throw SaveError.invalid("member") }
        return field.range.lowerBound + member.offset
    }
}

extension LevelSave {
    // UI and JSON use the same one-based lanes and columns. A coordinate
    // never maps to an isolated offset; validate the entire move first.
    static let controlVersion = 9
    public func controls() throws -> [LevelControl] { try controls(version: Self.controlVersion) }

    func controls(version: Int) throws -> [LevelControl] {
        let extended = version >= 6, expanded = version >= 7, current = version >= 8
        var result = [LevelControl]()
        func board(_ property: LevelControl.Property, _ key: BoardKey, _ bounds: ClosedRange<Int32>) {
            guard let field = try? body(.board)?.board.unique(key.rawValue), field.range.count == 4 else { return }
            let n: Int32
            switch try? key.layout.decode(field) {
            case .signed(let i): n = i
            case .unsigned(let i): n = Int32(bitPattern: i)
            default: return
            }
            guard bounds.contains(n) else { return }
            result.append(LevelControl(id: property.rawValue, property: property, kind: .board,
                objectID: nil, value: n, bounds: bounds, offset: field.range.lowerBound))
        }
        board(.plantsEaten, .plantsEaten, 0...Int32.max)
        board(.plantsShoveled, .plantsShoveled, 0...Int32.max)
        if version >= 9 {
            if let bounds = try? waveTimerBounds() { board(.waveTimer, .zombieCountDown, bounds) }
            board(.graveSpawn, .riseFromGraveCounter, 1...200)
        }
        // Board::UpdateSunSpawning uses min(950, 425 + 10 * count) + Rand(275).
        if case .signed(let scene) = try? value(.background), scene == 0 || scene == 2,
           case .signed(let timer) = try? value(.sunCountDown), timer > 0 {
            board(.skyTimer, .sunCountDown, 1...1224)
            board(.sunsFallen, .numSunsFallen, 0...1_000_000)
        }

        // SeedPacket::Update activates on ++counter > time, not equality.
        if extended, let packets = try? body(.seedPackets)?.objects,
           let bank = try? body(.seedBank)?.objects.first?.attributes(),
           case .signed(let active) = bank["mNumPackets"], (0...packets.count).contains(Int(active)) {
            // V4 can serialize all ten slots even when only eight are in play.
            for (i, packet) in packets.prefix(Int(active)).enumerated() {
                guard let f = try? packet.attributes(), f["mIndex"] == .signed(Int32(i)),
                      f["mActive"] == .flag(false), f["mRefreshing"] == .flag(true),
                      f["mSlotMachineCountDown"] == .signed(0),
                      case .signed(let seed) = f["mPacketType"], (0...47).contains(seed),
                      case .signed(let time) = f["mRefreshTime"], (1...5000).contains(time),
                      case .signed(let elapsed) = f["mRefreshCounter"], (0...time).contains(elapsed),
                      let tail = try? packet.fields.unique(100), tail.range.count == 42 else { continue }
                result.append(LevelControl(id: "packets.\(i).remaining", property: .packetTicks,
                    kind: .seedPackets, objectID: nil, value: time + 1 - elapsed, bounds: 1...(time + 1),
                    offset: try packet.address("mRefreshCounter"), packetSeed: seed))
            }
        }
        let lawn = try? MoveBoard(self)
        let animations = Set((try? body(.reanimations)?.objects.filter(\.isActive).compactMap(\.id)) ?? [])
        let bodies = try? uniqueBodies(includeHeads: current)
        let hasBrains = (try? body(.gridItems)?.objects.contains {
            try $0.isActive && $0.attributes()["mGridItemType"] == .signed(12)
        }) ?? true
        var kinds = [ChunkKind.plants, .zombies, .gridItems]
        if version >= 9 {
            kinds.append(.mowers)
            if case .signed(let scene) = try? value(.background), (0...5).contains(scene) { kinds.append(.coins) }
        }
        for kind in kinds {
            guard let pool = try? body(kind) else { continue }
            for record in pool.objects where record.isActive {
                guard let id = record.id, let f = try? record.attributes(), f["mDead"] == .flag(false),
                      let tail = try? record.fields.unique(100), let last = kind.tailLayout.last,
                      tail.range.count == last.offset + last.width else { continue }
                func add(_ property: LevelControl.Property, _ n: Int32, _ range: ClosedRange<Int32>,
                         _ name: String? = nil) throws {
                    guard range.contains(n), property.choices?.contains(n) != false else { return }
                    result.append(LevelControl(id: "\(kind).\(id).\(property.rawValue)", property: property,
                        kind: kind, objectID: id, value: n, bounds: range, offset: try name.map(record.address)))
                }
                if kind != .plants && kind != .zombies {
                    if version >= 9 { try Self.fixtureOptions(kind, f, add) }
                    // Challenge::IZombieEatBrain scores and changes state at zero.
                    if f["mGridItemType"] == .signed(12), f["mGridItemState"] == .signed(0),
                       f["mGridX"] == .signed(0), case .signed(let row) = f["mGridY"], (0..<5).contains(row),
                       case .signed(let count) = f["mGridItemCounter"] {
                        try add(.brainHealth, count, 1...70, "mGridItemCounter")
                    }
                    continue
                }
                guard let actor = record.actor(from: f), actor.maximum > 0, actor.health > 0 else { continue }
                let plant = kind == .plants
                try add(.health, actor.health, 1...actor.maximum, plant ? "mPlantHealth" : "mBodyHealth")
                guard case .unsigned(let bodyID) = f["mBodyReanimID"], animations.contains(bodyID) else { continue }
                if !plant, let (hp, range) = Self.helmet(f, expanded: expanded) {
                    let linked = extended ? try bodies?[bodyID]?.helmetTrack(f) : nil
                    try add(.helmetHP, hp, linked.map { 1...$0.maximum } ?? range, "mHelmHealth")
                }
                if extended, let animation = bodies?[bodyID] {
                    if plant && !hasBrains {
                        try Self.plantTimers(f, add, expanded: expanded)
                        if current { try Self.plantDelays(f, add) }
                    } else if !plant {
                        var headDefinition: Int32?
                        if current, case .unsigned(let headID) = f["mSpecialHeadReanimID"],
                           let head = bodies?[headID],
                           case .float(let rate) = try head.animationValue("mAnimRate"), rate.isFinite, rate >= 0,
                           case .signed(let def) = try head.animationValue("mDefinition"),
                           try head.animationValue("mReanimationType") == .signed(def) {
                            headDefinition = def
                        }
                        if expanded {
                            try Self.equipmentOptions(f, animation, add, current: current)
                            try Self.specialTimers(f, animation, add)
                        }
                        if current { try Self.actionDelays(f, animation, headDefinition, add) }
                        if let gear = try animation.damagedGear(f, shield: true),
                           case .signed(let hp) = f["mShieldHealth"] {
                            try add(.shieldHP, hp, 1...gear.maximum, "mShieldHealth")
                        }
                        if f["mHelmType"] == .signed(4), let gear = try animation.helmetTrack(f),
                           case .signed(let hp) = f["mHelmHealth"] {
                            try add(.helmetHP, hp, 1...gear.maximum, "mHelmHealth")
                        }
                        try Self.zombieOptions(f, animation, add, expanded: expanded,
                                               current: current, head: headDefinition)
                    }
                }
                guard let lawn, let x = lawn.movable(record, actor, f) else { continue }
                try add(.lane, actor.row + 1, 1...lawn.rows)
                if plant {
                    try add(.column, x + 1, 1...9)
                    if !extended, f["mSeedType"] == .signed(1), f["mLaunchRate"] == .signed(2500),
                       case .signed(let n) = f["mLaunchCounter"] {
                        try add(.produceTimer, n, 1...2500, "mLaunchCounter")
                    }
                } else {
                    try add(.pixelX, x, 40...799)
                    if case .signed(let n) = f["mGroanCounter"] {
                        try add(.groanTimer, n, 1...1499, "mGroanCounter")
                    }
                }
            }
        }
        return result
    }

    // Zombie::GetHelmDamageIndex and TakeHelmDamage. Crossing a threshold
    // changes reanimation tracks, and reaching zero calls DropHelm.
    private static func helmet(_ f: [String: FieldValue], expanded: Bool) -> (Int32, ClosedRange<Int32>)? {
        guard f["mZombiePhase"] == .signed(0), f["mHasHead"] == .flag(true),
              case .signed(let hp) = f["mHelmHealth"], case .signed(let max) = f["mHelmMaxHealth"],
              case .signed(let zombie) = f["mZombieType"], case .signed(let type) = f["mHelmType"],
              hp > 0, hp <= max else { return nil }
        let scale: Int32 = expanded && f["mScaleZombie"] == .float(0.5) ? 4 : 1
        switch (zombie, type, max) {
        case (2, 1, 370), (4, 2, 1100), (7, 3, 1400): break
        case (2, 1, 92), (4, 2, 275), (7, 3, 350): guard scale == 4 else { return nil }
        default: return nil
        }
        return (hp, damageBand(hp, max))
    }

    static func damageBand(_ hp: Int32, _ max: Int32) -> ClosedRange<Int32> {
        let low = max / 3, high = max * 2 / 3
        if hp < low { return 1...(low - 1) }
        if hp < high { return low...(high - 1) }
        return high...max
    }

    public mutating func applyLevelEdits(_ changes: [String: Int32]) throws {
        guard !changes.isEmpty else { return }
        var remaining = changes
        var words = [Int: UInt32]()
        var flags = [Int: UInt8]()
        var effects = [UInt32: [LevelControl.Property: Int32]]()
        var moves = [ChunkKind: [UInt32: [LevelControl.Property: Int32]]]()
        for c in try controls() {
            guard let n = remaining.removeValue(forKey: c.id) else { continue }
            guard c.bounds.contains(n), c.property.choices?.contains(n) != false else {
                throw SaveError.outOfRange(c.id)
            }
            if n == c.value { continue }
            if let id = c.objectID, [.helmetEquipped, .helmetHP, .shieldHP, .hypnotized, .chillTicks, .iceTicks, .butterTicks].contains(c.property) {
                effects[id, default: [:]][c.property] = n
            }
            if c.property == .hypnotized || c.property == .helmetEquipped { continue }
            if let offset = c.offset {
                let countdown = c.property == .packetTicks || c.property == .pickupTime
                words[offset] = UInt32(bitPattern: countdown ? c.bounds.upperBound - n : n)
            }
            else if let id = c.objectID { moves[c.kind, default: [:]][id, default: [:]][c.property] = n }
        }
        guard remaining.isEmpty else { throw SaveError.invalid("level edit") }
        if !moves.isEmpty {
            var lawn = try MoveBoard(self)
            for (kind, requests) in moves {
                for record in try body(kind)?.objects ?? [] {
                    guard let id = record.id, let change = requests[id] else { continue }
                    try lawn.move(record, change, into: &words)
                }
            }
        }
        if !effects.isEmpty {
            let bodies = try uniqueBodies()
            for zombie in try body(.zombies)?.objects ?? [] {
                guard let id = zombie.id, let edits = effects[id] else { continue }
                let f = try zombie.attributes()
                guard case .unsigned(let key) = f["mBodyReanimID"], let anim = bodies[key] else {
                    throw SaveError.invalid("animation")
                }
                if let equipped = edits[.helmetEquipped] {
                    guard edits[.helmetHP] == nil, let gear = try anim.removableHelmet(f) else {
                        throw SaveError.invalid("conflicting helmet changes")
                    }
                    try gear.setEquipped(equipped == 1, zombie, &words)
                }
                if let hp = edits[.helmetHP], let track = try anim.helmetTrack(f) {
                    words[track.offset] = track.image(for: hp)
                }
                if let hp = edits[.shieldHP], let track = try anim.damagedGear(f, shield: true) {
                    words[track.offset] = track.image(for: hp)
                }
                if let mind = edits[.hypnotized] {
                    guard let tail = try zombie.fields.unique(100),
                          let flag = ChunkKind.zombies.tailLayout.first(where: { $0.name == "mMindControlled" })
                    else { throw SaveError.invalid("mind") }
                    flags[tail.range.lowerBound + flag.offset] = UInt8(mind)
                }
                try anim.syncSpeed(f, edits, &words)
                // Zombie::ApplyButter also pauses the independent ZomBotany head.
                // Keep the existing one-tick minimum so RemoveButter can resume it.
                if edits[.butterTicks] != nil, case .signed(let species) = f["mZombieType"],
                   [26,27,28,29,31].contains(species) {
                    guard case .unsigned(let id) = f["mSpecialHeadReanimID"], let head = bodies[id],
                          let base = try head.fields.unique(1),
                          let rate = Layouts.reanimation.first(where: { $0.name == "mAnimRate" }),
                          case .float = try rate.decode(base) else { throw SaveError.invalid("head") }
                    words[base.range.lowerBound + rate.offset] = 0
                }
            }
        }
        try patchWords(words, flags: flags)
    }
}

private struct MoveBoard {
    private var occupied = Set<Int>()
    private let hasZombies: Bool
    private let hasPlants: Bool
    private let pool, roof: Bool
    private var pots = Set<Int>()
    private var protected = Set<Int>()
    var rows: Int32 { pool ? 6 : 5 }

    private func plantY(_ col: Int32, _ row: Int32) -> Int32 {
        if roof { return 70 + 85 * row + max(0, 5 - col) * 20 }
        return 80 + (pool ? 85 : 100) * row
    }

    init(_ level: LevelSave) throws {
        let preview = try BoardPreview(level)
        pool = preview.background == 2
        roof = preview.background == 4
        guard preview.rows == (pool ? 6 : 5), preview.columns == 9, preview.missing == 0,
              preview.background == 0 || preview.background == 1 || pool || roof,
              try level.value(.plantRow) == .integers(pool ? [1,1,2,2,1,1] : [1,1,1,1,1,0]),
              let plants = try level.body(.plants)?.pool, let zombies = try level.body(.zombies)?.pool,
              let shots = try level.body(.projectiles)?.objects,
              let items = try level.body(.gridItems)?.objects else { throw SaveError.invalid("terrain") }
        hasZombies = zombies.activeCount > 0
        hasPlants = plants.activeCount > 0
        for shot in shots where shot.isActive {
            guard roof, try shot.attributes()["mProjectileType"] == .signed(3) else {
                throw SaveError.invalid("projectile")
            }
        }
        for r in 0..<preview.rows {
            let water = pool && (2...3).contains(r)
            for c in 0..<9 {
                guard preview.terrain(row: r, column: c) == (water ? 3 : 1) else { throw SaveError.invalid("tile") }
                if water { occupied.insert(r * 10 + c) }
            }
        }
        for item in items where item.isActive {
            let fields = try item.attributes()
            guard case .signed(let x) = fields["mGridX"], case .signed(let y) = fields["mGridY"],
                  fields["mGridItemType"] == .signed(4) || fields["mGridItemType"] == .signed(5)
            else { throw SaveError.invalid("special board") }
            guard !pool, !roof, (0...9).contains(x), (0..<5).contains(y) else { throw SaveError.invalid("portal") }
            occupied.insert(Int(y) * 10 + Int(x))
        }
        if roof {
            for zombie in try level.body(.zombies)?.objects ?? [] where zombie.isActive {
                let f = try zombie.attributes()
                guard f["mTargetPlantID"] == .unsigned(0), f["mIsEating"] == .flag(false),
                      case .float(let x) = f["mPosX"], x >= 640, x < 800 else {
                    throw SaveError.invalid("roof combat")
                }
            }
            for plant in try level.body(.plants)?.objects ?? [] where plant.isActive {
                let f = try plant.attributes()
                guard f["mDead"] == .flag(false), f["mSquished"] == .flag(false),
                      f["mIsOnBoard"] == .flag(true), f["mOnBungeeState"] == .signed(0),
                      case .signed(let hp) = f["mPlantHealth"], hp > 0,
                      case .signed(let r) = f["mRow"], (0..<5).contains(r),
                      case .signed(let c) = f["mPlantCol"], (0..<9).contains(c),
                      f["mX"] == .signed(40 + c * 80), f["mY"] == .signed(plantY(c, r))
                else { throw SaveError.invalid("roof plant") }
                let cell = Int(r * 10 + c)
                if f["mSeedType"] == .signed(33) {
                    guard f["mState"] == .signed(0), pots.insert(cell).inserted else {
                        throw SaveError.invalid("pot")
                    }
                } else if f["mSeedType"] == .signed(30) {
                    protected.insert(cell)
                }
            }
        }
        for piece in preview.pieces {
            guard let col = piece.column, (0..<9).contains(col), (0..<rows).contains(piece.actor.row)
            else { throw SaveError.invalid("piece") }
            let cell = Int(piece.actor.row) * 10 + col
            if case .plant(let seed) = piece.actor.species {
                if roof && [30,33].contains(seed.rawValue) { continue }
                let allowed: [Int32] = roof ? [4,23,31,39] : pool ? [1] : [1,21,23,39,44]
                guard allowed.contains(seed.rawValue), occupied.insert(cell).inserted
                else { throw SaveError.invalid("stack or special plant") }
            } else {
                guard !pool, case .zombie(let type) = piece.actor.species,
                      type.rawValue == 0 || (roof && [2,4,7].contains(type.rawValue)) else {
                    throw SaveError.invalid("special zombie")
                }
                occupied.insert(cell)
            }
        }
    }

    func movable(_ record: ObjectRecord, _ actor: ObjectRecord.Actor, _ f: [String: FieldValue]) -> Int32? {
        let r = actor.row
        guard (try? record.fields.unique(1)?.range.count) == 25 else { return nil }
        if record.kind == .plants {
            guard !hasZombies || roof, case .signed(let col) = f["mPlantCol"], (0..<9).contains(col),
                  f["mStartRow"] == .signed(r), f["mState"] == .signed(0),
                  f["mSquished"] == .flag(false), f["mIsAsleep"] == .flag(false),
                  f["mIsOnBoard"] == .flag(true), f["mOnBungeeState"] == .signed(0),
                  f["mImitaterType"] == .signed(-1), f["mPottedPlantIndex"] == .signed(-1),
                  f["mTargetZombieID"] == .unsigned(0), f["mParticleID"] == .unsigned(0),
                  f["mTargetX"] == .signed(-1), f["mTargetY"] == .signed(-1),
                  f["mShootingCounter"] == .signed(0) else { return nil }
            let x = 40 + 80 * col
            if roof {
                let cell = Int(r * 10 + col)
                guard col < 5, f["mSeedType"] == .signed(39), pots.contains(cell),
                      !protected.contains(cell) else { return nil }
            }
            guard f["mX"] == .signed(x), f["mY"] == .signed(plantY(col, r)),
                  f["mRenderOrder"] == .signed(302805 + 10000 * r - x) else { return nil }
            return col
        }
        guard !roof, !pool, !hasPlants, f["mZombiePhase"] == .signed(0), f["mZombieHeight"] == .signed(0),
              f["mHasHead"] == .flag(true), f["mIsEating"] == .flag(false),
              f["mBlowingAway"] == .flag(false), f["mMindControlled"] == .flag(false),
              f["mHasObject"] == .flag(false), f["mInPool"] == .flag(false),
              f["mOnHighGround"] == .flag(false), f["mAltitude"] == .float(0),
              f["mTargetPlantID"] == .unsigned(0), f["mRelatedZombieID"] == .unsigned(0),
              f["mFollowerZombieID"] == .ids([0,0,0,0]), f["mAttachmentID"] == .signed(0),
              f["mLastPortalX"] == .signed(-1), f["mTargetCol"] == .signed(-1),
              f["mHelmType"] == .signed(0), f["mShieldType"] == .signed(0),
              case .float(let x) = f["mPosX"], x >= 40, x < 800,
              f["mX"] == .signed(Int32(x)), f["mPosY"] == .float(Float(50 + 100 * r)),
              f["mY"] == .signed(50 + 100 * r), f["mRenderOrder"] == .signed(303004 + r * 10000)
        else { return nil }
        return Int32(x)
    }

    mutating func move(_ record: ObjectRecord, _ change: [LevelControl.Property: Int32],
                       into words: inout [Int: UInt32]) throws {
        let f = try record.attributes()
        guard let actor = record.actor(from: f), let old = movable(record, actor, f) else {
            throw SaveError.invalid("position")
        }
        let plant = record.kind == .plants
        let row = change[.lane].map { $0 - 1 } ?? actor.row
        let x = plant ? 40 + 80 * (change[.column].map { $0 - 1 } ?? old) : change[.pixelX] ?? old
        let y = plant ? plantY((x - 40) / 80, row) : 50 + 100 * row
        let cell = Int(row * 10 + min(8, (x - 40) / 80))
        if roof && (x >= 440 || !pots.contains(cell) || protected.contains(cell)) {
            throw SaveError.invalid("occupied")
        }
        let sameTile = !plant && row == actor.row && min(8, (old - 40) / 80) == min(8, (x - 40) / 80)
        guard sameTile || occupied.insert(cell).inserted else { throw SaveError.invalid("occupied") }
        func put(_ key: String, _ value: Int32) throws {
            words[try record.address(key)] = UInt32(bitPattern: value)
        }
        try put("mRow", row)
        try put("mX", x)
        try put("mY", y)
        if plant {
            try put("mPlantCol", (x - 40) / 80)
            try put("mStartRow", row)
            try put("mRenderOrder", 302805 + 10000 * row - x)
        } else {
            if change[.pixelX] != nil { words[try record.address("mPosX")] = Float(x).bitPattern }
            words[try record.address("mPosY")] = Float(y).bitPattern
            try put("mRenderOrder", 303004 + 10000 * row)
        }
    }
}
