import Foundation
import simd

enum Side: String, CaseIterable, Identifiable {
    case left = "L", right = "R"
    var id: String { rawValue }
    var product: Int { self == .left ? 0x2006 : 0x2007 }
    var title: String { self == .left ? "左手柄" : "右手柄" }
    var face: [String] { self == .left ? ["↑", "→", "↓", "←"] : ["X", "A", "B", "Y"] }
    var keys: [String] {
        face + (self == .left ? ["L", "ZL", "−", "截图"] : ["R", "ZR", "+", "HOME"]) + ["SL", "SR", "摇杆"]
    }
}

typealias Vector = SIMD3<Double>
typealias Stick = SIMD2<Double>

struct StickScale: Equatable {
    var center = Stick(repeating: 2048)
    var high = Stick(repeating: 1600)
    var low = Stick(repeating: 1600)

    static func unpack(_ bytes: [UInt8], at offset: Int) -> Stick {
        let horizontal = Int(bytes[offset]) + (Int(bytes[offset+1] & 15) << 8)
        let vertical = Int(bytes[offset+1] >> 4) + (Int(bytes[offset+2]) << 4)
        return Stick(Double(horizontal), Double(vertical))
    }

    mutating func load(_ bytes: [UInt8], side: Side) -> Bool {
        guard bytes.count >= 9 else { return false }
        let groups = [0, 3, 6].map { Self.unpack(bytes, at: $0) }
        let index = side == .left ? 1 : 0
        let origin = groups[index], below = groups[index+1], above = groups[(index+2)%3]
        guard origin.min() > 500, origin.max() < 3600, below.min() > 200, above.min() > 200,
              below.max() < 3500, above.max() < 3500 else { return false }
        center = origin
        low = below
        high = above
        return true
    }

    func normalize(_ point: Stick) -> Stick {
        let delta = point - center
        return Stick(delta.x / (delta.x < 0 ? low.x : high.x), delta.y / (delta.y < 0 ? low.y : high.y))
    }
}

struct Sensors {
    var accelScale = Vector(repeating: 1 / 4096.0)
    var gyroOrigin = Vector.zero
    var gyroScale = Vector(repeating: 0.061)
    var acceleration = Vector.zero
    var velocity = Vector.zero
    var orientation = simd_quatd(real: 1, imag: .zero)
    var peak = 0.0
    var lastSample = -10.0
    var calibrated = false
    private var counter: UInt8?
    private var bias = Vector.zero
    private var stillCount = 0
    var history = [(accel: Vector, gyro: Vector)]()

    mutating func resetPose() {
        orientation = simd_quatd(real: 1, imag: .zero)
        peak = 0
        history.removeAll(keepingCapacity: true)
        stillCount = 0
    }

    private func vector(_ data: [UInt8], _ offset: Int) -> Vector {
        func signed(_ index: Int) -> Double {
            Double(Int16(bitPattern: UInt16(data[index]) | (UInt16(data[index+1]) << 8)))
        }
        return Vector(signed(offset), signed(offset+2), signed(offset+4))
    }

    mutating func calibrate(_ data: [UInt8]) {
        guard data.count >= 24 else { return }
        let acc = vector(data, 6) - vector(data, 0)
        let gyro = vector(data, 18) - vector(data, 12)
        guard acc.min() > 9000, acc.max() < 24000, gyro.min() > 9000, gyro.max() < 21000 else { return }
        accelScale = 4 / acc
        gyroOrigin = vector(data, 12)
        bias = .zero
        stillCount = 0
        for axis in 0..<3 {
            let factors = [816.0 / gyro[axis], 936.0 / gyro[axis]]
            gyroScale[axis] = factors.min { abs($0 - 0.061) < abs($1 - 0.061) } ?? 0.061
        }
        calibrated = true
    }

    mutating func update(_ bytes: [UInt8], side: Side, now: Double) {
        guard bytes.count >= 49, counter != bytes[1], bytes[13..<49].contains(where: { $0 != 0 }) else { return }
        counter = bytes[1]
        lastSample = now
        let sign = side == .left ? 1.0 : -1.0
        func align(_ value: Vector) -> Vector { Vector(-sign * value.y, value.x, sign * value.z) }
        for offset in [13, 25, 37] {
            acceleration = align(vector(bytes, offset) * accelScale)
            let raw = align((vector(bytes, offset+6) - gyroOrigin) * gyroScale)
            if abs(simd_length(acceleration) - 1) < 0.05 && simd_length(raw) < 2.5 {
                stillCount += 1
                if stillCount > 100 { bias += (raw - bias) * 0.005 }
            } else { stillCount = 0 }
            velocity = raw - bias
            let speed = simd_length(velocity)
            peak = max(peak, speed)
            if speed > 1.4 {
                let rotation = simd_quatd(angle: speed * .pi / 180 * 0.005, axis: velocity / speed)
                orientation = (orientation * rotation).normalized
            }
        }
        history.append((acceleration, velocity))
        if history.count > 180 { history.removeFirst() }
    }
}

struct PadData {
    let side: Side
    var name = ""
    var transport = ""
    var connected = false
    var error = ""
    var firmware = ""
    var deviceType: Int?
    var battery: Int?
    var charging = false
    var pressed = Set<String>()
    var tested = Set<String>()
    var stick = Stick.zero
    var scale = StickScale()
    var hasScale = false
    var path = [Stick]()
    var sensors = Sensors()
    var lastPacket = -10.0
    var samplingUntil: Double?
    var center: CenterStats?
    var samples = [Stick]()
    var sampleFailed = false
    var travel = Travel()
    var buzz = Buzz.idle
    var pattern = Pattern.short
    var nfc = "待扫描"
    var tagDetected = false
    var live: Bool { connected && ProcessInfo.processInfo.systemUptime - lastPacket < 1 }
    var hasMotion: Bool { live && ProcessInfo.processInfo.systemUptime - sensors.lastSample < 1 }
    var connection: String { !connected ? "未连接" : live ? "在线" : "等待输入" }
    var charge: String {
        guard let battery else { return "电量未知" }
        return (charging ? "充电中 · " : "") + String(battery) + "%"
    }

    mutating func read(_ report: [UInt8], now: Double) {
        guard report.count >= 3 else { return }
        if report[0] == 0x21 {
            reply(report)
            return
        }
        guard [0x30,0x31].contains(report[0]), report.count >= 49 else { return }
        lastPacket = now
        let level = Int(report[2] >> 5)
        battery = level <= 4 ? level * 25 : nil
        charging = report[2] & 16 != 0
        let left = side == .left
        let faceKeys = left ? ["↓","↑","→","←","SR","SL","L","ZL"] : ["Y","X","B","A","SR","SL","R","ZR"]
        let centerKeys = left ? ["−","","","摇杆","","截图"] : ["","+","摇杆","","HOME",""]
        pressed.removeAll(keepingCapacity: true)
        for (index,key) in faceKeys.enumerated() where report[left ? 5 : 3] & (1 << index) != 0 { pressed.insert(key) }
        for (index,key) in centerKeys.enumerated() where !key.isEmpty && report[4] & (1 << index) != 0 { pressed.insert(key) }
        tested.formUnion(pressed)
        stick = scale.normalize(StickScale.unpack(report, at: left ? 6 : 9))
        if path.last != stick {
            path.append(stick)
            if path.count > 220 { path.removeFirst() }
        }
        travel.record(stick)
        if let end = samplingUntil, now <= end { samples.append(stick) }
        sensors.update(report, side: side, now: now)
    }

    mutating func finishSample(now: Double) {
        guard let end = samplingUntil, now >= end else { return }
        samplingUntil = nil
        center = live ? CenterStats(samples) : nil
        sampleFailed = center == nil
        samples.removeAll(keepingCapacity: true)
    }

    mutating func clearStick() {
        path.removeAll()
        travel = Travel()
        samplingUntil = nil
        center = nil
        sampleFailed = false
        samples.removeAll()
    }

    private mutating func reply(_ report: [UInt8]) {
        guard report.count >= 18, report[13] & 0x80 != 0 else { return }
        if report[14] == 2 {
            firmware = String(report[15]) + "." + String(report[16])
            deviceType = Int(report[17])
        }
        guard report[14] == 16, report.count >= 20 else { return }
        let address = Int(report[15]) + Int(report[16]) * 256
        let count = Int(report[19])
        guard report.count >= 20 + count else { return }
        let bytes = Array(report[20..<(20+count)])
        if address == 0x6020 { sensors.calibrate(bytes) }
        if address == 0x603d && count == 18 {
            let start = side == .left ? 0 : 9
            var next = scale
            if next.load(Array(bytes[start..<(start+9)]), side: side) {
                if next != scale { clearStick() }
                scale = next
                hasScale = true
            }
        }
    }
}
