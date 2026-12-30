import SwiftUI
import UniformTypeIdentifiers
import SaveCore

struct FileAccessView: View {
    @State private var choosing = false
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
            }
            .navigationTitle("title")
            .safeAreaInset(edge: .bottom) {
                Button {
                    choosing = true
                } label: {
                    Label("choose", systemImage: "folder")
                        .padding(.horizontal)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(checking)
                .padding()
            }
            .fileImporter(isPresented: $choosing, allowedContentTypes: [.data]) { selection in
                Task { @MainActor in
                    checking = true
                    probe = nil
                    defer { checking = false }
                    do {
                        probe = try await FileAccess.inspect(selection.get())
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
}
