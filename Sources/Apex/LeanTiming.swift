import RacingCore
import Foundation

/// A short timing drill, separate from the instantaneous load comparison.
/// All times are lap seconds. Slow playback stretches the whole exercise.
struct LeanTiming {
    enum Cue: Equatable {
        case explore, centre, prepare, shift, release
    }

    struct Window {
        let apex: Float
        let sign: Float
        let lead: Float
    }
    let windows: [Window]
    let duration: Float

    init(lap: Lap, apexes: [Float]) {
        let times = apexes.map { lap.time(at:$0) }
        duration = lap.duration
        windows = lap.track.corners.enumerated().map { i, turn in
            let previous = times[i == 0 ? times.count-1 : i-1]
            let spacing = wrap(times[i]-previous,lap.duration)
            // Allow a return to neutral between closely linked turns.
            let limit = min(0.60,max(0,spacing-0.28))
            var lead: Float = 0
            // Trace backwards from the apex so that an early turn sign
            // change or a lull in a chicane never calls for the wrong side.
            for j in 1...30 {
                let offset = Float(j)/50
                guard offset <= limit else { break }
                let sample = lap.pose(time:times[i]-offset)
                if lap.motion(at:sample.station).lateral*turn.sign < 2 { break }
                lead = offset
            }
            return Window(apex:times[i],sign:turn.sign,lead:lead)
        }
    }

    func nextWindow(at clock: Float, repeating: Int?) -> (window: Window, until: Float, since: Float) {
        var until = duration, since = duration
        var next = windows[0]
        for (index,window) in windows.enumerated() where repeating == nil || repeating == index+1 {
            let delta = wrap(window.apex-clock,duration)
            if delta < until { next = window; until = delta }
            since = min(since,wrap(clock-window.apex,duration))
        }
        return (next,until,since)
    }

    func cue(at clock: Float, lateral: Float, insideLoad: Float, repeating: Int?) -> Cue {
        let (next,until,since) = nextWindow(at:clock,repeating:repeating)
        if since < 0.26 { return .release }
        if until <= next.lead && next.lead >= 0.12 && lateral*next.sign >= 1.5 && insideLoad >= 0.01 {
            return .shift
        }
        if since < 0.46 { return .release }
        if until > next.lead && until <= next.lead+0.4 && next.lead >= 0.12 { return .prepare }
        return .centre
    }
}

/// Grade the player's requested movement rather than the simulated torso,
/// whose easing would otherwise bias the release measurement.
struct LeanAttempt {
    private var turn: Int?
    private var time: Float = 0
    private var correct: Float = 0
    private var wrong: Float = 0
    private var lastOutside: Float?
    private var early = false
    private var waitingForRelease = false
    private(set) var result = ""
    private(set) var streak = 0

    mutating func reset() {
        turn = nil
        waitingForRelease = false
    }

    mutating func sample(cue: LeanTiming.Cue, number: Int, sign: Float, demand: Float, dt: Float) {
        let outside = demand*sign > 0.01
        if cue == .shift {
            if turn != number || waitingForRelease {
                turn = number
                correct = 0
                wrong = 0
                time = 0
                lastOutside = nil
                waitingForRelease = false
            }
            time += dt
            if outside { correct += dt; lastOutside = time }
            if demand*sign < -0.01 { wrong += dt }
        } else if let turn, cue == .release || waitingForRelease {
            if !waitingForRelease {
                early = time-(lastOutside ?? time) > 0.14
                time = 0
                waitingForRelease = true
            }
            time += dt
            guard abs(demand) < 0.01 || time >= 0.20 else { return }
            let message: String
            if wrong > correct { message = "Wrong side" }
            else if lastOutside == nil { message = "Missed shift" }
            else if time >= 0.20 { message = "Held too long" }
            else if early { message = "Released early" }
            else if correct < 0.08 { message = "Shift was brief" }
            else { message = "Good release" }
            streak = message == "Good release" ? streak+1 : 0
            result = String(format:"T%02d  ·  ",turn)+message
            reset()
        } else if cue == .centre || cue == .prepare { reset() }
    }
}

/// Strength relative to the original automatic weight shift. Manual lean
/// keeps its own controls and always takes priority.
enum AutoLean: Int, CaseIterable {
    case off = 0, quarter = 25, half = 50, strong = 75, full = 100
    static let key = "apex.autoLeanPercent"
    var label: String { self == .off ? "Off" : "\(rawValue)%" }
    static func saved(_ storage: UserDefaults?) -> Self {
        if let number = storage?.object(forKey:key) as? Int, let value = Self(rawValue:number) { return value }
        return storage?.bool(forKey:"apex.autoLean") == true ? .full : .off
    }

    func command(for car: Drive, course: Course) -> Float {
        guard self != .off, car.lap.vehicle != .formula, car.pose.speed > 1,
              !car.inReverse, !car.wrongWay else { return 0 }
        let motion = car.motion
        let baseline = LeanReading(motion,car.lap.vehicle).baseline
        let cue = course.leanTiming.cue(at:car.lap.time(at:car.pose.station),
                                        lateral:motion.lateral,insideLoad:baseline,repeating:nil)
        guard cue == .shift else { return 0 }
        return clamp(motion.lateral/9.81,-0.55,0.55)*Float(rawValue)/100
    }
}
