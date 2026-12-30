import SwiftUI
import SaveCore

private typealias Piece = BoardPreview.Piece

private extension BoardPreview.Piece {
    var name: String {
        switch actor.species {
        case .plant(let seed): gameName("seed", seed.rawValue)
        case .zombie(let type): gameName("zombie", type.rawValue)
        }
    }

    var position: String {
        "\(Int(actor.row) + 1), " + (column.map { String($0 + 1) } ?? "—")
    }
}

struct BoardBrowser: View {
    @Binding var entry: SaveEntry
    @State private var preview: BoardPreview?
    @State private var selection: Piece?
    @State private var tab = 0
    @State private var cell: Int?
    @State private var errorMessage: String?
    @ScaledMetric private var size = 52.0

    private var garden: Bool {
        if case .level(_, 43) = entry.name { return true }
        return false
    }

    var body: some View {
        List {
            Picker("objects", selection: $tab) {
                Text("board").tag(0)
                Text("plants").tag(1)
                Text("zombies").tag(2)
            }.pickerStyle(.segmented)
            if let preview {
                if preview.missing > 0 { Text("missingPieces").foregroundStyle(.secondary) }
                if tab == 0 {
                    if !garden, preview.rows > 0, preview.columns > 0,
                       let background = preview.background, (0...5).contains(background) || background == 8 {
                        board(preview, roof: background == 4 || background == 5)
                    } else { Text("noGrid") }
                } else {
                    rows(preview.pieces.filter { $0.kind == (tab == 1 ? .plants : .zombies) })
                }
            } else if let errorMessage {
                Text(verbatim: errorMessage)
            } else { ProgressView("reading") }
        }
        .navigationTitle("objects")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard case .level(let level) = entry.save else { return }
            do {
                preview = try await Task.detached { try BoardPreview(level) }.value
            } catch { errorMessage = explanation(error) }
        }
        .sheet(item: $selection) { piece in
            PieceDetail(piece: piece) { value in
                guard case .level(var level) = entry.save else { throw SaveError.invalid("level") }
                try level.setHealth(value, kind: piece.kind, id: piece.actor.id)
                preview = try BoardPreview(level)
                entry = SaveEntry(url: entry.url, folder: entry.folder, save: .level(level))
            }
        }
    }

    @ViewBuilder private func board(_ model: BoardPreview, roof: Bool) -> some View {
        let groups = Dictionary(grouping: model.pieces) { item -> Int in
            guard let c = item.column, (0..<model.columns).contains(c),
                  (0..<model.rows).contains(Int(item.actor.row)) else { return -1 }
            return Int(item.actor.row) * model.columns + c
        }
        Section {
            ScrollView(.horizontal) {
                Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                    ForEach(0..<model.rows, id: \.self) { r in
                        GridRow {
                            ForEach(0..<model.columns, id: \.self) { c in
                                let key = r * model.columns + c
                                tile(key, items: groups[key] ?? [], terrain: model.terrain(row: r, column: c) ?? -1,
                                     roof: roof, position: "\(r + 1), \(c + 1)")
                            }
                        }
                    }
                }.padding(3)
            }
            Label("plants", systemImage: "leaf.fill")
            Label("zombies", systemImage: "figure.walk")
        } footer: { Text("boardHint") }
        if let cell {
            Section {
                rows(groups[cell] ?? [])
            } header: {
                let r = cell / model.columns, c = cell % model.columns
                Text(verbatim: "\(r + 1), \(c + 1) · " + gameName("tile", model.terrain(row: r, column: c) ?? -1))
            }
        }
        if let other = groups[-1] {
            Section("outside") { rows(other) }
        }
    }

    private func tile(_ key: Int, items: [Piece], terrain: Int32, roof: Bool, position: String) -> some View {
        let color: Color = switch terrain {
        case 3: .blue
        case 2: .brown
        case 4: .orange
        case 1: roof ? .red : .green
        default: .gray
        }
        let plants = items.filter { $0.kind == .plants }.count
        let zombies = items.count - plants
        return Button {
            cell = key
        } label: {
            VStack(spacing: 0) {
                if plants > 0 { Label(String(plants), systemImage: "leaf.fill") }
                if zombies > 0 { Label(String(zombies), systemImage: "figure.walk") }
                if items.isEmpty {
                    Image(systemName: terrain == 3 ? "water.waves" : (roof ? "house" : "circle.small.fill"))
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption).labelStyle(.titleAndIcon)
            .frame(minWidth: max(44, size), minHeight: max(44, size))
            .background(color.opacity(0.24))
            .border(Color.accentColor, width: key == cell ? 3 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: position + " · " + gameName("tile", terrain) + " · " +
            items.map(\.name).joined(separator: ", ")))
        .accessibilityAddTraits(key == cell ? .isSelected : [])
    }

    @ViewBuilder private func rows(_ items: [Piece]) -> some View {
        if items.isEmpty { Text("noObjects").foregroundStyle(.secondary) }
        ForEach(items) { item in
            Button { selection = item } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Label(item.name, systemImage: item.kind == .plants ? "leaf.fill" : "figure.walk")
                    Text(verbatim: String(localized: "rowColumn") + " " + item.position +
                         "   ♥ \(item.actor.health) / \(item.actor.maximum)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct PieceDetail: View {
    @Environment(\.dismiss) private var dismiss
    let piece: Piece
    let apply: (Int32) throws -> Void
    @State private var input = ""
    @State private var problem: String?

    private var valid: Bool {
        guard let n = Int32(input) else { return false }
        return n > 0 && n <= piece.actor.maximum && n != piece.actor.health
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("rowColumn", value: piece.position)
                    if let x = piece.x, let y = piece.y {
                        LabeledContent("pixels", value: "\(x), \(y)")
                    }
                    if let state = piece.state { LabeledContent("actorState", value: String(state)) }
                    LabeledContent("actorID", value: String(piece.actor.id))
                    LabeledContent("health", value: "\(piece.actor.health) / \(piece.actor.maximum)")
                }
                if piece.editable {
                    Section {
                        TextField("newHealth", text: $input).keyboardType(.numberPad)
                    } footer: { Text("healthHint") }
                } else { Text("readOnlyHealth") }
                if let problem { Text(verbatim: problem).foregroundStyle(.red) }
            }
            .navigationTitle(Text(verbatim: piece.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("close") { dismiss() } }
                if piece.editable {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("apply") {
                            guard valid, let value = Int32(input) else { return }
                            do { try apply(value); dismiss() }
                            catch { problem = explanation(error) }
                        }.disabled(!valid)
                    }
                }
            }
        }
    }
}
