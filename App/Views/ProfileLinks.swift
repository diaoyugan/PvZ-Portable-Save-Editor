import SwiftUI
import SaveCore

func gameName(_ group: String, _ code: some BinaryInteger) -> String {
    AppLanguage.current.bundle.localizedString(forKey: "\(group).\(code)", value: "#\(code)", table: nil)
}

private enum ProfilePage: String, CaseIterable {
    case progress, unlocks, shop, challenges, achievements, garden
    var title: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

struct ProfileLinks: View {
    @Binding var player: PlayerSave
    @Binding var history: [PlayerSave]

    var body: some View {
        Section {
            ForEach(ProfilePage.allCases, id: \.self) { page in
                NavigationLink {
                    ProfilePanel(page: page, player: $player, history: $history)
                } label: { Text(page.title) }
            }
            if !history.isEmpty {
                Button("undoProfile", systemImage: "arrow.uturn.backward") {
                    if let previous = history.popLast() { player = previous }
                }
            }
        } footer: { Text("profileHint") }
    }
}

private struct ProfileAction {
    let warning: LocalizedStringKey
    let perform: () -> Void
}

private struct NumberEdit: Identifiable {
    let id = UUID()
    let title: String
    let label: LocalizedStringKey
    let value, maximum: UInt32
    var minimum: UInt32 = 0
    let apply: (UInt32) throws -> Void
}

private struct NumberForm: View {
    @Environment(\.dismiss) private var dismiss
    let edit: NumberEdit
    @State private var input = ""
    @State private var errorText: String?

    private var number: UInt32? {
        guard let n = UInt32(input), String(n) == input, n >= edit.minimum, n <= edit.maximum else { return nil }
        return n
    }

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent(edit.label) {
                    TextField("amount", text: $input).keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("editRange", value: "\(edit.minimum) … \(edit.maximum)")
                if let errorText { Text(verbatim: errorText).foregroundStyle(.red) }
            }
            .navigationTitle(Text(verbatim: edit.title))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { input = String(edit.value) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("apply") {
                        guard let number else { return }
                        do { try edit.apply(number); dismiss() }
                        catch { errorText = explanation(error) }
                    }.disabled(number == nil || number == edit.value)
                }
            }
        }
    }
}

private struct ProfilePanel: View {
    let page: ProfilePage
    @Binding var player: PlayerSave
    @Binding var history: [PlayerSave]
    @State private var pending: ProfileAction?
    @State private var number: NumberEdit?
    @State private var pot: PotSelection?
    @State private var problem: String?
    @State private var group = 0
    @State private var stage: Int32 = 3

    private func commit(_ edit: (inout PlayerSave) throws -> Void) throws {
        var draft = player
        try edit(&draft)
        guard draft.serialized() != player.serialized() else { return }
        let capacity = max(1, min(24, 8_388_608 / player.serialized().count))
        if history.count >= capacity { history.removeFirst() }
        history.append(player)
        player = draft
    }

    private func change(_ edit: (inout PlayerSave) throws -> Void) {
        do { try commit(edit) } catch { problem = explanation(error) }
    }

    private func confirm(_ warning: LocalizedStringKey, _ edit: @escaping (inout PlayerSave) throws -> Void) {
        pending = ProfileAction(warning: warning) { change(edit) }
    }

    var body: some View {
        Form {
            switch page {
            case .progress: progress
            case .unlocks: unlocks
            case .shop: shop
            case .challenges: challenges
            case .achievements: achievements
            case .garden: garden
            }
        }
        .navigationTitle(page.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("undoProfile", systemImage: "arrow.uturn.backward") {
                    if let previous = history.popLast() { player = previous }
                }.disabled(history.isEmpty)
            }
        }
        .sheet(item: $number) { NumberForm(edit: $0) }
        .sheet(item: $pot) { selection in
            GardenForm(selection: selection, player: player) { edit in
                try commit { draft in
                    if let edit { try draft.putPlant(edit, at: selection.index) }
                    else if let i = selection.index { try draft.removePlant(at: i) }
                }
            }
        }
        .confirmationDialog(pending?.warning ?? "confirmProfile", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        ), titleVisibility: .visible, presenting: pending) { action in
            Button("apply", role: .destructive) { action.perform() }
            Button("cancel", role: .cancel) {}
        }
        .alert("attention", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) { Button("dismiss", role: .cancel) {} } message: { Text(verbatim: problem ?? "") }
    }

    @ViewBuilder private var progress: some View {
        Section {
            Picker("adventure", selection: Binding(get: { player.level }, set: { n in
                confirm("progressWarning") { try $0.setProgress(level: n, completions: $0.completedAdventures) }
            })) {
                ForEach(1..<51, id: \.self) { n in
                    Text(verbatim: "\(1 + (n - 1) / 10)-\(1 + (n - 1) % 10)  ·  \(n)").tag(UInt32(n))
                }
                if !(1...50).contains(player.level) { Text(verbatim: "#\(player.level)").tag(player.level) }
            }
            Button {
                number = NumberEdit(title: appText("adventure"), label: "completions",
                                    value: player.completedAdventures, maximum: PlayerSave.countLimit) { n in
                    try commit { try $0.setProgress(level: $0.level, completions: n) }
                }
            } label: { LabeledContent("completions", value: String(player.completedAdventures)) }
        } footer: { Text("progressHint") }
        Section {
            ForEach(PlayerSave.unlockFlags, id: \.rawValue) { key in
                Toggle(gameName("access", key.rawValue), isOn: Binding(get: { player[key] != 0 }, set: { enabled in
                    change { try $0.setModeAccess(key, enabled: enabled) }
                }))
            }
        } footer: { Text("accessHint") }
        Section("readOnly") { Text("nameHint") }
    }

    @ViewBuilder private var unlocks: some View {
        Button("unlockAll") { confirm("unlockAllWarning") { try $0.unlockAllPlants() } }
        Section {
            ForEach(0..<40, id: \.self) { i in
                LabeledContent {
                    if let unlocked = player.unlocked(i) { Text(unlocked ? "unlocked" : "locked") }
                    else { Text(verbatim: "—") }
                } label: {
                    VStack(alignment: .leading) {
                        Text(verbatim: gameName("seed", i))
                        if let n = PlayerSave.firstLevel(for: i) {
                            Text(verbatim: appText("adventure") + " · \(n)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } header: { Text("adventure") } footer: { Text("unlockHint") }
        upgrades
    }

    private var upgrades: some View {
        Section {
            ForEach(0..<9, id: \.self) { slot in
                Toggle(isOn: purchase(slot)) {
                    VStack(alignment: .leading) {
                        Text(verbatim: gameName("seed", slot + 40))
                        if PlayerSave.prerequisites.indices.contains(slot) {
                            let seed = PlayerSave.prerequisites[slot]
                            Text(verbatim: appText("requiresSeed") + " · " + gameName("seed", seed))
                                .font(.caption).foregroundStyle(player.unlocked(seed) == true ? Color.secondary : .orange)
                        }
                    }
                }
            }
        } header: { Text("upgrades") } footer: { Text("baseRequired") }
    }

    private func purchase(_ slot: Int) -> Binding<Bool> {
        Binding(get: { player.purchases[slot] != 0 }, set: { value in
            if value { change { try $0.setPurchase(slot, value: 1) } }
            else { confirm("removePurchase") { try $0.setPurchase(slot, value: 0) } }
        })
    }

    @ViewBuilder private var shop: some View {
        snail
        Section {
            if player.purchases[27] <= 1 {
                Toggle("ownsTree", isOn: Binding(get: { player.ownsTree }, set: { owned in
                    if owned { change { try $0.setTreeHeight(max(1, $0.treeHeight)) } }
                    else { confirm("removeTree") { try $0.setTreeHeight(0) } }
                }))
                if player.ownsTree {
                    Button {
                        number = NumberEdit(title: appText("treeFeet"), label: "treeFeet",
                                            value: player.treeHeight, maximum: PlayerSave.treeLimit, minimum: 1) { n in
                            try commit { try $0.setTreeHeight(n) }
                        }
                    } label: { LabeledContent("treeFeet", value: String(player.treeHeight)) }
                }
            } else { shopRecord(27, player.purchases[27]) }
        } header: { Text("store.27") } footer: { Text("treeHint") }
        Section {
            ForEach(10...12, id: \.self) { i in
                shopRecord(i, player.purchases[i])
                if player.purchases[i] != 0 {
                    Button("resetDate") { confirm("resetDateHint") { try $0.resetMarigold(i) } }
                }
            }
            if player.purchases[10...12].filter({ $0 != 0 }).count > 1 {
                Button("resetDates") { confirm("resetDateHint") { draft in
                    for slot in 10...12 { try draft.resetMarigold(slot) }
                } }
            }
        } header: { Text("marigolds") } footer: { Text("specialShop") }
        Section("inventory") {
            ForEach(Consumable.allCases, id: \.rawValue) { item in
                let title = gameName("store", item.rawValue)
                Button {
                    number = NumberEdit(title: title, label: "quantity", value: player.quantity(item),
                                        maximum: item.editMaximum) { n in
                        try commit { try $0.setQuantity(n, of: item) }
                    }
                } label: { LabeledContent(title, value: String(player.quantity(item))) }
            }
        }
        Section {
            ForEach(PlayerSave.shopCounts.keys.sorted(), id: \.self) { slot in
                let offset: UInt64 = slot == 21 ? 6 : 0
                let value = UInt64(player.purchases[slot]) + offset
                let maximum = UInt64(PlayerSave.shopCounts[slot] ?? 0) + offset
                Picker(gameName("store", slot), selection: Binding(get: { value }, set: { n in
                    change { try $0.setPurchase(slot, value: UInt32(n - offset)) }
                })) {
                    ForEach(Array(offset...maximum), id: \.self) { Text(verbatim: String($0)).tag($0) }
                    if value > maximum { Text(verbatim: "#\(value)").tag(value) }
                }
            }
            ForEach(PlayerSave.shopFlags, id: \.self) { slot in
                Toggle(gameName("store", slot), isOn: purchase(slot))
            }
        } header: { Text("shop") } footer: { Text("slotHint") }
        upgrades
        Section {
            ForEach(player.purchases.indices, id: \.self) { i in
                if i != 9, i != 20, i != 27, !(10...12).contains(i), !PlayerSave.editablePurchases.contains(i), Consumable(rawValue: i) == nil,
                   i <= 30 || player.purchases[i] != 0 {
                    shopRecord(i, player.purchases[i])
                }
            }
        } header: { Text("readOnly") }
    }

    private func shopRecord(_ slot: Int, _ raw: UInt32) -> some View {
        let detail: String
        switch slot {
        case 10...12:
            // GetCurrentDaysSince2000 uses local calendar days. Its first
            // year is one-based due to C++ division truncating toward zero.
            if raw == 0 {
                detail = appText("noPurchaseDate")
            } else if raw <= 2_921_939 {
                let days = raw <= 366 ? raw - 1 : raw
                let date = Date(timeIntervalSince1970: 946684800 + Double(days) * 86400)
                detail = appText("lastPurchase") + " " + date.formatted(.iso8601.year().month().day())
            } else {
                detail = appText("unknownShopValue")
            }
        case 27:
            detail = raw == 0 ? appText("treeNotOwned") : appText("treeOwned")
        case 30:
            detail = appText("legacyGameOffer")
        default:
            detail = appText("unknownShopValue")
        }
        return VStack(alignment: .leading, spacing: 4) {
            LabeledContent(gameName("store", slot), value: String(raw))
            Text(verbatim: detail).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private var snail: some View {
        Section {
            Toggle("snailOwned", isOn: Binding(get: { player.ownsSnail }, set: { owned in
                if owned { change { try $0.editSnail(.purchase) } }
                else { confirm("removeSnail") { try $0.editSnail(.remove) } }
            }))
            if player.ownsSnail {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let now = UInt32(truncatingIfNeeded: Int64(context.date.timeIntervalSince1970))
                    let timers = player.snailTimers(at: now)
                    VStack(spacing: 8) {
                        LabeledContent("snailAwake", value: Duration.seconds(Int(timers.awake)).formatted(.time(pattern: .minuteSecond)))
                        LabeledContent("snailBoost", value: Duration.seconds(Int(timers.chocolate)).formatted(.time(pattern: .minuteSecond)))
                    }.monospacedDigit()
                }
                Button("wakeSnail") { change { try $0.editSnail(.wake) } }
                Button("sleepSnail") { confirm("sleepWarning") { try $0.editSnail(.sleep) } }
                Button("boostSnail") { change { try $0.editSnail(.chocolate) } }
                if player[.lastStinkyChocolateTime] != 0 {
                    Button("clearBoost") { change { try $0.editSnail(.clearChocolate) } }
                }
            }
        } header: { Text("store.20") } footer: { Text("snailHint") }
    }

    @ViewBuilder private var achievements: some View {
        Section {
            Button("allEarned") { confirm("confirmProfile") { try $0.setAllAchievements(true) } }
            Button("clearAwards", role: .destructive) {
                confirm("confirmProfile") { try $0.setAllAchievements(false) }
            }
        } footer: { Text("awardHint") }
        ForEach(player.achievements.indices, id: \.self) { i in
            if let key = AchievementId(rawValue: Int32(i)) {
                Toggle(isOn: Binding(get: { player.achievements[i] != 0 }, set: { earned in
                    change { try $0.setAchievement(key, earned: earned) }
                })) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: gameName("award", i))
                        Text(verbatim: gameName("awardRule", i))
                            .font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    @ViewBuilder private var challenges: some View {
        let modes = [Array(16...35), Array(51...70), Array(1...15)][group]
        Picker("challenges", selection: $group) {
            Text("mini").tag(0)
            Text("puzzle").tag(1)
            Text("survival").tag(2)
        }.pickerStyle(.segmented)
        Section {
            Button("completeGroup") { confirm("completeWarning") { try $0.setChallenges(modes, completed: true) } }
            Button("clearGroup", role: .destructive) {
                confirm("resetWarning") { try $0.setChallenges(modes, completed: false) }
            }
        } footer: { Text("challengeHint") }
        ForEach(modes, id: \.self) { mode in
            if let rule = RecordRule.forMode(mode) { challengeRow(mode, rule) }
        }
        Section("readOnly") {
            ForEach(player.challenges.indices, id: \.self) { i in
                if RecordRule.forMode(i + 1) == nil && (i < 70 || player.challenges[i] != 0) {
                    LabeledContent(gameName("mode", i + 1), value: String(player.challenges[i]))
                }
            }
        }
    }

    private func challengeRow(_ mode: Int, _ rule: RecordRule) -> some View {
        let title = gameName("mode", mode)
        let score = player.challenges[mode - 1]
        let label: LocalizedStringKey = switch rule {
        case .wins: "wins"
        case .flags: "flags"
        case .endlessFlags: "bestFlags"
        case .streak: "streak"
        }
        return Button {
            number = NumberEdit(title: title, label: label, value: score, maximum: rule.maximum) { n in
                try commit { try $0.setChallenge(mode, value: n) }
            }
        } label: {
            VStack(alignment: .leading) {
                Text(verbatim: title)
                LabeledContent(label, value: String(score)).font(.subheadline).foregroundStyle(.secondary)
                if let goal = rule.completion {
                    Text(score >= goal ? "cleared" : "notCleared").font(.caption)
                }
            }
        }
        .contextMenu {
            if let goal = rule.completion, score < goal {
                Button("completeOne") { change { try $0.setChallenge(mode, value: goal) } }
            }
            Button("reset", role: .destructive) {
                confirm("clearRecord") { try $0.setChallenge(mode, value: 0) }
            }
        }
    }

    @ViewBuilder private var garden: some View {
        Section {
            Button("addPot", systemImage: "plus") {
                guard let location = [Int32(0), 1, 3, 2].first(where: { player.freePosition(in: $0) != nil }),
                      let slot = player.freePosition(in: location) else { problem = appText("occupied"); return }
                var plant = PotEdit()
                plant.garden = location
                if location == 3 { plant.seed = 16 }
                plant.x = slot % 8
                plant.y = slot / 8
                pot = PotSelection(index: nil, plant: plant)
            }
            if !player.plants.isEmpty {
                Picker("growth", selection: $stage) {
                    ForEach(0..<4, id: \.self) { Text(verbatim: gameName("age", $0)).tag(Int32($0)) }
                }
                Button("growAll") { confirm("growWarning") { try $0.tendGarden(stage: stage) } }
                Button("fulfillAll") { confirm("fulfillWarning") { try $0.tendGarden(fulfill: true) } }
            }
        } footer: { Text("gardenHint") }
        ForEach(player.plants.indices, id: \.self) { i in
            let plant = PotEdit(player.plants[i])
            Button { pot = PotSelection(index: i, plant: plant) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: "#\(i + 1) · " + gameName("seed", plant.seed))
                    Text(verbatim: gameName("garden", plant.garden) + " (\(Int(plant.x) + 1), \(Int(plant.y) + 1)) · "
                         + gameName("age", plant.age) + " · " + gameName("need", plant.need))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}
