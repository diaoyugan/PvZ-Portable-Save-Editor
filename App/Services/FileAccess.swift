import Foundation
import SaveCore

enum FileAccess {
    static func inspect(_ url: URL) async throws -> FileProbe {
        try await Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }

            var failure: NSError?
            var result: Result<FileProbe, Error>?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &failure) { localURL in
                result = Result { try FileProbe(url: localURL) }
            }
            if let failure { throw failure }
            guard let result else { throw CocoaError(.fileReadUnknown) }
            return try result.get()
        }.value
    }
}
