import Foundation
#if !BAKED_SCENE
import RacingCore
#endif

/// A single local driver on the shared race clock. No room or seat state.
final class SoloRun {
    let course: Course
    var drive: Drive
    private(set) var field: SprintRace?
    private var trialField: SprintRace?
    let qualifying: Bool
    var mapCars: [RaceEntry] { field?.visibleEntrants ?? trialField?.entrants ?? [] }
    private(set) var approach: TrialRunIn?
    // The baked client supplies its own camera, lap history and scene.
    #if !BAKED_SCENE
    let timing: TimeTrial
    var camera = Camera.chase
    private var venueTime: Float = 0

    #endif
    var guide = true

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
        #if !BAKED_SCENE
        timing = TimeTrial(car,pace:.solo,storage:storage,race:racing)
        #endif
    }
    /// Run outstanding rivals in small fixed-step batches while results are
    /// visible. No post-flag input, player contacts or extra timing records.
    @discardableResult func advanceFinishers() -> Bool {
        guard var race = field, let flag = race.playerFinish else { return true }
        let done = race.settleField(since:flag,player:&drive)
        field = race
        return done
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
    func advance(_ seconds: Float, input: Controls, digital: Bool = false) {
        guard seconds.isFinite, seconds > 0, seconds <= 0.25, field?.playerFinish == nil else { return }
        #if !BAKED_SCENE
        venueTime += seconds
        let before = drive.laps
        #endif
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
                race.advancePlayer(&drive,input,dt:dt,digital:digital)
                race.resolveContacts(with:&drive)
                race.recordPlayer(from:priorLaps,distance:priorDistance,drive:drive,dt:dt)
                if race.playerFinish != nil { break }
            }
            field = race
        } else {
            let dt = approach?.advance(seconds,drive:&drive) ?? seconds
            if approach?.lights == nil { approach = nil }
            if dt > 0 { SprintRace.advanceTrial(&trialField,drive:&drive,input:input,seconds:dt,digital:digital) }
        }
        #if !BAKED_SCENE
        timing.update(drive,finished:drive.laps != before,field:field)
        #endif
    }
    #if !BAKED_SCENE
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
    #endif

    var sound: SoundState {
        let p = drive.pose, lap = course.lap
        var state = SoundState(vehicle:lap.vehicle,speed:p.speed,throttle:p.input.driveThrottle(for:lap.vehicle),
                               kerb:drive.kerb,slide:drive.cornerScrub,skid:drive.brakingSkid,level:1,
                               rpm:drive.motion.engineRPM,verge:drive.verge,scraping:drive.scraping,indoor:lap.track.venue.isIndoor)
        var screen: AcousticScreen?
        #if !BAKED_SCENE
        screen = course.acoustics?.screen
        state.ventilation = course.ventilation(at:p)
        if let hall = course.acoustics { state.reflections = hall.returns(at:p) }
        #endif
        for rival in mapCars {
            state.traffic.set(RivalSound(listener:p,rival:rival.pose,vehicle:lap.vehicle,circuit:lap.track,
                                         screen:screen,rpm:rival.motion?.engineRPM ?? 0,
                                         listenerVelocity:drive.velocity,rivalVelocity:rival.dynamics?.velocity),number:rival.number)
        }
        return state
    }
}
