import Foundation
import Observation
import IOKit.hid
import RacingCore

protocol EffectTransport {
    func output(_ data: [UInt8]) throws
    func allocate(_ request: [UInt8], query: [UInt8]) throws -> [UInt8]
}

struct R3Transport: EffectTransport {
    let device: IOHIDDevice

    private func send(_ bytes: [UInt8], _ type: IOHIDReportType) throws {
        let status = IOHIDDeviceSetReport(device,type,Int(bytes[0]),bytes,bytes.count)
        guard status == kIOReturnSuccess else {
            throw FeedbackError(String(format:"USB report %d failed (0x%08X).",bytes[0],status))
        }
    }
    func output(_ data: [UInt8]) throws { try send(data,kIOHIDReportTypeOutput) }
    func allocate(_ request: [UInt8], query: [UInt8]) throws -> [UInt8] {
        try send(request,kIOHIDReportTypeFeature)
        var bytes = query, count = bytes.count
        let status = IOHIDDeviceGetReport(device,kIOHIDReportTypeFeature,Int(query[0]),&bytes,&count)
        guard status == kIOReturnSuccess, count == query.count else {
            throw FeedbackError(String(format:"Failed to read effect slot (0x%08X).",status))
        }
        return bytes
    }
}

// Confined to the serial USB queue. Own exactly one allocated effect. Never
// reset the wheel, change its global gain, or stop other apps' effects.
final class WheelEffect {
    let pid: WheelPID
    let link: EffectTransport
    private var slot: Int?
    private var positive: Bool?
    private var started = false

    init(_ pid: WheelPID, _ link: EffectTransport) {
        self.pid = pid
        self.link = link
    }

    func prepare(fresh: () -> Bool = { true }) throws {
        guard slot == nil else { return }
        let expired = FeedbackError("USB setup cancelled or timed out.")
        guard fresh() else { throw expired }
        let reply = try link.allocate(pid.request(),query:pid.loadQuery)
        let id = try pid.block(from:reply)
        slot = id
        guard fresh() else { throw expired }
        try link.output(pid.configure(id,positive:true))
        positive = true
        try link.output(pid.magnitude(id,0))
        guard fresh() else { throw expired }
        try link.output(pid.enable())
    }
    @discardableResult
    func apply(_ value: Float, fresh: () -> Bool) throws -> Float {
        guard let id = slot else { throw FeedbackError("Wheel effect unavailable.") }
        guard value.isFinite else { throw FeedbackError("Invalid force sample.") }
        guard abs(value) >= 0.001, fresh() else { try stop(); return 0 }
        if positive != (value > 0) {
            try stop()
            try link.output(pid.configure(id,positive:value > 0))
            positive = value > 0
        }
        started = true
        try link.output(pid.magnitude(id,value))
        guard fresh() else { try stop(); return 0 }
        try link.output(pid.play(id,true))
        return clamp(value,-SteeringFeedback.limit,SteeringFeedback.limit)
    }
    func stop() throws {
        guard let id = slot, started else { return }
        // Try both commands even if one fails.
        let zero = Result { try link.output(pid.magnitude(id,0)) }
        try link.output(pid.play(id,false))
        try zero.get()
        started = false
    }
    func close() {
        guard let id = slot else { return }
        try? stop()
        try? link.output(pid.release(id))
        slot = nil
        started = false
        positive = nil
    }
}

@Observable final class WheelFeedback {
    enum State { case unavailable, ready, testing, direction, armed, failed }
    private(set) var state = State.unavailable
    private(set) var message = "Map the R3 steering axis to check compatibility."
    let history: DiagnosticHistory
    @ObservationIgnored private(set) var requested: Float = 0
    @ObservationIgnored private(set) var lastSent: Float = 0
    @ObservationIgnored private var writes = 0
    @ObservationIgnored private var skipped = 0
    @ObservationIgnored private var expired = 0
    var diagnosticSummary: String {
        String(format:"limit %.0f%% · parked %@ · last requested %+.1f%% · last acknowledged %+.1f%% · peak %d%% · acknowledged %d · busy skips %d · expired %d",
               strength*100,String(parked),requested*100,lastSent*100,peakOutputPercent,writes,skipped,expired)
    }
    private let storage: UserDefaults?
    var centreWeight: Float = 0.65 {
        didSet { storage?.set(centreWeight,forKey:"apex.r3CentreWeight") }
    }
    var allSpeedBoost = SteeringFeedback.defaultAllSpeedBoost {
        didSet { storage?.set(allSpeedBoost,forKey:"apex.r3AllSpeedBoost") }
    }
    var lowSpeedBoost = SteeringFeedback.defaultLowSpeedBoost {
        didSet { storage?.set(lowSpeedBoost,forKey:"apex.r3LowSpeedBoost") }
    }
    var strength: Float = 0.06 {
        didSet { storage?.set(strength,forKey:"apex.r3ForceLimit") }
    }
    private(set) var peakOutputPercent = 0
    @ObservationIgnored private var confirmationKey: String?
    @ObservationIgnored private var polarity: Float = 1
    @ObservationIgnored private var feel = SteeringFeedback()
    @ObservationIgnored private let queue = DispatchQueue(label:"Apex.R3.output",qos:.userInteractive)
    @ObservationIgnored private var effect: WheelEffect?
    @ObservationIgnored private var busy = false
    @ObservationIgnored private var parked = false
    @ObservationIgnored private var sending = false
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private let lock = NSLock()

    init(storage: UserDefaults? = nil, history: DiagnosticHistory = DiagnosticHistory()) {
        self.history = history
        self.storage = storage
        if let value = storage?.object(forKey:"apex.r3AllSpeedBoost") as? NSNumber, value.floatValue.isFinite {
            allSpeedBoost = clamp(value.floatValue)
        }
        if let value = storage?.object(forKey:"apex.r3LowSpeedBoost") as? NSNumber, value.floatValue.isFinite {
            lowSpeedBoost = clamp(value.floatValue,0,SteeringFeedback.lowSpeedBoostRange.upperBound)
        }
        if let value = storage?.object(forKey:"apex.r3CentreWeight") as? NSNumber, value.floatValue.isFinite {
            centreWeight = clamp(value.floatValue)
        }
        if let value = storage?.object(forKey:"apex.r3ForceLimit") as? NSNumber, value.floatValue.isFinite {
            strength = clamp(value.floatValue,0.01,SteeringFeedback.limit)
        }
    }

    private func invalidate() {
        lock.withLock { generation &+= 1 }
        busy = false
    }
    private func current(_ token: Int) -> Bool { lock.withLock { generation == token } }

    func bind(_ layout: WheelPID, link: EffectTransport, steering: WheelAxisID, direction: Float) {
        unbind()
        effect = WheelEffect(layout,link)
        history.record("R3 bound")
        let key = steering.feedbackPreferenceKey(direction:direction)
        confirmationKey = key
        if let right = storage?.object(forKey:key) as? Bool {
            polarity = right ? 1 : -1
            state = .armed
            parked = true
            message = "Saved feedback restored. Enabled while driving."
            history.record("FFB restored · pulse "+(right ? "right" : "left"))
            return
        }
        state = .ready
        message = "R3 detected. Test direction before enabling feedback."
    }
    // Keep the device open until stop and release have run on the USB queue.
    func finish(using manager: IOHIDManager) {
        queue.async { IOHIDManagerClose(manager,0) }
    }
    func unbind(_ reason: String = "Map the R3 steering axis to check compatibility.") {
        if effect != nil { history.record("R3 unbound") }
        stopEffect()
        effect = nil
        confirmationKey = nil
        peakOutputPercent = 0
        state = .unavailable
        message = reason
    }
    func disable() {
        if let confirmationKey { storage?.removeObject(forKey:confirmationKey) }
        if state == .armed { history.record("FFB switched off") }
        stopEffect()
    }
    private func stopEffect() {
        invalidate()
        feel = SteeringFeedback()
        parked = false
        if let effect {
            queue.async { effect.close() }
            state = .ready
            message = "Feedback off. Test direction to enable."
        }
        sending = false
    }
    private func fail(_ error: Error) {
        stopEffect()
        history.record("FFB error · "+error.localizedDescription)
        state = .failed
        message = "Feedback off. "+error.localizedDescription
    }

    // One explicit short pulse. A successful USB write does not establish
    // which direction the physical wheel moved, or whether it moved at all.
    func test(atRest: Bool) {
        guard atRest, state == .ready, let effect else { return }
        history.record("FFB direction test")
        state = .testing
        message = "Testing at 3%…"
        let token = generation, deadline = DispatchTime.now()+0.5
        queue.async { [weak self] in
            guard self?.current(token) == true else { return }
            do {
                let fresh = { [weak self] in self?.current(token) == true && DispatchTime.now() < deadline }
                try effect.prepare(fresh:fresh)
                try effect.apply(0.03,fresh:fresh)
                guard fresh() else { throw FeedbackError("Test pulse cancelled or timed out.") }
                self?.queue.asyncAfter(deadline:.now()+0.07) { [weak self] in
                    guard self?.current(token) == true else { return }
                    let result = Result { try effect.stop() }
                    DispatchQueue.main.async { [weak self] in
                        guard let self, current(token) else { return }
                        do {
                            try result.get()
                            state = .direction
                            message = "Which way did the wheel pull? Choose the direction to enable."
                        } catch { fail(error) }
                    }
                }
            } catch {
                effect.close()
                DispatchQueue.main.async { [weak self] in
                    if self?.current(token) == true { self?.fail(error) }
                }
            }
        }
    }
    func confirm(right: Bool, atRest: Bool) {
        guard state == .direction, atRest else { return }
        polarity = right ? 1 : -1
        if let confirmationKey { storage?.set(right,forKey:confirmationKey) }
        history.record("FFB confirmed · pulse "+(right ? "right" : "left"))
        state = .armed
        parked = false
        peakOutputPercent = 0
        message = "Enabled while driving."
    }
    func suspend(_ reason: String = "paused") {
        if state == .testing || state == .direction { stopEffect(); return }
        guard state == .armed, !parked, let effect else { return }
        invalidate()
        feel = SteeringFeedback()
        sending = false
        history.record("FFB parked · "+reason)
        parked = true
        // The base may discard an idle effect. Release our slot while parked
        // and allocate a fresh one on the first live steering sample.
        queue.async { effect.close() }
    }
    private func stopDrivingOutput() {
        guard sending, let effect else { return }
        invalidate()
        sending = false
        let token = generation
        queue.async { [weak self] in
            do { try effect.stop() }
            catch {
                effect.close()
                DispatchQueue.main.async { [weak self] in
                    if self?.current(token) == true { self?.fail(error) }
                }
            }
        }
    }

    func update(_ drive: Drive, steering: Float, dt: Float) {
        guard state == .armed, let effect else { return }
        let value = polarity*feel.update(drive:drive,wheel:steering,strength:strength,centreWeight:centreWeight,
                                        allSpeedBoost:allSpeedBoost,lowSpeedBoost:lowSpeedBoost,dt:dt)
        requested = value
        // A ripple passes through zero twice each cycle. Stop the motor at
        // zero while preserving phase for the opposite half of the pulse.
        guard abs(value) >= 0.001 else { stopDrivingOutput(); return }
        // Never build a backlog of torque samples if HID writes stall.
        guard !busy else { skipped += 1; return }
        if parked { history.record("FFB resuming on live input") }
        parked = false
        busy = true
        sending = true
        let token = generation, deadline = DispatchTime.now()+0.05
        queue.async { [weak self] in
            guard self?.current(token) == true else { return }
            let result = Result {
                try effect.prepare { self?.current(token) == true }
                return try effect.apply(value) { self?.current(token) == true && DispatchTime.now() < deadline }
            }
            if case .failure = result { effect.close() }
            DispatchQueue.main.async { [weak self] in
                guard let self, current(token) else { return }
                busy = false
                switch result {
                case .success(let sent):
                    lastSent = sent
                    if sent == 0 { expired += 1 } else { writes += 1 }
                    let percent = Int((100*abs(sent)).rounded())
                    if percent > peakOutputPercent { peakOutputPercent = percent }
                case .failure(let error): fail(error)
                }
            }
        }
    }

    deinit {
        if let effect { queue.async { effect.close() } }
    }
}
