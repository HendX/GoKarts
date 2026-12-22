import Foundation

/// Setup for the single-speed kart classes. Fuel is the fuel load carried for
/// the run. The stock power curves already include a 75 kg driver and 4 L.
public struct KartSetup: Codable, Equatable {
    public var driverKg = 75
    public var ballastKg = 0
    public var fuelLitres = 4
    public var rearTeethChange = 0
    public var brakePercent = 100
    public init() {}
    public func validated(for kart: Vehicle) -> Self {
        guard kart != .formula else { return Self() }
        var s = self
        s.driverKg = min(140,max(40,driverKg))
        s.ballastKg = min(25,max(0,ballastKg))
        s.fuelLitres = kart == .electric ? 4 : min(8,max(1,fuelLitres))
        s.rearTeethChange = kart == .two ? min(6,max(-6,rearTeethChange)) : 0
        s.brakePercent = min(100,max(60,brakePercent))
        return s
    }
    var extraLoad: Float { Float(ballastKg)+Float(fuelLitres-4)*0.74 }
}

extension Circuit {
    func setupMass(_ vehicle: Vehicle) -> Float {
        let setup = kartSetup.validated(for:vehicle)
        return referenceMass(vehicle)+Float(setup.driverKg-75)+setup.extraLoad
    }
    /// Mild tyre load sensitivity for the aggregate contact patches.
    func loadGrip(_ vehicle: Vehicle) -> Float { pow(referenceMass(vehicle)/setupMass(vehicle),0.14) }
    func pedalScale(_ vehicle: Vehicle) -> Float { Float(kartSetup.validated(for:vehicle).brakePercent)/100 }
    public var sprintRearTeeth: Int {
        Int((72*stockSprintRatio).rounded())+kartSetup.validated(for:.two).rearTeethChange
    }
}
