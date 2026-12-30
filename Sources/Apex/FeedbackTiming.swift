import Foundation
import RacingCore

/// Time host-side writes on the serial queue. A successful return does not
/// imply that the motor has reached the requested torque.
struct FeedbackTiming {
    // Uptime on this Mac. A held wheel can return a cached HID value,
    // so these times deliberately make no claim about sensor report age.
    struct Poll {
        let start, end: Double
        func current(at time: Double) -> Bool {
            start <= end && end <= time && time-start < FeedbackTiming.lifetime
        }
    }
    // Steering is read first in USB.read. Use the spacing of the reads
    // consumed by feedback, including frames where no race tick ran.
    struct SampleClock {
        private var lastStart: Double?
        mutating func interval(_ poll: Poll?, step: Float) -> Float? {
            guard step > 0, step <= 0.075 else { return nil }
            guard let poll else {
                lastStart = nil
                return step
            }
            if let previous = lastStart {
                let elapsed = poll.start-previous
                guard elapsed >= 0.001, elapsed <= 0.075 else { return nil }
                lastStart = poll.start
                return Float(elapsed)
            }
            lastStart = poll.start
            return step // No previous angle. Both models initialise with zero rim rate.
        }
    }
    static let lifetime = 0.050
    private(set) var latePolls = 0
    private var maxPollToSubmit = 0.0
    mutating func accept(_ poll: Poll, at stamp: Double) -> Bool {
        if !poll.current(at:stamp) {
            latePolls += 1
            if stamp.isFinite, poll.start.isFinite {
                maxPollToSubmit = max(maxPollToSubmit,1000*(stamp-poll.start))
            }
            return false
        }
        return true
    }

    private struct Entry {
        let pollMS, workMS, totalMS: Double?
        let end: Double, age: Double, write: Double, wait: Double
    }
    private var log = [Entry]()
    // Keep long gaps even if they fall outside the rolling rate window.
    // Count only uninterrupted non-zero requests in the same drive.
    // A command can be replaced while a new effect is allocated. Time
    // from the first nonzero request, including work for superseded writes.
    private var pickupStart: Double?
    private var pickupCount = 0, interruptedPickups = 0
    private var lastPickupMS = 0.0, worstPickupMS = 0.0

    mutating func beginPickup(_ stamp: Double) {
        pickupStart = stamp
    }

    mutating func completePickup(submitted: Double, end: Double) -> Double? {
        guard let first = pickupStart, first <= submitted, submitted <= end else { return nil }
        pickupStart = nil
        pickupCount += 1
        lastPickupMS = (end-first)*1000
        worstPickupMS = max(worstPickupMS,lastPickupMS)
        return lastPickupMS
    }

    private var previousRequest: Double?, previousReturn: Double?
    private var lastDirection: FloatingPointSign?
    private var unloading: (time: Double, side: FloatingPointSign)?
    private(set) var throughNeutral = 0
    private(set) var worstNeutralMS = 0.0
    private(set) var producerGaps = 0, returnGaps = 0, reversedWrites = 0
    private var maxRequest = 0.0, maxReturn = 0.0, maxReverse = 0.0
    // Rounded absolute output, relative to the active cap. A fixed histogram
    // avoids keeping an unbounded history or sorting while driving.
    private var levels = [Int](repeating:0,count:101)
    struct Review: Equatable {
        let count, typical, high, nearLimit: Int
    }
    var review: Review? {
        // At least one upper-tail sample before reporting the 95th percentile.
        guard total >= 20 else { return nil }
        func percentile(_ p: Int) -> Int {
            var n = (p*total+99)/100
            for i in levels.indices {
                n -= levels[i]
                if n <= 0 { return i }
            }
            return 100
        }
        return Review(count:total,typical:percentile(50),high:percentile(95),
                      nearLimit:Int((100*Double(hot)/Double(total)).rounded()))
    }
    private var hot = 0, total = 0
    mutating func request(_ stamp: Double) {
        if let previousRequest {
            let ms = (stamp-previousRequest)*1000
            maxRequest = max(ms,maxRequest)
            if ms >= Double(WheelPID.durationMilliseconds) { producerGaps += 1 }
        }
        previousRequest = stamp
    }
    mutating func interrupt(unloadedAt stamp: Double? = nil) {
        // A column reversal may deliberately go through a stop command.
        // Do not charge the neutral frame to USB or count a pause as a turn.
        if let stamp, let lastDirection, let previousReturn,
           stamp >= previousReturn, stamp-previousReturn < 0.1 {
            unloading = (stamp,lastDirection)
        } else { unloading = nil }
        if pickupStart != nil {
            interruptedPickups += 1
            pickupStart = nil
        }
        previousRequest = nil
        previousReturn = nil
        lastDirection = nil
    }
    private var count = 0, compressed = 0, limited = 0, suppressed = 0, released = 0
    private var peak: Float = 0
    private var sumSquares: Double = 0
    private var reversalCount = 0
    private var previous: Float = 0
    private(set) var last = ColumnFeedback.Sample()
    mutating func observe(_ s: ColumnFeedback.Sample) {
        count += 1
        peak = max(peak,abs(s.raw))
        sumSquares += Double(s.output)*Double(s.output)
        if abs(s.output) >= 0.001 {
            if previous*s.output < 0 { reversalCount += 1 }
            previous = s.output
        }
        if s.compressed { compressed += 1 }
        if s.slewLimited { limited += 1 }
        if s.released { released += 1 }
        if s.unstable { suppressed += 1 }
        last = s
    }
    mutating func sent(submitted: Double, start: Double, end: Double, output: Float = 0, limit: Float = 0, poll: Poll? = nil) {
        if let previousReturn {
            let ms = (end-previousReturn)*1000
            maxReturn = max(ms,maxReturn)
            if ms >= Double(WheelPID.durationMilliseconds) { returnGaps += 1 }
        }
        if previousReturn.map({ end-$0 > 0.25 }) ?? true {
            log.removeAll(keepingCapacity:true)
        }
        previousReturn = end
        if output.isFinite, output != 0, limit.isFinite, limit > 0 {
            if let unloading, output.sign != unloading.side, submitted >= unloading.time,
               submitted-unloading.time < 0.1 {
                throughNeutral += 1
                worstNeutralMS = max(worstNeutralMS,(end-unloading.time)*1000)
            }
            unloading = nil
            if let lastDirection, output.sign != lastDirection {
                reversedWrites += 1
                maxReverse = max(maxReverse,(end-submitted)*1000)
            }
            lastDirection = output.sign
            total += 1
            levels[Int((min(1,abs(output)/limit)*100).rounded())] += 1
            if abs(output) >= 0.95*limit { hot += 1 }
        }
        if log.count >= 120 { log.removeFirst() }
        log.append(Entry(pollMS:poll.map { ($0.end-$0.start)*1000 },
                         workMS:poll.map { (submitted-$0.end)*1000 },
                         totalMS:poll.map { (end-$0.start)*1000 },
                         end:end,age:(end-submitted)*1000,write:(end-start)*1000,wait:(start-submitted)*1000))
    }
    var rate: Double? {
        guard log.count >= 2, let a = log.first, let b = log.last, b.end > a.end else { return nil }
        return Double(log.count-1)/(b.end-a.end)
    }
    var usage: String? {
        guard total > 0 else { return nil }
        return String(format:"%d host writes  ·  %.0f%% near the force limit",total,100*Double(hot)/Double(total))
    }
    var summary: String {
        var lines = ["R3 host output · insufficient writes for cadence"]
        if pickupCount > 0 || interruptedPickups > 0 || pickupStart != nil {
            let duration = pickupCount > 0
                ? String(format:"last %.1f ms / worst %.1f ms",lastPickupMS,worstPickupMS)
                : "no confirmed write"
            let pending = pickupStart == nil ? "" : " · awaiting host return"
            lines.append("R3 after park · first demand to host return · \(duration) · \(pickupCount) confirmed / \(interruptedPickups) interrupted"+pending)
        }
        if let review {
            lines.append("R3 active output relative to cap · \(review.count) writes · median \(review.typical)% · p95 \(review.high)%")
        }
        if let rate {
            let ages = log.map(\.age).sorted()
            let writes = log.map(\.write).sorted()
            lines[0] = String(format:"R3 last %d active writes · %.1f Hz · request to return median %.2f ms / p95 %.2f ms · write sequence median %.2f ms",
                              log.count,rate,ages[ages.count/2],ages[Int(ceil(Double(ages.count)*0.95))-1],writes[writes.count/2])
        }
        if !log.isEmpty {
            let ix = Int(ceil(Double(log.count)*0.95))-1
            lines.append(String(format:"Host p95 queue %.2f ms / USB sequence %.2f ms · %d direct reversals, worst request to return %.2f ms",
                                log.map(\.wait).sorted()[ix],log.map(\.write).sorted()[ix],reversedWrites,maxReverse))
            if throughNeutral > 0 {
                lines.append(String(format:"%d reversals through neutral · worst unload request to opposite write return %.2f ms (includes game tick)",
                                    throughNeutral,worstNeutralMS))
            }
            lines.append(String(format:"Active gaps ≥ %d ms · game requests %d (max %.1f ms) / write returns %d (max %.1f ms) · near force limit %d of %d",
                                WheelPID.durationMilliseconds,producerGaps,maxRequest,returnGaps,maxReturn,hot,total))
        }
        let totals = log.compactMap(\.totalMS).sorted()
        if !totals.isEmpty {
            let ix = Int(ceil(Double(totals.count)*0.95))-1
            let read = log.compactMap(\.pollMS).sorted()[ix]
            let work = log.compactMap(\.workMS).sorted()[ix]
            lines.append(String(format:"Host poll to write return · %d samples · median %.2f ms / p95 %.2f ms · axis reads p95 %.2f ms · game work p95 %.2f ms",
                                totals.count,totals[totals.count/2],totals[ix],read,work))
        }
        if latePolls > 0 {
            lines.append(String(format:"Dropped before output · %d stale polls · worst %.2f ms",latePolls,maxPollToSubmit))
        }
        if count > 0 {
            let s = last
            lines.append(String(format:"Rim %+.1f° %+.2f rad/s · front L/R %.0f / %.0f N · slip %+.3f / %+.3f rad · lateral %+.2f m/s²",
                                s.angle*180/Float.pi,s.velocity,s.loads.x,s.loads.y,s.slips.x,s.slips.y,s.lateral))
            lines.append(String(format:"Trail mechanical %.1f mm · pneumatic %.1f / %.1f mm · ",1000*s.mechanicalTrail,1000*s.pneumaticTrail.x,1000*s.pneumaticTrail.y)+(s.inferred ? "axle estimate" : "contact solver"))
            lines.append(String(format:"Rim N m · caster %+.2f · tyre %+.2f · scrub %+.2f · jack %+.2f · friction %+.2f · surface %+.2f · raw %+.2f · filtered %+.2f",
                                s.mechanical,s.pneumatic,s.scrub,s.jack,s.friction,s.surface,s.raw,s.filtered))
            lines.append(String(format:"Peak raw %.2f N m · last model request %+.1f%% · RMS %.1f%% · sign changes %d",
                                peak,100*s.output,100*sqrt(sumSquares/Double(count)),reversalCount))
            lines.append("Samples \(count) · compression \(compressed) · slew limited \(limited) · unloaded on reversal \(released) · oscillation guard \(suppressed)")
        }
        return lines.joined(separator:"\n")
    }
}
