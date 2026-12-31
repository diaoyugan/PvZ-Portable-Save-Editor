import SwiftUI
import SaveCore

struct PotSelection: Identifiable {
    let id = UUID()
    let index: Int?
    let plant: PotEdit
}

struct GardenForm: View {
    @Environment(\.dismiss) private var dismiss
    let selection: PotSelection
    let player: PlayerSave
    let save: (PotEdit?) throws -> Void
    @State private var pot: PotEdit
    @State private var errorMessage: String?
    @State private var deleting = false
    @State private var replacing = false

    init(selection: PotSelection, player: PlayerSave, save: @escaping (PotEdit?) throws -> Void) {
        self.selection = selection
        self.player = player
        self.save = save
        _pot = State(initialValue: selection.plant)
    }

    private var changed: Bool { selection.index == nil || pot != selection.plant }

    private func apply(_ edit: PotEdit?) {
        do { try save(edit); dismiss() }
        catch { errorMessage = explanation(error) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("plantType", selection: $pot.seed) {
                        ForEach(PotEdit.seeds, id: \.self) { seed in
                            Text(verbatim: gameName("seed", seed)).tag(seed)
                        }
                    }
                    Picker("facing", selection: $pot.facing) {
                        Text("right").tag(Int32(0))
                        Text("left").tag(Int32(1))
                    }
                    placement
                } footer: { Text("gardenRule") }
                Section {
                    Picker("growth", selection: Binding(get: { pot.age }, set: { pot.grow(to: $0) })) {
                        ForEach(0..<4, id: \.self) { Text(verbatim: gameName("age", $0)).tag(Int32($0)) }
                    }
                    if pot.age == 3 {
                        Picker("storedNeed", selection: $pot.need) {
                            ForEach([Int32(0), 3, 4], id: \.self) { n in
                                Text(verbatim: gameName("need", n)).tag(n)
                            }
                        }
                    }
                    Picker("threshold", selection: $pot.threshold) {
                        ForEach(3..<6, id: \.self) { n in
                            Text(verbatim: String(n)).tag(Int32(n)).disabled(n < Int(pot.fed))
                        }
                    }
                    if (3...5).contains(pot.threshold), (0...pot.threshold).contains(pot.fed) {
                        Stepper(value: $pot.fed, in: 0...pot.threshold) {
                            LabeledContent("fed", value: "\(pot.fed) / \(pot.threshold)")
                        }
                    }
                } footer: { Text("needHint") }
                Section {
                    timeRow("watered", $pot.watered)
                    timeRow("fulfilled", $pot.fulfilled)
                    timeRow("fertilized", $pot.fertilized)
                    timeRow("chocolateTime", $pot.chocolate)
                } header: { Text("careTimes") } footer: { Text("timeRule") }
                if selection.index != nil {
                    Button("deletePot", role: .destructive) { deleting = true }
                }
            }
            .navigationTitle(selection.index == nil ? "addPot" : "editPot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("apply") {
                        if selection.index != nil && (pot.seed != selection.plant.seed || pot.age < selection.plant.age) {
                            replacing = true
                        } else { apply(pot) }
                    }.disabled(!changed)
                }
            }
            .confirmationDialog("deletePotWarning", isPresented: $deleting, titleVisibility: .visible) {
                Button("deletePot", role: .destructive) { apply(nil) }
            }
            .confirmationDialog("potWarning", isPresented: $replacing, titleVisibility: .visible) {
                Button("apply", role: .destructive) { apply(pot) }
            }
            .alert("attention", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) { Button("dismiss", role: .cancel) {} } message: { Text(verbatim: errorMessage ?? "") }
        }.interactiveDismissDisabled(changed)
    }

    @ViewBuilder private var placement: some View {
        Picker("location", selection: Binding(get: { pot.garden }, set: { garden in
            guard let pos = player.freePosition(in: garden, excluding: selection.index) else {
                errorMessage = appText("occupied")
                return
            }
            pot.garden = garden
            pot.x = pos % 8
            pot.y = pos / 8
        })) {
            ForEach(0..<4, id: \.self) { i in
                let garden = Int32(i)
                if player.ownsGarden(garden) {
                    Text(verbatim: gameName("garden", i)).tag(garden)
                }
            }
        }
        if pot.garden != 2 {
            Picker("coordinates", selection: Binding(get: { Int64(pot.y) * 8 + Int64(pot.x) }, set: { pos in
                pot.x = Int32(pos % 8)
                pot.y = Int32(pos / 8)
            })) {
                ForEach(0..<Int(PotEdit.slots(pot.garden)), id: \.self) { n in
                    let x = Int32(n % 8), y = Int32(n / 8)
                    if !occupied(x, y) {
                        Text(verbatim: "\(x + 1), \(y + 1)").tag(Int64(n))
                    }
                }
            }
        }
    }

    private func occupied(_ x: Int32, _ y: Int32) -> Bool {
        player.plants.indices.contains { i in
            let item = player.plants[i]
            return i != selection.index && item.garden.rawValue == pot.garden && item.x == x && item.y == y
        }
    }

    @ViewBuilder private func timeRow(_ name: LocalizedStringKey, _ timestamp: Binding<Int64>) -> some View {
        let now = Date()
        let epoch = Date(timeIntervalSince1970: 0)
        if (0...Int64(now.timeIntervalSince1970)).contains(timestamp.wrappedValue) {
            Toggle(name, isOn: Binding(get: { timestamp.wrappedValue != 0 }, set: {
                timestamp.wrappedValue = $0 ? Int64(Date().timeIntervalSince1970) : 0
            }))
            if timestamp.wrappedValue > 0 {
                DatePicker(name, selection: Binding(get: {
                    Date(timeIntervalSince1970: Double(timestamp.wrappedValue))
                }, set: { timestamp.wrappedValue = Int64($0.timeIntervalSince1970) }), in: epoch...now,
                displayedComponents: [.date, .hourAndMinute])
            }
        } else {
            LabeledContent(name, value: String(timestamp.wrappedValue))
        }
    }
}
