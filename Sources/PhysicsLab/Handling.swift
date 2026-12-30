import Foundation
import RacingCore
import simd

/// Open-loop wheel tests. The display, steering curves and path controller
/// cannot correct the response. Both models receive identical rack commands.
enum Handling {
    enum Case: String, CaseIterable {
        case parking, sweep, reversal, straighten, brake60, brake80, brake100, release, powerExit
        var speed: Float {
            switch self { case .parking: 1.7; case .powerExit: 7; case .sweep: 10; default: 15 }
        }

        func input(_ tick: Int) -> Controls {
            let t = Float(tick)/120
            let rise = clamp(t*4)
            switch self {
            case .parking: return Controls(steering:-0.8*rise,gas:0.17)
            case .sweep: return Controls(steering:-0.3*clamp(t/2),gas:0.23)
            case .reversal: return Controls(steering:-0.09*(rise-2*clamp((t-0.6)*5)+clamp((t-1.4)*5)),gas:0.18)
            case .straighten: return Controls(steering:t < 0.45 ? -0.045 : 0,gas:0.25)
            case .brake60,.brake80,.brake100: return Controls(brake:self == .brake60 ? 0.6 : self == .brake80 ? 0.8 : 1)
            case .release: return Controls(steering:-0.08*rise,brake:clamp(1.25-t*1.6))
            case .powerExit: return Controls(steering:-0.30*clamp(1.25-t*0.65)*rise,gas:clamp((t-0.4)*4))
            }
        }
    }

    static func run(_ url: URL) throws {
        var csv = "model,vehicle,case,peakYaw,peakBeta,peakRearAlpha,skidFrames,peakAy,metres,finalMps,endYaw,endBeta\n"
        for v: Vehicle in [.electric,.rt8,.four,.two] {
            let lap = Lap(.provingGround(narrow:false),v)
            for experimental in [false,true] {
                for test in Case.allCases {
                    var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:test.speed,fourContact:experimental)
                    d.directPedals = true
                    var metres: Float = 0, yaw: Float = 0, beta: Float = 0
                    var alpha: Float = 0, locking = 0, ay: Float = 0
                    for tick in 0..<360 {
                        let p = d.pose, velocity = d.velocity
                        d.advance(1/120,test.input(tick),digital:false)
                        metres += distance(d.pose.point,p.point)
                        yaw = max(yaw,abs(d.yawRate))
                        beta = max(beta,abs(d.sideslip))
                        alpha = max(alpha,abs(d.rearTyres.slip))
                        ay = max(ay,abs(dot(left(p.forward),d.velocity-velocity))*120)
                        if d.brakingSkid > 0.9 { locking += 1 }
                        guard d.velocity.x.isFinite, d.velocity.y.isFinite, d.impactCount == 0 else { throw LabError.invalidState }
                        if d.pose.speed == 0 { break }
                    }
                    let name = experimental ? "contacts" : "standard"
                    csv += "\(name),\(v.rawValue),\(test.rawValue),\(yaw),\(beta),\(alpha),\(locking),\(ay),\(metres),\(d.pose.speed),\(d.yawRate),\(d.sideslip)\n"
                }
            }
        }
        try csv.write(to:url,atomically:true,encoding:.utf8)
    }
}
