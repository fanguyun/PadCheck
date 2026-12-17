import Foundation
import Combine
import GameController
import simd

enum LayoutKind {
    case playStation, xbox, nintendo, standard

    var face: [String] {
        switch self {
        case .playStation: return ["×","○","□","△"]
        case .nintendo: return ["B","A","Y","X"]
        default: return ["A","B","X","Y"]
        }
    }
}

struct AxisReading {
    var position = Stick.zero
    var trail = [Stick]()
    var travel = Travel()
    var center: CenterStats?
    var samples = [Stick]()
    var trigger = 0.0
    var peak: Double?
    var deadZone = 0.08
    var output: Stick { simd_length(position) <= deadZone ? .zero : position }

    mutating func read(_ point: Stick, pressure: Double) {
        position = point
        if trail.last != point {
            trail.append(point)
            if trail.count > 220 { trail.removeFirst() }
            travel.record(point)
        }
        trigger = pressure
        if pressure > 0 { peak = max(pressure,peak ?? 0) }
    }
}

final class GamepadSession: Identifiable, ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    let id = UUID()
    let device: GCController
    let profile: GCExtendedGamepad
    let name: String
    let kind: LayoutKind
    let controls: [(String,GCControllerButtonInput)]
    let feedback = PadFeedback()
    private(set) var left = AxisReading()
    private(set) var right = AxisReading()
    private(set) var pressed = Set<String>()
    private(set) var tested = Set<String>()
    private(set) var until: Double?
    private(set) var rate = 0
    private(set) var peakRate = 0
    private var events = 0
    private var changed = true
    private var intervalStart = ProcessInfo.processInfo.systemUptime
    private var lastEvent = -1.0
    private(set) var touched = false

    init(device: GCController, profile: GCExtendedGamepad) {
        self.device = device
        self.profile = profile
        name = device.vendorName ?? device.productCategory
        let model = (name + " " + device.productCategory).lowercased()
        if profile is GCDualSenseGamepad || profile is GCDualShockGamepad { kind = .playStation }
        else if model.contains("xbox") { kind = .xbox }
        else if model.contains("nintendo") || model.contains("switch") || model.contains("joy-con") { kind = .nintendo }
        else { kind = .standard }
        let face = kind.face
        let shoulders = kind == .playStation ? ["L1","R1","L2","R2"] :
            kind == .nintendo ? ["L","R","ZL","ZR"] : ["LB","RB","LT","RT"]
        let buttons: [(String,GCControllerButtonInput?)] = [
            (face[0],profile.buttonA),(face[1],profile.buttonB),(face[2],profile.buttonX),(face[3],profile.buttonY),
            ("↑",profile.dpad.up),("↓",profile.dpad.down),("←",profile.dpad.left),("→",profile.dpad.right),
            (shoulders[0],profile.leftShoulder),(shoulders[1],profile.rightShoulder),
            (shoulders[2],profile.leftTrigger),(shoulders[3],profile.rightTrigger),
            ("L3",profile.leftThumbstickButton),("R3",profile.rightThumbstickButton),
            ("菜单",profile.buttonMenu),("选项",profile.buttonOptions),("主页",profile.buttonHome),
            ("触控板",(profile as? GCDualSenseGamepad)?.touchpadButton ?? (profile as? GCDualShockGamepad)?.touchpadButton)
        ]
        controls = buttons.compactMap { label, button in button.map { (label,$0) } }
        device.handlerQueue = .main
        profile.valueChangedHandler = { [weak self] input, _ in
            guard let self else { return }
            if input.lastEventTimestamp != self.lastEvent {
                self.events += 1
                self.lastEvent = input.lastEventTimestamp
            }
            self.capture()
        }
        capture()
    }

    var battery: String? {
        guard let battery = device.battery, (0...1).contains(battery.batteryLevel) else { return nil }
        return "\(Int((battery.batteryLevel * 100).rounded()))%" + (battery.batteryState == .charging ? " · 充电中" : "")
    }
    var touch: [Stick] {
        if let pad = profile as? GCDualSenseGamepad { return [point(pad.touchpadPrimary),point(pad.touchpadSecondary)] }
        if let pad = profile as? GCDualShockGamepad { return [point(pad.touchpadPrimary),point(pad.touchpadSecondary)] }
        return []
    }
    private func point(_ input: GCControllerDirectionPad) -> Stick {
        Stick(Double(input.xAxis.value),Double(input.yAxis.value))
    }
    private func capture() {
        changed = true
        pressed = Set(controls.compactMap { $0.1.isPressed ? $0.0 : nil })
        tested.formUnion(pressed)
        left.read(point(profile.leftThumbstick),pressure:Double(profile.leftTrigger.value))
        right.read(point(profile.rightThumbstick),pressure:Double(profile.rightTrigger.value))
        if touch.contains(where:{ $0 != .zero }) { touched = true }
    }
    func tick(_ now: Double) {
        let elapsed = now - intervalStart
        if changed || elapsed >= 1 || until != nil || feedback.running {
            objectWillChange.send()
            changed = false
        }
        if elapsed >= 1 {
            rate = Int((Double(events)/elapsed).rounded())
            peakRate = max(peakRate,rate)
            intervalStart = now
            events = 0
        }
        guard let end = until else { return }
        if now < end {
            left.samples.append(left.position)
            right.samples.append(right.position)
        } else {
            left.center = CenterStats(left.samples)
            right.center = CenterStats(right.samples)
            until = nil
        }
    }
    func setZone(_ value: Double) {
        objectWillChange.send()
        left.deadZone = value
        right.deadZone = value
    }
    func sample() {
        objectWillChange.send()
        left.samples.removeAll()
        right.samples.removeAll()
        left.center = nil
        right.center = nil
        until = ProcessInfo.processInfo.systemUptime + 3
    }
    func reset() {
        objectWillChange.send()
        feedback.reset()
        until = nil
        left = AxisReading()
        right = AxisReading()
        tested.removeAll()
        touched = false
        rate = 0
        peakRate = 0
        events = 0
        intervalStart = ProcessInfo.processInfo.systemUptime
        capture()
    }
    func disconnect() {
        profile.valueChangedHandler = nil
        feedback.stop()
    }
}
