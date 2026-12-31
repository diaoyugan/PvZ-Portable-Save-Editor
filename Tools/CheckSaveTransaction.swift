import Foundation

// Exercise the same atomic exchange implementation as the app, on disposable files.
@main
struct CheckSaveTransaction {
    static func main() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("fixture.dat")
        let original = Data([0, 1]), edited = Data([0, 2]), newer = Data([0, 3])
        try original.write(to: file)
        try Disk.backup(original, source: file)
        let copies = try Disk.backups(file)
        precondition(copies.count == 1)
        let backup = copies[0]
        defer { try? FileManager.default.removeItem(at: backup) }
        try expect(backup, original)
        try Disk.replace(file, original: original, updated: edited)
        try Disk.replace(file, original: edited, updated: Disk.read(backup))
        try expect(file, original)
        print("Backup, restore and read-back passed.")
        try Disk.replace(file, original: original, updated: edited)
        try expect(file, edited)
        do {
            try Disk.replace(file, original: original, updated: newer)
            fatalError("Accepted stale data")
        } catch Disk.Failure.changed {}
        try expect(file, edited)
        do {
            try Disk.replace(file, original: edited, updated: original) { _, _ in
                throw Disk.Failure.exportOnly
            }
            fatalError("Expected unsupported replacement")
        } catch Disk.Failure.exportOnly {}
        try expect(file, edited)
        var first = true
        do {
            try Disk.replace(file, original: edited, updated: original) { left, right in
                if first {
                    first = false
                    try newer.write(to: right)
                }
                try Disk.exchange(left, right)
            }
            fatalError("Missed concurrent write")
        } catch Disk.Failure.changed {}
        try expect(file, newer)
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        precondition(files == ["fixture.dat"])
        var swaps = 0
        do {
            try Disk.replace(file, original: newer, updated: edited) { left, right in
                swaps += 1
                try (swaps == 1 ? original : newer).write(to: right)
                try Disk.exchange(left, right)
            }
            fatalError("Discarded a concurrent write during rollback")
        } catch Disk.Failure.recoveryRequired {}
        try expect(file, original)
        let remaining = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "tmp" }
        precondition(remaining.count == 1)
        try expect(remaining[0], newer)
        print("Atomic exchange, stale input, unsupported swap, rollback and second concurrent write passed.")
    }

    static func expect(_ file: URL, _ data: Data) throws {
        let actual = try Disk.read(file)
        precondition(actual == data)
    }
}
