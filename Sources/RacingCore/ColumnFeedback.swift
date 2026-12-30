import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Estimated torque at the driver rim, positive right. Values in N m,
/// distances in metres and angles in radians. The HID device receives only
/// the bounded fraction, never the uncompressed moment.
public struct ColumnFeedback {
    public struct Sources: OptionSet {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let caster = Self(rawValue:1)
        public static let tyre = Self(rawValue:2)
        public static let scrub = Self(rawValue:4)
        public static let jack = Self(rawValue:8)
        public static let friction = Self(rawValue:16)
        public static let surface = Self(rawValue:32)
        public static let all: Self = [.caster,.tyre,.scrub,.jack,.friction,.surface]
    }
    public struct Sample {
        public var mechanical: Float = 0, pneumatic: Float = 0, scrub: Float = 0, jack: Float = 0
        public var friction: Float = 0, surface: Float = 0
        public var raw: Float = 0, filtered: Float = 0, output: Float = 0
        public var angle: Float = 0, velocity: Float = 0, lateral: Float = 0
        public var mechanicalTrail: Float = 0, pneumaticTrail = SIMD2<Float>.zero
        public var loads = SIMD2<Float>.zero, slips = SIMD2<Float>.zero
        public var inferred = true, compressed = false, slewLimited = false, unstable = false
        public var released = false
        public init() {}
    }

    public private(set) var sample = Sample()
    private var previous: Float?
    private var travel: Float = 0
    private var lastDirection: Float = 0
    private var reversals = 0
    private var age: Float = 0
    private var hold: Float = 0
    private var output: Float = 0
    public init() {}

    // A short repeated, fast oscillation is distinct from one change of
    // lock. Require a quiet interval before permitting a ramp back in.
    private mutating func unstable(_ rate: Float, _ dt: Float) -> Bool {
        age += dt
        if age > 0.145 { reversals = 0 }
        if abs(rate) > 2.4 {
            let sign = copysign(Float(1),rate)
            if sign != lastDirection {
                if lastDirection != 0 && age <= 0.145 { reversals += 1 }
                lastDirection = sign
                age = 0
            }
        }
        if reversals >= 4 { hold = 0.45; reversals = 0 }
        if hold > 0 { hold = abs(rate) > 1 ? 0.45 : max(0,hold-dt) }
        return hold > 0
    }

    @discardableResult public mutating func update(_ d: Drive, wheel: Float, range: Float, lock: Float,
                                                  limit: Float, gain: Float = 1, dt: Float, surfaceStep: Float? = nil,
                                                  enabled: Sources = .all) -> Sample {
        let roadStep = surfaceStep ?? dt
        guard dt > 0, dt <= 0.075, roadStep > 0, roadStep <= 0.075, wheel.isFinite, range.isFinite, lock.isFinite, limit.isFinite,
              limit > 0, gain.isFinite, d.pose.speed.isFinite, !d.inReverse else {
            self = Self()
            return sample
        }
        var s = Sample()
        let deg = Float.pi/180
        s.angle = clamp(wheel,-1,1)*clamp(range,180,2160)*deg/2
        let velocity = (s.angle-(previous ?? s.angle))/dt
        previous = s.angle
        s.velocity = velocity
        s.unstable = unstable(velocity,dt)
        let v = d.lap.vehicle, speed = d.pose.speed
        let tyres = d.tyreContacts
        let l = tyres[0], r = tyres[1]
        s.inferred = l.inferred || r.inferred
        s.loads = SIMD2(l.normal,r.normal)
        s.slips = SIMD2(l.slip,r.slip)
        s.lateral = tyres.reduce(0) { $0 + $1.fy*cos($1.steer) + $1.fx*sin($1.steer) } / d.loadedMass
        let ratio = 0.46/(clamp(lock,30,4320)*deg/2)
        s.mechanicalTrail = 0.13*tan(v.caster)
        let reference = d.loadedMass*9.81*v.frontShare/2
        func trail(_ tyre: TyreContact) -> Float {
            guard tyre.normal > 1 else { return 0 }
            // Approximate footprint growth and loss of adhering length
            // near peak slip. Longitudinal demand uses the same footprint.
            let footprint = 0.024*sqrt(clamp(tyre.normal/reference,0,2))
            let slip = tyre.slip*Chassis.kartStiffness/TyreState.peakDemand
            let longitudinal = clamp(abs(tyre.fx)/(tyre.normal*max(0.2,v.lateral(speed)/9.81)))
            return footprint*sqrt(1-longitudinal*longitudinal)/(1+slip*slip)
        }
        s.pneumaticTrail = SIMD2(trail(l),trail(r))
        // Virtual work through the steering ratio. Axle-model loads are
        // explicitly identified as inferred. Scrub arms have opposite signs.
        if enabled.contains(.caster) { s.mechanical = (l.fy+r.fy)*s.mechanicalTrail*ratio }
        if enabled.contains(.tyre) { s.pneumatic = (l.fy*s.pneumaticTrail.x+r.fy*s.pneumaticTrail.y)*ratio }
        if enabled.contains(.scrub) { s.scrub = (l.fx-r.fx)*v.scrubRadius*ratio }
        if enabled.contains(.jack) {
            s.jack = (l.normal-r.normal)*v.scrubRadius*sin(v.caster)*cos(d.motion.roadAngle)*ratio
        }
        if enabled.contains(.friction) {
            // Passive bearing/seal drag. Never interpolate across a reversal.
            s.friction = -0.12*tanh(velocity*4)-0.32*tanh(velocity*0.32)
        }
        if enabled.contains(.surface) {
            travel = wrap(travel+speed*roadStep/Circuit.rippleSpacing,1)
            let side = d.kerbBySide
            let wave = sin(travel*2*Float.pi)*clamp(1/(3*dt*max(1,speed/Circuit.rippleSpacing)))
            let impulse = clamp((d.contact-0.15)/0.13)
            let road = d.lap.track.section(d.pose.station)
            let direction: Float = dot(d.pose.point-road.point,left(road.forward)) > 0 ? 1 : -1
            s.surface = (0.35*(side.x-side.y)+0.86*wave*d.kerb) + direction*impulse*0.7
        }
        s.raw = s.mechanical+s.pneumatic+s.scrub+s.jack+s.friction+s.surface
        guard s.raw.isFinite else { self = Self(); return sample }
        let cap = min(limit,SteeringFeedback.limit)
        if speed <= 0.35 || s.unstable {
            output = 0
        } else {
            let rolling = clamp((speed-0.35)/2.15)
            // Short time constant, no centre spring. Compression is separate
            // from the user's absolute safety ceiling. R3 peak = 3.9 N m.
            let demand = s.raw*rolling
            s.filtered = sample.filtered+(demand-sample.filtered)*(-expm1(-dt/0.006))
            // Long travel reduces mechanical leverage. Compensate in the
            // output map only, up to 2.5× at 675° and beyond. A rational
            // soft knee retains a gradient through sustained cornering.
            let makeup = clamp(lock/270,1,2.5)
            let x = s.filtered*clamp(gain,0.25,2)*makeup/3.9
            s.compressed = abs(x) > 0.8
            let target = cap*x/sqrt(1+x*x)
            let step = dt*cap*18
            s.slewLimited = abs(target-output) > step
            let next = clamp(output+clamp(target-output,-step,step),-cap,cap)
            // Never keep pushing into a reversed load just to respect the
            // build rate. Release to neutral and build the new side from zero.
            s.released = next != 0 && (target == 0 || next.sign != target.sign)
            output = s.released ? 0 : next
            s.output = output
        }
        sample = s
        return s
    }
}
