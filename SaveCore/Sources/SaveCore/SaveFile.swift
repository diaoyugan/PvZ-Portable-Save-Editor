import Foundation

public enum SaveFile: Sendable {
    case index(ProfileIndex)
    case player(PlayerSave)
    case level(LevelSave)

    public init(_ data: Data) throws {
        if data.starts(with: LevelSave.magic) {
            self = .level(try LevelSave(data))
            return
        }
        var input = try BinaryReader(data)
        switch try input.read(UInt32.self) {
        case 14: self = .index(try ProfileIndex(data))
        case 12: self = .player(try PlayerSave(data))
        case 0xFEEDDEAD: throw SaveError.invalid("legacy level")
        case let version: throw SaveError.unsupportedVersion(version)
        }
    }

    public func serialized() -> Data {
        switch self {
        case .index(let index): index.serialized()
        case .player(let player): player.serialized()
        case .level(let level): level.serialized()
        }
    }
}
