import Foundation
import RacingCore
import Observation
import AVFoundation

struct LabRecord: Codable {
    let setup: FormulaSetup
    let result: FormulaResult
    let keyboard: Bool
    let slow: Bool
}

@Observable final class FormulaLab {
    enum Page { case prepare, moving, review, xbox, programme, comparison }
    private(set) var plan: FormulaPlan
    private(set) var course: Course
    private(set) var instructor: FormulaRun
    var run: FormulaRun
    var details = false
    var showTyres = false
    var page = Page.prepare
    var camera = Camera.driver
    var guided = true
    var continuous = false
    var slow = false
    var voice = false
    var ghost = false
    var countdown: Float = 0
    var active = false
    var offset = 0
    var lastClean = [FormulaPoint]()
    var trials = [FormulaResult]()
    var history = [LabRecord]()
    var reference = [FormulaResult]()
    var setup: FormulaSetup { plan.setup }
    var sourceNote = ""
    var imported: ConsoleLap.Zone?
    private let store: UserDefaults?
    private var remainder: Float = 0
    private var speaker: AVSpeechSynthesizer?
    private static let settingsKey = "apex.formula.settings.1"
    private static let historyKey = "apex.formula.records.5"
    private static let spareKey = "apex.formula.alternate"
    private static let slotKey = "apex.formula.slotB"
    private(set) var spare = FormulaSetup()
    private(set) var slotB = false
    var slot: String { slotB ? "B" : "A" }
    func applyCar(_ selected: FormulaSetup, spare: FormulaSetup, slotB: Bool) {
        self.slotB = slotB
        self.spare = spare
        store?.set(slotB,forKey:Self.slotKey)
        if let data = try? JSONEncoder().encode(spare) { store?.set(data,forKey:Self.spareKey) }
        configure { $0 = selected }
    }

    init(store: UserDefaults?) {
        self.store = store
        let settings = store?.data(forKey:Self.settingsKey).flatMap { try? FormulaSetup.savedGarageSetup(from:$0) } ?? FormulaSetup()
        let p = FormulaPlan(settings)
        plan = p
        course = Course(p)
        instructor = p.replay(.reference)
        run = FormulaRun(p)
        // Preserve older records on disk, but compare times only within
        // the current dynamics version and matching car setup.
        slotB = store?.bool(forKey:Self.slotKey) ?? false
        if let data = store?.data(forKey:Self.spareKey) {
            spare = (try? FormulaSetup.savedGarageSetup(from:data)) ?? settings
        } else { spare = settings }
        if let data = store?.data(forKey:Self.historyKey) {
            history = (try? JSONDecoder().decode([LabRecord].self,from:data)) ?? []
        }
        experiments()
    }
    private func experiments() {
        reference = [instructor.result]+[Strategy.early,.later,.coast].map { plan.replay($0).result }
    }
    func configure(_ change: (inout FormulaSetup)->Void) {
        var next = setup
        change(&next)
        if next != setup {
            plan = FormulaPlan(next)
            course = Course(plan)
            instructor = plan.replay(.reference)
            experiments()
            if let data = try? JSONEncoder().encode(next) { store?.set(data,forKey:Self.settingsKey) }
            trials = []
            lastClean = []
            offset = 0
            sourceNote = ""
            imported = nil
        }
        reset()
    }
    func reset() {
        stop()
        run = FormulaRun(plan)
        remainder = 0
        details = false
        page = .prepare
    }
    func stop() {
        active = false
        countdown = 0
        speaker?.stopSpeaking(at:.immediate)
    }
    func start(_ strategy: Strategy = .player) {
        reset()
        run = FormulaRun(plan,strategy:strategy)
        active = true
        page = .moving
    }
    var ghostPose: Pose? {
        guard ghost, !run.isDemo, !lastClean.isEmpty else { return nil }
        let i = Int((run.time/FormulaRun.dt).rounded())
        return i < lastClean.count ? lastClean[i].pose : nil
    }
    var scene: Scene {
        Scene(course:course,pose:run.drive.pose,camera:camera,guide:guided,compare:false,
              motion:run.drive.motion,livePedals:guided && !run.isDemo && page == .moving
                ? course.liveGuide(run.drive.pose,time:run.time,tyreGrip:run.drive.tyreGrip) : nil,
              running:active,ghost:ghostPose,
              trainingLine:course.trainingLine(plan,brake:targetPoint))
    }
    var targetPoint: Float {
        if run.isDemo { return run.cueBrake }
        return plan.brake+(setup.task == .brake ? Float(offset) : 0)
    }
    enum Landmark: Equatable {
        case brakeMarker(Int), turnIn(Int), turn
    }
    var nextLandmark: Landmark? {
        let d = run.position
        guard d < plan.turn.apex else { return nil }
        let remaining = plan.turnIn-d
        if remaining <= min(12,run.drive.pose.speed*0.23) { return .turn }
        if setup.task == .brake && d < targetPoint { return .brakeMarker(Int(ceil(targetPoint-d))) }
        return .turnIn(Int(ceil(remaining)))
    }
    func advance(_ dt: Float, input: Controls, keyboard: Bool, aero: Bool = false, boost: Bool = false, sensitivity: Float = 1, stick: StickResponse? = nil, wheel: Bool = false) {
        if page == .review && countdown > 0 {
            countdown = max(0,countdown-dt)
            if countdown == 0 { start() }
            return
        }
        guard page == .moving, active else { return }
        run.options(aero:aero,boost:boost,sensitivity:sensitivity,stick:stick,wheel:wheel)
        remainder += dt*(slow ? 0.5 : 1)
        while remainder >= FormulaRun.dt && !run.ended {
            run.step(input,keyboard:keyboard)
            remainder -= FormulaRun.dt
        }
        guard run.ended else { return }
        active = false
        page = .review
        if !run.isDemo {
            if run.result.clean { lastClean = run.points }
            trials.append(run.result)
            history.append(LabRecord(setup:setup,result:run.result,keyboard:keyboard,slow:slow))
            history = Array(history.suffix(300))
            if let data = try? JSONEncoder().encode(history) { store?.set(data,forKey:Self.historyKey) }
            if voice {
                if speaker == nil { speaker = AVSpeechSynthesizer() }
                speaker?.speak(AVSpeechUtterance(string:feedback))
            }
            if continuous { countdown = 5 }
        }
    }
    func best(_ keyboard: Bool, car: FormulaSetup? = nil) -> Float? {
        let spec = car ?? setup
        return history.filter { $0.keyboard == keyboard && $0.slow == slow && $0.setup == spec && $0.result.clean }.map { $0.result.time }.min()
    }
    var feedback: String {
        let r = run.result, demo = instructor.result
        if run.drive.touchedWall { return "Barrier contact. Try braking sooner and ease off pressure as steering builds." }
        if r.finish == nil { return "Run stopped. Release the brake earlier and keep moving through both gates." }
        if r.off { return "Outside the white line. Bring the speed down before adding more steering." }
        if run.isDemo { return "Try the same approach. You control steering, throttle and brake throughout." }
        if r.lockTime > 0.08 { return "Brake lock detected. Ease pressure as downforce falls, especially near turn-in." }
        if setup.task == .exit {
            if r.spinTime > demo.spinTime+0.05 { return "More wheelspin than the instructor. Feed in power gradually and save full throttle for a straighter wheel." }
            if let a = r.power, let b = demo.power, a > b+6 { return "Full throttle came \(Int(a-b)) m later. Start building power a little earlier." }
        }
        if setup.task == .release, let a = r.release, let b = demo.release {
            return "You released \(Int(abs(a-b).rounded())) m \(a < b ? "before" : "after") the instructor. Compare your minimum speed and the exit split before changing the release."
        }
        if setup.task == .brake, let a = r.brake {
            let diff = a-targetPoint
            if abs(diff) > 3 && r.time < demo.time {
                return "You braked \(Int(abs(diff).rounded())) m \(diff < 0 ? "early" : "late") against the target but beat the instructor. Repeat that point and check whether the gain holds."
            }
            if abs(diff) > 3 { return "Pressure began \(Int(abs(diff).rounded())) m \(diff < 0 ? "early" : "late") against the target. Use the distance boards to anticipate the cue." }
            return "Within 3 m of the target. Repeat for consistency, then try moving the target 5 m and check the finish delta."
        }
        if setup.task == .drive || setup.task == .exit {
            if let a = r.exit, let b = demo.exit {
                let gap = a.speed-b.speed
                if gap < -2 { return "Exit speed was \(-gap) km/h below the demo. Try straightening the wheel sooner as you accelerate." }
                return "Exit speed was \(a.speed) km/h. Try to repeat it on another clean run."
            }
        }
        if setup.task == .brake && r.brake == nil { return "You cleared the bend without braking. Compare the time with a short brake input." }
        if setup.task == .release { return "Try braking on the straight and reducing pressure as you turn in." }
        if let a = r.finish, let b = demo.finish {
            let diff = Int((a.gained-b.gained).rounded())
            return "You recovered \(abs(diff)) kJ \(diff >= 0 ? "more" : "less") than the instructor and finished \(String(format:"%.3f",abs(a.time-b.time))) s \(a.time < b.time ? "ahead" : "behind"). Check energy used as well as charge left."
        }
        return "Compare your exit with the finish 250 m later."
    }
}

extension FormulaLab {
    var energyNote: String {
        let early = reference[1], late = reference[2]
        guard early.clean, late.clean, let a = early.finish, let b = late.finish else { return setup.task.hint }
        let energy = Int((a.gained-b.gained).rounded())
        let delta = String(format:"%.3f",abs(a.time-b.time))
        return "Early vs late braking recovered \(abs(energy)) kJ \(energy >= 0 ? "more" : "less") and finished \(delta) s \(a.time < b.time ? "ahead" : "behind"). Compare 5% and 55% starting charge with the same deployment."
    }
}

extension ConsoleLap {
    func prioritised(versus other: ConsoleLap?) -> [Zone] {
        guard let other, id != other.id else { return zones }
        func loss(_ z: Zone) -> Float {
            guard let a = other.elapsed(z.start.distance), let b = other.elapsed(z.end.distance) else { return -.infinity }
            return z.end.seconds-z.start.seconds-(b-a)
        }
        return zones.sorted { loss($0) > loss($1) }
    }
}
