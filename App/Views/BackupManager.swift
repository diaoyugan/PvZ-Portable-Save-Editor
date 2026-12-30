import SwiftUI
import UniformTypeIdentifiers

struct BackupManager: View {
    let entries: [SaveEntry]
    @State private var files: [URL] = []
    @State private var names: [String: String] = [:]
    @State private var pending: URL?
    @State private var problem: String?
    @State private var document: ExportDocument?
    @State private var filename = ""
    @State private var exporting = false
    @State private var busy = true

    var body: some View {
        List {
            Section {
                if !busy && files.isEmpty { Text("noBackups") }
                ForEach(files, id: \.self) { file in
                    let key = file.deletingLastPathComponent().lastPathComponent
                    let name = names[key] ?? String(key.prefix(12))
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: name)
                            if let part = file.lastPathComponent.split(separator: "-").first, let ms = Int64(part) {
                                Text(Date(timeIntervalSince1970: Double(ms) / 1000),
                                     format: .dateTime.year().month().day().hour().minute().second())
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                                Text(verbatim: ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Menu {
                            Button("export", systemImage: "square.and.arrow.up") {
                                export(file, name: names[key] ?? name + ".backup")
                            }
                            Button("deleteBackup", systemImage: "trash", role: .destructive) { pending = file }
                        } label: { Label("backupActions", systemImage: "ellipsis.circle").labelStyle(.iconOnly) }
                    }
                }
            } footer: { Text("manageHint") }
        }
        .navigationTitle("manageBackups")
        .disabled(busy)
        .overlay { if busy { ProgressView() } }
        .task {
            do {
                for entry in entries { names[Disk.backupKey(entry.url)] = entry.url.lastPathComponent }
                files = try await Task.detached { try Disk.allBackups() }.value
            } catch { problem = explanation(error) }
            busy = false
        }
        .confirmationDialog("deleteWarning", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        ), titleVisibility: .visible, presenting: pending) { file in
            Button("deleteBackup", role: .destructive) {
                guard files.contains(file) else { return }
                do {
                    try FileManager.default.removeItem(at: file)
                    files.removeAll { $0 == file }
                } catch { problem = explanation(error) }
            }
            Button("cancel", role: .cancel) {}
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .data,
                      defaultFilename: filename) { result in
            document = nil
            if case .failure(let error) = result { problem = explanation(error) }
        }
        .alert("attention", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) { Button("dismiss", role: .cancel) {} } message: { Text(verbatim: problem ?? "") }
    }

    private func export(_ url: URL, name: String) {
        busy = true
        Task {
            defer { busy = false }
            do {
                let bytes = try await Task.detached { try Disk.read(url) }.value
                document = ExportDocument(bytes)
                filename = String(localized: "copyName \(name)")
                exporting = true
            } catch { problem = explanation(error) }
        }
    }
}

struct LicenseView: View {
    var body: some View {
        ScrollView {
            if let url = Bundle.main.url(forResource: "LICENSE", withExtension: nil),
               let text = try? String(contentsOf: url, encoding: .utf8) {
                Text(verbatim: text).font(.footnote).textSelection(.enabled).padding()
            } else { Text("credits") }
        }.navigationTitle("license")
    }
}
