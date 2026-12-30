import Foundation
import Testing
@testable import SaveCore

@Test func unlockProgress() throws {
    for (level, count): (UInt32, Int) in [(1,1), (5,4), (10,8), (11,9), (50,40)] {
        var bytes = playerFile()
        try bytes.writeLE(level, at: 4)
        let player = try PlayerSave(bytes)
        #expect((0...48).filter { player.unlocked($0) == true }.count == count)
        #expect(player.unlocked(49) == nil)
    }
}

@Test func previewTerrain() throws {
    let lanes = Data((0..<6).flatMap { word($0 == 5 ? 0 : 1) })
    let grid = Data((0..<54).flatMap { word($0 == 8 ? 3 : 1) })
    for background: UInt32 in [0, 2, 4] {
        let fields = tlv(2, grid) + tlv(11, lanes) + tlv(25, word(background))
        let preview = try BoardPreview(LevelSave(levelFile(chunk(1, blob(fields)))))
        #expect(preview.rows == (background == 2 ? 6 : 5))
        #expect(preview.terrain(row: 2, column: 1) == 3)
        #expect(preview.terrain(row: -1, column: 1) == nil)
        #expect(preview.terrain(row: 0, column: 9) == nil)
    }
}
