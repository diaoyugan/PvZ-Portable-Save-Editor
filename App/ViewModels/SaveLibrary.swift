import Foundation
import Observation
import SaveCore

@MainActor @Observable
final class SaveLibrary {
    var page = Page.players
    private(set) var busy = false
    private(set) var entries: [SaveEntry] = []
    private(set) var issues: [String] = []
    private var names: [UInt32: String] = [:]
    private var folder: URL?
    private var single: URL?
    private let bookmarkKey = "userdataBookmark"
    var message: String?
    var hasSource: Bool { folder != nil || single != nil }
    var location: String { (folder ?? single)?.lastPathComponent ?? String(localized: "none") }

    func playerName(_ entry: SaveEntry) -> String {
        guard let id = entry.playerID else { return entry.url.lastPathComponent }
        return names[id] ?? String(localized: "playerNumber \(id)")
    }

    func replace(_ entry: SaveEntry) {
        if let i = entries.firstIndex(where: { $0.id == entry.id }) { entries[i] = entry }
    }

    func forget() {
        UserDefaults.standard.removeObject(forKey: bookmarkKey)
        folder = nil
        single = nil
        entries = []
        names = [:]
        issues = []
    }

    func reopen() async {
        guard !hasSource, let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        do {
            var stale = false
            let url = try URL(resolvingBookmarkData: data, options: [.withoutUI],
                              relativeTo: nil, bookmarkDataIsStale: &stale)
            try await scan(url, directory: true, remember: stale)
        } catch {
            forget()
            message = String(localized: "reauthorize") + "\n" + explanation(error)
        }
    }

    func refresh() async {
        guard let source = folder ?? single, !busy else { return }
        do { try await scan(source, directory: folder != nil, remember: false) }
        catch { message = String(localized: "reauthorize") + "\n" + explanation(error) }
    }

    func open(_ result: Result<URL, Error>, directory: Bool) async {
        guard !busy else { return }
        do {
            try await scan(result.get(), directory: directory, remember: directory)
            if let first = entries.first, !entries.contains(where: { $0.page == page }) {
                page = first.page
            }
        } catch { message = explanation(error) }
    }

    private func scan(_ source: URL, directory: Bool, remember: Bool) async throws {
        busy = true
        defer { busy = false }
        let root = directory ? source : nil
        let urls = directory ? try await FileAccess.saves(in: source) : [source]
        var items: [SaveEntry] = []
        var players: [UInt32: String] = [:]
        var problems: [String] = []
        var remaining = 48 * 1024 * 1024
        for url in urls {
            if remaining <= 0 || items.count + problems.count >= 512 {
                problems.append(String(localized: "scanLimit"))
                break
            }
            do {
                let save = try await FileAccess.load(url, folder: root)
                try SaveName(url.lastPathComponent)?.check(save)
                remaining -= save.serialized().count
                if case .index(let index) = save {
                    for entry in index.entries {
                        if let name = entry.name, !name.isEmpty { players[entry.id] = name }
                    }
                    if !directory {
                        message = String(localized: "indexOnly \(index.entries.count)")
                        return
                    }
                } else {
                    items.append(SaveEntry(url: url, folder: root, save: save))
                }
            } catch {
                if !directory { throw error }
                problems.append(url.lastPathComponent + " — " + explanation(error))
            }
        }
        if remember {
            do { UserDefaults.standard.set(try FileAccess.bookmark(source), forKey: bookmarkKey) }
            catch {
                UserDefaults.standard.removeObject(forKey: bookmarkKey)
                message = String(localized: "temporary")
            }
        }
        if urls.isEmpty { message = String(localized: "empty") }
        folder = root
        single = directory ? nil : source
        entries = items
        names = players
        issues = problems
    }
}
