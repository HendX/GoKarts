import RacingCore
import Foundation
import Observation

/// Best results are independent per vehicle, turn, track and assistance mode.
struct DrillRecord: Codable {
    var stars: Int = 0
    var cleanTime: Float?
    var attempts = 0
}

@Observable final class DrillBook {
    private let store: UserDefaults?
    private var records: [String:DrillRecord]
    private static let key = "apex.drill.v2"
    init(_ store: UserDefaults?) {
        self.store = store
        records = store?.data(forKey:Self.key).flatMap {
            try? PropertyListDecoder().decode([String:DrillRecord].self,from:$0)
        } ?? [:]
    }
    private func id(_ lap: Lap, _ turn: Corner, _ mode: CornerRun.Mode) -> String {
        "\(lap.timingCombo).\(turn.number).\(mode.rawValue)"
    }
    func record(_ lap: Lap, _ turn: Corner, _ mode: CornerRun.Mode) -> DrillRecord {
        records[id(lap,turn,mode)] ?? DrillRecord()
    }
    func total(_ lap: Lap, _ mode: CornerRun.Mode) -> Int {
        lap.track.corners.reduce(0) { $0+record(lap,$1,mode).stars }
    }
    func save(_ run: CornerRun) {
        guard run.ended else { return }
        var r = record(run.lap,run.turn,run.mode)
        r.attempts += 1
        r.stars = max(r.stars,run.stars)
        if run.clean { r.cleanTime = min(r.cleanTime ?? .infinity,run.time) }
        records[id(run.lap,run.turn,run.mode)] = r
        if let store, let data = try? PropertyListEncoder().encode(records) {
            store.set(data,forKey:Self.key)
        }
    }
}

extension Session {
    func startDrill(_ turn: Corner, mode: CornerRun.Mode? = nil) {
        if !driving { setMode(true) }
        pause()
        cornerDetails = false
        showData = false
        let run = CornerRun(course.lap,turn,mode:mode ?? drillMode)
        drill = run
        priorRecord = book.record(run.lap,turn,drillMode)
        drive = run.rollingStart()
        trace = []
        if camera == .map || camera == .high { camera = .chase }
    }
    func nextDrill(_ step: Int) {
        guard let drill else { return }
        startDrill(track.corners[track.indexForTurn(drill.turn.number-1+step)])
    }
    func endDrill() {
        guard drill != nil else { return }
        pause()
        drill = nil
        cornerDetails = false
        resetDrive()
    }
}

extension CornerRun {
    var p1First: Bool { !lap.track.isReversed && lap.track.venue == .hindmarsh && lap.vehicle == .electric && turn.number == 1 }
    var feedback: String {
        if !completed { return "The run timed out. Keep moving through the finish, or press R to reset before the bend." }
        let neededBrake = brakeAt.flatMap { onset in samples.first { $0.distance >= onset } }.map {
            lap.pedalGuide.pedals(at:$0.pose.station,speed:$0.pose.speed).brake > 0.03
        } ?? false
        if p1First && brakeAt != nil && !contact {
            return neededBrake
                ? "Your entry speed called for braking. On the next run, lift at the pale green cue and compare your exit speed."
                : "You braked into Turn 1. Try lifting at the pale green cue and compare your exit speed."
        }
        if let expected = referenceLift, expected > 0, brakeAt == nil {
            if let actual = liftAt {
                if abs(actual-expected) > 2 {
                    let gap = Int(abs(actual-expected).rounded())
                    return actual < expected
                        ? "You lifted \(gap) m early. Stay on the accelerator until the pale green cue to carry more speed into the turn."
                        : "You lifted \(gap) m late. Release the accelerator as the cue turns pale green to give the front tyres time to turn."
                }
            } else {
                return "You stayed on the accelerator through the lift zone. Try a short lift at the pale green cue and compare your line."
            }
        }
        if contact {
            if mode == .pedals {
                return "The kart ran into the barrier with steering assist on. Try slowing down sooner."
            }
            if slideTime > 0.15 { return "The tyres slid before the finish. Shed speed before adding steering, then build power as you unwind." }
            return "You brushed the barrier. Leave more room on exit as you unwind the steering."
        }
        if let expected = referenceBrake, expected > 0 {
            if let actual = brakeAt, abs(actual-expected) > 2 {
                let offset = Int(abs(actual-expected).rounded())
                let timing = "You braked \(offset) m \(actual < expected ? "earlier" : "later") than the demo."
                if neededBrake { return timing+" Your entry speed called for braking there. Compare the exit speed on your next run." }
                return timing+" Try following the live pedal cue and compare your exit time."
            }
            if brakeAt == nil && slideTime > 0.1 { return "You skipped the braking zone and the tyres slid. Try a brief squeeze before turn-in." }
        }
        if mode == .pedals && error > lineLimit {
            return "The steering assist couldn't hold the line at this pace. Try a short lift before turn-in."
        }
        if error > lineLimit {
            return "Your path drifted from the demo. Try a smoother turn-in and aim for the inside of the bend."
        }
        if mode == .pedals && exitSpeed < targetSpeed {
            return "You finished \(targetSpeed-exitSpeed) km/h below target. Try getting back on the accelerator a little sooner."
        }
        if exitSpeed < targetSpeed {
            return "You finished \(targetSpeed-exitSpeed) km/h below the target. Try opening the steering and picking up the throttle a little earlier."
        }
        if p1First { return "Clean through the first left without braking. Now try the double left and watch how the first exit sets up the next turn." }
        return "You hit all three targets. Try switching off the guide with L and repeat the same line from memory."
    }
}
