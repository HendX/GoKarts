import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

public enum Posture: String, CaseIterable {
    case neutral = "Neutral", outside = "Outside", inside = "Inside"
}

/// Local coordinates for the driver. Positive lateral acceleration is a left
/// turn, positive lean moves the shoulders right. Angles are in radians.
public struct Motion {
    /// Deliberate torso input, left negative and right positive. Independent
    /// of the automatic response to acceleration and the driver's gaze.
    public var torsoShift: Float = 0
    public var lateral: Float = 0
    public var braking: Float = 0
    // Presentation only. Slower muscle response than the initial chassis
    // load. Never used to calculate lean input, grip or axle forces.
    public private(set) var cornerSupport: Float = 0
    public private(set) var brakeSupport: Float = 0
    public private(set) var supportedPitch: Float?
    // One fast response for the eyes and a slower one for the rib cage.
    // Leave static inspection poses unfiltered until the first physics tick.
    public private(set) var shoulderSteer: Float?
    public private(set) var gazeLead: Float = 0
    mutating func followDriverLoads(_ dt: Float, moving: Float) {
        let input = clamp(roadAngle/0.46,-1,1)
        let lastSteer = shoulderSteer ?? 0
        shoulderSteer = lastSteer + (input-lastSteer)*(1-exp(-dt*9))
        let target = -input*0.19*moving
        gazeLead += (target-gazeLead)*(1-exp(-dt*17))
        let corner = clamp(lateral/9.81,-1,1)*moving
        let brake = clamp(braking/9.81,0,1)*moving
        cornerSupport += (corner-cornerSupport)*(1-exp(-dt*8))
        brakeSupport += (brake-brakeSupport)*(1-exp(-dt*(brake > brakeSupport ? 13 : 6)))
        let last = supportedPitch ?? 0
        supportedPitch = last + (clamp(braking/9.81,-0.55,1)*0.14-last)*(1-exp(-dt*15))
    }
    public var look: Float = 0
    public var lag: Float = 0
    public var roadAngle: Float = 0
    public var vibration: Float = 0
    public var roll: Float = 0
    public var wheelTravel: Float = 0
    public var engineRPM: Float = 0
    // Front and rear right-hand fractions from the last contact solve.
    // Planned laps and the standard solver have only aggregate axle data.
    var contactShares: V?
    public internal(set) var rearClearance: V?
    public internal(set) var chaseDirection: V?
    private var chaseYawRate: Float = 0
    public init() {}

    mutating func followChase(_ target: V, dt: Float) {
        guard let heading = chaseDirection else { chaseDirection = target; return }
        let error = atan2(dot(left(heading),target),dot(heading,target))
        // Critically damp yaw in world space. Taking the short arc also
        // avoids a full orbit as the heading crosses the angle wrap.
        let rate: Float = 6.5
        chaseYawRate += (rate*rate*error-2*rate*chaseYawRate)*dt
        chaseYawRate = clamp(chaseYawRate,-2.2,2.2)
        chaseDirection = unit(atan2(heading.y,heading.x)+chaseYawRate*dt)
    }

    public func lean(_ vehicle: Vehicle,_ posture: Posture) -> Float {
        let load = clamp(lateral/9.81,-1,1)
        if vehicle == .formula { return 0.016 * load }
        switch posture {
        case .neutral: return 0.037 * load + 0.17 * clamp(torsoShift,-1,1)
        case .outside: return 0.205 * load
        case .inside: return -0.145 * load
        }
    }
    public func riderPitch(_ vehicle: Vehicle) -> Float {
        let load = pitch(vehicle)
        return load*0.28 + (supportedPitch ?? load)*0.72
    }
    public func pitch(_ vehicle: Vehicle) -> Float {
        clamp(braking/9.81,-0.55,1)*(vehicle == .formula ? 0.025 : 0.14)
    }

    public func rightFrontShare(_ vehicle: Vehicle) -> Float {
        contactShares?.x ?? clamp(0.5+lateral*(vehicle == .formula ? 0.011 : 0.026))
    }

    /// Fallback load split across the rear axle. Lateral transfer depends
    /// on effective height / track width. A steering term represents jacking.
    /// Driver displacement moves only the mobile fraction of the total mass.
    public func rightRearShare(_ vehicle: Vehicle,_ posture: Posture) -> Float {
        if let measured = contactShares { return measured.y }
        let kart = vehicle != .formula
        let g = lateral/9.81
        let rental = vehicle == .electric || vehicle == .rt8
        let heightToTrack: Float = rental ? vehicle.cgHeight/1.14 : (kart ? 0.31 : 0.12)
        let transfer = g*heightToTrack
        let jack = kart ? -clamp(roadAngle*5,-1,1)*0.16*min(1,abs(g)*2) : 0
        let shift = (kart ? 0.24 : 0.015)*sin(lean(vehicle,posture))
        let rear = clamp(1-braking*(kart ? 0.046 : 0.008),0.55,1.3)
        return clamp(0.5 + (transfer + jack + shift)/rear)
    }

    public func axleEffect(_ vehicle: Vehicle, _ posture: Posture = .neutral) -> AxleEffect {
        let right = rightRearShare(vehicle,posture)
        let binding = vehicle == .formula ? 0 : min(right,1-right)*clamp(abs(lateral)/8)
        return AxleEffect(rightShare:right, drag:binding*1.8, turnFactor:1-binding*0.25)
    }
}

/// Instantaneous terms used by Drive. Binding reduces the turning
/// moment and adds rolling resistance while both rear tyres are loaded.
public struct AxleEffect {
    public let rightShare: Float
    public let drag: Float        // speed loss in m/s per second
    public let turnFactor: Float  // fraction of front turning moment
}

extension Lap {
    /// Time windows, rather than frame history, keep motion identical when
    /// paused, scrubbed, played backwards by a step or viewed at half speed.
    public func motion(at station: Float) -> Motion {
        let t = time(at:station)
        let a = pose(time:t-0.20), b = pose(time:t+0.025), p = pose(at:station)
        let future = pose(time:t+0.56)
        var motion = Motion()
        motion.chaseDirection = normalize(a.forward*0.65+p.forward*0.35)
        let accel = (b.forward*b.speed - a.forward*a.speed)/0.225
        motion.lateral = dot(left(p.forward),accel)
        motion.braking = -dot(p.forward,accel)
        let ahead = future.point-p.point
        motion.look = clamp(atan2(dot(left(p.forward),ahead),dot(p.forward,ahead)),-0.59,0.59)
        motion.lag = clamp(dot(left(p.forward),a.forward)*0.58,-0.20,0.20)
        motion.roadAngle = p.input.steering*0.46
        let u = wrap(station,track.length)/track.step
        let i = min(Int(u),samples.count-1)
        motion.wheelTravel = lerp(travel[i],travel[i+1],u-Float(i))
        return motion
    }
}
