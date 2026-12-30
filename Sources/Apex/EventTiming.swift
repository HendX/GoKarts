import Foundation
import simd
import RacingCore

enum SplitColour: String, Codable {
    case purple, green, yellow, invalid
    static func compare(_ time: Float, personal: Float?, overall: Float?, valid: Bool = true) -> Self {
        guard valid else { return .invalid }
        let ms = Int((time*1000).rounded())
        if overall.map({ ms < Int(($0*1000).rounded()) }) ?? true { return .purple }
        if personal.map({ ms < Int(($0*1000).rounded()) }) ?? true { return .green }
        return .yellow
    }
}

struct TimedLap: Codable {
    let time: Float
    let sectors: [Float]
    var valid: Bool {
        time.isFinite && time > 0 && sectors.count == 3 && sectors.allSatisfy { $0.isFinite && $0 > 0 }
            && abs(sectors.reduce(0,+)-time) < 0.05
    }
}

struct LapRecords: Codable {
    var fastest: [TimedLap] = []
    var theoreticalCleanLap: TimedLap? {
        guard let first = fastest.first else { return nil }
        let splits = fastest.dropFirst().reduce(first.sectors) { best, lap in
            zip(best,lap.sectors).map(min)
        }
        let milliseconds = splits.map { Int(($0*1000).rounded()) }
        return TimedLap(time:Float(milliseconds.reduce(0,+))/1000,sectors:splits)
    }
    var combinedSectors: Float? {
        guard sectorBests.count == 3, sectorBests.allSatisfy({ ($0 ?? 0) > 0 }) else { return nil }
        return sectorBests.compactMap { $0 }.reduce(0,+)
    }
    var sectorBests = [Float?](repeating:nil,count:3)
    mutating func insert(_ lap: TimedLap) {
        guard lap.valid else { return }
        for i in 0..<3 { sectorBests[i] = min(sectorBests[i] ?? .infinity,lap.sectors[i]) }
        fastest.append(lap)
        fastest.sort { $0.time < $1.time }
        fastest = Array(fastest.prefix(10))
    }
}

enum RaceFormat: Equatable, Codable {
    case laps(Int), minutes(Int)

    var timed: Bool { if case .minutes = self { return true }; return false }
    var amount: Int {
        switch self { case .laps(let n),.minutes(let n): return n }
    }
    var label: String { timed ? "\(amount) min" : "\(amount) "+(amount == 1 ? "lap" : "laps") }
    func takesFlag(laps: Int, crossing: Float) -> Bool {
        guard laps > 0 else { return false }
        return timed ? crossing >= Float(amount*60) : laps >= amount
    }
}

/// What this driver still has to complete. Each local player's finish is independent.
enum RaceProgress: Equatable {
    case laps(Int, Int), timed(seconds: Int, lap: Int), finishThisLap(Int), finished, retired

    init(format: RaceFormat, elapsed: Float, completed: Int, finished: Bool, retired: Bool) {
        if finished { self = .finished }
        else if retired { self = .retired }
        else {
            switch format {
            case .laps(let total): self = .laps(min(total,completed+1),total)
            case .minutes(let minutes):
                let remaining = Int(ceil(Float(minutes*60)-elapsed))
                self = remaining > 0 ? .timed(seconds:remaining,lap:completed+1) : .finishThisLap(completed+1)
            }
        }
    }
}

/// A classified driver's clock and distance stay at the stripe. This actor
/// carries their visible kart on, easing from the exact pose at handover.
struct CooldownKart {
    var pose: Pose
    private var offset: V
    init(_ start: Pose, lap: Lap) {
        pose = start
        offset = start.point-lap.pose(at:start.station).point
    }
    mutating func advance(_ dt: Float,lap: Lap) {
        let target = lap.pose(at:pose.station+2)
        let speed = pose.speed + clamp(target.speed*0.63-pose.speed,-3*dt,2*dt)
        let i = lap.track.index(Int(pose.station/lap.track.step))
        let ds = distance(lap.samples[i].point,lap.samples[lap.track.index(i+1)].point)
        var next = lap.pose(at:pose.station+speed*dt*lap.track.step/max(0.01,ds))
        offset *= exp(-dt*1.5)
        next.point += offset
        let angle = atan2(dot(left(pose.forward),next.forward),dot(pose.forward,next.forward))
        next.forward = unit(atan2(pose.forward.y,pose.forward.x)+angle*(1-exp(-dt*8)))
        next.speed = speed
        pose = next
    }
}

struct RaceEntry {
    let number: Int
    let name: String
    let paint: Int
    let pace, lane: Float
    var distance, speed: Float
    var pose: Pose
    var recovery = RivalRecovery()
    var trafficLane: Float = 0
    var alongsideSides: [Int:Float] = [:]
    var alongsideLane: Float?
    var aggression: Float = 0.5
    var gridBox: GridBox?
    var dynamics: Drive?
    var motion: Motion? = nil
    var finish: Float?
    var gate = 1
    var cooldown: CooldownKart?
    var lastGate: Float = 0
    var lapStart: Float = 0
}

struct SprintRace {
    let format: RaceFormat
    let startingOrder: [Int]
    var playerCooldown: CooldownKart?
    var time: Float = 0
    static let lampCount = 3
    var countdown = Float(Self.lampCount)
    /// Zero holds the unlit lenses in view briefly at the instant the grid releases.
    var startLights: Int? {
        if countdown > 0 { return Self.lampCount + 1 - Int(ceil(countdown)) }
        return time < 0.65 ? 0 : nil
    }
    var entrants: [RaceEntry]
    private var previousPlayerSpeed: Float?
    private var playerDeceleration: Float = 0
    var playerFinish: Float?
    var sectorBests = [Float?](repeating:nil,count:3)
    var bestLap: Float?
    let lap: Lap

    init(_ lap: Lap, withRivals: Bool = true, format: RaceFormat = .laps(3),
         difficulty: RaceDifficulty = .sport, seed: UInt64 = 1, setup: FormulaSetup = FormulaSetup(), damage: Bool = false, grid: [Int]? = nil) {
        let normal = withRivals ? [3,2,1,27] : [27]
        if let grid, grid.sorted() == normal.sorted() { startingOrder = grid }
        else { startingOrder = normal }
        self.format = format
        self.lap = lap
        entrants = []
        guard withRivals else { return }
        let specs = [("Blake",0xf28a39),("Morgan",0x31baf0),("Ellis",0xd05da1)]
        var field = RivalFieldGenerator(seed:seed)
        for (i,spec) in specs.enumerated() {
            let box = lap.track.gridBox(startingOrder.firstIndex(of:i+1)!)
            var drive = Drive(lap,setup:setup)
            drive.driverMass = field.draw(60...92)
            drive.formula?.automatic = true
            drive.directWheel = lap.vehicle == .formula
            drive.realisticDamage = damage
            drive.gridLane(box.lane,station:box.station)
            drive.startClock()
            let line = lap.pose(at:box.station)
            let relativeLane = dot(drive.pose.point-line.point,left(box.section.forward))
            entrants.append(RaceEntry(number:i+1,name:spec.0,paint:spec.1,pace:field.draw(difficulty.pace),
                                      lane:field.draw(-0.22...0.22),distance:box.station,speed:0,pose:drive.pose,
                                      trafficLane:relativeLane,aggression:field.draw(difficulty.aggression),gridBox:box,
                                      dynamics:drive,motion:drive.motion))
        }
    }
    // A local race advances the entire field together. Otherwise an AI
    // decision or collision can happen even when no car has taken a step.
    private var fractionalTicks: Double = 0
    var displayFraction: Float { countdown > 0 ? 0 : clamp(Float(fractionalTicks)) }
    private(set) var greenTicks = 0
    mutating func localGreenTime(_ dt: Float) -> Float {
        guard dt > 0, dt <= 60 else { return 0 }
        fractionalTicks += Double(dt)*120
        let ticks = Int(fractionalTicks + 0.0001)
        fractionalTicks -= Double(ticks)
        let remaining = Int((countdown*120).rounded())
        let held = min(remaining,ticks)
        countdown = Float(remaining-held)/120
        greenTicks += ticks-held
        return Float(ticks-held)/120
    }

    mutating func greenTime(_ dt: Float) -> Float {
        let held = min(dt,countdown)
        countdown -= held
        return dt-held
    }
    mutating func advance(_ dt: Float, player: Pose? = nil, playerVelocity: V? = nil) {
        playerCooldown?.advance(dt,lap:lap)
        // Each driver reacts to the same instant, independent of grid order.
        var traffic = entrants.compactMap { other -> TrafficKart? in
            guard other.finish == nil else { return nil }
            return TrafficKart(number:other.number,pose:other.pose,velocity:other.dynamics?.velocity ?? other.pose.forward*other.speed,
                               deceleration:other.dynamics?.motion.braking ?? 0)
        }
        // Observe speed change, never the player's pedals. Match the velocity
        // derivative in Drive.motion and discard history across a grid reset.
        if let player {
            if let previousPlayerSpeed, dt > 0 {
                let slowing = clamp((previousPlayerSpeed-player.speed)/dt,-14,20)
                playerDeceleration = lerp(playerDeceleration,slowing,1-exp(-dt*12))
            }
            previousPlayerSpeed = player.speed
            traffic.append(TrafficKart(number:0,pose:player,velocity:playerVelocity ?? player.forward*player.speed,
                                       deceleration:playerDeceleration))
        } else {
            previousPlayerSpeed = nil
            playerDeceleration = 0
        }
        for i in entrants.indices {
            var car = entrants[i]
            if var cooldown = car.cooldown {
                cooldown.advance(dt,lap:lap)
                car.pose = cooldown.pose
                car.speed = cooldown.pose.speed
                car.cooldown = cooldown
                entrants[i] = car
                continue
            }
            let formula = lap.vehicle == .formula
            let target = lap.pose(at:car.pose.station+max(1,car.speed*(formula ? 0.45 : 0.22)))
            let targetSpeed = formula ? min(target.speed,lap.pose(at:car.pose.station).speed) : target.speed
            let look = formula ? clamp(car.speed*0.37,4.8,28) : clamp(car.speed*0.30,2.6,6)
            let aimStation = car.pose.station+look
            let plan = trafficPlan(&car,field:traffic,aimStation:aimStation,desiredSpeed:targetSpeed*car.pace,dt:dt)
            let old = car.distance
            car.driveToward(plan.aim,speed:plan.speed,dt:dt,field:traffic)
            let step = lap.track.delta(wrap(old,lap.track.length),car.pose.station)
            car.distance += step
            let nextGate = lap.track.length*Float(car.gate)/3
            if car.distance >= nextGate {
                let crossing = time+dt*clamp((nextGate-old)/max(0.001,step))
                let sector = (car.gate-1)%3
                let invalid = sector == 2 ? car.dynamics?.lastContactSectors : car.dynamics?.contactSectors
                if invalid?.contains(sector) != true {
                    sectorBests[sector] = min(sectorBests[sector] ?? .infinity,crossing-car.lastGate)
                }
                car.lastGate = crossing
                if sector == 2 {
                    if car.dynamics?.lastWasClean == true { bestLap = min(bestLap ?? .infinity,crossing-car.lapStart) }
                    car.lapStart = crossing
                }
                if sector == 2 && format.takesFlag(laps:car.gate/3,crossing:crossing) {
                    car.finish = crossing
                    car.distance = nextGate
                    car.cooldown = CooldownKart(car.pose,lap:lap)
                }
                car.gate += 1
            }
            entrants[i] = car
        }
        time += dt
    }
    mutating func resolveContacts(with drive: inout Drive, playerActive: Bool = true) {
        for i in entrants.indices where entrants[i].finish == nil {
            guard var first = entrants[i].dynamics else { continue }
            if playerActive, let c = CarContact(drive.pose,velocity:drive.velocity,first.pose,velocity:first.velocity,
                                                vehicle:lap.vehicle,track:lap.track,yawA:drive.yawRate,yawB:first.yawRate,
                                                massA:drive.loadedMass,massB:first.loadedMass) {
                drive.carContact(displacement:c.separation,impulse:c.impulse,closing:c.closing,angularImpulse:c.angularImpulseA)
                first.carContact(displacement:-c.separation,impulse:c.impulseB,closing:c.closing,angularImpulse:c.angularImpulseB)
            }
            for j in entrants.indices where j > i && entrants[j].finish == nil {
                guard var other = entrants[j].dynamics,
                      let c = CarContact(first.pose,velocity:first.velocity,other.pose,velocity:other.velocity,
                                         vehicle:lap.vehicle,track:lap.track,yawA:first.yawRate,yawB:other.yawRate,
                                         massA:first.loadedMass,massB:other.loadedMass) else { continue }
                first.carContact(displacement:c.separation,impulse:c.impulse,closing:c.closing,angularImpulse:c.angularImpulseA)
                other.carContact(displacement:-c.separation,impulse:c.impulseB,closing:c.closing,angularImpulse:c.angularImpulseB)
                entrants[j].sync(other)
            }
            entrants[i].sync(first)
        }
    }

    static func ahead(distance a: Float, finish t: Float?, of b: Float, finish u: Float?) -> Bool {
        if abs(a-b) > 0.01 { return a > b }
        return (t ?? .infinity) < (u ?? .infinity)
    }
    func position(playerDistance: Float) -> Int {
        if time == 0, entrants.count == 3 { return (startingOrder.firstIndex(of:27) ?? 3)+1 }
        return 1+entrants.filter { (time == 0 && abs($0.distance-playerDistance) < 0.01) || Self.ahead(distance:$0.distance,finish:$0.finish,of:playerDistance,finish:playerFinish) }.count
    }
}

extension RaceMeeting {
    static func reverseHeats(final: Bool) -> RaceMeeting {
        .make(final ? .cup : .sprint)
    }
}

extension SprintRace {
    func qualifyingTimes(playerBest: Float?) -> [Int:Float] {
        var times = [Int:Float]()
        for entry in entrants { times[entry.number] = entry.dynamics?.best }
        times[27] = playerBest
        return times
    }

    func classify(_ meeting: RaceMeeting, flagTime: Float, playerDistance: Float, retired: Bool, playerBest: Float? = nil) -> RaceMeeting? {
        var result = meeting
        let pending = entrants.contains { $0.finish == nil && $0.dynamics?.retired != true }
        guard !pending || time-flagTime >= 25 else { return nil }
        if meeting.qualifying {
            guard result.recordQualifying(round:meeting.index,best:qualifyingTimes(playerBest:playerBest)) else { return nil }
            return result
        }
        var rows = [(number:Int,distance:Float,time:Float)]()
        for entry in entrants {
            if let time = entry.finish, entry.dynamics?.retired != true {
                rows.append((entry.number,entry.distance,time))
            }
        }
        if let time = playerFinish, !retired { rows.append((27,playerDistance,time)) }
        let classified = rows.sorted {
            SprintRace.ahead(distance:$0.distance,finish:$0.time,of:$1.distance,finish:$1.time)
        }.map(\.number)
        guard result.record(round:result.index,finishers:classified) else { return nil }
        return result
    }
}
