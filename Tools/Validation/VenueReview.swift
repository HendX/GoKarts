import AppKit
import RacingCore
import simd
@testable import Apex

/// Matched driver-camera sequences. Pick a sightline from the lap, never move props.
@main enum VenueReview {
    static func main() throws {
        let args = CommandLine.arguments
        let dir = URL(fileURLWithPath:args[1])
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let outside = args.contains("trees")
        let track = Circuit(outside ? .monarto : .hindmarsh)
        let course = Course(track:track,outside ? .four : .electric,versus:.electric,previewOnly:true)
        if args.contains("--race") {
            let run = SoloRun(course:course,racing:true,laps:2,difficulty:.sport,storage:nil,grid:[27,3,2,1])
            run.camera = .driver
            var shots = Set<String>()
            for _ in 0..<12000 {
                guard let field = run.field, field.playerFinish == nil else { break }
                let key = run.lights.map { "start-\($0)" } ?? "lap-\(run.drive.laps+1)"
                if (run.lights != nil || run.drive.distanceRun < 1), shots.insert(key).inserted {
                    let bitmap = NSBitmapImageRep(cgImage:run.scene.preview(1280,720))
                    try encoded(bitmap.representation(using:.png,properties:[:])).write(to:dir.appendingPathComponent(key+".png"))
                    print(key,run.drive.pose.station)
                }
                run.advance(1/60,input:run.lights.map { $0 > 0 } == true ? Controls() : ReviewPilot.command(run.drive,field))
            }
            precondition(run.field?.playerFinish != nil && shots.contains("lap-2"))
            return
        }
        var targets = [P]()
        if outside {
            for mesh in [course.landscape,course.roof] {
                for i in stride(from:0,to:mesh.vertices.count,by:6) where mesh.vertices[i].normal.w == -3 {
                    let p = mesh.vertices[i].position
                    if p.z > 2 { targets.append(P(p.x,p.y,p.z)) }
                }
            }
        } else {
            for mesh in course.hallAssets {
                guard let group = mesh.instances, !group.distant, group.limit == 65,
                      abs(group.radius-1.26)<0.06 else { continue }
                targets += group.poses.map(\.point)
            }
        }
        func shot(_ s: Float,_ time: Float) -> Scene {
            var scene = Scene(course:course,pose:course.lap.pose(at:s),camera:.driver,guide:false,compare:false,motion:course.lap.motion(at:s))
            scene.weatherTime = 4+time
            return scene
        }
        var best: Float = 10000, station: Float = 0
        for i in stride(from:0,to:track.count,by:3) {
            let s = track.station(i), f = shot(s,0).frame(16/9)
            for p in targets {
                let d = Q(p,1)-Q(f.eye.x,f.eye.y,f.eye.z,1)
                let z = dot(f.ahead,d)
                if z < 6 || z > best { continue }
                if abs(dot(d,f.right))*f.eye.w < z*1.2 && abs(dot(d,f.above))*f.eye.w < z*0.76 {
                    best = z; station = s
                }
            }
        }
        if let fixed = Float(args.last!) { station = fixed }
        print("targets",targets.count,"station",station,"depth",best)
        let count = args.contains("grid") ? 5 : args.contains("film") ? 32 : 1
        if args.contains("audio") {
            var mixer = EffectsMixer(), original = EffectsMixer()
            var samples = [Float]()
            var change: Float = 0, energy: Float = 0
            for i in 0..<240 {
                var pose = course.lap.pose(at:station+max(0,Float(i)/60-2)*4)
                pose.speed = i < 120 ? 0 : 4
                var state = SoundState(vehicle:.electric,speed:pose.speed,level:1,indoor:true)
                if let hall = course.acoustics { state.reflections = hall.returns(at:pose) }
                var active = state
                active.ventilation = course.ventilation(at:pose)
                for _ in 0..<800 {
                    let base = original.sample(state,volume:1)
                    let current = mixer.sample(active,volume:1)
                    change += length_squared(current-base)
                    energy += length_squared(base)
                    samples.append(contentsOf:[current.x,current.y])
                }
            }
            print("ventilation difference relative to original mix dB",10*log10(change/energy))
            try samples.withUnsafeBytes { try Data($0).write(to:dir.appendingPathComponent("mix.f32")) }
        }
        let start = Date()
        for i in 0..<count {
            try autoreleasepool {
                let t = Float(i)/16
                var scene = shot(station+max(0,t-1)*3,t)
                if args.contains("grid") {
                    scene.startLights = i < 3 ? i+1 : nil
                    scene.timingScreenData.session(lights:scene.startLights,position:3,qualifying:false,finished:i == 4)
                    if i == 4 { scene.timingScreenData.last = 18.372 }
                }
                let bitmap = NSBitmapImageRep(cgImage:scene.preview(960,540))
                let data = try encoded(bitmap.representation(using:.png,properties:[:]))
                try data.write(to:dir.appendingPathComponent(String(format:"%03d.png",i)))
            }
        }
        print("software preview seconds",Date().timeIntervalSince(start))
    }
    enum Failure: Error { case encoding }
    static func encoded(_ data: Data?) throws -> Data {
        guard let data else { throw Failure.encoding }; return data
    }
}
