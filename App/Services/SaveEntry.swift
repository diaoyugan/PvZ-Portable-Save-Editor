import Foundation
import SaveCore

enum SaveName: Sendable {
    case index, player(UInt32), level(UInt32, Int32)

    init?(_ name: String) {
        let lower = name.lowercased()
        if lower == "users.dat" { self = .index }
        else if let match = lower.wholeMatch(of: /user([0-9]+)\.dat/), let id = UInt32(match.1) {
            self = .player(id)
        } else if let match = lower.wholeMatch(of: /game([0-9]+)_([0-9]+)\.v4/),
                  let id = UInt32(match.1), let mode = Int32(match.2) {
            self = .level(id, mode)
        } else { return nil }
    }

    func check(_ save: SaveFile) throws {
        switch (self, save) {
        case (.index, .index), (.player, .player), (.level, .level): return
        default: throw SaveError.invalid("name")
        }
    }
}

struct SaveEntry: Identifiable, Sendable {
    let url: URL
    let folder: URL?
    let save: SaveFile
    var id: URL { url }
    var page: Page { if case .level = save { .levels } else { .players } }
    var name: SaveName? { SaveName(url.lastPathComponent) }
    var playerID: UInt32? {
        switch name {
        case .player(let id), .level(let id, _): id
        default: nil
        }
    }

    var modeName: String {
        guard case .level(_, let mode) = name else { return url.lastPathComponent }
        let key = "mode.\(mode)"
        return AppLanguage.current.bundle.localizedString(forKey: key, value: appText("modeNumber \(mode)"), table: nil)
    }

    var amount: UInt64? {
        switch save {
        case .player(let player): return player.displayedCoins
        case .level(let level):
            guard let value = try? level.sun, value >= 0,
                  let board = try? level.body(.board),
                  board.board.first(where: { $0.id == BoardKey.sunMoney.rawValue })?.range.count == 4
            else { return nil }
            return UInt64(value)
        case .index: return nil
        }
    }

    func changing(_ value: UInt64) throws -> SaveEntry {
        let result: SaveFile
        switch save {
        case .player(var player):
            try player.setDisplayedCoins(value)
            result = .player(player)
        case .level(var level):
            guard let sun = Int32(exactly: value) else { throw SaveError.outOfRange("sun") }
            try level.setSun(sun)
            result = .level(level)
        case .index: throw SaveError.invalid("index")
        }
        return SaveEntry(url: url, folder: folder, save: result)
    }

    func subtitle(player: String) -> String {
        switch save {
        case .player(let p):
            return appText("wallet \(p.displayedCoins.formatted()) · \(p.level)")
        case .level:
            guard let amount else { return player }
            return appText("owner \(player) · \(amount.formatted())")
        case .index: return ""
        }
    }
}

func explanation(_ error: Error) -> String {
    switch error {
    case SaveError.checksum: return appText("badCRC")
    case SaveError.invalid("prerequisite"): return appText("baseRequired")
    case SaveError.invalid("wheelbarrow"): return appText("wheelRequired")
    case SaveError.invalid("occupied"): return appText("occupied")
    case SaveError.invalid("garden"): return appText("gardenRule")
    case SaveError.invalid("plant"): return appText("potRule")
    case SaveError.invalid("zen board"): return appText("savedGarden")
    case SaveError.invalid("tree board"): return appText("savedTree")
    case SaveError.outOfRange("timestamp"): return appText("timeRule")
    case SaveError.truncated: return appText("truncated")
    case SaveError.ambiguous: return appText("ambiguous")
    case SaveError.invalid("legacy level"): return appText("legacy")
    case SaveError.unsupportedVersion(let version): return appText("unsupported \(version)")
    case SaveError.limit: return appText("tooLarge")
    case is SaveError: return appText("invalid")
    case Disk.Failure.changed: return appText("conflict")
    case Disk.Failure.exportOnly: return appText("exportOnly")
    case Disk.Failure.recovered: return appText("recovered")
    case Disk.Failure.recoveryRequired: return appText("recoveryRequired")
    default: return error.localizedDescription
    }
}
