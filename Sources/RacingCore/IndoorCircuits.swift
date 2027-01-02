import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Dry baseline for each tyre compound. Grip, wear and groove contrasts
/// are estimates. The track guide and class data live in Calibration.md.
public enum KartSurface: String {
    case asphalt = "Asphalt", concrete = "Indoor concrete", sealed = "Sealed indoor pavement"
    case prepared = "Syrup-prepared concrete", indoorAsphalt = "Indoor asphalt (estimated)"

    public var grip: Float {
        switch self {
        case .asphalt: 1
        case .concrete: 1.18
        case .sealed: 0.83
        case .indoorAsphalt: 1.03
        case .prepared: 1.12
        }
    }
    var wearScale: Float {
        switch self {
        case .sealed: 0.72
        case .prepared: 0.88
        default: 1
        }
    }
    func grooveGrip(outside: Float) -> Float {
        self == .prepared ? 1 - 0.20*clamp(outside) : 1
    }
}

extension Venue {
    public var surface: KartSurface {
        switch self {
        case .fortWayne: .prepared
        case .auscarts: .indoorAsphalt
        case .hindmarsh: .concrete
        case .wandsworth,.stratford,.warrington,.edmonton,.indoor,.bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin,.driftCity: .sealed
        default: .asphalt
        }
    }
    public var reconstruction: String? {
        switch self {
        case .bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin: "Map estimate · Scale and ramps approximate"
        case .driftCity: "Onboard study · Scale and ramps estimated"
        case .stratford,.wandsworth: "Builder length and width · Layout and ramps estimated"
        case .edmonton,.warrington: "Venue length and turn count · Layout, width and ramps estimated"
        case .auscarts: "450 m · Traced venue illustration · Camber and width estimated"
        case .fortWayne: "2026 oval · 1/7 mile · Width and end radii estimated"
        default: nil
        }
    }
    var publishedLength: Float? {
        switch self {
        case .hindmarsh: 300
        case .auscarts: 450
        case .fortWayne: 1609.344/7
        default: nil
        }
    }
    static let rumblePlan: [(Float,Float,Float,String)] = [
        (32,0,11.95,"Turn one"),(32,24,11.95,"Turn two"),(-32,24,11.95,"Turn three"),(-32,0,11.95,"Turn four")]
}

extension Circuit {
    public var hasElevation: Bool { usesDeck || terrain != nil || venueTerrain != nil || camberedIsland != nil }
    // Auscarts describes its first hairpin as cambered. Approximate a smooth
    // dished corner. The centre and scale follow the tangent plan above.
    public var camberedIsland: SIMD4<Float>? {
        if let installation { return installation.bowl }
        guard venue == .auscarts else { return nil }
        let p = Auscarts.plan(V(831,266))*geographicScale
        return SIMD4(p.x,p.y,73*geographicScale,0.60)
    }
    // Estimated gearing setup for a visiting senior sprint kart. Short circuits
    // use up to six extra rear teeth relative to a 72-tooth long-track setup.
    var sprintFinalDriveScale: Float { Float(sprintRearTeeth)/72 }
    var stockSprintRatio: Float {
        // IWT Kartsport's Monarto TaG Rotax baseline is 12/79 for light and heavy.
        if hasClubPaddock { return 79.0/72.0 }
        return 1+(6*clamp((1000-length)/550)).rounded()/72
    }

    public func kartRPM(_ vehicle: Vehicle,speed: Float,throttle: Float) -> Float? {
        switch vehicle {
        case .two: return vehicle.kartRPM(speed:speed*sprintFinalDriveScale,throttle:throttle)
        case .four:
            return Vehicle.rentalRPM(axleEquivalent:speed*3600/petrolGearingSpeed,throttle:throttle)
        default: return vehicle.kartRPM(speed:speed,throttle:throttle)
        }
    }
    // Kranji's hire-speed programme caps the kart independently of gearing.
    private var petrolGearingSpeed: Float { rentalDrive?.gearing ?? (worldCircuit == .kranji ? Vehicle.four.topSpeed : speedLimit(.four)) }

    public var rentalDrive: TrackDocument.PetrolDrive? {
        if let sessionRules { return sessionRules.petrol }
        // The 200 cc class uses GX200 output as a proxy.
        guard venue == .edmonton else { return nil }
        return .init(limit:45*0.44704,mass:195,watts:4300,torque:12.4)
    }

    func referenceMass(_ vehicle: Vehicle) -> Float {
        let reference: Float
        switch vehicle {
        case .four:
            switch venue {
            case .auscarts: reference = 205 // Estimated 130 kg ready to run, plus the reference driver.
            case .fortWayne: reference = 163.3
            default: reference = (rentalDrive ?? .standard).mass
            }
        case .rt8: reference = 225
        case .electric: reference = 247
        case .two: reference = 165
        case .formula: reference = 800
        }
        return reference
    }

    /// Net longitudinal acceleration in m/s². The GT5 R rating applies
    /// to the recommended Melbourne rental, regardless of the input device.
    public func power(_ vehicle: Vehicle, at speed: Float) -> Float {
        stockPower(vehicle,at:speed)*(referenceMass(vehicle)/setupMass(vehicle))
    }
    private func stockPower(_ vehicle: Vehicle, at speed: Float) -> Float {
        if vehicle == .two {
            return Vehicle.sprintDrive(speed:speed,rpmPerSpeed:405*sprintFinalDriveScale,top:speedLimit(vehicle))
        }
        if vehicle == .four && worldCircuit == .genk {
            return Vehicle.petrolDrive(speed:speed,top:petrolGearingSpeed,watts:6300,torque:19.1,loadedMass:210)
        }
        if vehicle == .electric { return vehicle.power(speed)*electricPower.torqueFraction }
        if vehicle == .four, let drive = rentalDrive {
            return drive.acceleration(at:speed)
        }
        if venue == .fortWayne && vehicle == .four {
            // 360 lb clone class including driver. Engine and gearing are estimated.
            return Vehicle.petrolDrive(speed:speed,top:vehicle.topSpeed,watts:4900,torque:13.5,loadedMass:163.3)
        }
        guard venue == .auscarts && vehicle == .four else { return vehicle.power(speed) }
        return Vehicle.petrolDrive(speed:speed,top:speedLimit(vehicle),watts:6.5*745.7,torque:13.2,loadedMass:referenceMass(vehicle))
    }
}
