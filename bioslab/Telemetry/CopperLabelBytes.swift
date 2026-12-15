import Foundation

enum CopperLabelBytes {
    static let noteTitle: [UInt8] = [
        110, 111, 116, 105, 102, 105, 99, 97, 116, 105, 111, 110, 95, 116, 105, 116, 108, 101
    ]

    static let noteBody: [UInt8] = [
        110, 111, 116, 105, 102, 105, 99, 97, 116, 105, 111, 110, 95, 98, 111, 100, 121
    ]

    static let dailyPrefix: [UInt8] = [
        100, 97, 105, 108, 121, 95, 114, 101, 113, 117, 101, 115, 116, 115
    ]

    static let pathQueue: [UInt8] = [
        81, 117, 97, 115, 97, 114, 70, 108, 111, 119, 68, 105, 114, 101, 99, 116,
        111, 114, 78, 101, 116, 119, 111, 114, 107, 80, 97, 116, 104, 81, 117, 101, 117, 101
    ]

    static let schemeTg: [UInt8] = [116, 103]

    static let schemePhonepe: [UInt8] = [112, 104, 111, 110, 101, 112, 101]

    static let schemePaytm: [UInt8] = [112, 97, 121, 116, 109, 109, 112]

    static func decode(_ bytes: [UInt8]) -> String {
        CopperGlyphCodec.utf8(from: bytes)
    }
}
