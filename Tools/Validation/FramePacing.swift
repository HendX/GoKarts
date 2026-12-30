@testable import Apex
import RacingCore
import simd

/// Render positions only. This measures judder in scene sampling, not GPU
/// presentation time. Include a launch so consecutive pictures should move.
@main struct FramePacing {
    static func main() {
        print("hz,frames,frozenKart,frozenEye,minStepM,maxStepM,finalX,finalY")
        for rate in [30,60,90,120,144,165,240] {
            let s = Session.onGrid()
            s.playing = true
            s.camera = .driver
            let tick = 1/Float(rate)
            var old = V.zero, oldEye = V.zero
            var stationary = 0, frozenEye = 0
            var low = Float.infinity, high: Float = 0
            for frame in 1...(rate*2) {
                s.advanceDrive(tick,Controls(gas:1),digital:false)
                let scene = s.drivingScene
                let camera = scene.frame(16/9).eye
                let eye = V(camera.x,camera.y)
                let p = scene.pose.point
                if frame > rate {
                    let d = distance(p,old)
                    low = min(low,d)
                    high = max(high,d)
                    if d < 1e-6 { stationary += 1 }
                    if distance(eye,oldEye) < 1e-6 { frozenEye += 1 }
                }
                old = p
                oldEye = eye
            }
            print("\(rate),\(rate),\(stationary),\(frozenEye),\(low),\(high),\(s.pose.point.x),\(s.pose.point.y)")
        }
    }
}
