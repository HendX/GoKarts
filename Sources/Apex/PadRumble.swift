import CoreHaptics
import GameController
import RacingCore

/// One instance per player. Use two independent outputs only when both grips are addressable.
final class PadRumble {
    private let history: DiagnosticHistory
    init(history: DiagnosticHistory) { self.history = history }

    private var controller: GCController?
    private var motors: [GripMotor] = []
    private var sharedOnly = false
    private var retryAfter = 0.0

    static func localities(_ supported: Set<GCHapticsLocality>, sharedOnly: Bool = false) -> [GCHapticsLocality] {
        if !sharedOnly, supported.contains(.leftHandle), supported.contains(.rightHandle) {
            return [.leftHandle,.rightHandle]
        }
        return [supported.contains(.handles) ? .handles : .default]
    }

    // A road block may be scheduled to start *after* pause. Cancel removes
    // pending starts as well as stopping current playback on this grip.
    static func cancelPlayers(textures: inout [CHHapticPatternPlayer], taps: inout [Int:CHHapticPatternPlayer]) {
        func silence(_ player: CHHapticPatternPlayer) {
            // Cancellation is asynchronous. Silence active output even when
            // cancel succeeds, and explicitly stop before clearing future starts.
            player.isMuted = true
            try? player.stop(atTime:CHHapticTimeImmediate)
            try? player.cancel()
        }
        for player in textures { silence(player) }
        for player in taps.values { silence(player) }
        textures.removeAll()
        taps.removeAll()
    }

    // Only reuse active driving grips. Never start an engine on a menu or
    // schedule a delayed pulse that could outlive a pause.
    func recordTap(_ strength: RumbleStrength) {
        guard strength != .off else { return }
        for motor in motors where motor.state == .ready { try? motor.playTap(0.25*strength.gain) }
    }

    private func closeMotors() {
        for motor in motors { motor.close() }
        motors.removeAll()
    }

    func disconnect() {
        guard controller != nil else { return }
        closeMotors()
        controller = nil
        sharedOnly = false
        retryAfter = 0
    }

    func update(controller device: GCController?, drive: Drive?, strength: RumbleStrength, dt: Float, time: Double) {
        guard let device, let drive, strength != .off else { disconnect(); return }
        if controller !== device { disconnect(); controller = device }
        guard let haptics = device.haptics else { disconnect(); return }
        if drive.pose.speed <= 0.12 || dt <= 0 {
            for motor in motors { motor.rest() }
            return
        }
        if motors.contains(where:{ $0.state == .unavailable || $0.state == .interrupted }) {
            if motors.count == 2 && motors.contains(where:{ $0.state == .unavailable }) { sharedOnly = true }
            closeMotors()
        }
        if motors.isEmpty {
            guard time >= retryAfter else { return }
            retryAfter = time+0.5
            let routes = Self.localities(haptics.supportedLocalities,sharedOnly:sharedOnly)
            for route in routes {
                guard let motor = GripMotor(haptics,locality:route,history:history) else {
                    if routes.count == 2 { sharedOnly = true }
                    closeMotors()
                    return
                }
                motors.append(motor)
            }
        }
        let feel = DrivingRumble(drive)
        for motor in motors {
            motor.update(feel.grip(motor.locality),speed:drive.inReverse ? -drive.pose.speed : drive.pose.speed,
                         travel:drive.motion.wheelTravel,strength:strength,dt:dt,time:time)
        }
    }
}

private final class GripMotor {
    enum State { case starting, ready, unavailable, interrupted }
    let locality: GCHapticsLocality
    private(set) var state = State.starting
    private let history: DiagnosticHistory
    private let engine: CHHapticEngine
    private var texturePlayers: [CHHapticPatternPlayer] = []
    private var nextTexture = 0.0
    private var taps: [Int:CHHapticPatternPlayer] = [:]
    private var ridges = KerbPulseTrain()

    init?(_ haptics: GCDeviceHaptics, locality: GCHapticsLocality, history: DiagnosticHistory) {
        guard let engine = haptics.createEngine(withLocality:locality) else { return nil }
        self.history = history
        self.engine = engine
        self.locality = locality
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = true
        let interrupted = { [weak self] in
            DispatchQueue.main.async { self?.state = .interrupted }
        }
        engine.resetHandler = interrupted
        engine.stoppedHandler = { _ in interrupted() }
        engine.start { [weak self] error in
            DispatchQueue.main.async {
                guard let self, self.state == .starting else { return }
                self.state = error == nil ? .ready : .unavailable
            }
        }
    }

    func rest() {
        PadRumble.cancelPlayers(textures:&texturePlayers,taps:&taps)
        nextTexture = 0
        ridges = KerbPulseTrain()
    }

    func close() {
        let route = locality.rawValue
        let draining = !texturePlayers.isEmpty || !taps.isEmpty
        state = .interrupted
        engine.isMutedForHaptics = true
        history.record("Rumble \(route) muted · \(texturePlayers.count) road, \(taps.count) tap players")
        rest()

        // Keep this muted engine alive past the last queued block so teardown
        // cannot race its final silent controller update. A quick resume uses
        // a different engine and cannot be stopped by this callback.
        func shutdown(_ engine: CHHapticEngine, _ history: DiagnosticHistory) {
            engine.stop { [engine] error in
                history.record("Rumble \(route) stop · \(error?.localizedDescription ?? "complete")")
                if error != nil { engine.stop(completionHandler:nil) }
            }
        }
        if draining {
            DispatchQueue.main.asyncAfter(deadline:.now()+RoadHapticBlock.duration+0.06) { [engine,history] in
                shutdown(engine,history)
            }
        } else {
            shutdown(engine,history)
        }
    }

    func update(_ feel: GripRumble, speed: Float, travel: Float, strength: RumbleStrength, dt: Float, time: Double) {
        guard state == .ready else { return }
        do {
            let now = engine.currentTime
            if nextTexture <= now+0.04 {
                // Schedule adjoining blocks on the controller clock. On a missed
                // frame, start from the current contact rather than replaying it.
                let start = max(nextTexture,now+0.003)
                let lead = start-now
                let events = RoadHapticBlock.events(feel,strength:strength,speed:speed,
                                                    travel:travel+speed*Float(lead),time:time+lead)
                if !events.isEmpty {
                    let player = try engine.makePlayer(with:CHHapticPattern(events:events,parameters:[]))
                    try player.start(atTime:start)
                    // At most one playing block and one queued block need to be retained.
                    if texturePlayers.count == 2 { texturePlayers.removeFirst() }
                    texturePlayers.append(player)
                }
                nextTexture = start+RoadHapticBlock.duration
            }
            if let tap = ridges.next(contact:feel.kerb,speed:abs(speed),dt:dt) {
                try playTap(min(0.84,tap*strength.gain))
            }
        } catch {
            rest()
            state = .unavailable
        }
    }

    fileprivate func playTap(_ strength: Float) throws {
        let level = max(1,Int((strength*16).rounded()))
        if taps[level] == nil {
            let ridge = CHHapticEvent(eventType:.hapticContinuous,parameters:[
                .init(parameterID:.hapticIntensity,value:Float(level)/16),
                .init(parameterID:.hapticSharpness,value:0.48)
            ],relativeTime:0,duration:0.032)
            taps[level] = try engine.makePlayer(with:CHHapticPattern(events:[ridge],parameters:[]))
        }
        try taps[level]?.start(atTime:CHHapticTimeImmediate)
    }
}


/// Short events carry their intensity directly, as the kerb taps do. Adjacent
/// equal samples share one continuous event, so steady pavement has no gaps.
enum RoadHapticBlock {
    static let duration = 0.10
    static func events(_ feel: GripRumble, strength: RumbleStrength, speed: Float,
                       travel: Float, time: Double) -> [CHHapticEvent] {
        let count = 8, step = duration/Double(count)
        var events: [CHHapticEvent] = []
        var previousLevel = 0, first = 0
        for i in 0...count {
            let offset = (Double(i)+0.5)*step
            let value = feel.vibration(metres:travel+speed*Float(offset),seconds:time+offset)
            let level = i == count ? 0 : Int((min(0.97*(1-0.75*feel.kerb),value*strength.gain)*32).rounded())
            if previousLevel != level {
                if previousLevel > 0 {
                    events.append(CHHapticEvent(eventType:.hapticContinuous,parameters:[
                        .init(parameterID:.hapticIntensity,value:Float(previousLevel)/32),
                        .init(parameterID:.hapticSharpness,value:0.45)
                    ],relativeTime:Double(first)*step,duration:Double(i-first)*step))
                }
                first = i
                previousLevel = level
            }
        }
        return events
    }
}
