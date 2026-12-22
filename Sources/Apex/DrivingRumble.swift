import Foundation
import RacingCore
import GameController
import simd

enum RumbleStrength: String, CaseIterable {
    case off = "Off", normal = "Normal", strong = "Strong"
    var gain: Float {
        switch self { case .off: 0; case .normal: 1; case .strong: 1.35 }
    }
}

/// Strengths for one grip before mixing. Kerbs have their own short impact player.
struct GripRumble {
    var road, braking, sliding, locked, kerb: Float
    var pull: Float = 0
    var loose: Float = 0

    func vibration(metres: Float, seconds: Double) -> Float {
        let t = Float(seconds.truncatingRemainder(dividingBy:1))
        let turn = 2 * Float.pi
        let grain = 0.80 + 0.13*sin(metres*(turn/2.6)) + 0.07*sin(metres*(turn/0.91))
        let scrub = 0.57 + 0.43*sin(turn*19*t + 0.85*sin(turn*7*t))
        let lock = 0.63 + 0.37*sin(turn*9*t)
        let motor = 0.82 + 0.18*sin(turn*13*t)
        let pavement = min(0.76,road*grain + pull*motor + braking + sliding*scrub + locked*lock)
        // Broad, uneven bumps keyed to travel distance on loose ground. The
        // brake and tyre cues remain legible when only one side drops a wheel.
        let bumps = 0.72 + 0.19*sin(metres*4.8 + 0.9*sin(metres*2.2)) + 0.09*sin(metres*11.7)
        return min(0.97,pavement+loose*bumps)*(1-0.75*kerb)
    }
}

struct DrivingRumble {
    let road, braking, sliding, locked, kerb, loose: V
    let pull: Float

    init(_ drive: Drive) {
        let speed = drive.pose.speed
        let rolling = clamp((speed-0.12)/2.5)
        let speedGain = rolling*(0.74+0.26*clamp(speed/16))
        let surface: Float
        switch drive.lap.track.venue.surface {
        case .sealed: surface = 0.18
        case .concrete: surface = 0.20
        case .prepared: surface = 0.21
        case .indoorAsphalt: surface = 0.22
        case .asphalt: surface = 0.24
        }
        loose = drive.looseBySide*speedGain
        kerb = drive.kerbBySide

        let vehicle = drive.lap.vehicle
        let front = drive.frontTyres, rear = drive.rearTyres
        func load(_ right: Float) -> V { 2*V(1-right,right) }
        let frontLoad = load(drive.motion.rightFrontShare(vehicle))
        let rearLoad = load(drive.motion.rightRearShare(vehicle,drive.posture))
        let lateralForce = abs(front.lateral)*frontLoad + abs(rear.lateral)*rearLoad
        road = (V(repeating:surface)+simd_clamp(lateralForce/11,.zero,.one)*0.12)*speedGain
        pull = vehicle == .electric && !drive.inReverse ? 0.18*rolling*clamp(rear.longitudinal/5.5) : 0
        // Use force at the braking axles. Braking hard on a straight should feel
        // like a steady load. Chatter is reserved for tyres actually sliding.
        let brakeForce = max(0,-front.longitudinal)*frontLoad + max(0,-rear.longitudinal)*rearLoad
        let brakingDemand: Float = !drive.inReverse && drive.pose.input.brake > 0.02 ? rolling : 0
        braking = simd_clamp((brakeForce-V(repeating:0.45))/7,.zero,.one)*(0.49*brakingDemand)

        let frontWork = front.lateralScrubWorkPerMetre, rearWork = rear.lateralScrubWorkPerMetre
        let totalWork = frontWork+rearWork
        let scrubLoad = (frontWork*frontLoad+rearWork*rearLoad)/max(0.001,totalWork)
        let scrubRange: Float = drive.lap.track.venue.isIndoor ? 0.75 : 1.20
        sliding = scrubLoad*(0.46*rolling*clamp((totalWork-0.065)/scrubRange))
        let frontLock = front.locked ? frontLoad : .zero
        let rearSlip: Float = vehicle == .formula ? (rear.locked ? 1 : 0) : drive.brakingSkid
        locked = simd_min(.one,simd_max(frontLock,rearLoad*rearSlip))*(0.40*rolling)
    }

    func grip(_ locality: GCHapticsLocality) -> GripRumble {
        func channel(_ pair: V) -> Float {
            switch locality {
            case .leftHandle: pair.x
            case .rightHandle: pair.y
            default: max(pair.x,pair.y)
            }
        }
        return GripRumble(road:channel(road),braking:channel(braking),sliding:channel(sliding),
                          locked:channel(locked),kerb:channel(kerb),pull:pull,loose:channel(loose))
    }
}

/// Emit a tap on entry, then accumulate ridge crossings between display frames.
struct KerbPulseTrain {
    private var phase: Float?

    mutating func next(contact: Float, speed: Float, dt: Float) -> Float? {
        guard contact > 0.04, speed > 0.3, dt > 0 else {
            phase = nil
            return nil
        }
        let frequency = min(20,speed/Circuit.rippleSpacing)
        let cycles = phase.map { $0 + frequency*dt } ?? 1
        phase = cycles.truncatingRemainder(dividingBy:1)
        guard cycles >= 1 else { return nil }
        return clamp(contact)*(0.22+0.58*clamp(speed/16))
    }
}
