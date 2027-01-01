import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Game response presets, not measured barrier certification data.
/// Only assign a specific construction when the mesh identifies it.
public enum BarrierResponse: CaseIterable {
    case modular, plastic, tyres, concrete, metal
    var coefficients: (friction: Float, restitution: Float) {
        switch self {
        case .modular: (0.16,0.045)
        case .plastic: (0.14,0.07)
        case .tyres: (0.28,0.025)
        case .concrete: (0.32,0.06)
        case .metal: (0.19,0.10)
        }
    }

    public static func hindmarshBlock(_ point: V, side: Float) -> Bool {
        let nearWall = point.x > 18 || point.x < -35 || point.y > 37
        let onGrid = abs(point.y)<0.3 && point.x<0.5
        return side < 0 && (nearWall || onGrid)
    }
}

public struct WallStrike {
    public let point, inward, impulse, before, after: V
    public let yawBefore, yawAfter, penetration, lostJoules: Float
    public let material: BarrierResponse
}

/// Quantities in the solver are per kg of vehicle, including force and moment.
/// x forward, y left. Offsets are measured to the right, matching frontWheelAngle.
struct KartContacts {
    static let halfTrack: Float = 0.57

    // Invert the contact-space effective mass. Try sticking first, then
    // solve the coupled normal equation at the sliding friction limit.
    static func reaction(closing: Float, slip: Float, nn: Float, nt: Float, tt: Float,
                         friction: Float, restitution: Float) -> (normal: Float, friction: Float) {
        guard closing > 0 else { return (0,0) }
        let target = closing*(1+restitution*clamp((closing-0.8)/2))
        let tangent = (nn*slip-nt*target)/(nn*tt-nt*nt)
        let normal = (target-nt*tangent)/nn
        if abs(tangent) <= friction*normal { return (normal,tangent) }
        let ratio = copysign(friction,tangent)
        let impulse = target/(nn+ratio*nt)
        return (impulse,impulse*ratio)
    }

    static func wallReaction(closing: Float, slip: Float, arm: Float, tangentArm: Float,
                             inertia: Float, friction: Float = 0.25, restitution: Float = 0) -> (normal: Float, friction: Float) {
        reaction(closing:closing,slip:slip,nn:1+arm*arm/inertia,nt:arm*tangentArm/inertia,
                 tt:1+tangentArm*tangentArm/inertia,friction:friction,restitution:restitution)
    }

    struct Patch {
        private var longitudinalRate: Float = 4
        private var rateChange: Float = 0
        var tyre = TyreState()
        var angle: Float = 0
        var ratio: Float = 0
        var roadSpeed: Float = 0
        var capacity: Float = 0
        var lateralLimit: Float = 0
        var normalisedSide: Float = 0

        mutating func prepare(load: Float, reference: Float, lateral: Float, traction: Float,
                              grip: Float, steer: Float, vx: Float, vy: Float,
                              camber: Float, rate: Float, dt: Float, compliantRear: Bool = false) {
            let c = cos(steer), s = sin(steer)
            angle = steer
            roadSpeed = vx*c+vy*s
            let crossSpeed = vy*c-vx*s
            let rolling = max(2,abs(roadSpeed))
            // Camber thrust needs rolling tread. Use the same low-speed
            // denominator as lateral slip so steering a parked kart cannot
            // produce a continuous lateral force or yaw moment.
            let alpha = -atan2(crossSpeed,rolling)+camber*0.045*(abs(roadSpeed)/rolling)
            let response = -expm1(-max(4,rolling)*dt/0.14)
            let slip = lerp(tyre.slip,alpha,response)
            // Sublinear force/load curve. A lifted wheel contributes no force.
            let weight = load*pow(max(0.16,load/reference),-0.09)*grip
            capacity = weight*traction
            let relativeLoad = max(0.20,load/reference)
            lateralLimit = weight*lateral
            tyre.slip = slip
            tyre.load = load
            normalisedSide = slip*rate
            if compliantRear {
                // The lighter patch on a solid axle should bind less.
                // Estimate effective footprint length from the load ratio.
                // Lateral slip consumes part of the sticking footprint. Reduce
                // longitudinal stiffness in proportion to pure lateral usage.
                let u = abs(normalisedSide)
                longitudinalRate = 4*(sqrt(relativeLoad)*(1-0.5*u*Self.saturation(u*u)))
                rateChange = max(0,rate-longitudinalRate)
            } else {
                longitudinalRate = 4*pow(relativeLoad,-0.70)
                rateChange = 0
            }
        }

        private static func saturation(_ squaredDemand: Float) -> Float {
            1/sqrt(sqrt(1+squaredDemand*squaredDemand))
        }

        // Shared brush-force circle. The axle solve and the committed patch
        // must use the same longitudinal force, including saturation in a turn.
        func forces(_ tread: Float, slide: Float) -> (x: Float,y: Float,usage: Float,k: Float) {
            let k = (tread-roadSpeed)/max(2,abs(roadSpeed))
            // At large wheelspin or lock, approach equal directional
            // stiffness. Otherwise the much steeper lateral demand lets
            // the shaft race away without taking force from cornering.
            // k^3/(1+k^2) is odd and monotone, as required by solveAxle.
            let x = k*(longitudinalRate+rateChange*(k*k/(1+k*k)))
            let r2 = x*x+normalisedSide*normalisedSide
            // Resolve the two demands together, before either can saturate.
            let scale = Self.saturation(r2)
            return (capacity*x*scale*(1-0.21*slide),lateralLimit*normalisedSide*scale,sqrt(r2),k)
        }

        mutating func commit(tread: Float, slide: Float) {
            let f = forces(tread,slide:slide)
            ratio = f.k
            tyre.locked = slide > 0.94
            tyre.longitudinal = f.x
            tyre.lateral = f.y
            let nx = capacity > 0 ? f.x/capacity : 0
            let ny = lateralLimit > 0 ? f.y/lateralLimit : 0
            tyre.usage = min(1,sqrt(nx*nx+ny*ny))
            tyre.scrub = tyre.load > 0 ? clamp(f.usage-1) : 0
        }

        mutating func resist(_ loss: Float) {
            tyre.longitudinal -= loss*tyre.load*clamp(roadSpeed/0.5,-1,1)
        }

        func telemetry(_ mass: Float) -> TyreContact {
            TyreContact(normal:tyre.load*mass*9.81,fx:tyre.longitudinal*mass,fy:tyre.lateral*mass,
                        slip:tyre.slip,usage:tyre.usage,steer:angle,ratio:ratio,inferred:false)
        }
    }

    var fl = Patch(), fr = Patch(), rl = Patch(), rr = Patch()
    var tread: Float?
    var diagonal: Float = 0
    var lateral: Float = 0
    var rearClearance = V.zero

    static func pair(_ l: Patch, _ r: Patch) -> TyreState {
        var pair = TyreState()
        let sum = l.tyre.load+r.tyre.load
        pair.load = sum
        pair.slip = lerp(l.tyre.slip,r.tyre.slip,r.tyre.load/max(0.001,sum))
        pair.longitudinal = l.tyre.longitudinal+r.tyre.longitudinal
        pair.lateral = l.tyre.lateral+r.tyre.lateral
        pair.usage = max(l.tyre.usage,r.tyre.usage)
        pair.scrub = max(l.tyre.scrub,r.tyre.scrub)
        pair.locked = l.tyre.locked && r.tyre.locked
        return pair
    }

    mutating func solveAxle(_ vehicle: Vehicle, speed: Float, power: Powertrain, dt: Float) -> Float {
        let initial = tread ?? speed
        // Implicit angular momentum balance in tread-speed units. Holding
        // the previous lock state for one substep keeps the residual monotone.
        let inertia = vehicle.axleMassFraction
        let skid = power.canLock && power.brake > 0 ? clamp((1-abs(initial)/max(0.1,abs(speed))-0.10)/0.90) : 0
        let slide = skid*skid*(3-2*skid)
        let free = initial + power.drive*dt/inertia
        let brake = power.brake*dt/inertia
        var lo = free - brake - (rl.capacity+rr.capacity)*dt/inertia
        var hi = free + brake + (rl.capacity+rr.capacity)*dt/inertia
        // Dry friction can hold zero without driving the wheels backwards.
        for _ in 0..<16 {
            let mid = (lo+hi)*0.5
            let force = rl.forces(mid,slide:slide).x+rr.forces(mid,slide:slide).x
            let rolling = free-force*dt/inertia
            let next = copysign(max(0,abs(rolling)-brake),rolling)
            if mid < next { lo = mid } else { hi = mid }
        }
        let value = lo <= 0 && hi >= 0 ? Float(0) : (lo+hi)*0.5
        tread = value
        rl.commit(tread:value,slide:slide)
        rr.commit(tread:value,slide:slide)
        return power.canLock && power.brake > 0 ? max(0,abs(speed)-abs(value)) : 0
    }
}

extension Vehicle {
    var caster: Float { self == .two ? 0.23 : 0.17 }
    var scrubRadius: Float { 0.045 }
    var yawInertiaPerMass: Float { wheelbase*wheelbase*(self == .two ? 0.285 : 0.30) }
    var axleMassFraction: Float { self == .two ? 0.044 : 0.036 }
}

/// Quasi-static roll equilibrium, with vertical tyre springs at the hubs
/// and one torsion spring between the axles. Distances in m, loads in N.
/// See TECHNICAL_DECISIONS.md for the reference kart and limitations.
struct KartCompliance {
    let diagonalRate: Float
    let rearRollShare: Float

    init(frontRate: Float, rearRate: Float, torsionPerRadian: Float,
         track: Float, frontShare: Float) {
        let front = 1/frontRate, rear = 1/rearRate
        // A diagonal increment F twists the rails by F * track / K.
        // At each hub that contributes another half-track times the angle.
        let frame = track*track/(2*torsionPerRadian)
        let compliance = front+rear+frame
        diagonalRate = 1/compliance
        // Apply the lateral roll moment at the CG on a uniform frame.
        // With rigid rails only the relative tyre rates set the roll split.
        rearRollShare = (front+frame*(1-frontShare))/compliance
    }

    static let sprint = KartCompliance(frontRate:75000,rearRate:100000,
                                       torsionPerRadian:164*180/Float.pi,
                                       track:2*KartContacts.halfTrack,frontShare:Vehicle.two.frontShare)
}

extension Chassis {
    mutating func solveKart(_ vehicle: Vehicle, mass: Float, speed: Float, beta: Float, delta: Float,
                            power: Powertrain, dt: Float, lean: Float,
                            frontGrip: V, rearGrip: V, frontKerb: V, rearKerb: V,
                            frontLoss: V, rearLoss: V)
        -> (speed: Float,course: Float,lateral: Float) {
        let l = vehicle.wheelbase, balance = vehicle.frontShare
        let b = l*balance, a = l-b, half = KartContacts.halfTrack
        let vx = speed*cos(beta), vy = speed*sin(beta)
        let f = balance+transfer, r = 1-f
        let sprint = vehicle == .two
        let caster = vehicle.caster
        let toe: Float = sprint ? 0.0014 : 0
        let camber = sin(caster)*sin(delta)
        // Quasi-static total roll moment, with a compliant diagonal mode.
        // Steering displaces the contact at the scrub radius. Transfer equal
        // and opposite fractions at each axle to conserve the total load.
        let total = clamp((kart.lateral/9.81*vehicle.cgHeight+0.16*sin(lean))/(2*half),-0.49,0.49)
        let electric = vehicle == .electric
        let compliant = electric || vehicle == .four || sprint
        let jackRate: Float, rearRollShare: Float
        if sprint {
            // Convert absolute spring force to the solver's weight fractions.
            let springs = KartCompliance.sprint
            jackRate = springs.diagonalRate/(mass*9.81)
            rearRollShare = springs.rearRollShare
        } else {
            // Separate rental calibration in weight fractions per metre.
            jackRate = electric ? 36 : 84
            rearRollShare = 0.44
        }
        let jack = camber*vehicle.scrubRadius*jackRate
        let kerb = (frontKerb.x-frontKerb.y-rearKerb.x+rearKerb.y)*0.058*clamp(speed/8)
        let response = -expm1(-dt*(sprint ? 40 : 26))
        kart.diagonal = lerp(kart.diagonal,jack+kerb,response)
        let requested = total*rearRollShare+kart.diagonal
        let split = clamp(requested,max(-r/2,total-f/2),min(r/2,total+f/2))
        if sprint {
            // Once a rear contact opens, the remaining displacement across
            // the diagonal appears at that hub. No tensile tyre force.
            let excess = max(0,abs(requested)-r/2)
            let gap = 2*excess*mass*9.81/KartCompliance.sprint.diagonalRate
            kart.rearClearance = requested > 0 ? V(gap,0) : V(0,gap)
        }
        let rearRight = r/2+split, frontRight = f/2+total-split
        let leftSteer = vehicle.frontWheelAngle(rack:delta,offset:half)+toe
        let rightSteer = vehicle.frontWheelAngle(rack:delta,offset:-half)-toe
        let limit = power.lateral
        let stiffness: Float = electric ? 34 : Self.kartStiffness
        // prepare() already applies the patch load and a sublinear
        // load sensitivity. Dividing by the instantaneous axle fraction
        // here cancels pitch transfer and overworks the light front end
        // on power. Preserve the sprint kart's static rear advantage.
        let frontMu: Float, rearMu: Float
        if electric {
            frontMu = 1.10*limit
            rearMu = frontMu
        } else if sprint {
            frontMu = limit
            rearMu = limit*1.18
        } else {
            // Retain the separate petrol rental calibration.
            frontMu = limit*(balance+0.25*transfer)/f
            rearMu = limit*1.18*(1-balance-0.25*transfer)/r
        }
        let braking = power.brake > 0 && power.brake >= power.drive
        let traction = braking ? power.brakeLimit/(1-balance-0.12) : power.driveLimit/0.61
        let leftSpeed = vx-yaw*half, rightSpeed = vx+yaw*half
        kart.fl.prepare(load:max(0,f-frontRight),reference:balance/2,lateral:frontMu,traction:0,
                        grip:frontGrip.x,steer:leftSteer,vx:leftSpeed,vy:vy+a*yaw,camber:camber,rate:stiffness,dt:dt)
        kart.fr.prepare(load:max(0,frontRight),reference:balance/2,lateral:frontMu,traction:0,
                        grip:frontGrip.y,steer:rightSteer,vx:rightSpeed,vy:vy+a*yaw,camber:camber,rate:stiffness,dt:dt)
        kart.rl.prepare(load:max(0,r-rearRight),reference:(1-balance)/2,lateral:rearMu,traction:traction,
                        grip:rearGrip.x,steer:0,vx:leftSpeed,vy:vy-b*yaw,camber:0,rate:stiffness*1.03,dt:dt,compliantRear:compliant)
        kart.rr.prepare(load:max(0,rearRight),reference:(1-balance)/2,lateral:rearMu,traction:traction,
                        grip:rearGrip.y,steer:0,vx:rightSpeed,vy:vy-b*yaw,camber:0,rate:stiffness*1.03,dt:dt,compliantRear:compliant)
        // Free-rolling unbraked fronts. The rear pair has one angular speed.
        kart.fl.commit(tread:kart.fl.roadSpeed,slide:0)
        kart.fr.commit(tread:kart.fr.roadSpeed,slide:0)
        rearSpeedDeficit = kart.solveAxle(vehicle,speed:vx,power:power,dt:dt)
        // Rolling resistance opposes local motion. Crossing a verge with
        // only two tyres therefore produces a moment about the chassis.
        kart.fl.resist(frontLoss.x)
        kart.fr.resist(frontLoss.y)
        kart.rl.resist(rearLoss.x)
        kart.rr.resist(rearLoss.y)
        front = KartContacts.pair(kart.fl,kart.fr)
        rear = KartContacts.pair(kart.rl,kart.rr)
        let xl = kart.fl.tyre.longitudinal*cos(leftSteer)-kart.fl.tyre.lateral*sin(leftSteer)
        let xr = kart.fr.tyre.longitudinal*cos(rightSteer)-kart.fr.tyre.lateral*sin(rightSteer)
        let yf = kart.fl.tyre.lateral*cos(leftSteer)+kart.fr.tyre.lateral*cos(rightSteer)
               + kart.fl.tyre.longitudinal*sin(leftSteer)+kart.fr.tyre.longitudinal*sin(rightSteer)
        let fx = xl+xr+rear.longitudinal, fy = yf+rear.lateral
        let moment = a*yf-b*rear.lateral+half*(xr-xl+kart.rr.tyre.longitudinal-kart.rl.tyre.longitudinal)
        let lateral = fy*cos(beta)-fx*sin(beta), along = fx*cos(beta)+fy*sin(beta)
        let inertia = vehicle.yawInertiaPerMass
        // Integrate the impulse in the instantaneous travel frame, then
        // convert the vector back to the scalar speed and heading that Drive
        // stores. This remains defined through a stop without dividing by
        // speed or imposing a steering-derived yaw at low speed.
        yaw += dt*moment/inertia
        let forward = speed+along*dt, side = lateral*dt
        let next = max(0,hypot(forward,side)-power.drag*dt)
        let course: Float = next > 0 ? atan2(side,forward) : 0
        transfer = lerp(transfer,clamp(-fx*vehicle.cgHeight/(l*9.81),-0.16,0.19),-expm1(-24*dt))
        kart.lateral = lerp(kart.lateral,fy,response)
        return (next,course,lateral)
    }
}
