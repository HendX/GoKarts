import AppKit
import simd
@testable import Apex
@testable import RacingCore

/// Drive the production guide and capture repeatable views at wheel height.
/// A clean reference lap establishes playability, not real-world fidelity.
@main enum AdelaideReview {
    static func main() throws {
        let dir = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let cases: [(String, EventTrack, [Float])] = CommandLine.arguments.contains("--mallala") ? [
                ("Mallala",.world(.mallala),[0,43,100,256,355,445,591,666,709,752])] : CommandLine.arguments.contains("--north") ? [
            ("Holden",.world(.ozEkarts),[0, 35, 79, 117, 153]),
            ("Championship",.world(.bolivar),[0, 123, 246, 400, 575, 816]),
            ("Classic",.world(.bolivarClassic),[0, 111, 230, 400, 603]),
            ("Adult",.world(.xkarts),[0, 56, 137, 201, 294]),
            ("Junior",.world(.xkartsJunior),[0, 49, 107, 153])] : [
            ("Pooraka",.world(.pooraka),[0,35,148,256,77,178,214,244,292,325,356,382]),
            ("Kartmania",.world(.kartmania),[0,76,280,365,468,557]),
            ("Drift",.deck(.driftCity),[0,16,35,69,112,132,150,165])]
        let selected = CommandLine.arguments.contains("--pooraka") ? cases.filter { $0.1 == .world(.pooraka) } : CommandLine.arguments.contains("--drift") ? cases.filter { $0.1 == .deck(.driftCity) } : cases
        guard !selected.isEmpty else { throw CocoaError(.fileReadInvalidFileName) }
        var lines = "venue,reverse,lap,time_s,clean,apexes,peak_kmh,run_impact_count\n"
        for (key,choice,views) in selected {
            for reverse in [false,true] where !reverse || choice.allowsReverse {
                let track = choice.circuit(reverse:reverse,terrain:nil)
                let course = Course(track:track,choice.recommended,versus:choice.recommended,previewOnly:true)
                let lap = course.lap
                print(key,reverse,track.mapSpan,"crossings",track.overpasses,"apexes",track.corners.map{Int($0.apex)})
                if let lane = lap.pitLane {
                    print("pit",lane.path.first!.point,lane.path[lane.path.count/2].point,lane.path.last!.point)
                }
                let record = !reverse && CommandLine.arguments.contains("--flying-lap")
                var sequence = [(Pose, Motion)]()
                var ticks = 0
                var impacts = 0, contact = false
                let runs = P1Benchmark(lap).drivenLaps { drive in
                    if drive.contact > 0 && !contact { print("touch",drive.pose.station,drive.pose.kmh) }
                    contact = drive.contact > 0
                    impacts = drive.impactCount
                    if record && drive.laps == 1 {
                        // 120 Hz simulation, 24 fps playback. Record the
                        // benchmark car, including its real corrections.
                        if ticks%5 == 0 { sequence.append((drive.pose,drive.motion)) }
                        ticks += 1
                    }
                }
                if record {
                    guard runs.count >= 2, runs[1].clean, !sequence.isEmpty else {
                        throw CocoaError(.fileWriteUnknown)
                    }
                    let frames = dir.appendingPathComponent(key+"-lap")
                    try FileManager.default.createDirectory(at:frames,withIntermediateDirectories:true)
                    // Preserve the clock and the route station. Projecting
                    // XY alone aliases the two levels at a crossover.
                    var trace = "frame,seconds,station_m,x_m,y_m,height_m,speed_kmh\n"
                    for (n,sample) in sequence.enumerated() {
                        let pose = sample.0
                        let height = track.height(at:pose.point,station:pose.station)
                        let row: [Float] = [Float(n)/24,pose.station,pose.point.x,pose.point.y,height,pose.speed*3.6]
                        trace += String(n)+","+row.map { String($0) }.joined(separator:",")+"\n"
                        try autoreleasepool {
                            let scene = Scene(course:course,pose:sample.0,camera:.driver,guide:false,
                                              compare:false,motion:sample.1,running:true,weatherTime:Float(n)/24)
                            let image = scene.preview(1280,720,from:scene.frame(16/9))
                            let file = frames.appendingPathComponent(String(format:"%05d.jpg",n))
                            let bitmap = NSBitmapImageRep(cgImage:image)
                            try bitmap.representation(using:.jpeg,properties:[.compressionFactor:0.94])!.write(to:file)
                        }
                    }
                    try trace.write(to:dir.appendingPathComponent(key+"-lap.csv"),atomically:true,encoding:.utf8)
                }
                for (index,run) in runs.enumerated() {
                    lines += "\(key),\(reverse),\(index+1),\(run.time),\(run.clean),\(run.apexTimes.count),\(run.maximum),\(impacts)\n"
                }
                if reverse || CommandLine.arguments.contains("--data") { continue }
                func shot(_ title:String,_ s:Float,_ camera:Camera) throws {
                    let scene = Scene(course:course,pose:lap.pose(at:s),camera:camera,guide:false,compare:false,motion:lap.motion(at:s))
                    let bitmap = NSBitmapImageRep(cgImage:scene.preview(1280,720,from:scene.frame(16/9)))
                    try bitmap.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(key+"-"+title+".png"))
                }
                for (n,s) in views.enumerated() { try shot("drive-\(n)",s,.driver) }
                try shot("chase",views[2],.chase)
                try shot("plan",0,.map)
            }
        }
        try lines.write(to:dir.appendingPathComponent("runs.csv"),atomically:true,encoding:.utf8)
    }
}
