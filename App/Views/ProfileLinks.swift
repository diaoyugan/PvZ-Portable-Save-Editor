import SwiftUI
import SaveCore

func gameName(_ group: String, _ code: some BinaryInteger) -> String {
    AppLanguage.current.bundle.localizedString(forKey: "\(group).\(code)", value: "#\(code)", table: nil)
}

struct ProfileLinks: View {
    let player: PlayerSave

    var body: some View {
        Section {
            NavigationLink("unlocks") {
                List {
                    Section {
                        ForEach(0..<49, id: \.self) { index in
                            LabeledContent {
                                if let unlocked = player.unlocked(index) {
                                    Text(unlocked ? "unlocked" : "locked")
                                } else { Text(verbatim: "—") }
                            } label: { Text(verbatim: gameName("seed", index)) }
                        }
                    } footer: { Text("unlockHint") }
                }.navigationTitle("unlocks")
            }
            NavigationLink("shop") {
                List {
                    Section("inventory") {
                        ForEach(Consumable.allCases, id: \.rawValue) { item in
                            LabeledContent(gameName("store", item.rawValue), value: String(player.quantity(item)))
                        }
                    }
                    Section("rawRecords") {
                        ForEach(player.purchases.indices, id: \.self) { i in
                            if i <= 30 || player.purchases[i] != 0 {
                                LabeledContent(i < 9 ? gameName("seed", i + 40) : gameName("store", i),
                                               value: String(player.purchases[i]))
                            }
                        }
                    }
                }.navigationTitle("shop")
            }
            NavigationLink("challenges") {
                List {
                    Section("rawRecords") {
                        ForEach(player.challenges.indices, id: \.self) { i in
                            if i < 70 || player.challenges[i] != 0 {
                                LabeledContent(gameName("mode", i + 1), value: String(player.challenges[i]))
                            }
                        }
                    }
                }.navigationTitle("challenges")
            }
            NavigationLink("garden") {
                List(player.plants.indices, id: \.self) { index in
                    let plant = player.plants[index]
                    Section {
                        LabeledContent("location", value: gameName("garden", plant.garden.rawValue))
                        LabeledContent("coordinates", value: "\(plant.x), \(plant.y)")
                        LabeledContent("growth", value: gameName("age", plant.age.rawValue))
                        LabeledContent("fed", value: "\(plant.timesFed) / \(plant.feedingsPerGrow)")
                        LabeledContent("need", value: gameName("need", plant.need.rawValue))
                    } header: { Text(verbatim: "#\(index + 1) · " + gameName("seed", plant.seed.rawValue)) }
                }
                .overlay { if player.plants.isEmpty { ContentUnavailableView("emptyGarden", systemImage: "leaf") } }
                .navigationTitle("garden")
            }
            NavigationLink("achievements") {
                List(player.achievements.indices, id: \.self) { i in
                    LabeledContent {
                        Text(player.achievements[i] != 0 ? "earned" : "notEarned")
                    } label: { Text(verbatim: gameName("award", i)) }
                }.navigationTitle("achievements")
            }
        }
    }
}
