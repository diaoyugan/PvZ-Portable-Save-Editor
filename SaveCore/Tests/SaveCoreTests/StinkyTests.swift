import Foundation
import Testing
@testable import SaveCore

@Test func stinkyClockAndInventory() throws {
    var data = playerFile()
    try data.writeLE(UInt32(1005), at: 416 + 26 * 4)
    var p = try PlayerSave(data)
    #expect(throws: SaveError.self) { try p.editSnail(.wake) }
    #expect(throws: SaveError.self) { try p.setPurchase(9, value: 1) }
    try p.editSnail(.purchase, now: 5000)
    #expect(p.ownsSnail && p.snailTimers(at: 5179).awake == 1)
    #expect(p.snailTimers(at: 5180).awake == 0)
    try p.editSnail(.chocolate, now: 6000)
    #expect(p.snailTimers(at: 9599).chocolate == 1)
    #expect(p.snailTimers(at: 9600).awake == 0)
    #expect(p.snailTimers(at: 5999).awake == 0)
    try p.editSnail(.clearChocolate)
    #expect(p.snailTimers(at: 6000).awake == 180)
    try p.editSnail(.sleep)
    #expect(p.purchases[20] == 2 && p[.hasSeenStinky] == 1)
    try p.editSnail(.wake, now: .max)
    #expect(p.snailTimers(at: 0).awake == 179)
    try p.editSnail(.remove)
    #expect(p.serialized() == data)
}

@Test func stinkySnapshot() throws {
    let save = try SaveFile(playerFile())
    var root = try #require(JSONSerialization.jsonObject(with: save.exportJSON()) as? [String: Any])
    var fields = try #require(root["editable"] as? [String: String])
    fields["snailAction"] = "purchase"
    root["editable"] = fields
    let edited = try save.applyingJSON(JSONSerialization.data(withJSONObject: root))
    #expect(try PlayerSave(edited.serialized()).ownsSnail)
    fields.removeValue(forKey: "snailAction")
    fields.removeValue(forKey: "treeFeet")
    for slot in 10...12 { fields.removeValue(forKey: "resetMarigold.\(slot)") }
    fields["purchase.9"] = "0"
    root["schema"] = "SaveCore/2"
    root["editable"] = fields
    #expect(try save.applyingJSON(JSONSerialization.data(withJSONObject: root)).serialized() == save.serialized())
    fields["purchase.9"] = "1"
    root["editable"] = fields
    #expect(throws: SaveError.self) { try save.applyingJSON(JSONSerialization.data(withJSONObject: root)) }
}
