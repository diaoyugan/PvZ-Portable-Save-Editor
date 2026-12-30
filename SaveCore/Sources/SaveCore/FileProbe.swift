import Foundation

/// Tests read access without loading the entire file or interpreting its format.
public struct FileProbe: Sendable {
    public let name: String
    public let byteCount: UInt64

    public init(url: URL) throws {
        guard url.isFileURL, try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        name = url.lastPathComponent
        byteCount = try handle.seekToEnd()
        if byteCount > 0 {
            try handle.seek(toOffset: 0)
            guard try handle.read(upToCount: 1)?.count == 1 else {
                throw CocoaError(.fileReadUnknown)
            }
        }
    }
}
