import Foundation
import SaveCore

enum FileAccess {
    static func applyingJSON(_ url: URL, to draft: SaveEntry) async throws -> SaveEntry {
        try await read(url, scope: url) { local in
            let data = try Disk.read(local, limit: 96 * 1024 * 1024)
            let save = try draft.save.applyingJSON(data)
            return SaveEntry(url: draft.url, folder: draft.folder, save: save)
        }
    }

    static func load(_ url: URL, folder: URL?) async throws -> SaveFile {
        try await read(url, scope: folder ?? url) { try SaveFile(Disk.read($0)) }
    }

    static func bookmark(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    static func saves(in folder: URL) async throws -> [URL] {
        try await read(folder, scope: folder) { directory in
            let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
            let entries = try FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles
            )
            let saves = try entries.filter { entry in
                guard SaveName(entry.lastPathComponent) != nil else { return false }
                let values = try entry.resourceValues(forKeys: keys)
                return values.isRegularFile == true && values.isSymbolicLink == false
            }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            return saves.map { folder.appendingPathComponent($0.lastPathComponent) }
        }
    }

    private static func read<T: Sendable>(
        _ url: URL, scope: URL, operation: @escaping @Sendable (URL) throws -> T
    ) async throws -> T {
        try await Task.detached(priority: .userInitiated) {
            let scoped = scope.startAccessingSecurityScopedResource()
            defer {
                if scoped { scope.stopAccessingSecurityScopedResource() }
            }

            var failure: NSError?
            var result: Result<T, Error>?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &failure) { localURL in
                result = Result { try operation(localURL) }
            }
            if let failure { throw failure }
            guard let result else { throw CocoaError(.fileReadUnknown) }
            return try result.get()
        }.value
    }
}
