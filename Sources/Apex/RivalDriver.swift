import RacingCore
import simd

enum RaceDifficulty: String, CaseIterable, Codable {
    case club = "Club", sport = "Sport", pro = "Pro"

    var aggression: ClosedRange<Float> {
        switch self {
        case .club: 0.10...0.66
        case .sport: 0.18...0.82
        case .pro: 0.32...0.95
        }
    }

    var pace: ClosedRange<Float> {
        switch self {
        case .club: 0.73...0.83
        case .sport: 0.84...0.92
        case .pro: 0.93...0.98
        }
    }
}

struct RivalFieldGenerator {
    var seed: UInt64

    mutating func draw(_ range: ClosedRange<Float>) -> Float {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        let unit = Float(seed >> 40)/16777216
        return lerp(range.lowerBound,range.upperBound,unit)
    }
}

extension RaceEntry {
    /// Pursue a point on the chosen lane with steering and pedals. Only
    /// the tyre solver and contact impulses can move the kart in world space.
    mutating func driveToward(_ target: V, speed requested: Float, dt: Float) {
        guard var car = dynamics, !car.retired else { return }
        let kart = car.lap.vehicle
        let diff = target-car.pose.point, v = car.pose.speed
        let beta = car.sideslip, travel = v > 0 ? car.velocity/v : car.pose.forward
        let angle = atan(2*kart.wheelbase*dot(diff,left(travel))/max(1,length_squared(diff)))
        let front = atan2(v*sin(beta)+kart.wheelbase*0.55*car.yawRate,max(2,v*cos(beta)))
        let limit = lerp(0.38,0.054,clamp((v-1)/5))
        let steer = -clamp(angle,front-limit,front+limit)/0.46
        let error = requested-v
        var gas = requested > 0.05 ? clamp(0.20+error*1.2) : 0
        var brake = v > 0.04 ? clamp(-error*0.95) : 0
        if kart == .formula {
            let traction = 1-clamp((abs(car.rearTyres.slip)-0.025)/0.07)
            gas = requested > 0.05 ? clamp(0.16+error*0.36)*traction : 0
            brake = v > 0.04 ? clamp(-error*0.26,0,0.83) : 0
        }
        car.advance(dt,Controls(steering:steer,gas:gas,brake:brake),digital:false)
        sync(car)
    }

    mutating func sync(_ drive: Drive) {
        dynamics = drive
        pose = drive.pose
        speed = pose.speed
        motion = drive.motion
    }
}
