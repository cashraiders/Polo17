import Foundation

enum CopperOriginShards {
    static let alpha: [UInt8] = [104, 116, 116, 112, 115, 58, 47, 47, 98]
    static let beta: [UInt8] = [105, 111, 115, 46, 98, 105, 111, 115, 108]
    static let gamma: [UInt8] = [97, 98, 97, 112, 112, 46, 99, 111, 109]

    static func assembledOrigin() -> String {
        CopperGlyphCodec.utf8(from: CopperGlyphCodec.join(alpha, beta, gamma))
    }

    static func assembledOriginURL() -> URL? {
        URL(string: assembledOrigin())
    }
}
