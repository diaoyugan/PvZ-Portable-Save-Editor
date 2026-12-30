import Foundation

// SaveGame.cpp uses zlib crc32(0, payload, payloadSize).
public enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = (value >> 1) ^ (value & 1 == 0 ? 0 : 0xEDB88320)
        }
        return value
    }

    public static func checksum(_ data: Data) -> UInt32 {
        var crc = UInt32.max
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 255)] ^ (crc >> 8)
        }
        return ~crc
    }
}
