import Foundation

/// Adult N35 envelope published by P1. The rounded corner remains an
/// approximation shared by the contact projection and the outer rail.
public enum ElectricFootprint {
    public static let halfWidth: Float = 0.705
    public static let halfLength: Float = 1.018
    public static let cornerRadius: Float = 0.24

    /// Support of the rounded bumper on the road normal. The arguments
    /// are the forward axis projected on the road tangent and normal.
    public static func lateralExtent(along: Float, across: Float) -> Float {
        (halfWidth-cornerRadius)*abs(along) + (halfLength-cornerRadius)*abs(across) + cornerRadius
    }
}

public enum Vehicle: String, CaseIterable, Codable, Sendable {
    case four = "4-stroke", electric = "Electric", two = "2-stroke", formula = "Formula"
    case rt8 = "Sodi RT8"
    public var category: String {
        switch self {
        case .rt8: return "390 cc · 4-stroke"
        case .four: return "Petrol rental"
        case .electric: return "Electric rental"
        case .two: return "Petrol sprint"
        case .formula: return "High downforce"
        }
    }
    public var lesson: String {
        switch self {
        case .rt8: return "The 390 cc rental drives the rear axle through a centrifugal clutch. Release the brake as you turn and open the wheel to build speed onto the straight."
        case .four: return "With modest power, every lost km/h takes time to recover. Carry speed on a broad arc and avoid extra steering."
        case .electric: return "This motor pulls hard from low speed. Let the kart rotate, then squeeze on power as you open the wheel."
        case .two: return "This single-speed engine pulls hardest in its power band. Keep the revs up with one smooth steering input."
        case .formula: return "At high speed, downforce adds grip. Start with strong pressure and bleed it off as speed falls and steering builds."
        }
    }
    public var topSpeed: Float {
        switch self { case .rt8: 70/3.6; case .four: 19; case .electric: 20; case .two: 32; case .formula: 86 }
    }
    public var wheelbase: Float {
        switch self { case .electric: 1.070; case .formula: 3.2; default: 1.06 }
    }
    /// Estimated loaded centre-of-gravity height. For the heavy rental
    /// chassis, weight the low chassis and the seated driver separately.
    var cgHeight: Float {
        switch self {
        case .electric: (172*0.19+75*0.46)/247
        case .rt8: (150*0.18+75*0.46)/225
        case .two: 0.24
        case .four: 0.27
        case .formula: 0.29
        }
    }
    /// Static front load fraction. Also locates the centre of mass along
    /// the wheelbase for front and rear contact patch velocities.
    var frontShare: Float {
        switch self { case .electric: 0.44; case .four,.rt8: 0.43; case .two: 0.42; case .formula: 0.46 }
    }
    /// Ideal Ackermann angles for the two front hubs. Offset is positive right.
    public func frontWheelAngle(rack: Float, offset: Float) -> Float {
        let curvature = tan(rack)/wheelbase
        return atan2(wheelbase*curvature,1-offset*curvature)
    }
    public var clearance: Float { self == .formula ? 1.16 : 0.82 }
    public var coast: Float {
        switch self { case .rt8: 0.65; case .four: 0.72; case .electric: 1.25; case .two: 0.46; case .formula: 1.5 }
    }
    /// The electric controller blends out overrun braking near standstill.
    /// Keep a finite rolling loss so the kart settles when the pedal is lifted.
    /// Both the 2 m/s blending point and the rolling coefficient are estimates.
    func contactCoast(at speed: Float) -> Float {
        guard self == .electric, speed < 2 else { return coast }
        let u = max(0,speed*0.5)
        return lerp(0.015*9.80665,coast,u*u*(3-2*u))
    }
    static func petrolDrive(speed: Float,top: Float,watts: Float,torque: Float,loadedMass: Float) -> Float {
        let ratio = 3600*(2*Float.pi/60)/top
        let rpm = rentalRPM(axleEquivalent:speed*3600/top,throttle:1)
        let omega = rpm*(2*Float.pi/60)
        let wheelForce = min(torque,watts/omega)*ratio*0.88
        let resistance = 0.015*9.80665*loadedMass+0.5*1.20*0.55*speed*speed
        return max(0,(wheelForce-resistance)/loadedMass)*clamp((top-speed)/0.65)
    }
    public func power(_ speed: Float) -> Float {
        let drive: Float
        switch self {
        case .rt8: return Self.petrolDrive(speed:speed,top:topSpeed,watts:8700,torque:26.5,loadedMass:225)
        case .four: return Self.petrolDrive(speed:speed,top:topSpeed,watts:6300,torque:19.1,loadedMass:210)
        case .electric:
            // Rental controller envelope reconstructed from the timing runs.
            // Current limits launch torque, then the inverter limits power.
            let mass: Float = 247, wheelWatts: Float = 10000
            let schedule = max(0,(5.8-0.16*speed)*(1-pow(speed/topSpeed,3)))
            return min(schedule,wheelWatts/(mass*max(0.1,speed)))
        case .two:
            return Self.sprintDrive(speed:speed,rpmPerSpeed:405,top:topSpeed)
        case .formula: drive = 12.8 - 0.095 * speed
        }
        return max(0, drive * (1 - pow(speed/topSpeed, 3)))
    }
    static func sprintDrive(speed: Float,rpmPerSpeed: Float,top: Float) -> Float {
        // Single-speed senior 125. Published peak torque/power constrain
        // the envelope. Clutch engagement and intermediate torque are estimates.
        let rpm = sprintRPM(axleEquivalent:speed*rpmPerSpeed,throttle:1)
        let omega = rpm*(2*Float.pi/60)
        let belowPeak = exp(-pow((rpm-9000)/3200,2))
        let ratedTorque = 22000/(11500*2*Float.pi/60)
        let torqueCurve = rpm < 9000 ? 10.6+10.4*belowPeak : lerp(21,ratedTorque,clamp((rpm-9000)/2500))
        let torque = min(torqueCurve,22000/omega)
        let wheelForce = torque*(rpmPerSpeed*2*Float.pi/60)*0.93
        let drag: Float = 0.015*9.80665 + 0.5*1.20*0.52*speed*speed/165
        return max(0,wheelForce/165-drag)*clamp((top-speed)/0.85)
    }

    /// Quasi-static clutch slip, in crank RPM. As the shoes take up load,
    /// slip disappears smoothly and the crank follows the fixed axle ratio.
    static func sprintRPM(axleEquivalent: Float, throttle: Float) -> Float {
        let load = clamp(throttle)
        return clutchRPM(axleEquivalent:axleEquivalent,bite:1950+1300*load,lock:3500+1250*load)
    }

    static func rentalRPM(axleEquivalent: Float, throttle: Float) -> Float {
        let load = clamp(throttle)
        return clutchRPM(axleEquivalent:axleEquivalent,bite:1500+650*load,lock:2250+900*load)
    }

    private static func clutchRPM(axleEquivalent: Float, bite: Float, lock: Float) -> Float {
        let axle = max(0,axleEquivalent)
        let blend = clamp(axle/lock)
        return axle+bite*(1-blend)*(1-blend*blend)
    }

    /// Single-speed petrol driveline estimate, including clutch slip at launch.
    public func kartRPM(speed: Float, throttle: Float) -> Float? {
        switch self {
        case .four, .rt8: return Self.rentalRPM(axleEquivalent:speed*(3600/topSpeed),throttle:throttle)
        case .two: return Self.sprintRPM(axleEquivalent:speed*405,throttle:throttle)
        case .electric, .formula: return nil
        }
    }

    public func lateral(_ speed: Float) -> Float {
        switch self {
        case .rt8: 10.7
        case .four: 10.4
        case .electric: 10
        case .two: 14
        case .formula: 16 + 0.005 * speed * speed
        }
    }
    // Normalised combined grip. A rear-braked solid-axle kart loses
    // cornering capacity earlier than a car braking on both axles.
    // The exponent is a modelling choice, not measured tyre data.
    func brakeBudget(turning: Float) -> Float {
        let u = clamp(turning)
        return self == .formula ? sqrt(1-u*u) : powf(1-u,1.55)
    }
    func turnBudget(brake: Float, acceleration: Float) -> Float {
        let b = clamp(brake), a = clamp(acceleration)
        let brakingLimit = self == .formula ? sqrt(1-b*b) : 1-powf(b,1/1.55)
        return min(brakingLimit,sqrt(1-a*a))
    }
    /// Share excess demand between the two axes on the planner's grip
    /// boundary. Straight braking and feasible combinations stay unchanged.
    func combinedBrake(_ pressure: Float, turning: Float) -> Float {
        let demand = clamp(turning)
        let room = turnBudget(brake:pressure,acceleration:0)
        guard demand > room else { return pressure }
        // Rear-braked karts retain less turning authority under a hard stop.
        let turn = lerp(room,demand,self == .formula ? 0.58 : 0.42)
        return brakeBudget(turning:turn)
    }

    public func braking(_ speed: Float) -> Float {
        switch self {
        case .rt8: 6.7
        case .four: 6.4
        case .electric: 7.0
        case .two: 8.9
        case .formula: 15 + 0.006 * speed * speed
        }
    }
}
