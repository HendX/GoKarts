import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Forces divided by vehicle mass, in m/s². Longitudinal limits are
/// straight-line limits, before the tyres also have to corner.
struct Powertrain {
    var lateral, drive, brake, drag, brakeLimit, driveLimit: Float
    var bias: Float = 0
    var throttle: Float = 0
    var canLock = false
    var motorShare: Float = 0
    var coast: Float = 0
}

/// State at a contact patch pair. Slip is signed in radians, positive left.
/// Usage is the fraction of the combined tyre force envelope being used.
public struct TyreState {
    static let peakDemand: Float = 1.25
    public internal(set) var locked = false
    public internal(set) var slip: Float = 0
    public internal(set) var usage: Float = 0
    public internal(set) var scrub: Float = 0
    public internal(set) var longitudinal: Float = 0
    public internal(set) var lateral: Float = 0
    public internal(set) var load: Float = 0.5

    // Lateral force per unit vehicle mass times the lateral slip speed,
    // divided by forward speed. Pure longitudinal braking contributes zero.
    public var lateralScrubWorkPerMetre: Float {
        abs(lateral)*abs(sin(slip))
    }

    init() {}
    init(slip: Float, load: Float, stiffness: Float, limit: Float, request: Float, capacity: Float, canLock: Bool, rollingSign: Float = 1, brakeSlide: Float? = nil) {
        self.load = load
        self.slip = slip
        // Smoothly round off the linear cornering stiffness near the peak.
        let s = slip*stiffness
        let q = s*s*s
        let y = s/powf(1+q*q,1/6)*(1-0.10*clamp((abs(s)-Self.peakDemand)/2))
        let slide = brakeSlide ?? (canLock && -rollingSign*request > capacity*1.03 ? 1 : 0)
        locked = slide >= 0.94
        let x = clamp(request/max(0.01,capacity),-1,1)
        let combined = sqrt(x*x+y*y)
        let scale = 1/max(1,combined)
        longitudinal = capacity*x*scale*(1-0.21*slide)
        lateral = limit*y*scale*(1-0.62*slide)
        usage = min(1,combined)
        scrub = clamp((abs(s)-1)*0.65 + max(0,combined-1))
    }
}

/// Dynamic single-track model. The heading and direction of travel are
/// separate. Tyre forces change the latter, their moments change the former.
struct Chassis {
    static let kartStiffness: Float = 24
    static let formulaStiffness: Float = 32

    /// Velocity heading of the front axle in the body frame, positive left.
    func frontDirection(_ vehicle: Vehicle, vx: Float, vy: Float) -> Float {
        let lever = vehicle.wheelbase*(1-vehicle.frontShare)
        return atan2(vy+lever*yaw,max(2,vx))
    }

    var kart = KartContacts()
    var yaw: Float = 0
    var transfer: Float = 0
    // Difference between rolling and actual rear tread speed (m/s).
    var rearSpeedDeficit: Float = 0
    var front = TyreState()
    var rear = TyreState()

    mutating func solve(vehicle: Vehicle, speed v: Float, dt: Float, delta: Float,
                        beta: Float, power: Powertrain, axle: AxleEffect, trim: CarTrim?,
                        frontBump: Float, rearBump: Float,
                        frontGrip: Float, rearGrip: Float) -> (speed: Float, course: Float, lateral: Float) {
        let kart = vehicle != .formula
        let l = vehicle.wheelbase
        let balance = vehicle.frontShare
        let b = l*balance, a = l-b
        // The tyre model is singular at rest. Blend in rolling geometry at
        // walking speed, where neither the tread nor the chassis can slide far.
        let blend = kart ? clamp((v-1.8)/2.6) : clamp((v-3)/5)
        let bodyVx = v*cos(beta), vy = v*sin(beta)
        let rollingSign: Float = bodyVx < 0 ? -1 : 1
        let vx = max(2,abs(bodyVx))
        // Contact-patch deformation builds over distance after a steering
        // change. Use independent axle states so a quick reversal unwinds
        // the previous tyre force before it builds in the other direction.
        let relaxationLength: Float = kart ? 0.14 : 0.34
        let response = 1-exp(-max(4,v)*dt/relaxationLength)
        let frontSlip = lerp(front.slip,rollingSign*delta-frontDirection(vehicle,vx:vx,vy:vy),response)
        let rearSlip = lerp(rear.slip,-atan2(vy-b*yaw,vx),response)
        let f = balance+transfer, r = 1-f
        let stiffness = kart ? Self.kartStiffness : Self.formulaStiffness
        let limit = power.lateral
        // Lateral stiffness is less load-sensitive than vertical force.
        let lateralShift = transfer*(kart ? 0.25 : transfer < 0 ? 0.72 : 0.20)
        var frontLimit = limit*(balance+lateralShift)*frontGrip
        var rearLimit = limit*(1-balance-lateralShift)*rearGrip*(kart ? 1.06 : 1.10)
        let frontBrake = power.brake*power.bias
        let rearBrake = power.brake-frontBrake
        var frontCapacity = power.brakeLimit*f*frontGrip
        var rearCapacity = rearBrake > 0 && rearBrake >= rollingSign*power.drive ?
            power.brakeLimit*rearGrip*(kart ? r/(1-balance-0.12) : r) :
            power.driveLimit*rearGrip*clamp(r/(kart ? 0.61 : 0.60),0.6,1.12)
        var frontRate = stiffness, rearRate = stiffness*1.03
        var resistance: Float = kart ? 0.18 : 0.25
        if let t = trim {
            // Weight each side by the previous lateral acceleration. Left
            // turns load the right tyres even while the driver countersteers.
            let corner = clamp((front.lateral+rear.lateral)/max(1,limit),-1,1)
            let outside = 0.5+0.37*corner
            let pf = lerp(t.frontPressure.x,t.frontPressure.y,outside)
            let pr = lerp(t.rearPressure.x,t.rearPressure.y,outside)
            let aero = t.aeroBalance*clamp(1-16/limit)
            let roll = abs(corner)*t.rollBalance*0.043
            let diff = lerp(t.offDiff*0.07,t.onDiff*0.14,power.throttle)
            let kerbF = frontBump*t.frontBump, kerbR = rearBump*t.rearBump
            frontLimit *= 1+aero-roll+0.028*t.frontAngle*abs(corner)-0.024*pf-kerbF
            rearLimit *= 1-aero+roll+0.028*t.rearAngle*abs(corner)-0.024*pr-kerbR
            frontRate *= 1+0.08*t.frontToe+0.09*t.frontSpring+0.035*pf
            rearRate *= 1+0.07*t.rearToe+0.08*t.rearSpring+0.035*pr
            frontCapacity *= 1-0.018*t.frontAngle-0.02*pf-kerbF
            rearCapacity *= 1-0.018*t.rearAngle-0.02*pr-kerbR
            if power.drive > 0 { rearCapacity *= 1+0.13*t.onDiff*abs(corner) }
            resistance += diff+t.rearToe*0.045
        }
        front = TyreState(slip:frontSlip,load:f,stiffness:frontRate,limit:frontLimit,
                          request:-rollingSign*frontBrake,capacity:frontCapacity,canLock:power.canLock,rollingSign:rollingSign)
        var brakeSlide: Float?
        if kart {
            // Excess brake torque must spin down the axle and both wheels
            // before the rear can slide as a locked pair. J/(mass*r²) is an
            // estimated equivalent rotating mass fraction for a sprint axle.
            let equivalentMass: Float = vehicle == .two ? 0.044 : 0.036
            let deficitRate = (rearBrake-power.drive-rearCapacity)/equivalentMass
            rearSpeedDeficit = power.canLock ? clamp(rearSpeedDeficit+deficitRate*dt,0,v) : 0
            let ratio = rearSpeedDeficit/max(1,v)
            let postPeak = clamp((ratio-0.10)/0.90)
            brakeSlide = postPeak*postPeak*(3-2*postPeak)
        }
        rear = TyreState(slip:rearSlip,load:r,stiffness:rearRate,limit:rearLimit,
                         request:power.drive-rollingSign*rearBrake,capacity:rearCapacity,canLock:power.canLock,rollingSign:rollingSign,brakeSlide:brakeSlide)
        let cs = cos(delta), sn = sin(delta)
        let fx = front.longitudinal*cs - front.lateral*sn + rear.longitudinal
        let fyFront = front.lateral*cs + front.longitudinal*sn
        let fy = fyFront + rear.lateral
        // The solid axle resists yaw when both rear tyres are loaded.
        let damping = yaw*l*l*resistance
        let moment = a*fyFront*axle.turnFactor - b*rear.lateral - damping
        let inertia = l*l*(kart ? 0.30 : 0.24)
        let rollingYaw = rollingSign*v*tan(delta)/l
        let previous = yaw
        yaw = lerp(rollingYaw,yaw+moment*dt/inertia,blend)
        let bodyRotation = (previous+yaw)*0.5*dt
        let lateral = -fx*sin(beta) + fy*cos(beta)
        let along = fx*cos(beta) + fy*sin(beta)
        let alongTravel = lerp(rollingSign*(rear.longitudinal+front.longitudinal),along,blend)
        let acceleration = min(power.drive,alongTravel)-power.drag
        // Load transfer depends on tyre forces. Aero drag slows the body
        // directly, and downforce dilutes the fractional transfer at speed.
        let height = vehicle.cgHeight
        let vertical: Float = kart ? 9.81 : max(9.81,limit/1.63)
        let load = clamp(-along*rollingSign*height/(l*vertical),-0.16,0.19)
        transfer = lerp(transfer,load,1-exp(-dt*(kart ? 24 : 16)))
        let rollingBeta = atan2(b*rollingYaw,rollingSign*max(v,0.01))
        let difference = rollingBeta-beta
        let rollingCorrection = rollingSign < 0 ? atan2(sin(difference),cos(difference)) : difference
        let rotation = lerp(bodyRotation+rollingCorrection,lateral*dt/max(1,v),blend)
        // Drive integrates the road gradient before clamping speed at a stop.
        return (v+acceleration*dt,rotation,lerp(rollingYaw*v,lateral,blend))
    }
}
