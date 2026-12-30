import RacingCore
import Foundation

/// A single local driver on the shared race clock. No room or seat state.
final class SoloRun {
    let course: Course
    var drive: Drive
    private(set) var field: SprintRace?
    private(set) var approach: TrialRunIn?
    let timing: TimeTrial
    var camera = Camera.chase
    var guide = true

    init(course: Course, racing: Bool, laps: Int, difficulty: RaceDifficulty, storage: UserDefaults?, grid: [Int]? = nil, timed: Bool = false) {
        self.course = course
        let lap = course.lap
        var car: Drive
        if racing {
            let race = SprintRace(lap,format:timed ? .minutes(laps) : .laps(laps),difficulty:difficulty,grid:grid)
            field = race
            car = Drive(lap)
            let box = lap.track.gridBox(race.startingOrder.firstIndex(of:27) ?? race.entrants.count)
            car.gridLane(box.lane,station:box.station)
            car.startClock()
        } else {
            let roll = TrialRunIn(lap)
            approach = roll
            car = roll.startingDrive(lap)
        }
        car.thumbstickSteering = true
        car.stickResponse = .low
        drive = car
        timing = TimeTrial(car,pace:.solo,storage:storage,race:racing)
    }
    /// Run outstanding rivals in small fixed-step batches while results are
    /// visible. No post-flag input, player contacts or extra timing records.
    func resolveMeeting(_ meeting: RaceMeeting) -> RaceMeeting? {
        guard var race = field, let flag = race.playerFinish else { return nil }
        for _ in 0..<24 {
            if !race.entrants.contains(where:{ $0.finish == nil && $0.dynamics?.retired != true }) || race.time-flag >= 25 { break }
            race.advance(1/120)
            race.resolveContacts(with:&drive,playerActive:false)
        }
        field = race
        return race.classify(meeting,flagTime:flag,playerDistance:Float(drive.laps)*course.lap.track.length,retired:false,playerBest:drive.best)
    }

    var lights: Int? { field?.startLights ?? approach?.lights }
    var position: Int? {
        let distance = Float(drive.laps)*course.lap.track.length + (field?.playerFinish == nil ? drive.distanceRun : 0)
        return field?.position(playerDistance:distance)
    }
    func advance(_ seconds: Float, input: Controls) {
        guard seconds.isFinite, seconds > 0, seconds <= 0.25, field?.playerFinish == nil else { return }
        let before = drive.laps
        if var race = field {
            let secondsGreen = race.localGreenTime(seconds)
            let count = Int((secondsGreen*120).rounded())
            let dt: Float = 1/120
            for tick in 0..<count {
                race.time = Float(race.greenTicks-count+tick)/120
                race.advance(dt,player:drive.inPitLane ? nil : drive.pose,playerVelocity:drive.velocity)
                race.time = Float(race.greenTicks-count+tick+1)/120
                drive.advance(dt,input,digital:false)
                race.resolveContacts(with:&drive)
                if drive.laps > before && race.format.takesFlag(laps:drive.laps,crossing:race.time-drive.elapsed) {
                    race.playerFinish = race.time-drive.elapsed
                    break
                }
            }
            field = race
        } else {
            let dt = approach?.advance(seconds,drive:&drive) ?? seconds
            if approach?.lights == nil { approach = nil }
            if dt > 0 { drive.advance(dt,input,digital:false) }
        }
        timing.update(drive,finished:drive.laps != before,field:field)
    }
    var scene: Scene {
        let fraction = field?.displayFraction ?? drive.displayFraction
        let visible = drive.presentation(at:fraction)
        var traffic = field?.entrants ?? []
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
        return Scene(course:course,pose:visible.pose,camera:camera,guide:line,compare:false,
                     motion:visible.motion,livePedals:pedals,running:true,racers:traffic,
                     timingScreenData:TimingScreenData(drive,timing),
                     weatherTime:field?.time ?? drive.elapsed,emission:WheelEmission(drive),startLights:lights)
    }
    var sound: SoundState {
        let p = drive.pose, lap = course.lap
        var state = SoundState(vehicle:lap.vehicle,speed:p.speed,throttle:p.input.driveThrottle(for:lap.vehicle),
                               kerb:drive.kerb,slide:drive.cornerScrub,skid:drive.brakingSkid,level:1,
                               rpm:drive.motion.engineRPM,verge:drive.verge,scraping:drive.scraping,indoor:lap.track.venue.isIndoor)
        if let hall = course.acoustics { state.reflections = hall.returns(at:p) }
        for rival in field?.entrants ?? [] {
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
    func value(translation: Float, width: Float) -> Float {
        guard width > 0, translation.isFinite else { return 0 }
        let travel = min(88, width * 0.36) * (self == .quick ? 0.75 : 1)
        let x = max(-1, min(1, translation / travel))
        return self == .precision ? x * (0.6 + 0.4*x*x) : x
    }
}

enum MobileGraphics: String, CaseIterable {
    case economy = "Battery", standard = "Standard", detail = "Detail"
    func effective(constrained: Bool) -> Self { constrained ? .economy : self }
    var maxWidth: CGFloat {
        switch self { case .economy: 1152; case .standard: 1600; case .detail: 1920 }
    }
    var fps: Int { self == .economy ? 30 : 60 }
    var quality: RenderQuality { self == .detail ? .balanced : .performance }
}
