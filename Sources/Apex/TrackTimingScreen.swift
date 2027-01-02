import Foundation
import RacingCore
import simd

struct TimingScreenData: Equatable {
    enum Phase: Equatable {
        case trial, grid(Int), racing(Int), finalLap(Int), qualifying, finish
        var label: String {
            switch self {
            case .trial: "TRIAL"
            case .grid: "GRID"
            case .racing(let p): "P"+String(p)
            case .finalLap: "FINAL LAP"
            case .qualifying: "QUAL"
            case .finish: "FINISH"
            }
        }
    }
    var phase = Phase.trial
    mutating func session(lights: Int?,position: Int,qualifying: Bool,finished: Bool) {
        if finished { phase = .finish }
        else if let lights, lights > 0 { phase = .grid(min(lights,SprintRace.lampCount)) }
        else { phase = qualifying ? .qualifying : .racing(position) }
    }
    mutating func update(_ race: SprintRace, position: Int, qualifying: Bool, driver: Drive) {
        session(lights:race.startLights,position:position,qualifying:qualifying,finished:race.playerFinish != nil)
        // A race board reports this session, independent of saved time trials.
        best = driver.best
        if let rival = race.bestLap { best = min(best ?? rival,rival) }
        guard case .racing = phase else { return }
        let progress = RaceProgress(format:race.format,elapsed:race.time,completed:driver.laps,
                                    finished:false,retired:driver.retired)
        switch progress {
        case .laps(let current,let total) where current == total: phase = .finalLap(position)
        case .finishThisLap: phase = .finalLap(position)
        default: break
        }
    }
    var lap = 1
    var last: Float?
    var best: Float?
    var lastValid = true

    init() {}
    init(_ drive: Drive,_ trial: TimeTrial) {
        lap = drive.laps+1
        last = drive.lastTime
        best = trial.records.fastest.first?.time
        lastValid = trial.race || drive.lastWasClean
    }
}

struct TrackTimingScreen {
    let point, forward: V
    let groundHeight: Float
    let overhead: Bool

    init?(track: Circuit) {
        guard track.grandPrix == nil, !track.hasClubPaddock,
              track.venue != .fortWayne, !track.hasCoastalSurvey, !track.hasSprintPark, track.scenery?.grounds?.timingBoard ?? (track.worldCircuit?.kart != .two) else { return nil }
        let layout = track.hallFixtures
        overhead = track.hasChargingHall
        if overhead {
            // The onboard shows the display facing the grid straight. Suspend
            // this version downstream so the lap can update while still in view.
            let road = track.section(layout?.displayStation ?? 12)
            point = road.point
            forward = road.forward
            groundHeight = 0
        } else {
            let station = layout?.displayStation ?? 0
            let road = track.section(station)
            let outside: Float = dot(track.mapCenter-road.point,left(road.forward)) < 0 ? 1 : -1
            let offset = track.barrierOffset(at:station,side:outside)+(layout?.displayClearance ?? 2)
            point = road.across(outside*offset)
            forward = normalize(road.forward*(layout?.displayAim ?? 0.65)+left(road.forward)*outside)
            groundHeight = track.height(at:point,station:station)
        }
    }

    func mesh(_ data: TimingScreenData) -> Mesh {
        let mesh = Mesh()
        mesh.place(point,forward)
        mesh.origin.z += groundHeight
        // Only the discrete race state changes the cached board. Use the
        // actual light sequence, never an independent countdown or green cue.
        func grid(_ z: Float,_ y: Float) -> Bool {
            guard case .grid(let count) = data.phase else { return false }
            mesh.word("GRID",P(0,y,z+0.26),0.26,white,material:22)
            for i in 0..<SprintRace.lampCount {
                let x = Float(i-(SprintRace.lampCount-1)/2)*0.54
                let c = P(x,y,z-0.21)
                mesh.tube(c,c-P(0,0.015,0),0.167,i<count ? rgb(0xff3016) : rgb(0x352424),16,material:i<count ? 22 : 0)
            }
            return true
        }
        // A stationary white signal leaves the countdown and chequered flag distinct.
        // The mesh is cached until the race changes phase or position.
        if case .finalLap(let position) = data.phase {
            let z: Float = overhead ? 3.18 : 2.9
            let y: Float = overhead ? -0.123 : -0.102
            let width: Float = overhead ? 4.30 : 2.84
            mesh.box(P(0,y,z+0.27),P(width,0.008,0.52),white,22)
            mesh.word("FINAL LAP",P(0,y-0.012,z+0.24),overhead ? 0.35 : 0.28,rgb(0x07141b))
            mesh.word("P"+String(position),P(0,y,z-0.31),0.39,cyan,material:22)
        }
        if overhead {
            let z: Float = 3.18
            for x: Float in [-1.95,1.95] {
                mesh.tube(P(x,0.07,z+0.64),P(x,0.07,6.65),0.039,steel,8)
            }
            mesh.box(P(0,0,z),P(4.55,0.16,1.36),graphite)
            mesh.box(P(0,-0.09,z),P(4.44,0.035,1.25),rgb(0x101922))
            if case .finalLap = data.phase { return mesh }
            if grid(z,-0.122) { return mesh }
            let label = data.phase == .finish ? "FINISH" : data.phase.label + (data.last == nil ? " LAP" : " LAST")
            mesh.word(label,P(-1.12,-0.122,z+0.34),0.19,cyan,material:22)
            let value = data.last.map { String(format:"%.3f",$0) } ?? String(data.lap)
            mesh.word(value,P(-0.72,-0.122,z-0.23),min(0.48,3.02/Float(value.count)),data.lastValid || data.last == nil ? white : rgb(0xffbd61),material:22)
            mesh.box(P(0.64,-0.117,z),P(0.021,0.012,1.0),rgb(0x63808a))
            mesh.word("BEST",P(1.42,-0.122,z+0.23),0.18,rgb(0xcaabef),material:22)
            mesh.word(data.best.map { String(format:"%.3f",$0) } ?? "--",P(1.43,-0.122,z-0.20),0.237,white,material:22)
            return mesh
        }
        let z: Float = 2.9
        for x: Float in [-1.04,1.04] {
            mesh.box(P(x,0.1,z/2),P(0.09,0.12,z),steel,12)
            mesh.box(P(x,0.1,0.065),P(0.30,0.31,0.13),graphite)
        }
        mesh.box(P(0,0,z),P(3.06,0.14,1.29),graphite)
        mesh.box(P(0,-0.079,z),P(2.97,0.025,1.19),rgb(0x101b23))
        if case .finalLap = data.phase { return mesh }
        if grid(z,-0.097) { return mesh }
        let header = data.phase == .finish ? "FINISH" : data.phase.label+"  LAP "+String(data.lap)
        mesh.word(header,P(0,-0.097,z+0.39),0.18,cyan,material:22)
        mesh.box(P(0,-0.096,z+0.22),P(2.7,0.012,0.015),rgb(0x5d858e))
        mesh.word("LAST",P(-0.89,-0.10,z+0.03),0.18,white)
        mesh.word(data.last.map(clockText) ?? "--",P(0.56,-0.10,z+0.03),0.24,data.lastValid ? white : rgb(0xe7ae58),material:22)
        mesh.word("BEST",P(-0.89,-0.10,z-0.35),0.18,white)
        mesh.word(data.best.map(clockText) ?? "--",P(0.56,-0.10,z-0.35),0.24,rgb(0xd58afb),material:22)
        return mesh
    }
}
