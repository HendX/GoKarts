import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Normalised steering torque, positive to the driver's right. This is a
/// steering feel model, not a measurement of torque at the steering column.
public struct SteeringFeedback {
    public static let limit: Float = 0.60
    public static let defaultAllSpeedBoost: Float = 0.50
    public static let defaultLowSpeedBoost: Float = 0.30
    public static let lowSpeedBoostRange: ClosedRange<Float> = 0...1.5
    public private(set) var torque: Float = 0
    private var previous: Float?
    private var wheelRate: Float = 0
    private var phase: Float = 0

    public init() {}

    // Trail and scrub act in each steered hub frame. Positive output turns
    // the rim right. The steering ratio cancels in the normalisation.
    static func contactTorque(_ d: Drive) -> Float {
        let v = d.lap.vehicle
        let casterTrail = Float(0.13)*tan(v.caster)
        let pneumatic: Float = 0.026
        func moment(_ patch: KartContacts.Patch, _ offset: Float) -> Float {
            let tyre = patch.tyre
            // Pneumatic trail falls as more of the footprint starts sliding.
            let t = clamp((abs(patch.normalisedSide)-0.33)/1.15)
            let trail = casterTrail+pneumatic*(1-t*t*(3-2*t))
            return tyre.lateral*trail+tyre.longitudinal*offset
        }
        let torque = moment(d.kartState.fl,v.scrubRadius)+moment(d.kartState.fr,-v.scrubRadius)
        let reference = (casterTrail+pneumatic)*v.lateral(d.pose.speed)*v.frontShare
        return clamp(torque/reference,-1,1)
    }

    public mutating func update(drive: Drive, wheel: Float, strength: Float, centreWeight: Float = 0.65,
                                allSpeedBoost: Float = Self.defaultAllSpeedBoost,
                                lowSpeedBoost: Float = Self.defaultLowSpeedBoost, dt: Float,
                                surfaceStep: Float? = nil) -> Float {
        let p = drive.pose, tyre = drive.frontTyres
        let roadStep = surfaceStep ?? dt
        guard dt > 0, dt <= 0.075, roadStep > 0, roadStep <= 0.075, strength.isFinite, strength > 0,
              wheel.isFinite, p.speed.isFinite, p.speed > 0.6 else {
            self = SteeringFeedback()
            return 0
        }
        let steer = clamp(wheel,-1,1)
        let rate = (steer - (previous ?? steer))/dt
        previous = steer
        wheelRate += (rate-wheelRate)*(1-exp(-dt*32))
        // The front contact patch supplies aligning torque. Rear wheelspin
        // alone should never make the wheel suddenly go light.
        let vehicle = drive.lap.vehicle
        let lateral = clamp(tyre.lateral/(vehicle.lateral(p.speed)*vehicle.frontShare),-1,1)
        let trail: Float = tyre.locked ? 0.16 : 1-0.79*tyre.scrub
        // Tyre force is positive left, and wheel torque is positive right.
        // A leftward contact force behind the steering axis turns the rim
        // right. This sign still works when road-wheel angle crosses centre.
        let atSpeed = clamp(p.speed/16)
        // Use physical rim travel here. A soft input curve or dead zone
        // reduces road-wheel angle, but the driver should still feel the rim move.
        let nearCentre = clamp((0.30-abs(steer))/0.22)
        let weight = clamp(centreWeight)*nearCentre*atSpeed*(0.4+0.6*trail)
        let centring = -0.15*clamp(steer*4,-1,1)*atSpeed - 0.45*weight*tanh(16*steer)
        let weightedLateral = lateral*(1+0.28*(1-abs(lateral)))
        let contactTorque = drive.fourContact ? Self.contactTorque(drive) : weightedLateral*trail
        let aligning = 0.85*contactTorque+centring
        // Resist a fast-moving rim as it crosses centre. Stationary steering
        // still gets its weight from the front tyres and the centring term.
        let rapidSteering = clamp((abs(wheelRate)-0.35)/1.65)
        let dampingLimit: Float = 0.26+0.24*rapidSteering
        let damping = -clamp(wheelRate*(0.06+0.07*atSpeed+0.06*weight+0.12*rapidSteering),-dampingLimit,dampingLimit)
        // Keep a discernible pulse even at the lower display refresh rates.
        let frequency = min(p.speed/Circuit.rippleSpacing,10,0.25/roadStep)
        phase = wrap(phase+roadStep*frequency,1)
        let contact = drive.kerb
        let kerb = 0.30*contact*sin(phase*2 * .pi)
        let travel = drive.motion.wheelTravel
        let grain = 0.65*sin(travel*(2 * .pi/3.8))+0.35*sin(travel*(2 * .pi/2.1))
        let road: Float = drive.lap.track.venue.isIndoor ? 0.06 : 0.09
        let loose = max(drive.looseBySide.x,drive.looseBySide.y)
        let texture = lerp(road,0.22,loose)*grain*(1-contact)
        let section = drive.lap.track.section(p.station)
        let side = dot(p.point-section.point,left(section.forward))
        let impact: Float = (side > 0 ? 1 : -1)*0.25*clamp((drive.contact-0.15)/0.13)
        let contactScale = 1-0.30*contact
        let rollIn = clamp((p.speed-0.6)/4)
        let rack = clamp(aligning+damping+impact,-1,1)*contactScale
        let base = clamp(rack+kerb+texture,-1,1)*rollIn
        // Only the extra low-speed weight fades out from 36 to 60 km/h.
        // Keep some headroom to distinguish tyre loads near the force limit.
        let t = clamp((p.speed*3.6-36)/24)
        let boost = clamp(allSpeedBoost) + clamp(lowSpeedBoost,0,Self.lowSpeedBoostRange.upperBound)*(1-t*t*(3-2*t))
        let load = clamp(aligning+damping,-1,1)*contactScale*rollIn
        let extra = min(abs(load)*boost,0.8*(1-abs(load)))
        let target = clamp(base+copysign(extra,load),-1,1)
        guard target.isFinite else { self = SteeringFeedback(); return 0 }
        let cap = min(strength,Self.limit)
        // A quick change of lock must unload the previous corner's force
        // while the rim is moving, even when a high limit was selected.
        let step = dt*(1.8+cap*(12*rapidSteering+contact*0.30*2 * .pi*frequency))
        let change = clamp(target*cap-torque,-step,step)
        torque = clamp(torque+change,-cap,cap)
        return torque
    }
}
