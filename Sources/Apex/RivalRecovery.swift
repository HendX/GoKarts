import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// A three-point turn uses the same stop, release, reverse and forward
/// pedal sequence as a player. Keep yielding if a kart crosses behind us.
struct RivalRecovery {
    private enum Phase {
        case driving
        case stop
        case reverse(V,Float)
        case pullAway
    }
    private var phase = Phase.driving
    private var stopped: Float = 0

    private var anchor: Float?
    private var stranded: Float = 0
    private var retry: Float = 0
    var obstructing: Bool { stranded >= 0.85 }

    // Progress, not wheel speed, distinguishes a failed turn from a kart
    // rocking between bumpers. Ordinary aligned traffic can wait indefinitely.
    mutating func needsHelp(_ drive: Drive, distance: Float, dt: Float) -> Bool {
        guard drive.lap.vehicle != .formula, !drive.retired, !drive.inPitLane else { return false }
        if anchor == nil || distance >= (anchor ?? distance)+3 || drive.pose.speed > 3 {
            anchor = distance
            stranded = 0
            retry = 0
            return false
        }
        let p = drive.pose
        let heading = dot(p.forward,drive.lap.track.section(p.station).forward)
        let attempting: Bool
        switch phase {
        case .driving: attempting = p.input.gas > 0.4 && drive.contact > 0
        default: attempting = true
        }
        if heading < 0.52 || attempting || drive.inReverse { stranded += dt }
        else { stranded = max(0,stranded-dt*2) }
        retry -= dt
        guard stranded >= 4, retry <= 0, p.speed < 2 else { return false }
        retry = 0.2
        return true
    }

    mutating func command(_ car: Drive, aim: V, number: Int,
                          field: [SprintRace.TrafficKart], dt: Float) -> Controls? {
        let p = car.pose, target = aim-p.point
        guard car.lap.vehicle != .formula else { return nil }
        switch phase {
        case .driving:
            guard p.speed < 1, car.contact > 0, dot(p.forward,target) < 0 else {
                stopped = 0
                return nil
            }
            stopped += dt
            guard stopped > 0.38 else { return nil }
            phase = .stop
            stopped = 0
            return Controls()
        case .stop:
            if p.speed > 0 { return Controls(brake:0.7) }
            // Release for a tick at rest to arm reverse.
            phase = .reverse(p.point,dot(left(p.forward),target) >= 0 ? 1 : -1)
            return Controls()
        case .reverse(let origin,let turn):
            let backed = distance(origin,p.point)
            let clear = field.allSatisfy { other in
                if other.number == number { return true }
                let separation = other.pose.point-p.point
                let relative = other.velocity+p.forward*max(p.speed,1.5)
                let t = clamp(-dot(relative,separation)/max(0.001,length_squared(relative)),0,0.75)
                let closest = separation+relative*t
                return dot(closest,p.forward) > 0 || abs(dot(closest,left(p.forward))) > 1.9 ||
                    dot(closest,p.forward) < -2.6
            }
            if !clear && !car.inReverse {
                // A queued kart can be waiting for us to move for the
                // entire race. Re-evaluate after the collision has settled.
                // The aim can be behind a skewed nose solely because the
                // reserved lane is across the track. Check the road too.
                stopped += dt
                let tangent = car.lap.track.section(p.station).forward
                if stopped > 0.45 && dot(p.forward,tangent) > 0.35 &&
                    Self.forwardExit(p,tangent:tangent,number:number,field:field) {
                    phase = .driving
                    stopped = 0
                    return nil // normal pursuit still respects traffic stops
                }
                return Controls()
            }
            stopped = 0
            if !clear || backed > 2.2 || (backed > 0.7 && dot(p.forward,target) > 0) {
                phase = .pullAway
                return Controls(gas:0.7)
            }
            if !car.inReverse && p.speed > 0 { phase = .stop; return Controls() }
            return Controls(steering:turn,brake:p.speed < 1.6 ? 0.8 : 0)
        case .pullAway:
            if car.inReverse { return Controls(gas:0.7) }
            phase = .driving
            return nil
        }
    }

    /// Check both the turned nose and the intended direction of travel
    /// against moving traffic during the first metre of a restart.
    private static func forwardExit(_ p: Pose, tangent: V, number: Int, field: [SprintRace.TrafficKart]) -> Bool {
        field.allSatisfy { other in
            if other.number == number { return true }
            let offset = other.pose.point-p.point
            for direction in [p.forward,tangent] {
                let relative = other.velocity-direction*1.5
                if dot(offset,direction) < 0 && dot(relative,offset) >= 0 { continue }
                let t = clamp(-dot(relative,offset)/max(0.001,length_squared(relative)),0,0.75)
                if length_squared(offset+relative*t) <= 2.55*2.55 { return false }
            }
            return true
        }
    }
}

extension RaceEntry {
    // Use signed route distance so a stopped kart on a parallel lane does
    // not trigger a warning. Allow roughly two seconds at racing speed.
    func obstructs(_ driver: Pose, on track: Circuit) -> Bool {
        guard finish == nil, recovery.obstructing else { return false }
        let gap = track.delta(driver.station,pose.station)
        return gap >= -0.5 && gap <= clamp(driver.speed*2.2,20,55)
    }
}

extension SprintRace {
    // Reserve a single clear location per tick. Prefer turning in place,
    // then work back behind the queue. Check both the physical envelope
    // and approaching traffic along the route, including around bends.
    mutating func clearStrandedKart(_ dt: Float, field: inout [TrafficKart]) {
        guard lap.vehicle != .formula else { return }
        let track = lap.track
        for i in entrants.indices where entrants[i].finish == nil {
            guard var drive = entrants[i].dynamics else { continue }
            let progress = entrants[i].distance
            guard entrants[i].recovery.needsHelp(drive,distance:progress,dt:dt) else { continue }
            let id = entrants[i].number
            for n in 0...18 {
                let back = Float(n)*2
                let station = wrap(drive.pose.station-back,track.length)
                let point = track.section(station).point
                let clear = field.allSatisfy { other in
                    if other.number == id { return true }
                    let delta = point-other.pose.point, v = other.velocity
                    let t = clamp(dot(delta,v)/max(0.01,length_squared(v)),0,1.2)
                    if length_squared(delta-v*t) < 3.2*3.2 { return false }
                    let gap = track.delta(other.pose.station,station)
                    return gap < -3.6 || gap > 3.2+length(v)*1.2
                }
                guard clear, drive.recoverStrandedKart(back:back) else { continue }
                entrants[i].sync(drive)
                entrants[i].distance -= back
                entrants[i].recovery = RivalRecovery()
                entrants[i].attention = DriverAttention()
                entrants[i].trafficLane = 0
                entrants[i].alongsideLane = nil
                entrants[i].alongsideSides.removeAll()
                if let slot = field.firstIndex(where: { $0.number == id }) {
                    field[slot] = TrafficKart(number:id,pose:drive.pose,velocity:.zero)
                }
                return
            }
        }
    }
}
