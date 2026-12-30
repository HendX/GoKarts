import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

public enum Strategy: String, CaseIterable, Codable {
    case reference = "Instructor", early = "Early brake", later = "Late brake", coast = "Lift first", player = "You"
}
public struct FormulaGate: Codable {
    public let time, stored, gained, used: Float
    public let speed: Int
}
public struct FormulaResult: Codable {
    public var strategy: Strategy
    public var brake, lift, release, power: Float?
    public var minSpeed = 999
    public var off = false
    public var exit, finish: FormulaGate?
    public var lockTime: Float = 0
    public var spinTime: Float = 0
    public var slideTime: Float = 0
    public var clean: Bool { finish != nil && !off }
    public var time: Float { finish?.time ?? .infinity }
}
public struct FormulaPoint {
    public let time: Float
    public let pose: Pose
    public let stored: Float
    public let front, rear: TyreState
    public let sideslip: Float

    init(time: Float, drive: Drive) {
        self.time = time
        pose = drive.pose
        stored = drive.formula?.stored ?? 0
        front = drive.frontTyres
        rear = drive.rearTyres
        sideslip = drive.sideslip
    }
}

public struct FormulaPlan {
    public let setup: FormulaSetup
    public let lap: Lap
    public let turn: Corner
    public let start: Float = 32
    public let turnIn, unwind, minimum, finish: Float
    public private(set) var brake: Float
    public var exit: Float { unwind+12 }
    static func entryTargetDistance(_ section: FormulaSection) -> Float { min(10,section.radius*0.27) }
    public init(_ config: FormulaSetup) {
        setup = config
        let section = config.shape
        let (radius,extra) = section.racingArc(spread:config.spread)
        let grip = config.tyre*(config.worn ? 0.975 : 1)*0.84
        let load = config.aero*CarTrim(config).downforce
        minimum = min(Float(config.entry)/3.6,sqrt(16*grip*radius/max(0.05,1-load*grip*radius)))
        let line = Lap(training:section,spread:config.spread,exercise:(config,minimum))
        lap = line
        let bend = line.track.corners[0]
        turn = bend
        turnIn = bend.start-extra
        unwind = bend.end+extra
        finish = unwind+262
        // Find the latest point that reaches the target near turn-in with
        // these tyre, energy, brake and aero settings. No forced speed reset.
        var lo = start+6, hi = turnIn
        brake = lo
        for _ in 0..<11 {
            brake = (lo+hi)/2
            var run = FormulaRun(self,strategy:.reference)
            for _ in 0..<1700 {
                run.step(Controls(),keyboard:false,record:false)
                if run.drive.pose.station >= turnIn+Self.entryTargetDistance(section) || run.ended { break }
            }
            if run.drive.pose.speed > minimum+0.8 { hi = brake } else { lo = brake }
        }
        brake = lo
    }
    public func replay(_ strategy: Strategy) -> FormulaRun {
        var run = FormulaRun(self,strategy:strategy)
        while !run.ended { run.step(Controls(),keyboard:false) }
        return run
    }
}

public struct FormulaRun {
    public static let dt: Float = 1/120
    public let plan: FormulaPlan
    public private(set) var drive: Drive
    public private(set) var result: FormulaResult
    public private(set) var points = [FormulaPoint]()
    public private(set) var time: Float = 0
    public var ended: Bool { result.finish != nil || time >= 30 || drive.touchedWall || drive.pose.speed < 1.5 }
    public var system: FormulaSystem { drive.formula! }
    public var position: Float { drive.pose.station }
    public var isDemo: Bool { result.strategy != .player }
    public var cueBrake: Float {
        plan.brake + (result.strategy == .early ? -12 : result.strategy == .later ? 6 : 0)
    }
    public var cueLift: Float { cueBrake-(result.strategy == .coast ? 58 : 0) }
    // The exercise chooses the debrief, never who drives. Only a separately
    // requested demonstration may generate steering or pedal inputs.
    public var ownsSteering: Bool { !isDemo }
    public var ownsGears: Bool { !isDemo && !plan.setup.autoShift }
    public var ownsAero: Bool { !isDemo && !plan.setup.autoAero }
    public var ownsBoost: Bool { !isDemo }
    public init(_ plan: FormulaPlan, strategy: Strategy = .player) {
        self.plan = plan
        var d = Drive(plan.lap,start:plan.lap.pose(at:plan.start),speed:Float(plan.setup.entry)/3.6,used:plan.setup.worn)
        d.formula = FormulaSystem(plan.setup,plan.turn,tyreTemperature:d.frontTread.temperature)
        d.formula?.automatic = strategy != .player
        drive = d
        result = FormulaResult(strategy:strategy)
        points.append(FormulaPoint(time:0,drive:d))
    }
    public mutating func shift(_ n: Int) {
        if ownsGears { drive.formula?.shift(n,speed:drive.pose.speed) }
    }
    public mutating func options(aero: Bool, boost: Bool, sensitivity: Float, stick: StickResponse? = nil, wheel: Bool = false) {
        drive.directWheel = ownsSteering && wheel
        drive.directPedals = !isDemo && wheel
        drive.thumbstickSteering = ownsSteering && stick != nil
        if let stick { drive.stickResponse = stick }
        drive.sensitivity = sensitivity
        let manualAero = ownsAero, manualBoost = ownsBoost
        drive.formula?.aeroRequest = manualAero && aero
        drive.formula?.push = manualBoost && boost
    }
    public var target: Controls {
        let p = drive.pose, v = p.speed, s = p.station
        let look = clamp(v*0.31,4.8,24)
        let diff = plan.lap.pose(at:s+look).point-p.point
        // The reference driver should unwind excess lock when the front
        // tyres saturate, especially while trailing brake into the arc.
        let angle = atan(6.4*dot(diff,left(p.forward))/max(1,length_squared(diff)))
        let peak = TyreState.peakDemand/Chassis.formulaStiffness
        let direction = drive.frontDirection
        let steer = -clamp(angle,direction-peak,direction+peak)/0.46
        let braking = s >= cueBrake
        if !braking { return Controls(steering:steer,gas:s < cueLift ? 1 : 0) }
        let exit = plan.unwind-s
        if exit < -3 { return Controls(steering:steer,gas:1) }
        let excess = v-plan.minimum
        let trim = system.trim
        let available = (15.3+plan.setup.aero*trim.downforce*v*v)*plan.setup.tyre
        let cap = min(1,available/system.fullPedalBraking(at:v))
        let taper = clamp((excess-0.18)*0.18)
        let pressure = min(cap*0.985,taper)
        let opening = clamp(1-exit/max(8,v*0.34))
        let cruise = clamp((2.1+0.00115*v*v-excess*1.65)/max(10,640/max(v,5)),0,0.52)
        return Controls(steering:steer,gas:max(opening,pressure < 0.01 ? cruise : 0),brake:opening > 0 ? 0 : pressure)
    }
    public mutating func step(_ input: Controls, keyboard: Bool, record: Bool = true) {
        guard !ended else { return }
        let dt = Self.dt, old = drive.pose, before = system
        let control = isDemo ? target : input
        drive.advance(dt,control,digital:keyboard && ownsSteering)
        let p = drive.pose, s = p.station, sys = system
        func cross(_ gate: Float) -> FormulaGate? {
            guard old.station < gate && s >= gate else { return nil }
            let f = (gate-old.station)/(s-old.station)
            return FormulaGate(time:time+dt*f,stored:lerp(before.stored,sys.stored,f),
                gained:lerp(before.recovered,sys.recovered,f),used:lerp(before.spent,sys.spent,f),
                speed:Int((lerp(old.speed,p.speed,f)*3.6).rounded()))
        }
        if result.exit == nil { result.exit = cross(plan.exit) }
        result.finish = cross(plan.finish)
        time = result.finish?.time ?? (time+dt)
        if result.lift == nil && old.input.gas > 0.92 && p.input.gas <= 0.92 { result.lift = s }
        if p.input.brake > 0.04 {
            if result.brake == nil { result.brake = s }
            if s < plan.turn.apex { result.release = nil }
        } else if result.brake != nil && result.release == nil { result.release = s }
        if s >= plan.turn.apex && p.input.gas > 0.9 && result.power == nil { result.power = s }
        result.minSpeed = min(result.minSpeed,p.kmh)
        if sys.locked { result.lockTime += dt }
        if sys.spin { result.spinTime += dt }
        if drive.sliding { result.slideTime += dt }
        let road = plan.lap.track.section(s)
        if abs(dot(p.point-road.point,left(road.forward))) > plan.lap.track.width/2 || drive.touchedWall { result.off = true }
        if record { points.append(FormulaPoint(time:time,drive:drive)) }
    }
}
