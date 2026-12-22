import Foundation
import RacingCore
import simd

enum Topic: String, CaseIterable {
    case brake = "Braking", line = "Racing line", body = "Body position", exit = "Exit"
    var icon: String {
        switch self {
        case .brake: "gauge.with.dots.needle.33percent"
        case .line: "point.topleft.down.to.point.bottomright.curvepath"
        case .body: "figure.seated.side"
        case .exit: "arrow.up.forward"
        }
    }
}

struct GuidedRun {
    let turn: Corner
    let topic: Topic
    let a, b: CornerStudy
    let trial: CornerStudy?
    let start, focus, end: Float

    init(_ course: Course,_ turn: Corner,_ topic: Topic) {
        self.turn = turn
        self.topic = topic
        let track = course.lap.track
        a = CornerStudy(course.lap,turn)
        b = CornerStudy(course.reference,turn)
        trial = topic == .line ? course.kartOnFormulaLine.map { CornerStudy($0,turn) } : nil
        let prev = track.corners[track.indexForTurn(turn.number-2)]
        let next = track.corners[track.indexForTurn(turn.number)]
        let before = wrap(turn.start-prev.end,track.length)
        let after = wrap(next.start-turn.end,track.length)
        let from = turn.start-min(16,before), to = turn.end+min(14,after)
        let first = turn.apex-max(a.slowingDistance ?? 0,b.slowingDistance ?? 0,trial?.slowingDistance ?? 0)
        switch topic {
        case .brake:
            start = max(turn.start-before,min(from,first-7))
            end = turn.apex
            focus = min(turn.apex,max(start,first+3))
        case .line:
            let steer = turn.apex-max(a.turnInDistance ?? 0,b.turnInDistance ?? 0)
            start = max(turn.start-before,min(from,first-2,steer-1))
            end = to
            focus = turn.apex+(a.apexOffset+b.apexOffset)/2
        case .body:
            start = from
            end = to
            focus = turn.apex
        case .exit:
            start = turn.apex-3
            end = to
            focus = turn.end
        }
    }
}

extension Session {
    func startLesson(_ topic: Topic, turn: Corner? = nil) {
        let target = turn ?? study?.turn ?? corner
        if driving || practice != nil { setMode(false) }
        if topic == .body && vehicle == .formula {
            course = Course(track:track,other,versus:.formula)
        }
        pause()
        repeatCorner = nil
        compare = true
        let lesson = GuidedRun(course,target,topic)
        if lesson.trial == nil { sameKart = false }
        if topic != .line { lineCameras = false }
        study = lesson
        clock = course.lap.time(at:lesson.focus)
        rewindLesson = true
    }

    func playPause() {
        if let drill, drill.ended { startDrill(drill.turn); return }
        if let run = study, !playing, rewindLesson {
            clock = course.lap.time(at:run.start)
            rewindLesson = false
        }
        if playing { pause() } else { playing = true }
    }

    func scrubLesson(_ position: Float) {
        guard let run = study else { return }
        playing = false
        rewindLesson = position >= 1
        clock = course.lap.time(at:lerp(run.start,run.end,clamp(position)))
    }

    var lessonPosition: Float {
        guard let run = study else { return 0 }
        return clamp((track.delta(run.turn.apex,pose.station)+run.turn.apex-run.start)/(run.end-run.start))
    }

    func lessonScene(_ run: GuidedRun, right: Bool) -> Scene {
        let reference = right && run.topic != .body
        let lap = reference ? course.reference : course.lap
        let p = lap.pose(at:pose.station)
        let cam: Camera = run.topic == .body ? .balance : run.topic == .line ? .high : .chase
        let lean: Posture = right && run.topic == .body ? example : .neutral
        return Scene(course:course,pose:p,camera:cam,guide:run.topic != .body,
                     compare:false,motion:lap.motion(at:p.station),posture:lean,second:reference,running:playing,seatOffset:seatOffset)
    }
}
