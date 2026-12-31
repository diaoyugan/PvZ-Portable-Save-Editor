extension PlayerSave {
    mutating func applyProfileChanges(_ changes: [String: String], commands: [[String: String]]) throws {
        func number(_ key: String) throws -> UInt32? {
            guard let text = changes[key] else { return nil }
            guard let value = UInt32(text), String(value) == text else { throw SaveError.invalidJSON }
            return value
        }
        guard commands.count <= 64 else { throw SaveError.limit("garden commands") }
        // Remove upgrades before reducing progress. Release gardens after moving their plants.
        for slot in 0...8 where try number("purchase.\(slot)") == 0 {
            try setPurchase(slot, value: 0)
        }
        if changes["level"] != nil || changes["completedAdventures"] != nil {
            try setProgress(level: number("level") ?? level,
                            completions: number("completedAdventures") ?? completedAdventures)
        }
        for flag in Self.unlockFlags {
            if let n = try number("access.\(flag)") {
                guard n <= 1 else { throw SaveError.invalidJSON }
                try setModeAccess(flag, enabled: n == 1)
            }
        }
        for mode in Self.challengeModes {
            if let n = try number("mode.\(mode)") { try setChallenge(mode, value: n) }
        }
        for slot in Self.editablePurchases where slot != 19 {
            if let n = try number("purchase.\(slot)"), n != 0 || (slot != 18 && slot != 25) {
                try setPurchase(slot, value: n)
            }
        }
        if try number("purchase.19") == 1 { try setPurchase(19, value: 1) }
        for command in commands { try applyGardenCommand(command) }
        for slot in [19, 18, 25] where try number("purchase.\(slot)") == 0 {
            try setPurchase(slot, value: 0)
        }
        if let n = try number("purchase.19"), n > 1 { throw SaveError.invalidJSON }
    }

    // Indices are zero based and refer to the result of the preceding command.
    private mutating func applyGardenCommand(_ command: [String: String]) throws {
        var fields = command
        let action = fields.removeValue(forKey: "action")
        var index: Int?
        if action == "update" || action == "remove" {
            guard let raw = fields.removeValue(forKey: "index"), let i = Int(raw),
                  plants.indices.contains(i), String(i) == raw else { throw SaveError.invalidJSON }
            if action == "remove" {
                guard fields.isEmpty else { throw SaveError.invalidJSON }
                return try removePlant(at: i)
            }
            index = i
        } else if action != "add" || fields["seed"] == nil || fields["x"] == nil || fields["y"] == nil {
            throw SaveError.invalidJSON
        }
        var edit = index.map { PotEdit(plants[$0]) } ?? PotEdit()
        if let age = fields.removeValue(forKey: "age") {
            guard let n = Int32(age) else { throw SaveError.invalidJSON }
            edit.grow(to: n)
        }
        for (key, raw) in fields {
            if let path = PotEdit.integers[key], let value = Int32(raw) { edit[keyPath: path] = value }
            else if let path = PotEdit.times[key], let value = Int64(raw) { edit[keyPath: path] = value }
            else { throw SaveError.invalidJSON }
        }
        try putPlant(edit, at: index)
    }
}

extension PotEdit {
    fileprivate static var integers: [String: WritableKeyPath<Self, Int32>] {
        ["seed": \.seed, "garden": \.garden, "x": \.x, "y": \.y, "facing": \.facing,
         "need": \.need, "fed": \.fed, "threshold": \.threshold]
    }
    fileprivate static var times: [String: WritableKeyPath<Self, Int64>] {
        ["lastWatered": \.watered, "lastNeedFulfilled": \.fulfilled,
         "lastFertilized": \.fertilized, "lastChocolate": \.chocolate]
    }
    var fields: [String: String] {
        var result = Self.integers.mapValues { String(self[keyPath: $0]) }
        result["age"] = String(age)
        return result
    }
}
