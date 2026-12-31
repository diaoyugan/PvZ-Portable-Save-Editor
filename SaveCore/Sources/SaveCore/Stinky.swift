import Foundation

// StoreScreen.cpp 988–992 and ZenGarden.cpp 1280–1327, 1520–1524,
// 2327–2363 (PvZ-Portable 0.3.2). Slot 20 doubles as a wake timestamp.
public enum SnailAction: String, Sendable {
    case purchase, remove, wake, sleep, chocolate, clearChocolate
}

extension PlayerSave {
    public var ownsSnail: Bool { purchases[20] != 0 }

    public func snailTimers(at now: UInt32) -> (awake: UInt32, chocolate: UInt32) {
        guard ownsSnail else { return (0, 0) }
        func remaining(_ start: UInt32, _ duration: UInt32) -> UInt32 {
            let elapsed = now &- start
            return start != 0 && elapsed < duration ? duration - elapsed : 0
        }
        let boost = remaining(self[.lastStinkyChocolateTime], 3600)
        return (max(boost, remaining(purchases[20], 180)), boost)
    }

    public mutating func editSnail(_ action: SnailAction) throws {
        try editSnail(action, now: UInt32(truncatingIfNeeded: Int64(Date().timeIntervalSince1970)))
    }

    mutating func editSnail(_ action: SnailAction, now: UInt32) throws {
        guard action == .purchase || ownsSnail else { throw SaveError.invalid("snail") }
        let time = max(1, now)
        if action == .purchase && ownsSnail { return }
        try editBytes { data in
            switch action {
            case .purchase:
                try data.writeLE(time, at: 496)
            case .remove:
                // No in-game sale. Reset only Stinky's own fields to PlayerInfo defaults.
                for offset in [496, 748, 756, 760, 764, 804] { try data.writeLE(UInt32(0), at: offset) }
            case .sleep:
                try data.writeLE(UInt32(2), at: 496)
                try data.writeLE(UInt32(0), at: 756)
                // Otherwise AddStinky would immediately overwrite 2 on first entry.
                try data.writeLE(UInt32(1), at: 804)
            case .wake, .chocolate:
                try data.writeLE(time, at: 496)
                try data.writeLE(UInt32(1), at: 748)
                try data.writeLE(UInt32(1), at: 804)
                if action == .chocolate { try data.writeLE(time, at: 756) }
            case .clearChocolate:
                try data.writeLE(UInt32(0), at: 756)
            }
        }
    }
}
