import Foundation
import Testing
@testable import SaveCore

@Test func boundedInputAndSlicedData() throws {
    let index = word(14) + Data([1, 0, 1, 0, 65]) + word(1) + word(1)
    for i in index.indices {
        #expect(throws: SaveError.self) { try SaveFile(index.prefix(i)) }
    }
    let level = levelFile(chunk(1, blob(tlv(30, word(50)))))
    for input in [index, level, playerFile(plants: 1)] {
        let padded = Data([0, 1, 2]) + input
        let file = try SaveFile(padded.dropFirst(3))
        #expect(file.serialized() == input)
        #expect(try file.applyingJSON(file.exportJSON()).serialized() == input)
    }
    #expect(throws: SaveError.limit("file")) { try SaveFile(Data(count: Limits.file + 1)) }
    #expect(throws: SaveError.invalid("legacy level")) { try SaveFile(word(0xFEEDDEAD)) }
}

@Test func ambiguousOrExtendedFieldsRemainReadOnly() throws {
    let field = tlv(30, word(5))
    let block = chunk(1, blob(field))
    for payload in [block + block, chunk(1, blob(field + field)),
                    chunk(1, blob(tlv(30, word(5) + Data([0]))))] {
        let bytes = levelFile(payload)
        var level = try LevelSave(bytes)
        #expect(throws: SaveError.self) { try level.setSun(10) }
        #expect(level.serialized() == bytes)
        let save = SaveFile.level(level)
        var root = try #require(JSONSerialization.jsonObject(with: save.exportJSON()) as? [String: Any])
        root["editable"] = ["sun": "10"]
        let forged = try JSONSerialization.data(withJSONObject: root)
        #expect(throws: SaveError.invalidJSON) { try save.applyingJSON(forged) }
    }
}

@Test func previewAndHealthRejectDeadOrMissingRecords() throws {
    let board = chunk(1, blob(tlv(30, word(50))))
    let id = UInt32(3) << 16
    let header = word(1) + word(1) + word(1) + word(4) + word(1024) + word(id)
    for kind in [ChunkKind.plants, .zombies] {
        let length = try #require(kind.tailLayout.last)
        var tail = Data(count: length.offset + length.width)
        for member in kind.tailLayout where ["mPlantHealth", "mPlantMaxHealth", "mBodyHealth", "mBodyMaxHealth"].contains(member.name) {
            try tail.writeLE(Int32(50), at: member.offset)
        }
        let dead = try #require(kind.tailLayout.first { $0.name == "mDead" })
        tail[dead.offset] = 1
        for fields in [Data(), tlv(1, Data(count: 25)) + tlv(100, tail)] {
            let data = levelFile(board + chunk(kind.rawValue, header + blob(fields)))
            var level = try LevelSave(data)
            let preview = try BoardPreview(level)
            #expect(preview.missing == (fields.isEmpty ? 1 : 0))
            #expect(!preview.pieces.contains { $0.editable })
            #expect(throws: SaveError.self) { try level.setHealth(20, kind: kind, id: id) }
            #expect(level.serialized() == data)
        }
    }
}

@Test func nestedLengthMutations() throws {
    // Recompute the outer CRC so malformed inner lengths reach the nested readers.
    let payload = chunk(1, blob(tlv(30, word(50))))
    for offset in [4, 16, 20, 28] {
        for length: UInt32 in [0, 1, 3, 5, 0x7fff_ffff, .max] {
            var corrupt = payload
            try corrupt.writeLE(length, at: offset)
            if offset == 20 && length == 0 {
                // A zero-length Board list is valid. Preserve the remaining extension bytes.
                let bytes = levelFile(corrupt)
                var empty = try LevelSave(bytes)
                #expect(try empty.body(.board)?.trailing == tlv(30, word(50)))
                #expect(throws: SaveError.self) { try empty.setSun(10) }
                #expect(empty.serialized() == bytes)
            } else {
                #expect(throws: SaveError.self) { try LevelSave(levelFile(corrupt)) }
            }
        }
    }
}
