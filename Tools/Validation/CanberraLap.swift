import AppKit
import RacingCore
@testable import Apex

/// Offline review of the first complete flying lap. Split frame indices
/// across workers without changing the 120 Hz simulation or camera.
@main struct CanberraLap {
    static func main() {
        let args = CommandLine.arguments
        let folder = URL(fileURLWithPath:args[1],isDirectory:true)
        let part = Int(args[2])!, workers = Int(args[3])!
        let course = Course(track:Circuit(world:.powerKart),.electric,versus:.electric,previewOnly:true)
        var tick = 0
        let laps = P1Benchmark(course.lap).drivenLaps(count:2) { driver in
            guard driver.laps == 1 else { return }
            defer { tick += 1 }
            guard tick%5 == 0, (tick/5)%workers == part else { return }
            autoreleasepool {
                let scene = Scene(course:course,pose:driver.pose,camera:.driver,guide:false,compare:false,
                                  motion:driver.motion,running:true,weatherTime:Float(tick)/120)
                let image = NSBitmapImageRep(cgImage:scene.preview(768,432))
                let dest = folder.appendingPathComponent(String(format:"%04d.jpg",tick/5))
                try! image.representation(using:.jpeg,properties:[.compressionFactor:0.92])!.write(to:dest)
            }
        }
        precondition(laps.count == 2 && laps[1].clean)
        print(part,tick,laps[1].time)
    }
}
