extension PlayerSave {
    // LawnApp::GetAwardSeedForLevel / HasSeedType, excluding runtime trial restrictions.
    public func unlocked(_ seed: Int) -> Bool? {
        guard (0...48).contains(seed) else { return nil }
        if seed >= 40 { return purchases[seed - 40] > 0 }
        if completedAdventures > 0 || level > 50 { return true }
        guard level > 0 else { return nil }
        return seed < Self.available(at: Int(level))
    }

    public static func firstLevel(for seed: Int) -> Int? {
        guard (0..<40).contains(seed) else { return nil }
        return (1...50).first { seed < available(at: $0) }
    }

    private static func available(at level: Int) -> Int {
        let previous = level - 1
        let stage = previous % 10 + 1
        let skipped = stage == 10 ? 2 : (stage >= 5 ? 1 : 0)
        return previous / 10 * 8 + stage - skipped
    }
}

public struct BoardPreview: Sendable {
    public struct Piece: Identifiable, Sendable {
        public let kind: ChunkKind
        public let actor: ObjectRecord.Actor
        public let column: Int?
        public let x, y: Float?
        public let state: Int32?
        public let editable: Bool
        public var id: String { "\(kind.rawValue)-\(actor.id)" }

        fileprivate init?(_ record: ObjectRecord, columns: Int) throws {
            guard let actor = try record.actor() else { return nil }
            self.actor = actor
            kind = record.kind
            let fields = try record.attributes()
            func number(_ key: String) -> Int32? {
                if case .signed(let n) = fields[key] { return n }
                return nil
            }
            func position(_ axis: String) -> Float? {
                if case .float(let n) = fields["mPos" + axis], n.isFinite { return n }
                return number("m" + axis).map { Float($0) }
            }
            x = position("X")
            y = position("Y")
            state = number(kind == .plants ? "mState" : "mZombiePhase")
            editable = actor.health > 0 && actor.maximum > 0 && fields["mDead"] == .flag(false)
            if kind == .plants {
                column = number("mPlantCol").map { Int($0) }
            } else if let x, x >= 40, columns > 0 {
                // Board::PixelToGridX uses LAWN_XMIN and 80 px tiles.
                column = Int(min((x - 40) / 80, Float(columns - 1)))
            } else {
                column = nil
            }
        }
    }

    public let pieces: [Piece]
    public let missing: Int
    public let rows, columns: Int
    public let background: Int32?
    private let tiles: [Int32]
    private let stride: Int

    public init(_ level: LevelSave) throws {
        if case .signed(let n) = try level.value(.background) { background = n }
        else { background = nil }
        var lanes = [Int32]()
        if case .integers(let values) = try level.value(.plantRow) { lanes = values }
        if case .integers(let values) = try level.value(.gridSquareType) { tiles = values }
        else { tiles = [] }
        stride = lanes.count
        let width = stride > 0 && tiles.count % stride == 0 ? tiles.count / stride : 0
        columns = width
        var items = [Piece]()
        var skipped = 0
        for kind in [ChunkKind.plants, .zombies] {
            for record in try level.body(kind)?.objects ?? [] where record.isActive {
                if let item = try Piece(record, columns: width) { items.append(item) }
                else { skipped += 1 }
            }
        }
        pieces = items
        missing = skipped
        // Standard lawns and roofs reserve a final inactive dirt lane.
        if let background, [0, 1, 4, 5].contains(background), lanes.last == 0,
           !items.contains(where: { Int($0.actor.row) == lanes.count - 1 }) {
            lanes.removeLast()
        }
        rows = lanes.count
    }

    public func terrain(row: Int, column: Int) -> Int32? {
        guard (0..<rows).contains(row), (0..<columns).contains(column) else { return nil }
        return tiles[column * stride + row]
    }
}
