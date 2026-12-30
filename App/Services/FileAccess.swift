import Foundation
import SaveCore

enum FileAccess {
    static func inspect(_ url: URL, folder: URL? = nil) async throws -> FileProbe {
        try await read(url, scope: folder ?? url) { try FileProbe(url: $0) }
    }

    static func saves(in folder: URL) async throws -> [URL] {
        try await read(folder, scope: folder) { directory in
            let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
            let entries = try FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles
            )
            return try entries.filter { entry in
                guard ["dat", "v4"].contains(entry.pathExtension.lowercased()) else { return false }
                let values = try entry.resourceValues(forKeys: keys)
                return values.isRegularFile == true && values.isSymbolicLink == false
            }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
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
