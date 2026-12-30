import Foundation
import Darwin
import CryptoKit

enum Disk {
    enum Failure: Error { case changed, exportOnly, recovered, recoveryRequired }

    static func read(_ url: URL, limit: Int = 32 * 1024 * 1024) throws -> Data {
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard info.isRegularFile == true, info.isSymbolicLink == false else { throw Failure.exportOnly }
        guard let size = info.fileSize, size <= limit else { throw CocoaError(.fileReadTooLarge) }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var bytes = Data()
        while let part = try file.read(upToCount: 65536), !part.isEmpty {
            guard part.count <= limit - bytes.count else { throw CocoaError(.fileReadTooLarge) }
            bytes.append(part)
        }
        return bytes
    }

    static func backupKey(_ source: URL) -> String {
        SHA256.hash(data: Data(source.standardizedFileURL.path.utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    private static func backupRoot() throws -> URL {
        let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        let directory = root.appendingPathComponent("SaveBackups")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func allBackups() throws -> [URL] {
        let fm = FileManager.default
        let folders = try fm.contentsOfDirectory(at: backupRoot(), includingPropertiesForKeys: nil)
        var files = [URL]()
        for folder in folders where folder.lastPathComponent.count == 64 {
            let info = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard info.isDirectory == true, info.isSymbolicLink == false else { continue }
            for file in try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])
                where file.pathExtension == "backup" {
                let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                if values.isRegularFile == true && values.isSymbolicLink == false { files.append(file) }
            }
        }
        return files.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private static func backupDirectory(_ source: URL) throws -> URL {
        let directory = try backupRoot().appendingPathComponent(backupKey(source))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func backups(_ source: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: backupDirectory(source),
            includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            .filter { $0.pathExtension == "backup" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    static func backup(_ data: Data, source: URL) throws {
        let name = "\(Int64(Date().timeIntervalSince1970 * 1000))-\(UUID()).backup"
        let file = try backupDirectory(source).appendingPathComponent(name)
        try data.write(to: file, options: .atomic)
        guard try read(file) == data else { throw CocoaError(.fileWriteUnknown) }
    }

    // RENAME_SWAP exchanges both names in a single filesystem operation.
    // Never fall back to deleting the destination or opening it for truncation.
    static func exchange(_ a: URL, _ b: URL) throws {
        let status = a.withUnsafeFileSystemRepresentation { left in
            b.withUnsafeFileSystemRepresentation { right -> Int32 in
                guard let left, let right else { return -1 }
                return renamex_np(left, right, UInt32(RENAME_SWAP))
            }
        }
        guard status == 0 else { throw Failure.exportOnly }
    }

    static func replace(_ url: URL, original: Data, updated: Data,
                        swap: (URL, URL) throws -> Void = exchange) throws {
        let attributes = try url.resourceValues(forKeys: [.volumeIsLocalKey, .isUbiquitousItemKey])
        guard attributes.volumeIsLocal == true, attributes.isUbiquitousItem != true else {
            throw Failure.exportOnly
        }
        guard try read(url) == original else { throw Failure.changed }
        let temp = url.deletingLastPathComponent().appendingPathComponent(".pvz-\(UUID()).tmp")
        try updated.write(to: temp, options: .withoutOverwriting)
        var removeTemp = true
        defer { if removeTemp { try? FileManager.default.removeItem(at: temp) } }
        guard try read(temp) == updated else { throw CocoaError(.fileWriteUnknown) }
        guard try read(url) == original else { throw Failure.changed }
        try swap(temp, url)
        removeTemp = false

        // A game that does not coordinate its writes may race the last read.
        // Check the displaced inode too and put it back if it was newer.
        let displaced = try? read(temp)
        let current = try? read(url)
        if displaced == original && current == updated {
            removeTemp = true
            return
        }
        guard current == updated else {
            // Do not clobber a newer external write during recovery.
            if displaced == original { removeTemp = true }
            throw Failure.recoveryRequired
        }
        do {
            guard try read(url) == updated else { throw Failure.recoveryRequired }
            try swap(temp, url)
            // Never unlink an external write that raced the rollback itself.
            guard let displaced, try read(url) == displaced, try read(temp) == updated else {
                throw Failure.recoveryRequired
            }
            removeTemp = true
        } catch { throw Failure.recoveryRequired }
        if displaced != original { throw Failure.changed }
        throw Failure.recovered
    }
}
