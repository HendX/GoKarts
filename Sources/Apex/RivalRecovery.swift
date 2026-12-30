import RacingCore
import simd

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
