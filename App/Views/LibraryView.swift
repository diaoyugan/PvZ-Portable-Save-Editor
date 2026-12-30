import SwiftUI
import UniformTypeIdentifiers

enum Page: Hashable {
    case players, levels, settings
}

struct LibraryView: View {
    @AppStorage(AppLanguage.key) private var language = AppLanguage.system
    @State private var library = SaveLibrary()
    @State private var picker = false
    @State private var directory = true
    @State private var selection: SaveEntry?

    var body: some View {
        @Bindable var model = library
        TabView(selection: $model.page) {
            Tab("players", systemImage: "person.crop.circle", value: Page.players) {
                browser(.players)
            }
            Tab("levels", systemImage: "square.grid.3x3", value: Page.levels) {
                browser(.levels)
            }
            Tab("settings", systemImage: "gearshape", value: Page.settings) {
                NavigationStack { settings }
            }
        }
        .disabled(library.busy)
        .overlay {
            if library.busy { ProgressView("reading").padding().glassEffect() }
        }
        .fileImporter(isPresented: $picker, allowedContentTypes: directory ? [.folder] : [.item]) { result in
            let folder = directory
            Task { await library.open(result, directory: folder) }
        }
        .sheet(item: $selection) { item in
            SaveEditor(entry: item, player: library.playerName(item)) { updated in
                library.replace(updated)
            }
        }
        .alert("attention", isPresented: Binding(
            get: { library.message != nil }, set: { if !$0 { library.message = nil } }
        )) {
            Button("dismiss", role: .cancel) {}
        } message: {
            Text(verbatim: library.message ?? "")
        }
        .id(language.rawValue)
        .environment(\.locale, language.locale)
        .task { await library.reopen() }
    }

    private func choose(_ folder: Bool) {
        directory = folder
        picker = true
    }

    private func browser(_ page: Page) -> some View {
        let entries = library.entries.filter { $0.page == page }
        let title: LocalizedStringKey = page == .players ? "players" : "levels"
        return NavigationStack {
            List {
                if entries.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label(page == .players ? "noPlayers" : "noLevels", systemImage: "folder")
                        } description: {
                            Text("instructions")
                        } actions: {
                            Button("chooseFolder") { choose(true) }.buttonStyle(.glassProminent)
                            Button("choose") { choose(false) }.buttonStyle(.glass)
                        }
                        .listRowBackground(Color.clear)
                    }
                } else {
                    Section {
                        ForEach(entries) { entry in
                            Button { selection = entry } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(verbatim: page == .players ? library.playerName(entry) : entry.modeName)
                                        .font(.headline).foregroundStyle(.primary)
                                    Text(verbatim: entry.subtitle(player: library.playerName(entry)))
                                        .font(.subheadline).foregroundStyle(.secondary)
                                    Text(verbatim: entry.url.lastPathComponent)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text(verbatim: library.location)
                    }
                }
                if !library.issues.isEmpty {
                    Section("skipped") {
                        ForEach(library.issues.indices, id: \.self) { i in
                            Text(verbatim: library.issues[i]())
                        }
                    }
                }
            }
            .navigationTitle(title)
            .refreshable { await library.refresh() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("refresh", systemImage: "arrow.clockwise") {
                        Task { await library.refresh() }
                    }.disabled(!library.hasSource)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("chooseFolder", systemImage: "folder") { choose(true) }
                        Button("choose", systemImage: "doc") { choose(false) }
                    } label: { Label("open", systemImage: "folder.badge.plus") }
                }
            }
        }
    }

    private var settings: some View {
        Form {
            Section {
                Picker("language", selection: $language) {
                    Text("automatic").tag(AppLanguage.system)
                    Text("english").tag(AppLanguage.english)
                    Text("chinese").tag(AppLanguage.chinese)
                }
            } footer: { Text("languageHint") }
            Section {
                LabeledContent("source") { Text(verbatim: library.location) }
                Button("chooseFolder", systemImage: "folder") { choose(true) }
                Button("choose", systemImage: "doc") { choose(false) }
                if library.hasSource {
                    Button("forget", role: .destructive) { library.forget() }
                }
            } footer: { Text("permissionHint") }
            Section("safety") {
                NavigationLink("manageBackups") { BackupManager(entries: library.entries) }
                Text("backupHint")
                Text("closeGame")
            }
            Section("about") {
                LabeledContent("version") {
                    Text(verbatim: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                }
                LabeledContent("supported") { Text(verbatim: "0.3.2 · 0.3.3") }
                Text("compatibility").font(.footnote).foregroundStyle(.secondary)
                Text("credits").font(.footnote)
                NavigationLink("license") { LicenseView() }
                Link("upstream", destination: URL(string: "https://github.com/wszqkzqk/PvZ-Portable")!)
            }
        }
        .navigationTitle("settings")
    }
}
