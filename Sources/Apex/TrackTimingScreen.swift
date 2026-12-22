import Foundation
import RacingCore
import simd

struct TimingScreenData: Equatable {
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
        guard track.grandPrix == nil, track.venue != .monarto,
              track.venue != .fortWayne, track.worldCircuit != .portElliot, track.worldCircuit?.kart != .two else { return nil }
        overhead = track.venue == .hindmarsh
        if overhead {
            // The onboard shows the display facing the grid straight. Suspend
            // this version downstream so the lap can update while still in view.
            let road = track.section(12)
            point = road.point
            forward = road.forward
            groundHeight = 0
        } else {
            let road = track.section(0)
            let outside: Float = dot(track.mapCenter-road.point,left(road.forward)) < 0 ? 1 : -1
            let offset = track.barrierOffset(at:0,side:outside)+2
            point = road.across(outside*offset)
            forward = normalize(road.forward*0.65+left(road.forward)*outside)
            groundHeight = track.height(at:point,station:0)
        }
    }

    func mesh(_ data: TimingScreenData) -> Mesh {
        let mesh = Mesh()
        mesh.place(point,forward)
        mesh.origin.z += groundHeight
        if overhead {
            let z: Float = 3.18
            for x: Float in [-1.95,1.95] {
                mesh.tube(P(x,0.07,z+0.64),P(x,0.07,6.65),0.039,steel,8)
            }
            mesh.box(P(0,0,z),P(4.55,0.16,1.36),graphite)
            mesh.box(P(0,-0.09,z),P(4.44,0.035,1.25),rgb(0x101922))
            let label = data.last == nil ? "LAP" : "LAST LAP"
            mesh.word(label,P(-1.12,-0.122,z+0.34),0.20,cyan)
            let value = data.last.map { String(format:"%.3f",$0) } ?? "1"
            mesh.word(value,P(-0.72,-0.122,z-0.23),0.48,data.lastValid || data.last == nil ? white : rgb(0xffbd61))
            mesh.box(P(0.64,-0.117,z),P(0.021,0.012,1.0),rgb(0x63808a))
            mesh.word("BEST",P(1.42,-0.122,z+0.23),0.18,rgb(0xcaabef))
            mesh.word(data.best.map { String(format:"%.3f",$0) } ?? "--",P(1.43,-0.122,z-0.20),0.237,white)
            return mesh
        }
        let z: Float = 2.9
        for x: Float in [-1.04,1.04] {
            mesh.box(P(x,0.1,z/2),P(0.09,0.12,z),steel,12)
            mesh.box(P(x,0.1,0.065),P(0.30,0.31,0.13),graphite)
        }
        mesh.box(P(0,0,z),P(3.06,0.14,1.29),graphite)
        mesh.box(P(0,-0.079,z),P(2.97,0.025,1.19),rgb(0x101b23))
        mesh.word("LAP "+String(data.lap),P(0,-0.097,z+0.39),0.155,cyan)
        mesh.box(P(0,-0.096,z+0.22),P(2.7,0.012,0.015),rgb(0x5d858e))
        mesh.word("LAST",P(-0.89,-0.10,z+0.03),0.18,white)
        mesh.word(data.last.map(clockText) ?? "--",P(0.56,-0.10,z+0.03),0.24,data.lastValid ? white : rgb(0xe7ae58))
        mesh.word("BEST",P(-0.89,-0.10,z-0.35),0.18,white)
        mesh.word(data.best.map(clockText) ?? "--",P(0.56,-0.10,z-0.35),0.24,rgb(0xd58afb))
        return mesh
    }
}
