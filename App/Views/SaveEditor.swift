import SwiftUI
import UniformTypeIdentifiers
import SaveCore

struct SaveEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var source: SaveEntry
    @State private var base: SaveEntry
    @State private var input: String
    @State private var busy = false
    @State private var confirmSave = false
    @State private var confirmDiscard = false
    @State private var showBackups = false
    @State private var profileHistory: [PlayerSave] = []
    @State private var confirmImport = false
    @State private var document: ExportDocument?
    @State private var exporting = false
    @State private var jsonExport = false
    @State private var importing = false
    @State private var message: String?
    @State private var success = false
    @FocusState private var typing: Bool
    let player: String
    let onSave: (SaveEntry) -> Void

    init(entry: SaveEntry, player: String, onSave: @escaping (SaveEntry) -> Void) {
        _source = State(initialValue: entry)
        _base = State(initialValue: entry)
        _input = State(initialValue: entry.amount.map(String.init) ?? "")
        self.player = player
        self.onSave = onSave
    }

    private var coins: Bool { base.page == .players }
    private var dirty: Bool {
        input != (base.amount.map(String.init) ?? "") || base.save.serialized() != source.save.serialized()
    }
    private var valid: Bool {
        if input == (base.amount.map(String.init) ?? "") { return true }
        guard let number = UInt64(input), String(number) == input else { return false }
        return coins ? number <= 999990 && number.isMultiple(of: 10) : number <= 9990
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("player") { Text(verbatim: player) }
                    LabeledContent("filename") { Text(verbatim: source.url.lastPathComponent) }
                }
                if base.amount != nil {
                    Section {
                        LabeledContent(coins ? "coins" : "sun") {
                            TextField("amount", text: $input)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                                .focused($typing)
                                .accessibilityLabel(Text(coins ? "coins" : "sun"))
                        }
                        if let amount = source.amount {
                            LabeledContent("original") { Text(amount, format: .number) }
                        }
                    } footer: {
                        Text(coins ? "coinsHint" : "sunHint")
                            .foregroundStyle(valid ? Color.secondary : Color.red)
                    }
                } else {
                    Text("unavailable")
                }
                information
                Section {
                    Button("jsonExport", systemImage: "square.and.arrow.up") { perform(write: false, json: true) }
                    Button("jsonImport", systemImage: "square.and.arrow.down") {
                        if coins { confirmImport = true } else { importing = true }
                    }
                } footer: { Text("jsonHint") }
                .disabled(!valid)
                Section {
                    if source.folder != nil {
                        Button("save", systemImage: "square.and.arrow.down") {
                            typing = false
                            confirmSave = true
                        }.disabled(!dirty || !valid)
                    }
                    Button("export", systemImage: "square.and.arrow.up") {
                        perform(write: false)
                    }.disabled(!valid)
                    Button("backups", systemImage: "clock.arrow.circlepath") { showBackups = true }
                        .disabled(dirty)
                } footer: {
                    Text(source.folder == nil ? "singleHint" : "saveHint")
                }
            }
            .navigationTitle(coins ? "profile" : "levelSave")
            .navigationBarTitleDisplayMode(.inline)
            .navigationSubtitle(dirty ? "unsaved" : "workingCopy")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close") {
                        if dirty { confirmDiscard = true } else { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if typing {
                        Button("done") { typing = false }
                    } else if dirty {
                        Button("reset") { confirmDiscard = true }
                    }
                }
            }
            .disabled(busy)
            .overlay { if busy { ProgressView("processing").padding().glassEffect() } }
            .confirmationDialog("discardTitle", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("discard", role: .destructive) { reset(to: source) }
                Button("discardClose", role: .destructive) { dismiss() }
                Button("cancel", role: .cancel) {}
            }
            .confirmationDialog("replaceTitle", isPresented: $confirmSave, titleVisibility: .visible) {
                Button("replace", role: .destructive) { perform(write: true) }
                Button("cancel", role: .cancel) {}
            } message: { Text("closeGame") }
            .confirmationDialog("profileJSONWarning", isPresented: $confirmImport, titleVisibility: .visible) {
                Button("jsonImport") { importing = true }
                Button("cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showBackups) {
                BackupList(source: source) { restored in
                    reset(to: restored)
                    showBackups = false
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item]) { result in
                importJSON(result)
            }
            .fileExporter(isPresented: $exporting, document: document, contentType: jsonExport ? .json : .data,
                          defaultFilename: jsonExport ? source.url.lastPathComponent + ".json" :
                            appText("copyName \(source.url.lastPathComponent)")) { result in
                document = nil
                switch result {
                case .success:
                    success = true
                    message = appText("exported")
                case .failure(let error):
                    success = false
                    message = explanation(error)
                }
            }
            .alert(success ? "completed" : "attention", isPresented: Binding(
                get: { message != nil }, set: { if !$0 { message = nil } }
            )) { Button("dismiss", role: .cancel) {} } message: { Text(verbatim: message ?? "") }
        }
        .interactiveDismissDisabled(dirty || busy)
    }

    @ViewBuilder private var information: some View {
        switch base.save {
        case .player(let player):
            Section("progress") {
                LabeledContent("adventure") { Text(player.level, format: .number) }
                LabeledContent("completions") { Text(player.completedAdventures, format: .number) }
                LabeledContent("garden") { Text(player.plants.count, format: .number) }
                LabeledContent("achievements") {
                    Text(verbatim: "\(player.achievements.filter { $0 != 0 }.count) / \(player.achievements.count)")
                }
            }
            ProfileLinks(player: Binding(get: {
                if case .player(let current) = base.save { return current }
                return player
            }, set: { updated in
                base = SaveEntry(url: base.url, folder: base.folder, save: .player(updated))
            }), history: $profileHistory)
        case .level(let level):
            LevelInfo(entry: base, level: level)
            Section {
                NavigationLink { BoardBrowser(entry: $base) } label: {
                    Label("objects", systemImage: "square.grid.3x3")
                }
            }
        case .index: EmptyView()
        }
    }

    private func reset(to entry: SaveEntry) {
        profileHistory.removeAll()
        base = entry
        input = entry.amount.map(String.init) ?? ""
    }

    private func workingCopy() throws -> SaveEntry {
        if let value = UInt64(input), value != base.amount { return try base.changing(value) }
        return base
    }

    private func importJSON(_ result: Result<URL, Error>) {
        guard valid, !busy else { return }
        busy = true
        typing = false
        Task {
            defer { busy = false }
            do {
                let draft = try workingCopy()
                let updated = try await FileAccess.applyingJSON(result.get(), to: draft)
                reset(to: updated)
                success = true
                message = updated.save.serialized() == draft.save.serialized()
                    ? appText("jsonSame") : appText("jsonApplied")
            } catch {
                success = false
                switch error {
                case SaveError.invalid("JSON source"): message = appText("jsonMismatch")
                case is SaveError, is DecodingError: message = appText("jsonInvalid")
                default: message = explanation(error)
                }
            }
        }
    }

    private func perform(write: Bool, json: Bool = false) {
        guard valid, !busy else { return }
        busy = true
        typing = false
        Task {
            defer { busy = false }
            do {
                let draft = try workingCopy()
                let bytes = try await SaveOperations.prepare(source: source, draft: draft, write: write)
                if write {
                    source = draft
                    reset(to: draft)
                    onSave(draft)
                    success = true
                    message = appText("saved")
                } else {
                    let output = json ? try await Task.detached { try draft.save.exportJSON() }.value : bytes
                    document = ExportDocument(output)
                    jsonExport = json
                    exporting = true
                }
            } catch {
                success = false
                message = explanation(error) + (write ? "\n" + appText("exportHint") : "")
            }
        }
    }
}

private struct LevelInfo: View {
    let entry: SaveEntry
    let level: LevelSave

    private func value(_ key: BoardKey) -> Int32? {
        if case .signed(let n) = try? level.value(key) { return n }
        return nil
    }

    var body: some View {
        Section("progress") {
            LabeledContent("mode") { Text(verbatim: entry.modeName) }
            if let number = value(.level) {
                LabeledContent("level") { Text(number, format: .number) }
            }
            if let background = value(.background) {
                LabeledContent("background") {
                    Text(verbatim: AppLanguage.current.bundle.localizedString(forKey: "background.\(background)",
                          value: String(background), table: nil))
                }
            }
            if let rows = try? level.visibleLanes(), !rows.isEmpty {
                let names = rows.map { row in
                    level.isRoof && row == 1 ? appText("roofTile") : gameName("row", row)
                }
                LabeledContent("terrain") {
                    if Set(names).count == 1, let first = names.first {
                        Text(verbatim: "\(first) × \(names.count)")
                    } else {
                        Text(verbatim: names.joined(separator: " · ")).multilineTextAlignment(.trailing)
                    }
                }
            }
            if let wave = value(.currentWave), let total = value(.numWaves) {
                LabeledContent("waves") { Text(verbatim: "\(wave) / \(total)") }
            }
            if let plants = try? level.body(.plants)?.pool?.activeCount {
                LabeledContent("plants") { Text(plants, format: .number) }
            }
            if let zombies = try? level.body(.zombies)?.pool?.activeCount {
                LabeledContent("zombies") { Text(zombies, format: .number) }
            }
        }
    }
}

private struct BackupList: View {
    @Environment(\.dismiss) private var dismiss
    let source: SaveEntry
    let restore: (SaveEntry) -> Void
    @State private var backups: [URL] = []
    @State private var failure: String?
    @State private var busy = false

    var body: some View {
        NavigationStack {
            List {
                if let failure { Text(verbatim: failure).foregroundStyle(.red) }
                Section {
                    if backups.isEmpty && failure == nil { Text("noBackups") }
                    ForEach(backups, id: \.self) { url in
                        if let part = url.lastPathComponent.split(separator: "-").first, let ms = Double(part) {
                            Button {
                                busy = true
                                Task {
                                    defer { busy = false }
                                    do { restore(try await SaveOperations.restore(url, for: source)) }
                                    catch { failure = explanation(error) }
                                }
                            } label: {
                                Text(Date(timeIntervalSince1970: ms / 1000),
                                     format: .dateTime.year().month().day().hour().minute().second())
                            }
                        }
                    }
                } footer: { Text("restoreHint") }
            }
            .navigationTitle("backups")
            .toolbar { Button("close") { dismiss() } }
            .disabled(busy)
            .task {
                let url = source.url
                do { backups = try await Task.detached { try Disk.backups(url) }.value }
                catch { failure = explanation(error) }
            }
        }
    }
}
