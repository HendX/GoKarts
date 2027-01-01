import RacingCore
import Foundation

/// A single local driver on the shared race clock. No room or seat state.
final class SoloRun {
    let course: Course
    var drive: Drive
    private(set) var field: SprintRace?
    private var trialField: SprintRace?
    let qualifying: Bool
    var mapCars: [RaceEntry] { field?.visibleEntrants ?? trialField?.entrants ?? [] }
    private(set) var approach: TrialRunIn?
    let timing: TimeTrial
    var camera = Camera.chase
    var guide = true
    private var venueTime: Float = 0

    init(course: Course, racing: Bool, laps: Int, difficulty: RaceDifficulty, storage: UserDefaults?, grid: [Int]? = nil, timed: Bool = false,
         quickGrid: QuickGrid = .four, traffic: TrialTraffic = .solo, qualifying: Bool = false) {
        self.qualifying = qualifying
        self.course = course
        let lap = course.lap
        var car: Drive
        if racing {
            let race = SprintRace(lap,format:timed ? .minutes(laps) : .laps(laps),difficulty:difficulty,grid:grid,opponents:quickGrid.opponents,qualifying:qualifying)
            field = race
            car = Drive(lap)
            let box = lap.track.gridBox(race.startingOrder.firstIndex(of:27) ?? race.entrants.count)
            car.gridLane(box.lane,station:box.station)
            race.preparePlayer(&car)
        } else {
            let roll = TrialRunIn(lap)
            approach = roll
            trialField = SprintRace.traffic(traffic,lap:lap,difficulty:difficulty,release:roll.releaseStation)
            car = roll.startingDrive(lap)
        }
        car.thumbstickSteering = true
        car.stickResponse = .low
        drive = car
        timing = TimeTrial(car,pace:.solo,storage:storage,race:racing)
    }
    /// Run outstanding rivals in small fixed-step batches while results are
    /// visible. No post-flag input, player contacts or extra timing records.
    @discardableResult func advanceFinishers() -> Bool {
        guard var race = field, let flag = race.playerFinish else { return true }
        for _ in 0..<24 {
            if !race.entrants.contains(where:{ $0.finish == nil && $0.dynamics?.retired != true }) || race.time-flag >= 25 { break }
            race.advance(1/120)
            race.resolveContacts(with:&drive,playerActive:false)
        }
        field = race
        return race.time-flag >= 25 || !race.entrants.contains { $0.finish == nil && $0.dynamics?.retired != true }
    }

    func resolveMeeting(_ meeting: RaceMeeting) -> RaceMeeting? {
        guard advanceFinishers(), let race = field, let flag = race.playerFinish else { return nil }
        return race.classify(meeting,flagTime:flag,playerDistance:Float(drive.laps)*course.lap.track.length,retired:false,playerBest:drive.best)
    }

    var lights: Int? { field?.startLights ?? approach?.lights }
    var position: Int? {
        let distance = Float(drive.laps)*course.lap.track.length + (field?.playerFinish == nil ? drive.distanceRun : 0)
        return field?.position(playerDistance:distance)
    }
    func advance(_ seconds: Float, input: Controls) {
        guard seconds.isFinite, seconds > 0, seconds <= 0.25, field?.playerFinish == nil else { return }
        venueTime += seconds
        let before = drive.laps
        if var race = field {
            if !qualifying { race.stage(input,seconds:seconds) }
            let secondsGreen = race.localGreenTime(seconds)
            let count = Int((secondsGreen*120).rounded())
            let dt: Float = 1/120
            for tick in 0..<count {
                race.time = Float(race.greenTicks-count+tick)/120
                race.advance(dt,player:drive.inPitLane ? nil : drive.pose,playerVelocity:drive.velocity,pitPlayer:drive.inPitLane ? drive.pose : nil)
                race.time = Float(race.greenTicks-count+tick+1)/120
                let priorLaps = drive.laps
                let priorDistance = Float(priorLaps)*race.lap.track.length + drive.distanceRun
                race.advancePlayer(&drive,input,dt:dt,digital:false)
                race.resolveContacts(with:&drive)
                race.recordPlayer(from:priorLaps,distance:priorDistance,drive:drive,dt:dt)
                if race.playerFinish != nil { break }
            }
            field = race
        } else {
            let dt = approach?.advance(seconds,drive:&drive) ?? seconds
            if approach?.lights == nil { approach = nil }
            if dt > 0 { SprintRace.advanceTrial(&trialField,drive:&drive,input:input,seconds:dt,digital:false) }
        }
        timing.update(drive,finished:drive.laps != before,field:field)
    }
    var scene: Scene {
        let fraction = field?.displayFraction ?? drive.displayFraction
        let visible = drive.presentation(at:fraction)
        var traffic = mapCars
        if fraction > 0.0001 {
            for i in traffic.indices where traffic[i].finish == nil {
                if let car = traffic[i].dynamics {
                    let sample = car.presentation(at:fraction)
                    traffic[i].pose = sample.pose
                    traffic[i].motion = sample.motion
                }
            }
        }
        let line = guide && !drive.inPitLane
        let pedals = line ? course.liveGuide(drive.pose,time:drive.elapsed,tyreGrip:drive.tyreGrip) : nil
        var board = TimingScreenData(drive,timing)
        if let field {
            board.update(field,position:position ?? 1,qualifying:qualifying,driver:drive)
        }
        return Scene(course:course,pose:visible.pose,camera:camera,guide:line,compare:false,
                     motion:visible.motion,livePedals:pedals,running:true,racers:traffic,
                     timingScreenData:board,lapElapsed:drive.awaitingTimingLine ? 0 : drive.elapsed,
                     weatherTime:venueTime,emission:WheelEmission(drive),startLights:lights)
    }
    var sound: SoundState {
        let p = drive.pose, lap = course.lap
        var state = SoundState(vehicle:lap.vehicle,speed:p.speed,throttle:p.input.driveThrottle(for:lap.vehicle),
                               kerb:drive.kerb,slide:drive.cornerScrub,skid:drive.brakingSkid,level:1,
                               rpm:drive.motion.engineRPM,verge:drive.verge,scraping:drive.scraping,indoor:lap.track.venue.isIndoor)
        state.ventilation = course.ventilation(at:p)
        if let hall = course.acoustics { state.reflections = hall.returns(at:p) }
        for rival in mapCars {
            state.traffic.set(RivalSound(listener:p,rival:rival.pose,vehicle:lap.vehicle,circuit:lap.track,
                                         screen:course.acoustics?.screen,rpm:rival.motion?.engineRPM ?? 0,
                                         listenerVelocity:drive.velocity,rivalVelocity:rival.dynamics?.velocity),number:rival.number)
        }
        return state
    }
}

/// Touch starts at neutral anywhere on the strip. The travel is independent
/// of screen scale and the input reaches lock without touching the bezel.
enum TouchSteering: String, CaseIterable {
    case precision = "Precise", standard = "Normal", quick = "Quick"
    var response: StickResponse { self == .precision ? .medium : .high }
    func travel(_ width: Float) -> Float {
        min(88, width * 0.36) * (self == .quick ? 0.60 : self == .standard ? 0.80 : 1)
    }
    func value(translation: Float, width: Float) -> Float {
        guard width > 0, translation.isFinite else { return 0 }
        let travel = travel(width)
        let x = max(-1, min(1, translation / travel))
        return self == .precision ? x * (0.6 + 0.4*x*x) : x
    }
}

/// Each finger has its own bounded travel. Discard motion past a stop so
/// reversing direction immediately unwinds lock or rolls off the pedal.
struct DrivingFinger {
    enum Control { case steering(TouchSteering), gas, brake }
    let control: Control
    private(set) var value: Float = 0
    private var previous: Float?
    private var travel: Float = 0

    init(_ control: Control) { self.control = control }

    mutating func sample(x: Float, y: Float, width: Float, height: Float) {
        guard width > 0, height > 0, x.isFinite, y.isFinite else { return }
        switch control {
        case .steering(let response):
            let stop = response.travel(width)
            travel = min(stop,max(-stop,travel+(x-(previous ?? x))))
            value = response.value(translation:travel,width:width)
            previous = x
        case .gas, .brake:
            if let previous {
                value = min(1,max(0,value+(previous-y)/min(92,height*0.8)))
            } else {
                // Contact anywhere in the zone is a full press. Travel from
                // there controls pressure independently of screen height.
                value = 1
            }
            previous = y
        }
    }

    mutating func release() { self = DrivingFinger(control) }
}

enum MobileGraphics: String, CaseIterable {
    case economy = "Battery", standard = "Standard", detail = "Detail"
    func effective(constrained: Bool) -> Self { constrained ? .economy : self }
    var maxWidth: CGFloat {
        switch self { case .economy: 1152; case .standard: 1600; case .detail: 1920 }
    }
    func outputWidth(television: Bool) -> CGFloat {
        television && self == .standard ? 1920 : maxWidth
    }
    var fps: Int { self == .economy ? 30 : 60 }
    var quality: RenderQuality { self == .detail ? .balanced : .performance }
}

/// Keep the HUD at display resolution. Reduce only the scene when sustained
/// GPU work exceeds the frame budget. Require ample headroom before stepping up.
struct MobileSceneScale {
    private(set) var profile: MobileGraphics
    private let scales: [Float]
    private var level: Int
    private var samples = 0, overBudget = 0, coolWindows = 0, warmWindows = 0
    private var total = 0.0
    init(_ profile: MobileGraphics, television: Bool = false) {
        self.profile = profile
        // On a TV keep the resolve at 1080p and scale the 3D pass alone.
        // Retain the previous 1088-wide scene as an overload fallback.
        if television && profile == .standard {
            let output = Float(profile.outputWidth(television:true))
            scales = [1920,1760,1600,1440,1280,1088].map { Float($0)/output }
            level = 3
            return
        }
        switch profile {
        case .economy: scales = [profile.quality.scale]
        case .standard: scales = [1,0.90,0.79,0.74,0.68]
        case .detail: scales = [1,0.88,0.76]
        }
        level = profile == .standard ? 1 : 0
    }
    var value: Float { scales[level] }

    mutating func record(seconds: Double, renderedScale: Float? = nil) {
        // Completions from the previous target can arrive after a resize.
        guard renderedScale == nil || renderedScale == value,
              profile != .economy, seconds > 0, seconds.isFinite else { return }
        samples += 1
        total += min(seconds,0.05)
        let budget = 1/Double(profile.fps)
        if seconds > budget { overBudget += 1 }
        guard samples == 30 else { return }
        let mean = total/Double(samples)
        let slow = mean > 0.014 || overBudget >= 3
        warmWindows = slow ? warmWindows+1 : 0
        // A single marginal window can be a transient spike. Respond to
        // sustained pressure or severe overload without a long cooldown.
        if mean >= budget || overBudget >= 8 || warmWindows >= 2 {
            level = min(level+1,scales.count-1)
            coolWindows = 0
            warmWindows = 0
        } else if level > 0 {
            // Estimate the next target's pixel cost. Small steps can recover
            // safely even when GPU time never falls below 9 ms.
            let ratio = Double(scales[level-1]/value)
            let projected = mean*ratio*ratio
            coolWindows = !slow && projected < 0.0135 && overBudget <= 1 ? coolWindows+1 : 0
            if coolWindows == 6 {
                level -= 1
                coolWindows = 0
            }
        }
        samples = 0
        overBudget = 0
        total = 0
    }
}

/// Hold the remote lengthwise, pointing at the TV. Lowering the right
/// edge gives positive X gravity. The existing stick response supplies
/// the small centre dead zone and the kart's steering rate limit.
struct RemoteSteering {
    private var filtered: Float?
    private var buttonAxis: Float = 0

    mutating func axis(gravity: SIMD3<Float>?, touch: Float, click: Float, dt: Float) -> Float {
        let step = min(0.1,max(0,dt))
        if let g = gravity {
            let squared = g.x*g.x + g.y*g.y + g.z*g.z
            if squared.isFinite && (0.49...1.69).contains(squared) {
                // Full lock at roughly 30 degrees. Ignore thumb position
                // while tilting, including when clicking the centre to coast.
                let target = min(1,max(-1,2*g.x/sqrt(squared)))
                let last = filtered ?? target
                let result = last + (target-last)*(1-exp(-step*30))
                filtered = result
                buttonAxis = 0
                return result
            }
        }
        filtered = nil
        // A tap on a directional ring is digital. Build lock with the
        // length of the press so a small correction needn't be full lock.
        if click != 0 {
            if click*buttonAxis < 0 { buttonAxis = 0 }
            buttonAxis = max(-1,min(1,buttonAxis+click*step*3.5))
            return buttonAxis
        }
        buttonAxis = 0
        return touch
    }
}

/// Lifting the accelerator never requires holding a second
/// button while braking. Leave a short neutral interval for the kart's existing
/// brake-release-brake reverse interlock when stopped.
struct RemoteDriveInput {
    private var neutral: Float = 0
    mutating func sample(axis: Float, coast: Bool, brake: Bool, lights: Int?,
                         stopped: Bool, dt: Float) -> Controls {
        let steering = max(-1,min(1,axis))
        guard (lights ?? 0) == 0 else {
            neutral = 0
            return Controls(steering:steering)
        }
        if brake {
            neutral = stopped ? 0.4 : 0
            return Controls(steering:steering,brake:1)
        }
        let lift = coast || neutral > 0
        neutral = max(0,neutral-dt)
        return Controls(steering:steering,gas:lift ? 0 : 1)
    }
}
