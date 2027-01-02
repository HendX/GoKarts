import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

enum RaceDifficulty: String, CaseIterable, Codable {
    case club = "Club", sport = "Sport", pro = "Pro"

    var aggression: ClosedRange<Float> {
        switch self {
        case .club: 0.10...0.66
        case .sport: 0.18...0.82
        case .pro: 0.68...1.0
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
    mutating func driveToward(_ target: V, speed requested: Float, dt: Float, field: [SprintRace.TrafficKart] = []) {
        guard var car = dynamics, !car.retired else { return }
        if let input = recovery.command(car,aim:target,number:number,field:field,dt:dt) {
            car.advance(dt,input,digital:false)
            sync(car)
            return
        }
        let kart = car.lap.vehicle
        let diff = target-car.pose.point, v = car.pose.speed
        let beta = car.sideslip, travel = v > 0 ? car.velocity/v : car.pose.forward
        let angle = atan(2*kart.wheelbase*dot(diff,left(travel))/max(1,length_squared(diff)))
        let front = atan2(v*sin(beta)+kart.wheelbase*0.55*car.yawRate,max(2,v*cos(beta)))
        let limit = lerp(0.38,0.054,clamp((v-1)/5))
        var steer = -clamp(angle,front-limit,front+limit)/0.46
        let error = requested-v
        var gas = requested > 0.05 ? clamp(0.20+error*1.2) : 0
        var brake = v > 0.04 ? clamp(-error*0.95) : 0
        if kart == .formula {
            let traction = 1-clamp((abs(car.rearTyres.slip)-0.025)/0.07)
            gas = requested > 0.05 ? clamp(0.16+error*0.36)*traction : 0
            brake = v > 0.04 ? clamp(-error*0.26,0,0.83) : 0
        }
        // Pure pursuit needs a point ahead of the axle. If a spin has
        // put that point behind us, slow down before trying to turn back.
        if kart != .formula {
            // A tight bend can put the aim point alongside a correctly
            // aligned kart. Require a wrong-way heading as well.
            if dot(diff,car.pose.forward) < 0 && dot(car.pose.forward,car.lap.track.section(car.pose.station).forward) < 0 {
                if v > 2.5 {
                    gas = 0
                    brake = max(brake,0.32)
                } else {
                    // Full lock at walking speed. Keep a traffic stop intact.
                    steer = dot(diff,left(car.pose.forward)) >= 0 ? -1 : 1
                    gas = min(gas,clamp((2.5-v)*0.6))
                }
            }
        }
        // The sprint kart brakes through the solid rear axle. Trail off
        // as measured lateral demand consumes the combined grip budget.
        // Keep light pedal authority during a slide. This changes the
        // driver's pedal request only, never the tyre solver.
        if kart == .two && brake > 0 {
            let grip = car.lap.track.conditions.surfaceGrip*car.tyreGrip
            let slip = clamp(car.rearCorneringDemand)
            let available = sqrt(max(0.04,1-slip*slip))
            brake = min(brake,0.82*grip*available)
        }
        // Catch a slide with the same pedals and steering as the player.
        // Aim the front wheels along their velocity, easing back into
        // pursuit as the kart straightens. Leave spins to low-speed recovery.
        let recoverable = clamp((1.2-abs(beta))/0.3)
        let slide: Float
        if kart == .two && beta*car.yawRate < 0 {
            // A sprint kart can lose the rear during trail braking long
            // before it develops a large body slip angle.
            let demand = clamp((car.rearCorneringDemand-1)/0.65)
            slide = demand*clamp(abs(beta)*20)*clamp(abs(car.yawRate)/0.30)*clamp((v-3)/2)*recoverable
        } else if kart == .electric {
            // After a barrier deflection yaw can reverse while the kart is
            // still crossing the lane sideways. Wait for body slip to settle.
            slide = clamp((abs(beta)-0.065)/0.15)*clamp((v-3)/2)*recoverable
        } else {
            slide = 0
        }
        if slide > 0 {
            steer = clamp(steer+(-front/0.46-steer)*slide,-1,1)
            gas *= 1-slide
            brake *= 1-slide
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
