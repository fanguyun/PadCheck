import GameController
import Combine
import CoreHaptics

final class PadFeedback: ObservableObject {
    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?
    private var trigger: GCDualSenseAdaptiveTrigger?
    @Published private(set) var buzz = Buzz.idle
    @Published private(set) var resistance = Buzz.idle
    private(set) var triggerName = ""
    private var generation = 0
    var running: Bool { engine != nil || trigger != nil }

    func vibrate(_ device: GCController) {
        guard !running else { return }
        guard let output = device.haptics?.createEngine(withLocality:.default) else {
            buzz = .failed
            return
        }
        engine = output
        do {
            let intensity = CHHapticEventParameter(parameterID:.hapticIntensity,value:0.45)
            let event = CHHapticEvent(eventType:.hapticContinuous,parameters:[intensity],relativeTime:0,duration:0.4)
            let pattern = try CHHapticPattern(events:[event],parameters:[])
            try output.start()
            let active = try output.makePlayer(with:pattern)
            player = active
            try active.start(atTime:CHHapticTimeImmediate)
            buzz = .playing
            finish(after:0.5)
        } catch {
            stop()
            buzz = .failed
        }
    }
    func resist(_ pad: GCDualSenseGamepad, left: Bool) {
        guard !running else { return }
        let selected = left ? pad.leftTrigger : pad.rightTrigger
        trigger = selected
        triggerName = left ? "L2" : "R2"
        selected.setModeSlopeFeedback(startPosition:0.3,endPosition:0.85,startStrength:0.15,endStrength:0.25)
        resistance = .playing
        finish(after:3)
    }
    private func finish(after delay: Double) {
        let token = generation
        DispatchQueue.main.asyncAfter(deadline:.now()+delay) { [weak self] in
            guard let self, token == self.generation else { return }
            self.stop(completed:true)
        }
    }
    func confirm(_ felt: Bool, adaptive: Bool) {
        if adaptive && resistance == .waiting { resistance = felt ? .felt : .absent }
        if !adaptive && buzz == .waiting { buzz = felt ? .felt : .absent }
    }
    func stop(completed: Bool = false) {
        generation += 1
        if buzz == .playing { buzz = completed ? .waiting : .cancelled }
        if resistance == .playing { resistance = completed ? .waiting : .cancelled }
        trigger?.setModeOff()
        trigger = nil
        try? player?.stop(atTime:CHHapticTimeImmediate)
        engine?.stop(completionHandler:nil)
        engine = nil
        player = nil
    }
    func reset() {
        stop()
        triggerName = ""
        buzz = .idle
        resistance = .idle
    }
}
