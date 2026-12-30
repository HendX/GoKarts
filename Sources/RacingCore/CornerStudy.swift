import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Distances are measured along the centreline. A geometric midpoint
/// is common to both paths, unlike the closest approach to the kerb.
public struct CornerStudy {
    public let brakingDistance: Float?
    public let approachSpeed: Int?
    public let liftDistance: Float?
    public var slowingDistance: Float? { brakingDistance ?? liftDistance }
    public let apexOffset: Float
    public let exitSpeed: Int
    public let turnInDistance: Float?
    public let cornerTime, cornerDistance, timeToNext: Float

    public init(_ lap: Lap, _ turn: Corner) {
        let track = lap.track
        let previous = track.corners[(turn.number+track.corners.count-2)%track.corners.count]
        let length = wrap(turn.apex-previous.end,track.length)
        let next = track.corners[turn.number % track.corners.count]
        let startTime = lap.time(at:turn.start)
        // A corner may finish exactly on the stripe. Lap.time wraps that
        // station to zero, while the duration here spans the end of the lap.
        cornerTime = wrap(lap.time(at:turn.end)-startTime,lap.duration)
        timeToNext = wrap(lap.time(at:next.start)-startTime,lap.duration)
        func travelled(_ station: Float) -> Float {
            let u = clamp(station/track.step,0,Float(lap.travel.count-1))
            let i = min(Int(u),lap.travel.count-2)
            return lerp(lap.travel[i],lap.travel[i+1],u-Float(i))
        }
        cornerDistance = travelled(turn.end)-travelled(turn.start)

        // Use a relative threshold because steering lock differs by wheelbase.
        // Search backwards from the strongest input on the way to mid-corner.
        // A linked bend can have steering already applied at the previous exit.
        let count = Int(length/track.step)
        let steer = (0...count).map { i in
            -turn.sign*lap.pose(at:turn.apex-Float(i)*track.step).input.steering
        }
        let peak = steer.max() ?? 0
        if peak > 0, let i = steer.firstIndex(of:peak),
           let start = steer[i...].firstIndex(where:{ $0 < peak*0.2 }) {
            turnInDistance = Float(start-1)*track.step
        } else {
            turnInDistance = nil
        }
        var approach: Pose?, coast: Pose?
        var onPower = false
        var lowSinceBrake = Float.infinity
        var regainedSpeed = false
        for i in 0...Int(length/track.step) {
            let p = lap.pose(at:previous.end+Float(i)*track.step)
            if p.input.brake > 0.03 {
                // A separate braking zone can lie just beyond the previous
                // geometric corner. Attribute the fresh application after
                // substantial re-acceleration to the bend being studied.
                if approach == nil || regainedSpeed { approach = p }
                lowSinceBrake = p.speed
                regainedSpeed = false
            } else if approach != nil {
                lowSinceBrake = min(lowSinceBrake,p.speed)
                if p.input.gas > 0.2 && p.speed-lowSinceBrake > 4 { regainedSpeed = true }
            }
            if onPower && p.input.gas <= 0.08 && coast == nil { coast = p }
            onPower = p.input.gas > 0.08
        }
        brakingDistance = approach.map { wrap(turn.apex-$0.station,track.length) }
        // Show a lift marker only on approaches without braking. Keep
        // first-brake statistics independent of any throttle release.
        liftDistance = approach == nil ? coast.map { wrap(turn.apex-$0.station,track.length) } : nil
        approachSpeed = approach?.kmh
        var offset: Float = 0, nearest = -Float.infinity
        for p in lap.samples where p.station >= turn.start && p.station <= turn.end {
            let r = track.section(p.station)
            let inside = dot(p.point-r.point,left(r.forward))*turn.sign
            if inside > nearest {
                nearest = inside
                offset = p.station-turn.apex
            }
        }
        apexOffset = offset
        exitSpeed = lap.pose(at:turn.end).kmh
    }
}
