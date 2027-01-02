import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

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

    // Local race setup, including saved event rounds. Qualifying has its own rules.
    static let lengths = 1...99
    static func local(timed: Bool, amount: Int) -> Self {
        let value = min(lengths.upperBound,max(lengths.lowerBound,amount))
        return timed ? .minutes(value) : .laps(value)
    }
    // Qualifying replaces the session distance without changing the race settings.
    func session(_ meeting: RaceMeeting?) -> Self {
        guard let meeting, meeting.qualifying else { return self }
        return meeting.qualifyingFormat
    }
    func selecting(timed next: Bool) -> Self {
        next == timed ? self : next ? .minutes(5) : .laps(3)
    }
    func adjusted(by step: Int) -> Self {
        .local(timed:timed,amount:amount + step.signum())
    }
    static func modeLabel(_ timed: Bool) -> String { timed ? "Timed" : "Laps" }
    static let timedHint = "Finish your lap when time expires."

    var timed: Bool { if case .minutes = self { return true }; return false }
    var amount: Int {
        switch self { case .laps(let n),.minutes(let n): return n }
    }
    var label: String { timed ? "\(amount) min" : "\(amount) "+(amount == 1 ? "lap" : "laps") }
    func takesFlag(laps: Int, crossing: Float) -> Bool {
        guard laps > 0 else { return false }
        switch self {
        case .minutes(let minutes): return crossing.isFinite && crossing >= Float(minutes)*60
        case .laps(let target): return laps >= target
        }
    }
}

/// What this driver still has to complete. Each local player's finish is independent.
enum RaceProgress: Equatable {
    case laps(Int, Int), timed(seconds: Int, lap: Int), finishThisLap(Int), finished, retired

    struct Readout: Equatable {
        var caption: String?
        var finalLap = false
        var value: String?
        var detail: String?
        static let finalTitle = "FINAL LAP"
    }

    var readout: Readout {
        switch self {
        case .laps(let lap,let total):
            return Readout(caption:lap == total ? nil : "Lap",finalLap:lap == total,value:"\(lap) / \(total)")
        case .timed(let seconds,let lap):
            return Readout(caption:"Time remaining",value:String(format:"%d:%02d",seconds/60,seconds%60),detail:"LAP \(lap)")
        case .finishThisLap(let lap): return Readout(caption:"Lap \(lap)",finalLap:true)
        case .finished: return Readout(value:"Finished")
        case .retired: return Readout(value:"DNF")
        }
    }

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

/// Measured passage times every ten metres. Keep a bounded history per kart,
/// ignoring repeat passes after a spin or reversing over the same timing line.
struct PassageTimes {
    private var stamps = [Float]()
    private(set) var last = -1
    mutating func record(from start: Float, to end: Float, time: Float, dt: Float) {
        guard end > start, end >= Float(last+1)*10 else { return }
        let next = Int(end/10)
        if stamps.isEmpty { stamps = Array(repeating:-1,count:128) }
        let first = max(last+1,Int(ceil(start/10)),next-127)
        guard first <= next else { return }
        for gate in first...next {
            stamps[gate%128] = time - dt * clamp((end-Float(gate)*10)/(end-start))
        }
        last = next
    }
    func interval(behind front: Self) -> Float? {
        guard last >= 0, front.last >= last, front.last-last < 128 else { return nil }
        let a = front.stamps[last%128], b = stamps[last%128]
        guard a >= 0, b >= a else { return nil }
        return b-a
    }
}

struct RaceEntry {
    var exitClearance = ExitClearance()
    var returning = false
    var returned = false
    var flaggedBest: Float?
    var attention = DriverAttention()
    var passages = PassageTimes()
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
    var reaction: Float = 0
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

/// Presentation order shared by native and portable race configuration.
/// A new session is ready to launch. Returning from a picker keeps
/// focus on its opener, including when the layout row has appeared.
enum SetupFocus: Hashable {
    case circuit, launch, choice(Int)
    static func landing(editing: Bool, canDrive: Bool = true) -> Self {
        editing || !canDrive ? .circuit : .launch
    }
}

// Ordinary lists wrap. Destructive confirmations retain their own clamped policy.
enum MenuFocus {
    // Do not move a touch user's scroll position just to update the target
    // for the next controller press. The pinned footer is outside the list.
    static func scrollTarget(_ index:Int, count:Int, directional:Bool) -> Int {
        directional && (0..<count).contains(index) ? index : -1
    }
    static func move(_ index: Int, by delta: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return (max(0,min(index,count-1)) + delta.signum() + count) % count
    }
}

enum RaceSetupField: String, CaseIterable {
    static func launchTitle(_ mode: String) -> String { "Start "+mode.lowercased() }

    case preset = "Event type", rules = "Edit"
    case format = "Race", length = "Length", skill = "AI skill", grid = "Grid"

    static func groupLabel(_ rules: Bool) -> String { rules ? "Event rules" : "Race settings" }

    // Keep the switch in place while replacing the rows below it.
    static func rows(event: RaceMeeting.Preset?, editingRules: Bool = false) -> [Self] {
        allCases.filter { field in
            switch field {
            case .preset: return event != nil
            case .rules: return event == .custom
            default: return event != .custom || !editingRules
            }
        }
    }
}

/// One schedule for the briefing and the portable overlay. Qualifying
/// retains its own distance even when the following race is timed.
extension RaceMeeting {
    var qualifyingFormat: RaceFormat {
        if let minutes = customRules?.qualifier.minutes { return .minutes(minutes) }
        return .laps(customRules?.qualifier.laps ?? 2)
    }

    struct ScheduleRow {
        let number, title, length: String
        let current, doublePoints: Bool
    }

    func schedule(_ format: RaceFormat) -> [ScheduleRow] {
        rounds.enumerated().map { i, round in
            ScheduleRow(number:String(format:"%02d",i+1),title:round.title,
                        length:round.kind == .qualifying ? qualifyingFormat.label : format.label,
                        current:i == index,doublePoints:round.kind == .final && customRules?.finale == .double)
        }
    }
}

enum QuickGrid: String, CaseIterable {
    case four = "4", six = "6", eight = "8"
    var label: String { rawValue+" karts" }
    var opponents: Int { self == .four ? 3 : self == .six ? 5 : 7 }
}

enum TrialTraffic: String, CaseIterable {
    case solo = "Solo", light = "2", busy = "4"
    var label: String { self == .solo ? rawValue : rawValue+" rivals" }
    var opponents: Int { self == .solo ? 0 : self == .light ? 2 : 4 }
}

enum RaceNotice: Equatable {
    case wrongWay, stopped, damage(Int)
    var label: String {
        switch self {
        case .wrongWay: return "Wrong way"
        case .stopped: return "Kart stopped"
        case .damage(let percent): return "Damage \(percent)%"
        }
    }
}

// Wait for a continuous gap after a conflict. A momentary opening between
// two passing karts must not cause repeated throttle and brake pulses.
struct ExitClearance {
    private var remaining: Float = 0
    mutating func hold(blocked: Bool, dt: Float) -> Bool {
        remaining = blocked ? 0.35 : max(0,remaining-dt)
        return remaining > 0
    }
}

struct ProvisionalGrid: Equatable {
    static let title = "Provisional grid"
    let report: RaceMeeting.Report
    let names: [Int:String]
    let progress: String
    func name(_ number: Int) -> String { names[number] ?? "You" }
}

struct SprintRace {
    private var exitClearance = ExitClearance()
    func notice(for drive: Drive, finished: Bool) -> RaceNotice? {
        if drive.wrongWay { return .wrongWay }
        if !finished && entrants.contains(where:{ $0.obstructs(drive.pose,on:drive.lap.track) }) { return .stopped }
        if drive.damage > 0 && !drive.retired { return .damage(Int(ceil(drive.damage*100))) }
        return nil
    }


    // Sample only the red portion of a frame. Lifting before release clears
    // the interlock progressively. Steering and brakes always remain live.
    private var preload: Float = 0
    let timedQualifying: Bool
    private let qualifying: Bool
    private var staged: Bool { timedQualifying || pits != nil }
    var pits: QualifyingPits?
    private(set) var returnBy: Float?
    private(set) var missedReturn = false
    private var flaggedBest: Float?
    private var entryDistance: Float = 0

    func preparePlayer(_ drive: inout Drive) {
        if let pits { drive.stageInPit(pits.slot(startingOrder.firstIndex(of:27) ?? 0)) }
        drive.startClock(awaitBeam:staged)
    }

    // Lane guidance commands a rack angle, so applying device response curves
    // a second time would push a stick user into the opposite wall at the merge.
    private(set) var waitingForTraffic = false
    private func blocked(_ drive: Drive, pits: QualifyingPits, number: Int, player: Pose? = nil, playerInLane: Bool = false) -> Bool {
        if let player, pits.yieldRequired(drive,to:player,inLane:playerInLane) { return true }
        return entrants.contains { rival in
            rival.number != number && !rival.returned &&
                pits.yieldRequired(drive,to:rival.pose,inLane:rival.dynamics?.inPitLane == true)
        }
    }

    private func hold(_ drive: Drive) -> Controls {
        // Release the brake at rest so a traffic hold cannot select reverse.
        Controls(brake:drive.pose.speed > 0.01 ? 1 : 0)
    }

    mutating func advancePlayer(_ drive: inout Drive, _ input: Controls, dt: Float, digital: Bool) {
        waitingForTraffic = false
        if let pits, drive.awaitingTimingLine, drive.inPitLane ||
            abs(lap.track.delta(pits.exit,drive.pose.station)) < 5 {
            let stick = drive.thumbstickSteering
            var command = launch(input)
            if stick { command.steering = drive.stickResponse.demand(command.steering) }
            drive.thumbstickSteering = false
            let conflict = blocked(drive,pits:pits,number:27)
            waitingForTraffic = time >= release && exitClearance.hold(blocked:conflict,dt:dt)
            let guided = pits.departure(drive,input:command)
            drive.advance(dt,waitingForTraffic ? hold(drive) : guided,digital:false)
            drive.thumbstickSteering = stick
        } else {
            drive.advance(dt,playerControls(input,drive:drive),digital:digital)
        }
    }

    private func playerControls(_ input: Controls, drive: Drive) -> Controls {
        let controls = launch(input)
        if returnBy != nil && drive.pose.speed > 10 {
            var limited = controls
            limited.gas = 0
            return limited
        }
        return controls
    }
    private var release: Float = 0
    // Karts that have checked in leave the live lane and remain on the timing sheet.
    var visibleEntrants: [RaceEntry] {
        pits == nil ? entrants : entrants.filter { !$0.returned }
    }

    func procedureMessage(_ drive: Drive) -> String? {
        if waitingForTraffic { return "Hold · Traffic" }
        if let message = launchMessage { return message }
        if pits != nil && drive.awaitingTimingLine {
            if drive.inPitLane { return "Accelerate · Pit exit" }
            return "Out lap"
        }
        return nil
    }

    var launchMessage: String? {
        if let returnBy {
            let left = max(0,Int(ceil(returnBy-time)))
            if missedReturn { return "Missed pits · Grid +"+String(pits?.missedReturnPlaces ?? 0) }
            if playerFinish != nil { return "Pit return complete" }
            let direction = entryDistance < 20 || entryDistance > lap.track.length-8 ? (pits?.instruction ?? "Pit entry") : String(Int(entryDistance))+" m"
            return "PIT IN · "+direction+" · "+String(left)+" s"
        }
        if staged {
            if time < release { return "Wait · "+String(Int(ceil(release-time)))+" s" }
            return time < release+2 ? (pits == nil ? "Go · Out lap" : "Go · Accelerate") : nil
        }
        guard preload > 0.06 else { return nil }
        if countdown > 0 { return "Lift off" }
        return time < 1.1 ? "Early throttle" : nil
    }
    mutating func stage(_ input: Controls, seconds: Float) {
        guard countdown > 0, lap.vehicle != .formula, !entrants.isEmpty else { return }
        let pressure = clamp((input.gas-0.10)/0.90)
        let duration = min(seconds,countdown)
        preload = clamp(preload + duration * (pressure > 0 ? pressure*3 : -5))
    }
    func launch(_ input: Controls) -> Controls {
        if staged { return time < release ? Controls() : input }
        guard preload > 0.06, time < 1 else { return input }
        var result = input
        let recovery = clamp((time-0.32)/0.68)
        result.gas *= 1 - 0.64*preload*(1-recovery*recovery*(3-2*recovery))
        return result
    }

    let difficulty: RaceDifficulty
    private var openPractice = false
    static func traffic(_ option: TrialTraffic, lap: Lap, difficulty: RaceDifficulty, release: Float) -> SprintRace? {
        guard option != .solo, lap.vehicle != .formula else { return nil }
        var group = SprintRace(lap,difficulty:difficulty,opponents:option.opponents)
        group.openPractice = true
        group.countdown = 0
        for i in group.entrants.indices {
            let station = wrap(release + lap.track.length * Float(i+1)/Float(option.opponents+1),lap.track.length)
            var driver = Drive(rolling:lap,at:station)
            driver.driverMass = group.entrants[i].dynamics?.driverMass ?? 75
            group.entrants[i].sync(driver)
            group.entrants[i].distance = station
            group.entrants[i].gridBox = nil
            group.entrants[i].trafficLane = 0
            group.entrants[i].reaction = 0
        }
        return group
    }

    // Keep the trial clock, ghost and personal records independent of race classification.
    static func advanceTrial(_ group: inout SprintRace?, drive: inout Drive, input: Controls, seconds: Float, digital: Bool) {
        guard var traffic = group else { drive.advance(seconds,input,digital:digital); return }
        let count = max(1,Int(ceil(seconds*120)))
        let dt = seconds/Float(count)
        for _ in 0..<count {
            traffic.advance(dt,player:drive.inPitLane ? nil : drive.pose,playerVelocity:drive.velocity)
            drive.advance(dt,input,digital:digital)
            traffic.resolveContacts(with:&drive,playerActive:!drive.inPitLane)
        }
        group = traffic
    }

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
    var playerPassages = PassageTimes()

    /// Use the same green clock as the countdown. A timed race has no lap cap.
    mutating func recordPlayer(from previous: Int, distance: Float, drive: Drive, dt: Float) {
        guard playerFinish == nil else { return }
        if let pits {
            entryDistance = wrap(pits.entry-drive.pose.station,lap.track.length)
            if let deadline = returnBy {
                let parked = pits.returned(drive)
                if parked || time >= deadline {
                    missedReturn = !parked
                    playerFinish = time
                }
                return
            }
            // Bound an abandoned session even if the driver never crosses again.
            if format.timed && time >= Float(format.amount*60)+pits.grace {
                missedReturn = true
                playerFinish = time
                flaggedBest = drive.best
                returnBy = time
                return
            }
        }
        let end = Float(drive.laps)*lap.track.length + drive.distanceRun
        playerPassages.record(from:distance,to:end,time:time,dt:dt)
        guard drive.laps > previous else { return }
        let crossing = time-drive.elapsed
        guard format.takesFlag(laps:drive.laps,crossing:crossing) else { return }
        // Offline kart sessions must also have consumed the full green tick
        // budget, even if a frame boundary ever supplies a stale clock.
        if case .minutes(let minutes) = format, greenTicks > 0, greenTicks < minutes*60*120 { return }
        if let pits {
            flaggedBest = drive.best
            returnBy = crossing+pits.grace
            return
        }
        playerFinish = crossing
        playerCooldown = CooldownKart(drive.pose,lap:lap)
    }
    var sectorBests = [Float?](repeating:nil,count:3)
    var bestLap: Float?
    let lap: Lap

    init(_ lap: Lap, withRivals: Bool = true, format: RaceFormat = .laps(3),
         difficulty: RaceDifficulty = .sport, seed: UInt64 = 1, setup: FormulaSetup = FormulaSetup(), damage: Bool = false, grid: [Int]? = nil, opponents: Int = 3, qualifying: Bool = false) {
        // Multi-session grids retain the roster in the meeting checkpoint.
        let size = min(7,max(1,grid.map { $0.count-1 } ?? opponents))
        let normal = withRivals ? Array((1...size).reversed())+[27] : [27]
        if let grid, grid.sorted() == normal.sorted() { startingOrder = grid }
        else { startingOrder = normal }
        self.qualifying = qualifying
        timedQualifying = qualifying && format.timed
        pits = qualifying ? QualifyingPits(lap) : nil
        let interval = pits?.interval ?? 1.5
        if qualifying && (format.timed || pits != nil) { release = Float(startingOrder.firstIndex(of:27) ?? 0)*interval }
        self.difficulty = difficulty
        self.format = format
        self.lap = lap
        entrants = []
        guard withRivals else { return }
        let specs = [("Blake",0xf28a39),("Morgan",0x31baf0),("Ellis",0xd05da1),
                     ("Jesse",0x20cba6),("Riley",0xe04039),("Ari",0x946aff),("Sam",0xffcd39)]
        var starts = RivalFieldGenerator(seed:seed ^ 0xA13B)
        let delay: ClosedRange<Float> = difficulty == .pro ? 0.065...0.155 : difficulty == .sport ? 0.10...0.21 : 0.13...0.23
        var field = RivalFieldGenerator(seed:seed)
        for (i,spec) in specs.prefix(size).enumerated() {
            let box = lap.track.gridBox(startingOrder.firstIndex(of:i+1)!)
            var drive = Drive(lap,setup:setup)
            drive.driverMass = field.draw(60...92)
            drive.formula?.automatic = true
            // Pro indoor drivers command rack angle directly, as with a
            // physical wheel. The pursuit controller already limits front slip.
            drive.directWheel = lap.vehicle == .formula ||
                (difficulty == .pro && lap.vehicle == .electric && lap.track.venue.isIndoor)
            drive.realisticDamage = damage
            drive.gridLane(box.lane,station:box.station)
            if let pits { drive.stageInPit(pits.slot(startingOrder.firstIndex(of:i+1)!)) }
            drive.startClock(awaitBeam:staged)
            let line = lap.pose(at:box.station)
            let relativeLane = dot(drive.pose.point-line.point,left(box.section.forward))
            entrants.append(RaceEntry(number:i+1,name:spec.0,paint:spec.1,pace:field.draw(difficulty.pace),
                                      lane:field.draw(-0.22...0.22),distance:drive.distanceRun,speed:0,pose:drive.pose,
                                      trafficLane:relativeLane,reaction:staged ? Float(startingOrder.firstIndex(of:i+1)!)*interval : lap.vehicle == .formula ? 0 : starts.draw(delay),aggression:field.draw(difficulty.aggression),gridBox:pits == nil ? box : nil,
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
    mutating func advance(_ dt: Float, player: Pose? = nil, playerVelocity: V? = nil, pitPlayer: Pose? = nil) {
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
        clearStrandedKart(dt,field:&traffic)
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
            if car.returned || time < car.reaction && car.speed == 0 { continue }
            if let pits, var d = car.dynamics {
                if car.returning && pits.returned(d) {
                    car.finish = time
                    car.returned = true
                    entrants[i] = car
                    continue
                }
                let departing = d.awaitingTimingLine && d.inPitLane
                if let input = departing ? pits.departure(d,input:Controls(gas:1)) : (car.returning ? pits.approach(d) : nil) {
                    let conflict = departing && blocked(d,pits:pits,number:car.number,player:pitPlayer ?? player,playerInLane:pitPlayer != nil)
                    let wait = departing && car.exitClearance.hold(blocked:conflict,dt:dt)
                    d.advance(dt,wait ? hold(d) : input,digital:false)
                    car.sync(d)
                    car.distance = d.distanceRun
                    entrants[i] = car
                    continue
                }
            }
            let formula = lap.vehicle == .formula
            let target = lap.pose(at:car.pose.station+max(1,car.speed*(formula ? 0.45 : 0.22)))
            let targetSpeed = formula ? min(target.speed,lap.pose(at:car.pose.station).speed) : target.speed
            let track = lap.track
            let linked = track.isDockHall
            let preview: Float = difficulty != .pro ? 0.30 : linked ? 0.33 : track.proPreview
            let look = formula ? clamp(car.speed*0.37,4.8,28) : clamp(car.speed*preview,2.6,6)
            let aimStation = car.pose.station+look
            let plan = trafficPlan(&car,field:traffic,aimStation:aimStation,desiredSpeed:targetSpeed*car.pace,dt:dt)
            if !formula {
                let f = car.pose.forward, side = left(f)
                let exit = lap.linePoint(at:car.pose.station+clamp(car.speed*0.72,4,12))
                let sight = plan.aim*0.46+exit*0.54-car.pose.point
                let angle = atan2(dot(side,sight),max(0.5,dot(f,sight)))
                var nearest: Int?, lateral: Float = 0, limit: Float = 3.5*3.5
                if !car.alongsideSides.isEmpty {
                    for peer in traffic where car.alongsideSides[peer.number] != nil {
                        let delta = peer.pose.point-car.pose.point
                        let range = length_squared(delta)
                        guard range < limit, dot(f,peer.pose.forward) > 0.55 else { continue }
                        limit = range
                        nearest = peer.number
                        lateral = dot(side,delta)
                    }
                }
                let drive = car.dynamics
                car.attention.advance(dt,road:angle,speed:car.speed,braking:car.pose.input.brake,
                    overlap:nearest,lateral:lateral,aggression:car.aggression,contacts:drive?.impactCount ?? 0,
                    impulse:drive?.impactSpeed ?? 0,pan:drive?.impactPan ?? 0,
                    lateralG:(drive?.motion.lateral ?? 0)/9.81,brakingG:drive.map { $0.motion.braking/9.81 })
            }
            let old = car.distance
            let onOutLap = pits != nil && car.dynamics?.awaitingTimingLine == true
            car.driveToward(plan.aim,speed:car.returning ? min(10,plan.speed) : plan.speed,dt:dt,field:traffic)
            // Slots can straddle station zero (Port Elliot). A projected
            // wrap inside the pit lane must never credit an extra lap.
            if onOutLap, let drive = car.dynamics {
                car.distance = drive.awaitingTimingLine ? drive.pose.station-lap.track.length : drive.distanceRun
                if !drive.awaitingTimingLine {
                    car.lapStart = time+dt-drive.elapsed
                    car.lastGate = car.lapStart
                }
                entrants[i] = car
                continue
            }
            let step = lap.track.delta(wrap(old,lap.track.length),car.pose.station)
            car.distance += step
            if !openPractice {
                car.passages.record(from:old,to:car.distance,time:time+dt,dt:dt)
            }
            let nextGate = lap.track.length*Float(car.gate)/3
            if car.returning { entrants[i] = car; continue }
            if !openPractice && car.distance >= nextGate {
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
                    if pits != nil {
                        car.returning = true
                        car.flaggedBest = car.dynamics?.best
                    } else {
                        car.finish = crossing
                        car.distance = nextGate
                        car.cooldown = CooldownKart(car.pose,lap:lap)
                    }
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
        if time == 0, !entrants.isEmpty { return (startingOrder.firstIndex(of:27) ?? entrants.count)+1 }
        return 1+entrants.filter { (time == 0 && abs($0.distance-playerDistance) < 0.01) || Self.ahead(distance:$0.distance,finish:$0.finish,of:playerDistance,finish:playerFinish) }.count
    }
}

extension RaceMeeting {
    static func reverseHeats(final: Bool) -> RaceMeeting {
        .make(final ? .cup : .sprint)
    }
}

extension SprintRace {
    // A late qualifier may still need to finish a flying lap and then
    // drive a complete in lap. A stalled field must still have a deadline.
    var settlementLimit: Float {
        if let pits { return pits.grace*2 }
        // On long circuits the last qualifier may still be halfway around.
        // Allow up to one guide lap, with a bounded wait for a stalled kart.
        return qualifying ? clamp(lap.duration,25,120) : 25
    }
    var settlementTicks: Int { pits == nil ? 24 : 48 }
    var settlementBatches: Int { Int(ceil(settlementLimit*120/Float(settlementTicks)))+4 }
    var returnProgress: String? {
        guard pits != nil else { return nil }
        let active = entrants.filter { $0.dynamics?.retired != true }
        return "Rivals in pits · "+String(active.filter { $0.returned }.count)+" / "+String(active.count)
    }

    func settled(since flag: Float) -> Bool {
        time-flag >= settlementLimit || !entrants.contains { $0.finish == nil && $0.dynamics?.retired != true }
    }

    // Run the same fixed steps behind every results screen without
    // continuing to drive the finished player or advancing their clock.
    mutating func settleField(since flag: Float, player: inout Drive) -> Bool {
        for _ in 0..<settlementTicks {
            if settled(since:flag) { return true }
            advance(1/120)
            resolveContacts(with:&player,playerActive:false)
        }
        return settled(since:flag)
    }

    // Preview a copy so the provisional order includes grid penalties
    // without advancing a checkpoint or awarding a result.
    func provisionalGrid(_ meeting: RaceMeeting?, best: Float?) -> ProvisionalGrid? {
        guard var copy = meeting, copy.qualifying,
              recordGrid(&copy,best:best), let report = copy.report else { return nil }
        return ProvisionalGrid(report:report,names:Dictionary(uniqueKeysWithValues:entrants.map { ($0.number,$0.name) }),
                               progress:returnProgress ?? "Waiting for the remaining drivers")
    }

    private func recordGrid(_ event: inout RaceMeeting, best: Float?) -> Bool {
        event.recordQualifying(round:event.index,best:qualifyingTimes(playerBest:best),
                               pitDrop:missedReturn ? pits?.missedReturnPlaces ?? 0 : 0)
    }

    func qualifyingTimes(playerBest: Float?) -> [Int:Float] {
        var times = [Int:Float]()
        for entry in entrants { times[entry.number] = entry.returning ? entry.flaggedBest : entry.dynamics?.best }
        times[27] = returnBy == nil ? playerBest : flaggedBest
        return times
    }

    func classify(_ meeting: RaceMeeting, flagTime: Float, playerDistance: Float, retired: Bool, playerBest: Float? = nil) -> RaceMeeting? {
        var result = meeting
        guard settled(since:flagTime) else { return nil }
        if meeting.qualifying {
            guard recordGrid(&result,best:playerBest) else { return nil }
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

/// Stable part IDs also address the portable wardrobe's baked colour regions.
enum GarageParts {
    static let parts = ["Paint","Wrap","Decals","Underglow","Helmet","Stripe","Suit","Gloves","Wheel","Secondary","Accent","Finish","Plate","Visor","Graphics","Trim","Model","Shell","Team kits","Design","Style","Binding"]
    static let groups = ["Kart","Helmet","Suit","Gloves","Model","Wheel"]
    static let sections = [[0,1,9,10,11,12,2,3],[4,5,13,14,17],[6,15,19,18],[7,20],[16],[8,21]]
    static let pages = [("Kart",Array(sections[0].prefix(4))),("Finish",Array(sections[0].dropFirst(4)))] +
        groups.indices.dropFirst().map { (groups[$0],sections[$0]) }

    static func available(_ ids: Set<Int>) -> [(String,[Int])] {
        pages.compactMap { name, parts in
            let rows = parts.filter(ids.contains)
            return rows.isEmpty ? nil : (name,rows)
        }
    }
}

/// Shared garage order. Hosts with individual parts insert their editor before Equip.
enum GarageField: String, CaseIterable {
    case kit = "Team kit", body = "Kart wrap", helmet = "Helmet", suit = "Suit & gloves"
    case number = "Race number", equip = "Equip"

    static func overview<Row>(field: (Self) -> Row, details: Row?, discard: Row) -> [Row] {
        allCases.filter { $0 != .equip }.map(field) + [details, field(.equip), discard].compactMap { $0 }
    }

    // A mixed draft is an extra stop on the kit dial. Returning to it must
    // restore the exact parts, including colours inherited from the driver.
    static func cycleKit<Look: Equatable>(_ options: [Look], start: Look, current: Look, step: Int) -> Look {
        let choices = options.contains(start) ? options : [start] + options
        let i = choices.firstIndex(of:current) ?? 0
        return choices[(i + choices.count + step % choices.count) % choices.count]
    }

    static func adjustedNumber(_ current: Int, by step: Int) -> Int {
        (current + 98 + step) % 99 + 1
    }
}

// Every adapter begins on the non-destructive choice and clamps at the ends.
enum GarageExit: String, CaseIterable {
    case equip = "Equip and exit", keep = "Keep editing", discard = "Discard changes"
    static let title = "Unsaved changes"
    func moved(_ step:Int) -> Self {
        let rows = Self.allCases
        return rows[min(rows.count-1,max(0,rows.firstIndex(of:self)!+step))]
    }
}

enum LapSelection {
    static func moving(_ index:Int, by step:Int, count:Int) -> Int {
        guard count > 0 else { return 0 }
        return (index % count + count + step % count) % count
    }
}

/// A constant station count matches the portable outline. Keep elevation
/// separate from sector hue and group adjacent strokes for the rotating map.
struct MapRelief {
    static let count = 192
    struct Band {
        let start, end, level: Int
        var sector: Int { start * 3 / MapRelief.count }
        var brightness: Float { 0.52 + 0.48 * Float(level) / 12 }
    }
    let bands: [Band]
    init?(_ track: Circuit) {
        guard track.usesDeck || track.venueTerrain != nil else { return nil }
        let heights = (0..<Self.count).map { i -> Float in
            let s = track.length * Float(i) / Float(Self.count)
            return track.height(at:track.section(s).point,station:s)
        }
        guard let low = heights.min(), let high = heights.max(), high-low > 1 else { return nil }
        let levels = heights.map { Int((12 * ($0-low)/(high-low)).rounded()) }
        var groups = [Band]()
        var first = 0
        for i in 1...Self.count where i % (Self.count/3) == 0 || levels[i] != levels[first] {
            groups.append(Band(start:first,end:i,level:levels[first]))
            first = i
        }
        bands = groups.sorted { $0.level < $1.level }
    }
}
