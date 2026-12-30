import Foundation
import Testing
import SaveCore

@Test(arguments: [Data(), Data([0, 255, 1, 0])])
func readsWithoutModifying(_ bytes: Data) throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("测试 \(UUID()).bin")
    try bytes.write(to: url, options: .withoutOverwriting)
    defer { try? FileManager.default.removeItem(at: url) }
    let probe = try FileProbe(url: url)
    #expect(probe.name == url.lastPathComponent)
    #expect(probe.byteCount == UInt64(bytes.count))
    #expect(try Data(contentsOf: url) == bytes)
}

@Test func rejectsDirectory() {
    #expect(throws: (any Error).self) {
        try FileProbe(url: FileManager.default.temporaryDirectory)
    }
}

@Test func missingFileIsNotCreated() {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    #expect(throws: (any Error).self) { try FileProbe(url: url) }
    #expect(!FileManager.default.fileExists(atPath: url.path))
}
