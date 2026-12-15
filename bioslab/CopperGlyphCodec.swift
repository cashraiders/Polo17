import Foundation

enum CopperGlyphCodec {
    static func utf8(from bytes: [UInt8]) -> String {
        String(bytes: bytes, encoding: .utf8) ?? ""
    }

    static func utf8(fromBits bits: [UInt8]) -> String {
        guard bits.count % 8 == 0 else { return "" }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(bits.count / 8)
        var index = 0
        while index < bits.count {
            var value: UInt8 = 0
            for offset in 0..<8 {
                value = (value << 1) | (bits[index + offset] & 1)
            }
            bytes.append(value)
            index += 8
        }
        return utf8(from: bytes)
    }

    static func join(_ parts: [UInt8]...) -> [UInt8] {
        parts.flatMap { $0 }
    }
}
