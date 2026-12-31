import Foundation
import SaveCore
import SwiftUI
import UniformTypeIdentifiers

struct ExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.data, .json]
    let bytes: Data
    init(_ data: Data) { bytes = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

enum SaveOperations {
    static func prepare(source: SaveEntry, draft: SaveEntry, write: Bool) async throws -> Data {
        try await Task.detached(priority: .userInitiated) {
            let original = source.save.serialized()
            let updated = draft.save.serialized()
            let verified = try SaveFile(updated)
            guard source.url == draft.url, source.page == draft.page,
                  verified.serialized() == updated else { throw SaveError.invalid("verification") }
            try SaveName(source.url.lastPathComponent)?.check(verified)
            if !write {
                try Disk.backup(original, source: source.url)
                return updated
            }
            guard let folder = source.folder else { throw Disk.Failure.exportOnly }
            let access = folder.startAccessingSecurityScopedResource()
            defer { if access { folder.stopAccessingSecurityScopedResource() } }
            var coordinationError: NSError?
            var outcome: Result<Void, Error>?
            NSFileCoordinator().coordinate(writingItemAt: source.url, options: .forReplacing,
                                          error: &coordinationError) { local in
                outcome = Result {
                    guard local.standardizedFileURL == source.url.standardizedFileURL else {
                        throw Disk.Failure.exportOnly
                    }
                    guard try Disk.read(local) == original else { throw Disk.Failure.changed }
                    if case .player(let before) = source.save, case .player(let after) = draft.save,
                       let id = source.playerID, before.treeHeight != after.treeHeight || before.ownsTree != after.ownsTree {
                        let tree = local.deletingLastPathComponent().appendingPathComponent("game\(id)_50.v4")
                        if FileManager.default.fileExists(atPath: tree.path) { throw SaveError.invalid("tree board") }
                    }
                    // A saved Zen board can reference potted plants by array index.
                    if case .player(let before) = source.save, case .player(let after) = draft.save,
                       let id = source.playerID,
                       (before.purchases[20] != after.purchases[20] ||
                        before[.lastStinkyChocolateTime] != after[.lastStinkyChocolateTime] ||
                        before.plants.map(PotEdit.init) != after.plants.map(PotEdit.init) ||
                        [18, 19, 25].contains(where: { before.purchases[$0] != after.purchases[$0] })) {
                        let zen = local.deletingLastPathComponent().appendingPathComponent("game\(id)_43.v4")
                        if FileManager.default.fileExists(atPath: zen.path) { throw SaveError.invalid("zen board") }
                    }
                    try Disk.backup(original, source: source.url)
                    try Disk.replace(local, original: original, updated: updated)
                }
            }
            if let coordinationError { throw coordinationError }
            guard let outcome else { throw Disk.Failure.exportOnly }
            try outcome.get()
            return updated
        }.value
    }

    static func restore(_ backup: URL, for source: SaveEntry) async throws -> SaveEntry {
        try await Task.detached(priority: .userInitiated) {
            guard try Disk.backups(source.url).contains(backup) else { throw SaveError.invalid("backup") }
            let save = try SaveFile(Disk.read(backup))
            try SaveName(source.url.lastPathComponent)?.check(save)
            let draft = SaveEntry(url: source.url, folder: source.folder, save: save)
            guard source.page == draft.page else { throw SaveError.invalid("backup type") }
            return draft
        }.value
    }
}
