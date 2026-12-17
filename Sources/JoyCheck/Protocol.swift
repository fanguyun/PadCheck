import Foundation

enum Reports {
    static let silent: [UInt8] = [0, 1, 0x40, 0x40]
    static func command(_ code: UInt8, _ data: [UInt8] = [], id: UInt8 = 1) -> [UInt8] {
        let prefix = [id, 0] + silent + silent + [code] + data
        return prefix + Array(repeating: 0, count: 49 - prefix.count)
    }

    static let setup: [[UInt8]] = [
        command(2), command(3,[0x30]), command(0x40,[1]),
        command(0x10,[0x20,0x60,0,0,24]), command(0x10,[0x3d,0x60,0,0,18])
    ]

    static func rumble(frequency: Double, intensity: Double) -> [UInt8] {
        var packet = [UInt8](repeating: 0, count: 49)
        packet[0] = 0x10
        packet.replaceSubrange(2..<10, with: silent + silent)
        guard intensity > 0 else { return packet }
        let tone = Int((32 * log2(min(500, max(90,frequency)) / 10)).rounded())
        let high = (tone - 96) * 4
        let low = tone - 64
        let level = min(65, max(1, Int((intensity * 65).rounded())))
        for offset in [2,6] {
            packet[offset] = UInt8(high & 255)
            packet[offset+1] = UInt8((high >> 8) + level * 2)
            packet[offset+2] = UInt8(low + (level % 2) * 128)
            packet[offset+3] = UInt8(64 + level / 2)
        }
        return packet
    }

    static func crc(_ data: ArraySlice<UInt8>) -> UInt8 {
        var value: UInt8 = 0
        for byte in data {
            value ^= byte
            for _ in 0..<8 {
                value = value & 0x80 == 0 ? value << 1 : (value << 1) ^ 7
            }
        }
        return value
    }

    static var nfcMode: [UInt8] {
        var packet = command(0x21, [0x21,0,4])
        packet[48] = crc(packet[12..<48])
        return packet
    }

    static func poll(_ request: UInt8) -> [UInt8] {
        var payload: [UInt8] = [request,0,0,8,0]
        if request == 1 { payload = [1,0,0,8,5,1,0,0,0x2c,1] }
        var packet = command(2,payload,id:0x11)
        packet[47] = crc(packet[11..<47])
        return Array(packet.prefix(48))
    }

    static func tagInfo(_ input: [UInt8]) -> String? {
        guard input.count >= 65, input[0] == 0x31, input[49] == 0x2a, input[50] == 0,
              input[51] == 5, input[56] == 9 else { return nil }
        let length = Int(input[64])
        guard [4,7,10].contains(length), input.count >= 65 + length else { return nil }
        return String(format: "已感应标签 · 类型 %02X · 标识长度 %d 字节", input[62], length)
    }
}
