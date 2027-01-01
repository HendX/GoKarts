import AppKit
import RacingCore
import simd
@testable import Apex

/// Fixed-input comparison of a real driven turn, independent of display refresh.
/// Compile alongside ReviewPilot. The software preview is not a GPU benchmark.
@main enum CornerReview {
    static func main() throws {
        let out = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
        for indoor in [true,false] {
            let track = indoor ? Circuit(.hindmarsh) : Circuit(world:.nuriootpa)
            let kart: Vehicle = indoor ? .electric : .two
            let course = Course(track:track,kart,versus:kart,previewOnly:true)
            let guide = SprintRace(course.lap)
            var drive = Drive(course.lap)
            var run = [Drive]()
            for step in 0..<2400 {
                let input = ReviewPilot.command(drive,guide,traffic:false)
                drive.advance(1/120,input,digital:false)
                if step%5 == 0 { run.append(drive) }
            }
            if indoor && CommandLine.arguments.contains("--shoulders") {
                for sign: Float in [-1,1] {
                    let sample = run.max { $0.yawRate*sign < $1.yawRate*sign }!
                    precondition(sample.checkSide == sign)
                    let key = sign > 0 ? "left" : "right"
                    for camera in [Camera.chase,.driver] {
                        var scene = Scene(course:course,pose:sample.pose,camera:camera,
                                          guide:false,compare:false,motion:sample.motion)
                        scene.running = true
                        scene.rearSide = sample.checkSide
                        for tick in 0...10 {
                            scene.rearTurn = Float(tick)/10
                            scene.lookingBack = tick >= 5
                            if tick == 5 {
                                let axis = scene.frame(16/9).ahead
                                precondition(dot(V(axis.x,axis.y),left(sample.pose.forward))*sign > 0.5)
                            }
                            let view = camera == .driver ? "eye" : "chase"
                            try save(scene,out,"\(key)-\(view)-\(tick)")
                        }
                    }
                }
            }
            let peak = (30..<run.count-30).max { abs(run[$0].motion.lateral) < abs(run[$1].motion.lateral) }!
            let key = indoor ? "hall" : "outdoor"
            for i in 0..<48 {
                let d = run[peak-24+i]
                print(key,i,d.pose.station,d.pose.speed,d.motion.look,d.motion.roadAngle)
                var scene = Scene(course:course,pose:d.pose,camera:.chase,guide:false,compare:false,motion:d.motion)
                scene.nightLighting = indoor
                scene.running = true
                try save(scene,out,String(format:"%@-%02d",key,i))
            }
            for (index,camera) in Camera.allCases.enumerated() {
                var scene = Scene(course:course,pose:drive.pose,camera:camera,guide:false,compare:false,motion:drive.motion)
                scene.running = true
                scene.nightLighting = indoor
                for step in 0...10 {
                    let fraction = Float(step)/10
                    scene.rearTurn = fraction
                    scene.lookingBack = fraction >= 0.5
                    let f = scene.frame(16/9)
                    let axis = P(f.ahead.x,f.ahead.y,f.ahead.z)
                    precondition(abs(length(axis)-1) < 0.005 && abs(dot(axis,P(f.right.x,f.right.y,f.right.z))) < 0.005)
                    if indoor && step%5 == 0 { try save(scene,out,"check-\(index)-\(step)") }
                }
            }
        }
    }

    static func save(_ scene:Scene,_ out:URL,_ key:String) throws {
        let image = NSBitmapImageRep(cgImage:scene.preview(512,288))
        try image.representation(using:.png,properties:[:])!.write(to:out.appendingPathComponent(key+".png"))
    }
}
