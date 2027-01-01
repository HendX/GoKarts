import AppKit
@testable import RacingCore
import simd
@testable import Apex

/// Reproducible game mesh turntable. Use with Tools/Validation/run.sh PoseReview folder.
@main enum PoseReview {
    static func main() throws {
        let folder = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var bones = [String:[[[Float]]]]()
        var log = "kart,step,side,elbow_deg,upper_out_mm,elbow_drop_mm,wrist_deflection_deg,shoulder_x,shoulder_y,shoulder_z,elbow_x,elbow_y,elbow_z,wrist_x,wrist_y,wrist_z,knee_x,knee_z,ankle_x,ankle_y,hip_angle,elbow_gap_mm,socket_shift_mm\n"
        let views: [(String,P)] = [("side",P(2.55,0.1,0.68)),("front",P(0,2.36,0.86)),
            ("quarter",P(1.66,1.93,1.33)),("above",P(0,0.06,3.36)),("eye",.zero),("chase",.zero)]
        let reversal = CommandLine.arguments.contains("--reversal")
        for (name,kart,seat) in [("club",Vehicle.two,Float(0)),("rental",.rt8,0.06),("rear",.rt8,-0.06),("electric",.electric,0)] {
            if reversal && kart != .electric { continue }
            let track = kart == .electric ? Circuit(.hindmarsh) : Circuit(world:.nuriootpa)
            let course = Course(track:track,kart,versus:kart,previewOnly:true)
            var pose = course.lap.pose(at:0)
            let fwd = ground(pose.forward), origin = ground(pose.point,track.height(at:pose.point,station:0))
            let local = simd_float3x3(columns:(cross(fwd,up),fwd,up))
            var motion = Motion()
            for i in -12...12 {
                let phase = Float(i)/12
                // Releasing the brake and applying power through a steering reversal.
                motion.roadAngle = phase*0.46
                motion.lateral = -phase*7
                motion.braking = phase < 0 ? -8*phase*phase : -4*phase*phase
                if reversal {
                    // Sample a steering reversal at 24 fps with 120 Hz driver updates.
                    for tick in 0..<5 {
                        let time = Float((i+12)*5+tick)/120
                        let input = sin(2*Float.pi*time)*0.66
                        motion.roadAngle = input*0.46
                        motion.look = -input*0.35
                        motion.lateral = -input*9
                        motion.braking = max(0,6-time*18)
                        motion.followDriverLoads(1/120,moving:1)
                    }
                }
                let t = motion.roadAngle/0.46
                pose.input = Controls(steering:t,gas:max(0,t),brake:max(0,-t))
                let driver = Driver(motion,kart,.neutral,seatOffset:seat,steering:t)
                let wheel = KartSteeringPose(angle:kart.handwheelAngle(input:t))
                var paths = [[driver.pivot,driver.pivot+driver.spine*P(0,-0.028,0.215),
                              driver.pivot+driver.spine*P(0,0.015,0.363),driver.head]]
                for s: Float in [-1,1] {
                    let arm = driver.kartArm(s,wheel:wheel)
                    let (a,e,w) = (arm.shoulder,arm.elbow,arm.wrist)
                    let grip = arm.grip
                    func angle(_ x:P,_ y:P) -> Float { acos(clamp(dot(normalize(x),normalize(y)),-1,1))*180 / .pi }
                    let pedal = KartPedalPose(side:s,pressure:s < 0 ? pose.input.brake : pose.input.gas)
                    let leg = driver.kartLeg(s,ankle:pedal.ankle)
                    paths.append([paths[0][2],a,e,w,grip])
                    paths.append([driver.pivot,leg.hip,leg.knee,pedal.ankle,pedal.toe])
                    let rest = driver.pivot + driver.spine*P(s*0.182,-0.027,0.371)
                    let thigh = leg.knee-leg.hip
                    let gap = distance(leg.hip+thigh*clamp(dot(e-leg.hip,thigh)/length_squared(thigh)),e)
                    let values = [s,angle(a-e,w-e),s*(e.x-a.x)*1000,(a.z-e.z)*1000,angle(w-e,grip-w),
                                  a.x,a.y,a.z,e.x,e.y,e.z,w.x,w.y,w.z,leg.knee.x,leg.knee.z,pedal.ankle.x,pedal.ankle.y,
                                  angle(thigh,driver.spine.columns.2),gap*1000,distance(a,rest)*1000]
                    log += "\(name),\(i)," + values.map{ String(format:"%.5f",$0) }.joined(separator:",") + "\n"
                }
                for (view,spot) in views {
                    if reversal { if view != "quarter" && view != "eye" { continue } }
                    else if i%6 != 0 && (kart != .two || !["quarter","eye"].contains(view)) { continue }
                    let scene = Scene(course:course,pose:pose,camera:view == "eye" ? .driver : .chase,
                                      guide:false,compare:false,motion:motion,seatOffset:seat)
                    let w = 960, h = 540
                    var frame = scene.frame(Float(w)/Float(h))
                    if spot != .zero {
                        // The P1 pit divider is immediately to the right of the grid.
                        let offset = kart == .electric && view == "side" ? P(-spot.x,spot.y,spot.z) : spot
                        let eye = origin+local*offset
                        let aim = origin+local*P(0,0.07,0.52)
                        let forward = normalize(aim-eye)
                        let right = view == "above" ? local.columns.0 : normalize(cross(forward,up))
                        frame.eye = Q(eye,view == "above" ? 2.52 : 3.5)
                        frame.ahead = Q(forward,0)
                        frame.right = Q(right,Float(w)/Float(h))
                        frame.above = Q(normalize(cross(right,forward)),frame.above.w)
                    }
                    let bitmap = NSBitmapImageRep(cgImage:scene.preview(w,h,from:frame))
                    let file = String(format:"%@-%@-%02d.png",name,view,i+12)
                    // Use the same extrinsics, near plane and vertical focal length as Preview.
                    let roll = simd_quatf(angle:motion.roll,axis:along)
                    bones[file] = paths.map { path in
                        path.map { p -> [Float] in
                            let point = origin+local*(roll.act(p)+up*motion.vibration)
                            let offset = Q(point,1)-frame.eye
                            let ray = Q(offset.x,offset.y,offset.z,0)
                            let z = dot(ray,frame.ahead)
                            guard z > 0.035 else { return [] }
                            let scale = Float(h)*0.5*frame.eye.w/z
                            return [Float(w)*0.5+scale*dot(ray,frame.right),Float(h)*0.5-scale*dot(ray,frame.above)]
                        }
                    }
                    try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(file))
                }
            }
        }
        let json = JSONEncoder()
        json.outputFormatting = .sortedKeys
        try json.encode(bones).write(to:folder.appendingPathComponent("bones.json"))
        try log.write(to:folder.appendingPathComponent("pose.csv"),atomically:true,encoding:.utf8)
    }
}
