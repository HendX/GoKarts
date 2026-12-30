@testable import Apex
import AppKit
import RacingCore
import simd

@main struct Starts {
    static func main() throws {
        let folder = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        for (name,t) in [("Monarto",Circuit(kartLayout:.monartoA)),("Barossa",Circuit(world:.nuriootpa)),
                         ("Bend",Circuit(kartLayout:.bendGP)),("Park",Circuit(.outdoor))] {
            try autoreleasepool {
                let course = Course(track:t,.two,versus:.two,previewOnly:true)
                print(name,t.siteFrame != nil,t.width,t.wallOffset)
                for position in [3,0] {
                    let box = t.gridBox(position)
                    var drive = Drive(course.lap)
                    drive.gridLane(box.lane,station:box.station)
                    var scene = Scene(course:course,pose:drive.pose,camera:.driver,guide:false,compare:false,motion:drive.motion)
                    scene.running = true
                    let view = scene.frame(16/9)
                    print(name,position,view.eye,view.ahead,view.lighting)
                    for count in CommandLine.arguments.contains("--all") ? [0,1,2,3] : [3] {
                        scene.startLights = count
                        let image = scene.preview(960,540,from:view)
                        let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
                        try png.write(to:folder.appendingPathComponent("\(name)-\(position)-\(count).png"))
                    }
                }
            }
        }
    }
}
