import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

public enum FormulaSection: String, CaseIterable, Codable {
    case hairpin = "Foundry", right = "Quarry", sweeper = "Meridian", left = "Harbour"
    public var name: String { rawValue }
    public var radius: Float {
        switch self { case .hairpin: 23; case .right: 50; case .sweeper: 108; case .left: 36 }
    }
    public var sign: Float { self == .right || self == .hairpin ? -1 : 1 }
    public var degrees: Int {
        switch self { case .hairpin: 150; case .right: 90; case .sweeper: 64; case .left: 112 }
    }
    public var angle: Float { Float(degrees) * .pi / 180 }
    // The racing circle touches the outside of both straights and the
    // inside of the bend at the apex. Project its centre displacement
    // along the straight to find where steering begins and ends.
    func racingArc(spread: Float) -> (radius: Float, reach: Float) {
        let half = angle/2
        let shift = 2*spread/(1-cos(half))
        return (radius+shift-spread,shift*sin(half))
    }
    public var description: String { "\(degrees)° \(sign > 0 ? "left" : "right") · R\(Int(radius))" }
}

public enum FormulaTask: String, CaseIterable, Codable {
    case brake = "Braking point", release = "Trail braking", exit = "Traction", energy = "Energy trade-off", drive = "Full control"
    public var title: String { self == .drive ? "Overall pace" : rawValue }
    public var hint: String {
        switch self {
        case .brake: "Try a different braking point and compare your finish time."
        case .release: "Ease off the brake as you add steering."
        case .exit: "Build power as you unwind the wheel."
        case .energy: "Compare the charge you save with the time you lose."
        case .drive: "Carry speed through the bend and finish cleanly."
        }
    }
}

public enum Deployment: String, CaseIterable, Codable {
    case save = "Save", balanced = "Balanced", push = "Push"
    var fraction: Float { self == .save ? 0 : self == .balanced ? 0.62 : 1 }
}

public struct FormulaSetup: Codable, Equatable {
    public var year = 2026
    public var shape = FormulaSection.hairpin
    public var task = FormulaTask.brake
    public var entry = 310
    public var charge = 55
    public var harvestRoom = 1000
    public var deploy = Deployment.balanced
    var clicks: [String:Int]?
    var presetRevision: Int? = 2
    public var bias = 55
    public var worn = false
    public var absOn = true
    public var autoShift = true
    public var autoAero = true
    public var wide = true
    public var spread: Float { wide ? 4 : 1.35 }
    public var modern: Bool { year == 2026 }
    public var aero: Float { modern ? 0.0038 : 0.0045 }
    public var tyre: Float { worn ? 0.88 : 1 }
    public var power: Float { modern ? 350 : 120 }
    public init() {}
}

// Educational energy and tyre model. SI units, except kW and kJ. Harvest
// is part of the requested braking force, never extra braking on top.
public struct FormulaSystem {
    public let setup: FormulaSetup
    public let turn: Corner
    let trim: CarTrim
    public private(set) var stored: Float
    public private(set) var recovered: Float = 0
    public private(set) var spent: Float = 0
    public private(set) var gear: Int
    public private(set) var rpm: Float = 0
    public private(set) var lowDrag = false
    public private(set) var locked = false
    public private(set) var spin = false
    public private(set) var temperature: Float
    public var aeroRequest = false
    public var push = false
    public var automatic = false
    private var lapRecovery: Float = 0
    mutating func crossTimingLine() { lapRecovery = recovered }
    private var shiftCut: Float = 0
    private static let limits: [Float] = [0,29,39,49,59,69,78,87,99]
    public init(_ setup: FormulaSetup, _ turn: Corner, standing: Bool = false, tyreTemperature: Float = 89) {
        trim = CarTrim(setup)
        self.setup = setup
        self.turn = turn
        stored = Float(setup.charge)*40
        temperature = tyreTemperature
        gear = standing ? 1 : (1...8).first { Float(setup.entry)/3.6 < Self.limits[$0]*0.96 } ?? 8
    }
    public mutating func shift(_ step: Int, speed: Float) {
        let g = min(8,max(1,gear+step))
        guard g != gear, speed < Self.limits[g]*1.03 else { return }
        gear = g
        shiftCut = step > 0 ? 0.043 : 0
    }
    func fullPedalBraking(at speed: Float) -> Float {
        trim.brake*(21.2+0.0031*speed*speed)
    }
    mutating func dynamics(_ v: Float,_ s: Float,_ input: Controls,_ surface: Float,_ dt: Float, straightZone: Bool? = nil) -> Powertrain {
        let throttle = input.gas, brake = input.brake
        let open = straightZone ?? (s < turn.start-25 || s > turn.end+26)
        lowDrag = open && (setup.autoAero || automatic || aeroRequest) && brake < 0.02 && throttle > 0.95
        if setup.autoShift || automatic {
            if v >= Self.limits[gear]*0.97 { shift(1,speed:v) }
            else if gear > 1 && v < Self.limits[gear-1]*0.85 { shift(-1,speed:v) }
        }
        let ratio = v/Self.limits[gear]
        rpm = max(3850,ratio*12400)
        shiftCut = max(0,shiftCut-dt)
        let load = v*v*setup.aero*trim.downforce*(lowDrag ? 0.74 : 1)
        let grip = surface*setup.tyre
        let lateral = (16.0+load)*grip
        let mass = trim.mass
        let dragCoefficient: Float = lowDrag ? (setup.modern ? 0.00071 : 0.00088) : 0.00115
        let drag = dragCoefficient*v*v*trim.drag*(setup.modern ? 778 : 800)/mass
        let engine = (setup.modern ? Float(410) : 570)*clamp(ratio*1.36,0.28,1)
        let request = push ? 1 : setup.deploy.fraction
        let motor = min(stored*0.94/dt,setup.power*request*clamp((96-v)/11))
        let delivering = shiftCut == 0 && ratio < 1.01
        let available = delivering ? (engine+motor)*1000/(mass*max(11,v)) : 0
        let demand = throttle*available
        let limit = (12.2+load*0.66)*grip
        spin = demand > limit*1.12 && v > 4
        let thrust = min(demand,limit)*(spin ? 0.91 : 1)
        let maxBrake = (15.3+load)*grip
        let applied = brake*fullPedalBraking(at:v)
        let braking = setup.absOn ? min(applied,maxBrake) : applied
        let coast = (1-throttle)*(0.8+0.9*ratio)
        return Powertrain(lateral:lateral,drive:thrust,brake:braking,
                          drag:drag+coast+0.24+trim.rolling,brakeLimit:maxBrake,driveLimit:limit,
                          bias:Float(setup.bias)/100,throttle:throttle,canLock:!setup.absOn,motorShare:motor/max(1,engine+motor),coast:coast)
    }

    mutating func account(_ v: Float,_ dt: Float,_ power: Powertrain, front: TyreState, rear: TyreState, temperature: Float) {
        locked = front.locked || rear.locked
        let mass = trim.mass
        let thrust = max(0,rear.longitudinal)
        let used = min(stored,thrust*mass*v*0.001*power.motorShare*dt/0.94)
        // Only braking transmitted through the driven axle can be harvested.
        let potential = (rear.locked ? 0 : max(0,-rear.longitudinal)+power.coast)*v*mass*0.001*0.82
        let space = min(4000-stored,Float(setup.harvestRoom)-(recovered-lapRecovery))
        let gained = max(0,min(space,min(setup.power,potential)*dt))
        recovered += gained
        spent += used
        stored = clamp(stored+gained-used,0,4000)
        self.temperature = temperature
    }
}

// Sample the full-lap car's force model at 1 m/s intervals. The guide plans
// for the selected setup and initial battery state, independent of the player.
struct FormulaPace {
    struct Limits {
        let cornering, acceleration, braking, coasting, fullPedalBraking: Float
    }
    let car: FormulaSetup
    let aero: Float
    private let speeds: [Limits]
    init(_ setup: FormulaSetup, track: Circuit) {
        car = setup
        aero = setup.aero*CarTrim(setup).downforce
        speeds = (0...98).map { index in
            let v = Float(index)
            var selection = setup
            selection.entry = Int((v*3.6).rounded())
            var system = FormulaSystem(selection,track.corners[0])
            let dt: Float = 1/120
            let gas = system.dynamics(v,0,Controls(gas:1),track.grip,dt,straightZone:true)
            let brake = system.dynamics(v,0,Controls(brake:1),track.grip,dt,straightZone:false)
            return Limits(cornering:brake.lateral,acceleration:max(0,gas.drive-gas.drag),
                          braking:min(brake.brake,brake.brakeLimit),coasting:brake.drag,
                          fullPedalBraking:system.fullPedalBraking(at:v))
        }
    }
    func limits(at speed: Float) -> Limits { speeds[min(98,max(0,Int(speed.rounded())))] }
}
