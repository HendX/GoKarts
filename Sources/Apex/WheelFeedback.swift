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

    func prepare(initialPositive: Bool = true, fresh: () -> Bool = { true }) throws {
        guard slot == nil else { return }
        let expired = FeedbackError("USB setup cancelled or timed out.")
        guard fresh() else { throw expired }
        let reply = try link.allocate(pid.request(),query:pid.loadQuery)
        let id = try pid.block(from:reply)
        slot = id
        guard fresh() else { throw expired }
        try link.output(pid.configure(id,positive:initialPositive))
        positive = initialPositive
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
            guard fresh() else { try stop(); return 0 }
        }
        started = true
        try link.output(pid.magnitude(id,value))
        guard fresh() else { try stop(); return 0 }
        try link.output(pid.play(id,true))
        // The final HID call can block too. An effect started after its
        // deadline or after a reversal must be unloaded on this worker,
        // even if the main thread never supplies another sample.
        guard fresh() else { try stop(); return 0 }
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
        String(format:"limit %.0f%% · parked %@ · last requested %+.1f%% · last acknowledged %+.1f%% · peak %d%% · acknowledged %d · superseded %d · expired %d",
               strength*100,String(parked),requested*100,lastSent*100,peakOutputPercent,writes,skipped,expired)
    }
    enum Profile: String { case classic = "Classic", column = "R3 column" }
    private(set) var profile: Profile = .classic
    var columnGain: Float = 1 {
        didSet {
            if oldValue != columnGain { clearRun() }
            storage?.set(columnGain,forKey:"apex.r3ColumnGain")
        }
    }
    @ObservationIgnored private var sampleClock = FeedbackTiming.SampleClock()
    @ObservationIgnored private var column = ColumnFeedback()
    @ObservationIgnored private var timing = FeedbackTiming()
    private struct Command {
        let value: Float, limit: Float, stamp: Double
        let poll: FeedbackTiming.Poll?
        func fresh(at time: Double) -> Bool {
            time-(poll?.start ?? stamp) < FeedbackTiming.lifetime
        }
    }
    @ObservationIgnored private var pending: Command?
    var outputUsage: String? {
        timing.usage.map { "Peak \(peakOutputPercent)%  ·  "+$0 }
    }
    var outputReview: FeedbackTiming.Review? { state == .armed ? timing.review : nil }
    private func clearRun() {
        // A graph captured at a previous ceiling or gain is misleading. Park
        // first so a delayed completion cannot enter the new population.
        if sending { suspend("force settings changed") }
        else { resetModels() }
        timing = FeedbackTiming()
        peakOutputPercent = 0
    }
    var transportSummary: String { profile.rawValue+" · "+timing.summary }
    func selectProfile(_ choice: Profile) {
        guard profile != choice, state != .testing && state != .direction else { return }
        suspend("profile change")
        profile = choice
        peakOutputPercent = 0
        storage?.set(choice.rawValue,forKey:"apex.r3Profile")
        timing = FeedbackTiming()
        history.record("R3 profile · "+choice.rawValue)
    }
    private let storage: UserDefaults?
    var centreWeight: Float = 0.65 {
        didSet {
            if oldValue != centreWeight { clearRun() }
            storage?.set(centreWeight,forKey:"apex.r3CentreWeight")
        }
    }
    var allSpeedBoost = SteeringFeedback.defaultAllSpeedBoost {
        didSet {
            if oldValue != allSpeedBoost { clearRun() }
            storage?.set(allSpeedBoost,forKey:"apex.r3AllSpeedBoost")
        }
    }
    var lowSpeedBoost = SteeringFeedback.defaultLowSpeedBoost {
        didSet {
            if oldValue != lowSpeedBoost { clearRun() }
            storage?.set(lowSpeedBoost,forKey:"apex.r3LowSpeedBoost")
        }
    }
    var strength: Float = 0.06 {
        didSet {
            if oldValue != strength { clearRun() }
            storage?.set(strength,forKey:"apex.r3ForceLimit")
        }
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
        // Existing direction confirmations keep their force behaviour until
        // the driver selects the new profile. Never raise a saved ceiling.
        if let saved = storage?.string(forKey:"apex.r3Profile"), let choice = Profile(rawValue:saved) {
            profile = choice
        }
        if let saved = storage?.object(forKey:"apex.r3ColumnGain") as? NSNumber, saved.floatValue.isFinite {
            columnGain = clamp(saved.floatValue,0.25,2)
        }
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

    private func invalidate(unloadedAt stamp: Double? = nil) {
        timing.interrupt(unloadedAt:stamp)
        lock.withLock {
            generation &+= 1
            busy = false
            pending = nil
        }
        requested = 0
        lastSent = 0
    }
    private func current(_ token: Int) -> Bool { lock.withLock { generation == token } }

    func bind(_ layout: WheelPID, link: EffectTransport, steering: WheelAxisID, direction: Float) {
        unbind()
        effect = WheelEffect(layout,link)
        clearRun()
        writes = 0
        expired = 0
        skipped = 0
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
    private func resetModels() {
        sampleClock = FeedbackTiming.SampleClock()
        feel = SteeringFeedback()
        column = ColumnFeedback()
    }
    private func stopEffect() {
        invalidate()
        resetModels()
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
        clearRun()
        message = "Enabled while driving."
    }
    func suspend(_ reason: String = "paused") {
        if state == .testing || state == .direction { stopEffect(); return }
        resetModels()
        guard state == .armed, !parked, let effect else { return }
        invalidate()
        sending = false
        history.record("FFB parked · "+reason)
        parked = true
        // The base may discard an idle effect. Release our slot while parked
        // and allocate a fresh one on the first live steering sample.
        queue.async { effect.close() }
    }
    private func stopDrivingOutput() {
        guard sending, let effect else { return }
        let releasing = profile == .column && timing.last.released
        invalidate(unloadedAt:releasing ? ProcessInfo.processInfo.systemUptime : nil)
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

    func update(_ drive: Drive, steering: Float, dt step: Float, range: Float = 900, lock degrees: Float = 900,
                poll: FeedbackTiming.Poll? = nil) {
        guard state == .armed, effect != nil else { return }
        if let poll, !timing.accept(poll,at:ProcessInfo.processInfo.systemUptime) {
            suspend("steering poll expired")
            return
        }
        guard let dt = sampleClock.interval(poll,step:step) else {
            suspend("steering sample discontinuity")
            return
        }
        let value: Float
        if profile == .column {
            let sample = column.update(drive,wheel:steering,range:range,lock:degrees,limit:strength,gain:columnGain,dt:dt,surfaceStep:step)
            timing.observe(sample)
            value = polarity*sample.output
        } else {
            value = polarity*feel.update(drive:drive,wheel:steering,strength:strength,centreWeight:centreWeight,
                                         allSpeedBoost:allSpeedBoost,lowSpeedBoost:lowSpeedBoost,dt:dt,surfaceStep:step)
        }
        let submitted = ProcessInfo.processInfo.systemUptime
        // Do not grant a new 50 ms lease to a pre-hitch steering sample.
        // Discard its filter history too, even if the output was parked.
        if let poll, !timing.accept(poll,at:submitted) {
            suspend("steering poll expired")
            return
        }
        requested = value
        guard value.isFinite, abs(value) >= 0.001 else { stopDrivingOutput(); return }
        if parked {
            timing.beginPickup(submitted)
            history.record("FFB requested after park")
        }
        parked = false
        sending = true
        let request = Command(value:clamp(value,-strength,strength),limit:strength,stamp:submitted,poll:poll)
        timing.request(request.stamp)
        // Producers replace one waiting sample. Only the USB worker consumes
        // it. Waiting for a UI acknowledgement here adds a frame under load.
        let launch = lock.withLock {
            if pending != nil { skipped += 1 }
            pending = request
            guard !busy else { return false }
            busy = true
            return true
        }
        guard launch, let effect else { return }
        let token = generation
        queue.async { [weak self] in self?.drain(effect,token) }
    }

    // All accesses to the mailbox, including releasing worker ownership,
    // share the cancellation lock. Never hold it over a HID call.
    private func take(_ token: Int) -> Command? {
        lock.withLock {
            guard generation == token else { return nil }
            guard let request = pending else { busy = false; return nil }
            pending = nil
            return request
        }
    }

    private func drain(_ effect: WheelEffect, _ token: Int) {
        let now = { ProcessInfo.processInfo.systemUptime }
        while let request = take(token) {
            let start = now()
            do {
                var sent: Float = 0
                if request.fresh(at:start) {
                    // Configure the first requested direction while magnitude is zero.
                    // apply still checks for a different sign after a blocked allocation.
                    try effect.prepare(initialPositive:request.value > 0) { self.current(token) }
                    // After a pause, allocation can span several ticks even
                    // for a same-direction load. Leave the newest sample in
                    // the mailbox and skip the obsolete one before writing.
                    // Once a write begins, allow same-sign renewals to avoid
                    // starving output on a slow link.
                    let replaced = lock.withLock { pending != nil }
                    if !replaced {
                        sent = try effect.apply(request.value) {
                            self.lock.withLock {
                                self.generation == token && request.fresh(at:now()) &&
                                    (self.pending?.value.sign ?? request.value.sign) == request.value.sign
                            }
                        }
                    }
                } else { try effect.stop() }
                let end = now()
                let value = sent
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.current(token) else { return }
                    self.lastSent = value
                    if value == 0 {
                        if !request.fresh(at:end) { self.expired += 1 }
                        else { self.skipped += 1 }
                        return
                    }
                    self.writes += 1
                    self.timing.sent(submitted:request.stamp,start:start,end:end,output:value,limit:request.limit,poll:request.poll)
                    if let ms = self.timing.completePickup(submitted:request.stamp,end:end) {
                        self.history.record(String(format:"FFB first host write after park · %.1f ms",ms))
                    }
                    let percent = Int((100*abs(value)).rounded())
                    if percent > self.peakOutputPercent { self.peakOutputPercent = percent }
                }
            } catch {
                // Keep this generation blocked until failure is acknowledged
                // or cancelled. A disconnection must not restart the effect.
                effect.close()
                DispatchQueue.main.async { [weak self] in
                    if self?.current(token) == true { self?.fail(error) }
                }
                return
            }
        }
    }

    deinit {
        if let effect { queue.async { effect.close() } }
    }
}
