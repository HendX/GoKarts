import AppKit
import simd
@testable import RacingCore
@testable import Apex

/// Same analogue command replay at a fixed physics frequency. The tight
/// camera follows the kart frame so the circuit's turn cannot fake arm motion.
@main enum SteeringReview {
    static func main() throws {
        let out = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
        let track = Circuit(kartLayout:.monartoA)
        let course = Course(track:track,.two,versus:.two,previewOnly:true)
        let lap = course.lap
        var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:22)
        d.thumbstickSteering = true
        var log = "tick,axis,speed,command,road_deg,rim_deg,left_shoulder_mm,right_shoulder_mm,left_elbow_mm,right_elbow_mm,lateral,brake,contacts\n"
        var rest = [P]()
        for i in 0...192 {
            let t = Float(i)/120
            let axis: Float = i < 72 ? 0.36*sin(t*2 * .pi/0.6) : 0.88*sin((t-0.6)*2 * .pi)
            if i != 0 { d.advance(1/120,Controls(steering:axis,gas:i<102 ? 0.41 : 0,brake:i>111 && i<153 ? 0.33 : 0),digital:false) }
            let pose = d.pose, motion = d.motion
            let scene = Scene(course:course,pose:pose,camera:.chase,guide:false,compare:false,motion:motion)
            let driver = scene.rider
            let angle = driver.handwheel
            let wheel = KartSteeringPose(angle:angle)
            let left = driver.kartArm(-1,wheel:wheel), right = driver.kartArm(1,wheel:wheel)
            let joints = [left.shoulder,right.shoulder,left.elbow,right.elbow]
            if i == 0 { rest = joints }
            let values: [Float] = [axis,pose.speed,pose.input.steering,motion.roadAngle*180 / .pi,angle*180 / .pi]
            let delta = zip(joints,rest).map { distance($0,$1)*1000 }
            let row = values+delta+[motion.lateral,pose.input.brake]
            log += String(i)+","+row.map { String($0) }.joined(separator:",")+",\(d.impactCount)\n"
            guard i%6 == 0 && !CommandLine.arguments.contains("--data") else { continue }
            let origin = ground(pose.point), forward = ground(pose.forward)
            let follow = simd_float3x3(columns:(cross(forward,up),forward,up))
            var frame = scene.frame(16/9)
            let eye = origin+follow*P(1.46,1.68,1.18)
            let f = normalize(origin+follow*P(0,0.07,0.52)-eye), r = normalize(cross(f,up))
            frame.eye = Q(eye,3.5)
            frame.ahead = Q(f,0)
            frame.right = Q(r,16/9)
            frame.above = Q(cross(r,f),frame.above.w)
            let image = NSBitmapImageRep(cgImage:scene.preview(800,450,from:frame))
            try image.representation(using:.png,properties:[:])!.write(to:out.appendingPathComponent(String(format:"run-%03d.png",i)))
        }
        try log.write(to:out.appendingPathComponent("steering.csv"),atomically:true,encoding:.utf8)
    }
}
