import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// A rolling time-trial start ends at the exit of the last corner in the
/// selected direction. Both the CPU and the player drive the same kart.
public struct TrialRunIn {
    public static let duration: Float = 3
    public let releaseStation: Float
    private let cruise: Float
    private var elapsed: Double = 0

    public var remaining: Float { Float(max(0,Double(Self.duration)-elapsed)) }
    public var lights: Int? {
        if remaining > 0 { return Int(ceil(remaining)) }
        return elapsed < Double(Self.duration)+0.65 ? 0 : nil
    }

    public init(_ lap: Lap) {
        let track = lap.track
        releaseStation = track.corners.last!.end
        cruise = min(13,track.speedLimit(lap.vehicle)*0.53)
    }

    public func startingDrive(_ lap: Lap) -> Drive {
        let track = lap.track
        let station = releaseStation-min(track.length*0.45,cruise*4.5)
        var start = Drive(trialApproach:lap,at:station,speed:cruise*0.68)
        // Find the initial state exactly three seconds upstream, including the
        // time this kart spends cornering on this surface and in this weather.
        var scout = start
        let tick: Float = 1/120
        driveCPU(&scout,for:Self.duration)
        for _ in 0..<2400 {
            if track.delta(scout.pose.station,releaseStation) <= 0 { break }
            driveCPU(&scout,for:tick)
            driveCPU(&start,for:tick)
        }
        return start
    }

    /// Returns the part of this frame owned by the player, including the
    /// fraction after lights-out if a frame straddles the handover.
    public mutating func advance(_ seconds: Float, drive: inout Drive) -> Float {
        let held = min(remaining,seconds)
        if held > 0 { driveCPU(&drive,for:held) }
        elapsed += Double(seconds)
        return seconds-held
    }

    private func driveCPU(_ drive: inout Drive, for seconds: Float) {
        let count = max(1,Int(ceil(seconds*120))), dt = seconds/Float(count)
        let lap = drive.lap, track = lap.track
        for _ in 0..<count {
            let p = drive.pose, look = clamp(p.speed*0.42,2.6,6)
            let aim = track.section(p.station+look).point-p.point
            let curvature = 2*dot(aim,left(p.forward))/max(0.1,length_squared(aim))
            let steering = -atan(curvature*lap.vehicle.wheelbase)/0.46
            // Leave grip and revs in reserve. Progressively open the throttle
            // on the corner exit with the same power, coast and tyre model as manual driving.
            let toExit = track.delta(p.station,releaseStation)
            let exitPace = cruise*lerp(0.72,1,clamp(1-toExit/(cruise*1.8)))
            let target = min(exitPace,lap.pose(at:p.station+look).speed*0.72)
            let coast = lap.vehicle.coast
            let demand = 1.4*(target-p.speed)+coast
            let gas = clamp(demand/(coast+track.power(lap.vehicle,at:p.speed)),0,0.58)
            let brake = clamp(-demand/lap.vehicle.braking(p.speed),0,0.45)
            drive.advance(dt,Controls(steering:steering,gas:gas,brake:brake),digital:false)
        }
    }
}
