import AppKit
import RacingCore
import simd
@testable import Apex

/// Freeze the FIRST on-track passage, including measured load shares, at
/// the former wet exit failure. All three views share the same physics tick.
@main struct ContactView {
    enum Failure: Error { case missedExit, encoding }
    static func main() throws {
        let folder = URL(fileURLWithPath:CommandLine.arguments.dropFirst().first ?? ".build/ContactView")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var track = Circuit(world:.nuriootpa)
        track.conditions = TrackConditions(.wet,tyres:TrackWeather.wet.recommendedTyres)
        let course = Course(track:track,.two,versus:.two,previewOnly:true)
        var sample: Drive?
        _ = P1Benchmark(course.lap).drivenLaps(count:1,fourContact:true,previewPilot:true,targetScale:0.94) { d in
            if sample == nil, (319.4...320).contains(d.pose.station) { sample = d }
        }
        guard let d = sample, let axle = d.kartReadout else { throw Failure.missedExit }
        print("station,speed,beta,loadL,loadR")
        print("\(d.pose.station),\(d.pose.speed),\(d.sideslip),\(axle.rearLoad.x),\(axle.rearLoad.y)")
        for name in ["driver","chase","trackside"] {
            var scene = Scene(course:course,pose:d.pose,camera:name == "driver" ? .driver : .chase,
                              guide:false,compare:false,motion:d.motion)
            scene.trackside = name == "trackside"
            scene.running = true
            scene.weatherTime = 4
            scene.previewConditions = track.conditions
            let frame = scene.frame(16/9)
            let image = scene.preview(1440,810,from:frame)
            guard let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
            else { throw Failure.encoding }
            try png.write(to:folder.appendingPathComponent(name+".png"),options:.atomic)
        }
    }
}
