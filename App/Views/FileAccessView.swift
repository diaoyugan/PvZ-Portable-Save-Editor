import SwiftUI
import UniformTypeIdentifiers
import SaveCore

struct FileAccessView: View {
    @State private var choosing = false
    @State private var choosingFolder = false
    @State private var folder: URL?
    @State private var files: [URL] = []
    @State private var checking = false
    @State private var probe: FileProbe?
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("readOnly", systemImage: "lock.shield")
                    Text("instructions").foregroundStyle(.secondary)
                } footer: {
                    Text("fallback")
                }
                if checking {
                    ProgressView("reading")
                } else if let probe {
                    Section {
                        LabeledContent("filename") { Text(verbatim: probe.name) }
                        LabeledContent("bytes") { Text(probe.byteCount, format: .number) }
                    } header: {
                        Label("success", systemImage: "checkmark.circle")
                    } footer: {
                        Text("scope")
                    }
                }
                if let folder {
                    Section {
                        if files.isEmpty {
                            Text("empty").foregroundStyle(.secondary)
                        }
                        ForEach(files, id: \.self) { file in
                            Button {
                                inspect(.success(file), in: folder)
                            } label: {
                                Label {
                                    Text(verbatim: file.lastPathComponent)
                                } icon: {
                                    Image(systemName: "doc")
                                }
                            }
                            .disabled(checking)
                        }
                    } header: {
                        Text(verbatim: folder.lastPathComponent)
                    }
                }
            }
            .navigationTitle("title")
            .safeAreaInset(edge: .bottom) {
                GlassEffectContainer {
                    ViewThatFits(in: .horizontal) {
                        HStack { actions }
                        VStack { actions }
                    }
                }
                .controlSize(.large)
                .disabled(checking)
                .padding()
            }
            .fileImporter(isPresented: $choosing, allowedContentTypes: [.item]) { selection in
                inspect(selection)
            }
            .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { selection in
                Task { @MainActor in
                    checking = true
                    probe = nil
                    defer { checking = false }
                    do {
                        let directory = try selection.get()
                        files = try await FileAccess.saves(in: directory)
                        folder = directory
                    } catch {
                        failure = error.localizedDescription
                    }
                }
            }
            .alert("error", isPresented: Binding(
                get: { failure != nil },
                set: { if !$0 { failure = nil } }
            )) {
                Button("dismiss", role: .cancel) {}
            } message: {
                Text(verbatim: failure ?? "")
            }
        }
    }

    @ViewBuilder private var actions: some View {
        Button { choosingFolder = true } label: {
            Label("chooseFolder", systemImage: "folder")
        }
        .buttonStyle(.glassProminent)
        Button { choosing = true } label: {
            Label("choose", systemImage: "doc")
        }
        .buttonStyle(.glass)
    }

    private func inspect(_ selection: Result<URL, Error>, in directory: URL? = nil) {
        Task { @MainActor in
            checking = true
            probe = nil
            defer { checking = false }
            do {
                probe = try await FileAccess.inspect(selection.get(), folder: directory)
            } catch {
                failure = error.localizedDescription
            }
        }
    }
}
