import Foundation
import simd

enum Buzz: String {
    case idle = "待测试", playing = "正在震动", waiting = "请确认是否有震感"
    case felt = "已确认有震感", absent = "未感到震动", cancelled = "已停止", failed = "发送失败"
}

enum Pattern: String, CaseIterable {
    case short = "短震", hit = "碰撞", engine = "发动机", heart = "心跳"

    var pulses: Int {
        switch self {
        case .short: return 33
        case .hit: return 24
        case .engine, .heart: return 100
        }
    }

    func packet(_ index: Int, frequency: Double, intensity: Double) -> [UInt8] {
        let phase = Double(index) / Double(pulses)
        let gain: Double
        let tone: Double
        switch self {
        case .short:
            gain = 1
            tone = frequency
        case .hit:
            gain = pow(1 - phase, 3)
            tone = frequency * (1.6 - phase)
        case .engine:
            gain = 0.8 + 0.2 * sin(phase * 32 * .pi)
            tone = frequency * (0.65 + phase)
        case .heart:
            let beat = index % 50
            gain = beat < 6 ? 1 : (12..<17).contains(beat) ? 0.65 : 0
            tone = frequency
        }
        return Reports.rumble(frequency: tone, intensity: intensity * gain)
    }
}

struct Travel {
    private var radii = Array(repeating: 0.0, count: 36)
    var covered: Int { radii.filter { $0 > 0 }.count }
    var coverage: String { "\(covered) / \(radii.count)" }
    var maximum: Double? { radii.max().flatMap { $0 > 0 ? $0 : nil } }
    var radialError: Double? {
        guard covered == radii.count else { return nil }
        return radii.reduce(0) { $0 + abs($1 - 1) } / Double(radii.count)
    }

    mutating func record(_ point: Stick) {
        let radius = simd_length(point)
        guard radius >= 0.6 else { return }
        let turn = (atan2(point.y, point.x) + .pi) / (2 * .pi)
        let index = Int(turn * Double(radii.count)) % radii.count
        radii[index] = max(radii[index], radius)
    }
}

struct CenterStats {
    let mean: Double
    let peak: Double
    let jitter: Double

    init?(_ samples: [Stick]) {
        guard samples.count >= 20 else { return nil }
        let count = Double(samples.count)
        let origin = samples.reduce(Stick.zero, +) / count
        let offsets = samples.map { simd_length($0) }
        mean = offsets.reduce(0, +) / count
        peak = offsets.max() ?? 0
        jitter = sqrt(samples.reduce(0) { $0 + simd_length_squared($1 - origin) } / count)
    }
}

func percent(_ value: Double?) -> String {
    value.map { String(format: "%.1f%%", $0 * 100) } ?? "待测"
}
