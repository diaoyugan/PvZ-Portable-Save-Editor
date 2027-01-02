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

private struct BatchEdit: Identifiable {
    let id: String
    let changes: [String: Int32]
}

struct BoardBrowser: View {
    @Binding var entry: SaveEntry
    @State private var preview: BoardPreview?
    @State private var selection: LevelSelection?
    @State private var controls = [LevelControl]()
    @State private var confirmHeal = false
    @State private var batch: BatchEdit?
    @State private var undo: LevelSave?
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
                Text("fixtures").tag(3)
            }.pickerStyle(.segmented)
            if let errorMessage { Text(verbatim: errorMessage).foregroundStyle(.red) }
            if let preview {
                if preview.missing > 0 { Text("missingPieces").foregroundStyle(.secondary) }
                if tab == 0 {
                    let stats = controls.filter { $0.kind == .board }
                    let packets = controls.filter { $0.kind == .seedPackets }
                    if !packets.isEmpty {
                        Button("packetTicks", systemImage: "hourglass") {
                            selection = LevelSelection(title: appText("packetTicks"), fields: packets)
                        }
                    }
                    if !stats.isEmpty {
                        Button("levelStats", systemImage: "timer") {
                            selection = LevelSelection(title: appText("levelStats"), fields: stats)
                        }
                    }
                    if !garden, preview.rows > 0, preview.columns > 0,
                       let background = preview.background, (0...5).contains(background) || background == 8 {
                        board(preview, roof: preview.isRoof)
                    } else { Text("noGrid") }
                } else if tab == 3 {
                    if case .level(let level) = entry.save {
                        let drops = controls.filter { $0.property == .pickupTime && $0.value < $0.bounds.upperBound }
                        if !drops.isEmpty {
                            Button("refreshDrops", systemImage: "timer") {
                                batch = BatchEdit(id: "refreshDrops", changes: Dictionary(
                                    uniqueKeysWithValues: drops.map { ($0.id, $0.bounds.upperBound) }))
                            }
                        }
                        Fixtures(level: level, controls: controls, selection: $selection)
                    }
                } else {
                    if !heal.isEmpty {
                        Button("healAll", systemImage: "heart") { confirmHeal = true }
                    }
                    let actions = batches
                    if !actions.isEmpty {
                        Menu {
                            ForEach(actions) { action in
                                Button(LocalizedStringKey(action.id)) { batch = action }
                            }
                        } label: { Label("batchActors", systemImage: "checklist") }
                    }
                    rows(preview.pieces.filter { $0.kind == selectedKind })
                }
            } else if errorMessage == nil { ProgressView("reading") }
        }
        .toolbar {
            if let undo {
                Button("undoBoard", systemImage: "arrow.uturn.backward") {
                    do { try show(undo); self.undo = nil }
                    catch { errorMessage = explanation(error) }
                }
            }
        }
        .alert("applyBatch", isPresented: Binding(get: { batch != nil },
            set: { if !$0 { batch = nil } }), presenting: batch) { action in
            Button("apply") {
                do { try apply(action.changes) } catch { errorMessage = explanation(error) }
            }
            Button("cancel", role: .cancel) {}
        } message: { action in
            let title = AppLanguage.current.bundle.localizedString(forKey: action.id, value: nil, table: nil)
            Text(verbatim: "\(title) × \(action.changes.count)")
        }
        .confirmationDialog("healConfirm", isPresented: $confirmHeal, titleVisibility: .visible) {
            Button("healAll") {
                do { try apply(heal) } catch { errorMessage = explanation(error) }
            }
            Button("cancel", role: .cancel) {}
        }
        .navigationTitle("objects")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard case .level(let level) = entry.save else { return }
            do {
                let result = try await Task.detached { (try BoardPreview(level), try level.controls()) }.value
                (preview, controls) = result
            } catch { errorMessage = explanation(error) }
        }
        .sheet(item: $selection) { selected in
            LevelDetail(item: selected, apply: apply)
        }
    }

    private var selectedKind: ChunkKind { tab == 1 ? .plants : .zombies }

    private var batches: [BatchEdit] {
        let plans: [(String, LevelControl.Property, Int32)] = tab == 1 ? [
            ("fastAttack", .attackTimer, 1), ("fastProduce", .produceTimer, 1),
            ("fastMagnet", .magnetTimer, 1)
        ] : [
            ("stripHelmets", .helmetEquipped, 0), ("restoreHelmets", .helmetEquipped, 1),
            ("fastBungee", .bungeeWait, 1), ("slowBungee", .bungeeWait, 300),
            ("chillAll", .chillTicks, 1000), ("freezeAll", .iceTicks, 300),
            ("butterAll", .butterTicks, 400), ("charmAll", .hypnotized, 1),
            ("uncharmAll", .hypnotized, 0), ("clearChill", .chillTicks, 0),
            ("clearFreeze", .iceTicks, 1), ("clearButter", .butterTicks, 1)
        ]
        var result = plans.compactMap { (name, key, value) -> BatchEdit? in
            var changes = [String: Int32]()
            for field in controls where field.kind == selectedKind && field.property == key &&
                field.value != value && field.bounds.contains(value) {
                if value == 1 && (key == .iceTicks || key == .butterTicks) && field.value == 0 { continue }
                changes[field.id] = value
            }
            return changes.isEmpty ? nil : BatchEdit(id: name, changes: changes)
        }
        if selectedKind == .zombies {
            let limits: [(String, [LevelControl.Property], Bool)] = [
                ("fastHead", [.headAttack], false), ("slowHead", [.headAttack], true),
                ("repairGear", [.helmetHP, .shieldHP, .flightHP], true),
                ("weakenGear", [.helmetHP, .shieldHP, .flightHP], false)
            ]
            for (name, properties, maximum) in limits {
                var changes = [String: Int32]()
                for field in controls where properties.contains(field.property) {
                    let value = maximum ? field.bounds.upperBound : field.bounds.lowerBound
                    if value != field.value { changes[field.id] = value }
                }
                if !changes.isEmpty {
                    result.append(BatchEdit(id: name, changes: changes))
                }
            }
        }
        return result
    }

    private var heal: [String: Int32] {
        var changes = [String: Int32]()
        for field in controls where field.kind == selectedKind && field.property == .health &&
            field.value < field.bounds.upperBound {
            changes[field.id] = field.bounds.upperBound
        }
        return changes
    }

    private func show(_ level: LevelSave) throws {
        let model = try BoardPreview(level)
        controls = try level.controls()
        preview = model
        errorMessage = nil
        entry = SaveEntry(url: entry.url, folder: entry.folder, save: .level(level))
    }

    private func apply(_ changes: [String: Int32]) throws {
        guard case .level(let original) = entry.save else { throw SaveError.invalid("level") }
        var draft = original
        try draft.applyLevelEdits(changes)
        try show(draft)
        undo = original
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
                Text(verbatim: "\(r + 1), \(c + 1) · " + terrainName(model.terrain(row: r, column: c) ?? -1, roof))
            }
        }
        if let other = groups[-1] {
            Section("outside") { rows(other) }
        }
    }

    private func terrainName(_ tile: Int32, _ roof: Bool) -> String {
        roof && tile == 1 ? appText("roofTile") : gameName("tile", tile)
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
        .accessibilityLabel(Text(verbatim: position + " · " + terrainName(terrain, roof) + " · " +
            items.map(\.name).joined(separator: ", ")))
        .accessibilityAddTraits(key == cell ? .isSelected : [])
    }

    @ViewBuilder private func rows(_ items: [Piece]) -> some View {
        if items.isEmpty { Text("noObjects").foregroundStyle(.secondary) }
        ForEach(items) { item in
            Button {
                guard case .level(let level) = entry.save else { return }
                do {
                    let record = try level.body(item.kind)?.objects.first { $0.id == item.actor.id }
                    let fields = controls.filter { $0.kind == item.kind && $0.objectID == item.actor.id }
                    selection = LevelSelection(title: item.name, fields: fields, piece: item,
                                               attributes: try record?.attributes() ?? [:])
                } catch { errorMessage = explanation(error) }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Label(item.name, systemImage: item.kind == .plants ? "leaf.fill" : "figure.walk")
                    Text(verbatim: appText("rowColumn") + " " + item.position +
                         "   ♥ \(item.actor.health) / \(item.actor.maximum)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct LevelSelection: Identifiable {
    let id = UUID()
    let title: String
    let fields: [LevelControl]
    var piece: Piece?
    var attributes = [String: FieldValue]()
}

private struct Fixtures: View {
    let level: LevelSave
    let controls: [LevelControl]
    @Binding var selection: LevelSelection?

    var body: some View {
        group(.gridItems, "gridItems")
        group(.mowers, "mowers")
        let drops = Dictionary(grouping: controls.filter { $0.kind == .coins }, by: \.objectID)
        if !drops.isEmpty, let pool = try? level.body(.coins) {
            Section("groundDrops") {
                ForEach(pool.objects.filter { drops[$0.id] != nil }, id: \.id) { record in
                    if let field = drops[record.id]?.first,
                       let f = try? record.attributes(), case .signed(let type) = f["mType"],
                       case .float(let x) = f["mPosX"], case .float(let y) = f["mPosY"],
                       x.isFinite, y.isFinite {
                        let title = gameName("drop", type) + String(format: " (%.0f, %.0f)", x, y)
                        Button {
                            selection = LevelSelection(title: title, fields: [field])
                        } label: {
                            LabeledContent {
                                Text(verbatim: "\(field.value) / \(field.bounds.upperBound)")
                            } label: { Text(verbatim: title) }
                        }
                    }
                }
            }
        }
    }

    private func group(_ kind: ChunkKind, _ title: LocalizedStringKey) -> some View {
        Section(title) {
            if let pool = try? level.body(kind) {
                let records = pool.objects.filter(\.isActive)
                let fields = Dictionary(grouping: controls.filter { $0.kind == kind }, by: \.objectID)
                if records.isEmpty { Text("noObjects").foregroundStyle(.secondary) }
                ForEach(records, id: \.id) { record in
                    if let f = try? record.attributes(), f["mDead"] == .flag(false) {
                        fixture(record, f, fields[record.id] ?? [])
                    } else { Text("unavailable") }
                }
            } else { Text("unavailable") }
        }
    }

    @ViewBuilder private func fixture(_ record: ObjectRecord, _ f: [String: FieldValue],
                                     _ editable: [LevelControl]) -> some View {
        let mower = record.kind == .mowers
        if case .signed(let type) = f[mower ? "mMowerType" : "mGridItemType"],
           case .signed(let row) = f[mower ? "mRow" : "mGridY"],
           case .signed(let state) = f[mower ? "mMowerState" : "mGridItemState"] {
            let title = gameName(mower ? "mower" : "grid", type)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: title)
                if mower {
                    Text(verbatim: appText("lane") + " \(Int(row) + 1) · " + gameName("mowerState", state))
                        .foregroundStyle(.secondary)
                } else if case .signed(let col) = f["mGridX"] {
                    let status = type == 7 ? gameName("vaseStyle", state) : appText("actorState") + " \(state)"
                    Text(verbatim: appText("rowColumn") + " \(Int(row) + 1), \(Int(col) + 1) · " + status)
                        .foregroundStyle(.secondary)
                }
                if let field = editable.first {
                    Button {
                        selection = LevelSelection(title: title, fields: editable)
                    } label: {
                        let value = field.property.choices == nil
                            ? "\(field.value) / \(field.bounds.upperBound)"
                            : gameName(field.property == .vaseSeed ? "seed" : "zombie", field.value)
                        LabeledContent(LocalizedStringKey(field.property.rawValue), value: value)
                    }
                } else if !mower, type == 7, state == 5, f["mZombieType"] == .signed(23) {
                    Text(verbatim: gameName("zombie", 23))
                }
            }
        } else { Text("unavailable") }
    }
}

private struct LevelDetail: View {
    @Environment(\.dismiss) private var dismiss
    let item: LevelSelection
    let apply: ([String: Int32]) throws -> Void
    @State private var input = [String: String]()
    @State private var problem: String?
    @State private var confirmRemoval = false

    private var removing: Bool {
        item.fields.contains { $0.property == .helmetEquipped && $0.value == 1 && input[$0.id] == "0" }
    }

    private func commitChanges() {
        guard let changes else { return }
        do { try apply(changes); dismiss() }
        catch SaveError.invalid("occupied") { problem = appText("busyTile") }
        catch { problem = explanation(error) }
    }

    private var changes: [String: Int32]? {
        var result = [String: Int32]()
        for field in item.fields {
            if removing && field.property == .helmetHP { continue }
            guard let text = input[field.id] else { continue }
            guard let n = Int32(text), field.bounds.contains(n) else { return nil }
            if n != field.value { result[field.id] = n }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Form {
                if let piece = item.piece {
                    Section {
                        LabeledContent("rowColumn", value: piece.position)
                        if let x = piece.x, let y = piece.y {
                            LabeledContent("pixels", value: "\(x), \(y)")
                        }
                        if let state = piece.state {
                            LabeledContent("actionPhase", value: gameName(piece.kind == .plants ? "plantPhase" : "zombiePhase", state))
                        }
                        LabeledContent("actorID", value: String(piece.actor.id))
                        LabeledContent("health", value: "\(piece.actor.health) / \(piece.actor.maximum)")
                        if piece.kind == .zombies {
                            if item.fields.contains(where: { $0.property == .helmetHP }) {
                                armor("mHelm", "helmetTotal")
                            } else {
                                armor("mHelm", "helmet")
                            }
                            if item.fields.contains(where: { $0.property == .shieldHP }) {
                                armor("mShield", "shieldTotal")
                            } else { armor("mShield", "shield") }
                            if item.fields.contains(where: { $0.property == .flightHP }) {
                                armor("mFlying", "flightTotal")
                            } else { armor("mFlying", "flight") }
                        }
                    }
                }
                if !item.fields.isEmpty {
                    Section {
                        ForEach(item.fields) { field in
                            if field.property != .helmetHP || !removing { editor(field) }
                        }
                    } footer: {
                        VStack(alignment: .leading, spacing: 5) {
                            if item.fields.contains(where: { $0.property == .helmetEquipped }) { Text("equipHint") }
                            if item.fields.contains(where: { $0.property == .headAttack }) { Text("headHint") }
                            if item.fields.contains(where: { $0.property == .waveTimer }) { Text("waveHint") }
                            if let gear = item.fields.first(where: { $0.property == .helmetHP || $0.property == .shieldHP }), !removing {
                                if case .signed(let limit) = item.attributes[gear.property == .helmetHP ? "mHelmMaxHealth" : "mShieldMaxHealth"],
                                   gear.bounds == 1...limit {
                                    Text("linkedHelmetHint")
                                } else { Text("helmetHint") }
                            }
                            if item.fields.contains(where: { $0.property == .iceTicks }) { Text("statusHint") }
                            if item.fields.contains(where: { $0.property == .lane }) { Text("moveHint") }
                            else if item.fields.first?.kind == .seedPackets { Text("packetHint") }
                            else if let first = item.fields.first,
                                    [.vaseSeed, .vaseZombie, .vaseSun].contains(first.property) { Text("gridEditHint") }
                            else if item.fields.first?.kind == .coins { Text("dropHint") }
                            else if item.piece == nil { Text("counterHint") }
                            else { Text("actorTimerHint") }
                        }
                    }
                } else { Text("readOnly") }
                if let problem { Text(verbatim: problem).foregroundStyle(.red) }
            }
            .navigationTitle(Text(verbatim: item.title))
            .confirmationDialog("removeHelmetPrompt", isPresented: $confirmRemoval, titleVisibility: .visible) {
                Button("removeHelmet", role: .destructive) { commitChanges() }
                Button("cancel", role: .cancel) {}
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("close") { dismiss() } }
                if !item.fields.isEmpty {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("apply") {
                            if removing { confirmRemoval = true } else { commitChanges() }
                        }.disabled(changes?.isEmpty != false)
                    }
                }
            }
        }
    }

    @ViewBuilder private func armor(_ prefix: String, _ title: LocalizedStringKey) -> some View {
        if case .signed(let n) = item.attributes[prefix + "Health"],
           case .signed(let max) = item.attributes[prefix + "MaxHealth"], max > 0 {
            LabeledContent(title, value: "\(n) / \(max)")
        }
    }

    private func editor(_ field: LevelControl) -> some View {
        let title = field.packetSeed.map { "seed.\($0)" } ?? (field.property == .health ? "newHealth" : field.property.rawValue)
        let name = LocalizedStringKey(title)
        let value = Binding<String>(get: { input[field.id] ?? String(field.value) },
                                    set: { input[field.id] = $0; problem = nil })
        return VStack(alignment: .leading) {
            if field.property == .hypnotized || field.property == .helmetEquipped {
                Toggle(name, isOn: Binding(get: { value.wrappedValue == "1" },
                                          set: { value.wrappedValue = $0 ? "1" : "0" }))
            } else if let choices = field.property.choices {
                Picker(name, selection: value) {
                    ForEach(choices, id: \.self) { n in
                        Text(verbatim: gameName(field.property == .vaseSeed ? "seed" : "zombie", n)).tag(String(n))
                    }
                }
            } else if field.property == .lane || field.property == .column || field.property == .vaseSun {
                Picker(name, selection: value) {
                    ForEach(Array(field.bounds), id: \.self) { n in
                        Text(verbatim: String(n)).tag(String(n))
                    }
                }
            } else {
                LabeledContent(name) {
                    TextField(name, text: value).labelsHidden().multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad).monospacedDigit()
                }
                Text(verbatim: "\(field.bounds.lowerBound) – \(field.bounds.upperBound)")
                    .font(.caption)
                    .foregroundStyle(Int32(value.wrappedValue).map(field.bounds.contains) == true
                                     ? Color.secondary : Color.red)
                if field.property == .helmetHP || field.property == .shieldHP,
                   case .signed(let limit) = item.attributes[field.property == .shieldHP ? "mShieldMaxHealth" : "mHelmMaxHealth"],
                   limit > 0, let hp = Int32(value.wrappedValue), field.bounds.contains(hp) {
                    let index = hp < limit / 3 ? 2 : hp < Int32(Int64(limit) * 2 / 3) ? 1 : 0
                    Text(verbatim: gameName("helmetStage", index)).font(.caption)
                }
            }
        }
    }
}
