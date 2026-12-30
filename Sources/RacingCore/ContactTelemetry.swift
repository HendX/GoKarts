import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Left-positive tyre axes. Force is in newtons, angle in radians and
/// positive slip ratio means the tread runs faster than the road.
public struct TyreContact {
    public let normal, fx, fy, slip, usage, steer: Float
    public let ratio: Float?
    public let inferred: Bool
}

/// Last solved forward substep. The free fronts roll at their projected
/// ground velocities. Both rears share a shaft, but have different road
/// speeds. All speeds are tangential m/s, load is N, torque is normalised.
public struct KartReadout {
    public let frontLeft, frontRight, rearTread: Float
    public let rearRoad, rearRatio, rearLoad: SIMD2<Float>
    public let aligning: Float
}

extension Drive {
    public var kartReadout: KartReadout? {
        guard fourContact, !inReverse, let tread = kartState.tread else { return nil }
        let k = kartState
        return KartReadout(frontLeft:k.fl.roadSpeed,frontRight:k.fr.roadSpeed,rearTread:tread,
                           rearRoad:V(k.rl.roadSpeed,k.rr.roadSpeed),rearRatio:V(k.rl.ratio,k.rr.ratio),
                           rearLoad:V(k.rl.tyre.load,k.rr.tyre.load)*(loadedMass*9.81),
                           aligning:SteeringFeedback.contactTorque(self))
    }

    /// Order FL, FR, RL, RR. The original axle model has no rolling
    /// wheel speeds. Never display missing slip measurements as zero.
    public var tyreContacts: [TyreContact] {
        let v = lap.vehicle
        if v != .formula, let _ = kartState.tread {
            let k = kartState, mass = loadedMass
            return [k.fl.telemetry(mass),k.fr.telemetry(mass),k.rl.telemetry(mass),k.rr.telemetry(mass)]
        }
        return (0..<4).map { i in
            let front = i < 2, right = i % 2 == 1
            let t = front ? frontTyres : rearTyres
            let r = front ? motion.rightFrontShare(v) : motion.rightRearShare(v,posture)
            let mass = loadedMass*(right ? r : 1-r)
            let angle = front ? -v.frontWheelAngle(rack:motion.roadAngle,offset:right ? 0.57 : -0.57) : 0
            return TyreContact(normal:t.load*mass*9.81,fx:t.longitudinal*mass,fy:t.lateral*mass,
                               slip:t.slip,usage:t.usage,steer:angle,ratio:nil,inferred:true)
        }
    }
}
