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
        print("Atomic exchange, stale input, unsupported swap and rollback passed.")
    }

    static func expect(_ file: URL, _ data: Data) throws {
        let actual = try Disk.read(file)
        precondition(actual == data)
    }
}
