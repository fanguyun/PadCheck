import Foundation
import simd
import IOKit.hid
import GameController
import SwiftUI

final class Link {
    let device: IOHIDDevice
    let outgoing = DispatchQueue(label: "local.joycheck.output")
    var sequence: UInt8 = 0
    var busyUntil = 0.0
    var scanning = false
    var buzzing = false
    var generation = 0
    var failure: ((IOReturn) -> Void)?

    init(_ device: IOHIDDevice) { self.device = device }

    func send(_ report: [UInt8]) {
        var bytes = report
        bytes[1] = sequence
        sequence = (sequence + 1) & 15
        let packet = bytes
        let token = generation
        outgoing.async { [self] in
            let result = packet.withUnsafeBufferPointer { buffer in
                IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, CFIndex(packet[0]), buffer.baseAddress!, packet.count)
            }
            if result != kIOReturnSuccess {
                DispatchQueue.main.async { [weak self] in
                    guard let self, token == self.generation else { return }
                    self.failure?(result)
                }
            }
        }
    }

    func after(_ delay: Double, _ block: @escaping (Link) -> Void) {
        let token = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, token == self.generation else { return }
            block(self)
        }
    }

    func initialize() {
        generation += 1
        busyUntil = ProcessInfo.processInfo.systemUptime + 0.6
        for (index, report) in Reports.setup.enumerated() {
            after(Double(index) * 0.10) { $0.send(report) }
        }
    }

    func stop() {
        generation += 1
        if buzzing {
            let neutral = Reports.rumble(frequency: 160, intensity: 0)
            send(neutral)
            after(0.015) { $0.send(neutral) }
            after(0.030) { $0.send(neutral) }
            buzzing = false
        }
        if scanning {
            send(Reports.poll(2))
            send(Reports.command(0x22,[0]))
            send(Reports.command(3,[0x30]))
            scanning = false
        }
    }
}

final class Hub: ObservableObject {
    private var links = [Side:Link]()
    private var readings = [Side:PadData]()
    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
    private var heartbeat: Timer?
    private var dirty = false
    private(set) var error = ""
    private(set) var gamepads = 0
    private(set) var sessions = [GamepadSession]()
    var now: Double { ProcessInfo.processInfo.systemUptime }

    init() {
        let devices = Side.allCases.map { ["VendorID":0x057e, "ProductID":$0.product] }
        IOHIDManagerSetDeviceMatchingMultiple(manager, devices as CFArray)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            guard let context else { return }
            Unmanaged<Hub>.fromOpaque(context).takeUnretainedValue().attach(device)
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            guard let context else { return }
            Unmanaged<Hub>.fromOpaque(context).takeUnretainedValue().detach(device)
        }, context)
        IOHIDManagerRegisterInputReportCallback(manager, { context, result, sender, _, _, bytes, length in
            guard let context, result == kIOReturnSuccess, let sender, length > 0, length <= 1024 else { return }
            let hub = Unmanaged<Hub>.fromOpaque(context).takeUnretainedValue()
            let device = Unmanaged<IOHIDDevice>.fromOpaque(sender).takeUnretainedValue()
            hub.receive(device, Array(UnsafeBufferPointer(start: bytes, count: length)))
        }, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(manager, 0)
        if result != kIOReturnSuccess { error = String(format: "无法访问 HID 设备 · 0x%08X", result) }
        var lastCheck = 0.0
        heartbeat = Timer(timeInterval: 1.0/30, repeats: true) { [weak self] _ in
            guard let self else { return }
            let time = self.now
            if time - lastCheck > 0.5 {
                self.refreshControllers()
                lastCheck = time
                self.dirty = true
            }
            for session in self.sessions { session.tick(time) }
            guard self.dirty else { return }
            for side in Side.allCases { self.readings[side]?.finishSample(now: time) }
            self.dirty = false
            self.objectWillChange.send()
        }
        RunLoop.main.add(heartbeat!, forMode: .common)
    }

    private func refreshControllers() {
        let connected = GCController.controllers()
        gamepads = connected.count
        sessions.removeAll { session in
            guard !connected.contains(where:{ $0 === session.device }) else { return false }
            session.disconnect()
            return true
        }
        for device in connected where !sessions.contains(where:{ $0.device === device }) {
            guard let profile = device.extendedGamepad else { continue }
            sessions.append(GamepadSession(device:device,profile:profile))
        }
    }

    func pad(_ side: Side) -> PadData { readings[side] ?? PadData(side: side) }
    func ready(_ side: Side) -> Bool {
        guard let link = links[side] else { return false }
        return !link.scanning && !link.buzzing && now > link.busyUntil
    }
    func scanning() -> Bool { links[.right]?.scanning == true }
    func buzzing(_ side: Side) -> Bool { links[side]?.buzzing == true }

    private func attach(_ device: IOHIDDevice) {
        let product = IOHIDDeviceGetProperty(device, "ProductID" as CFString) as? Int
        guard let side = Side.allCases.first(where: { $0.product == product }), links[side] == nil else { return }
        let link = Link(device)
        links[side] = link
        link.failure = { [weak self, weak link] result in
            guard let self, let link, self.links[side] === link else { return }
            self.readings[side]?.error = String(format: "手柄通信错误 · 0x%08X", result)
            if link.buzzing { self.readings[side]?.buzz = .failed }
            if link.scanning { self.readings[side]?.nfc = "传输失败，请检查连接" }
            link.stop()
            self.dirty = true
        }
        var state = PadData(side: side)
        state.name = IOHIDDeviceGetProperty(device, "Product" as CFString) as? String ?? "Joy-Con"
        state.transport = IOHIDDeviceGetProperty(device, "Transport" as CFString) as? String ?? "HID"
        state.connected = true
        readings[side] = state
        dirty = true
        link.initialize()
    }

    private func detach(_ device: IOHIDDevice) {
        guard let side = links.first(where: { CFEqual($0.value.device, device) })?.key else { return }
        links.removeValue(forKey: side)?.stop()
        readings[side] = nil
        dirty = true
    }

    private func receive(_ device: IOHIDDevice, _ bytes: [UInt8]) {
        guard let side = links.first(where: { CFEqual($0.value.device, device) })?.key else { return }
        readings[side]?.read(bytes, now: now)
        if side == .right, let link = links[side], link.scanning {
            if let tag = Reports.tagInfo(bytes) {
                readings[side]?.nfc = tag
                readings[side]?.tagDetected = true
                link.stop()
            } else if bytes.count > 56 && bytes[0] == 0x31 && bytes[49] == 0x2a && bytes[51] == 5 {
                readings[side]?.nfc = "读卡模块有响应 · 请贴近标签"
            }
        }
        dirty = true
    }

    func reset(_ side: Side) {
        cancelOutput(side)
        readings[side]?.tested.removeAll()
        readings[side]?.clearStick()
        readings[side]?.buzz = .idle
        readings[side]?.nfc = "待扫描"
        readings[side]?.tagDetected = false
        resetPose(side)
    }

    func cancelOutput(_ side: Side) {
        if buzzing(side) || (side == .right && scanning()) { stop(side) }
    }

    func clearTravel(_ side: Side) {
        readings[side]?.travel = Travel()
        readings[side]?.path.removeAll()
        dirty = true
    }

    func resetPose(_ side: Side) {
        readings[side]?.sensors.resetPose()
        dirty = true
    }

    func sample(_ side: Side) {
        guard pad(side).live, pad(side).samplingUntil == nil else { return }
        readings[side]?.samples.removeAll()
        readings[side]?.center = nil
        readings[side]?.sampleFailed = false
        let deadline = now + 3
        readings[side]?.samplingUntil = deadline
    }

    func retry(_ side: Side) {
        guard ready(side) else { return }
        readings[side]?.error = ""
        links[side]?.initialize()
    }

    func vibrate(_ side: Side, frequency: Double, intensity: Double, pattern: Pattern) {
        guard let link = links[side], ready(side) else { return }
        readings[side]?.buzz = .playing
        readings[side]?.pattern = pattern
        dirty = true
        readings[side]?.error = ""
        link.buzzing = true
        link.send(Reports.command(0x48,[1]))
        for pulse in 0..<pattern.pulses {
            let effect = pattern.packet(pulse, frequency: frequency, intensity: intensity)
            link.after(0.09 + 0.015 * Double(pulse)) { $0.send(effect) }
        }
        link.after(0.09 + 0.015 * Double(pattern.pulses)) { [weak self] session in
            session.stop()
            self?.readings[side]?.buzz = .waiting
            self?.dirty = true
        }
    }

    func confirm(_ side: Side, felt: Bool) {
        guard pad(side).buzz == .waiting else { return }
        readings[side]?.buzz = felt ? .felt : .absent
        dirty = true
    }

    func scan() {
        guard let link = links[.right], ready(.right) else { return }
        readings[.right]?.tagDetected = false
        dirty = true
        readings[.right]?.nfc = "等待右手柄读卡模块响应…"
        readings[.right]?.error = ""
        link.scanning = true
        let sequence = [Reports.command(3,[0x31]), Reports.command(0x22,[1]),
                        Reports.command(1,id:0x11), Reports.nfcMode, Reports.command(1,id:0x11), Reports.poll(4)]
        for (step, report) in sequence.enumerated() {
            link.after(Double(step) * 0.18) { $0.send(report) }
        }
        for attempt in 0..<50 {
            link.after(1.2 + Double(attempt) * 0.20) { $0.send(Reports.poll(1)) }
        }
        link.after(11.4) { [weak self] session in
            let responded = self?.readings[.right]?.nfc.hasPrefix("读卡模块") == true
            self?.readings[.right]?.nfc = responded ? "模块已响应，未读到标签" : "未收到 NFC 回应 · 结果未确定"
            session.stop()
        }
    }

    func stop(_ side: Side) {
        guard let link = links[side] else { return }
        if link.scanning { readings[side]?.nfc = "扫描已取消" }
        if link.buzzing { readings[side]?.buzz = .cancelled }
        link.stop()
        dirty = true
    }

    func shutdown() {
        heartbeat?.invalidate()
        for session in sessions { session.disconnect() }
        for link in links.values { link.stop() }
        for link in links.values { link.outgoing.sync {} }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(manager, 0)
    }
}
