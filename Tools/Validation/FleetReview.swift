import AppKit
import simd
@testable import Apex
import RacingCore

// Fixed race start, matched inputs across camera cuts. Same geometry as
// gameplay. This path deliberately works without a Metal device.
@main struct FleetReview {
    // Match the supplied product angles without changing gameplay cameras.
    // Use the unmodified venue trim plus an equipped wrap as a separate check.
    @MainActor static func referenceViews(_ directory: URL) throws {
        let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        let pose = course.lap.pose(at:0)
        let front = P(-3,4,1.8)
        for (id,eye) in [("front",front),("side",P(-5,0,0.9)),("top",P(0,-0.01,5)),("rear",P(3,-4,2.65)),
                         ("driver",P.zero),("equipped",front)] {
            let driver = id == "driver"
            var scene = Scene(course:course,pose:pose,camera:driver ? .driver : .chase,
                              guide:false,compare:false,motion:Motion())
            scene.showroom = !driver
            if !driver { scene.studioRear = false }
            if id == "equipped" { scene.wear(TeamKit.reef.applying(to:DriverLook())) }
            let w = id == "top" ? 550 : 900, h = id == "top" ? 790 : 510
            var frame = scene.frame(Float(w)/Float(h))
            if !driver {
                let offset = ground(pose.forward*eye.y+left(pose.forward)*eye.x,eye.z)
                let axis = normalize(up*(id == "top" ? 0 : 0.52)-offset)
                let right = normalize(cross(axis,up))
                frame.eye = Q(ground(pose.point)+offset,id == "top" ? 3.9 : 5.1)
                frame.ahead = Q(axis,0)
                frame.above = Q(cross(right,axis),frame.above.w)
                frame.right = Q(right,frame.right.w)
            }
            print(id,scene.vehicle().vertices.count)
            let bitmap = NSBitmapImageRep(cgImage:scene.preview(w,h,from:frame))
            guard let bytes = bitmap.representation(using:.jpeg,properties:[.compressionFactor:0.94])
                else { throw CocoaError(.fileWriteUnknown) }
            try bytes.write(to:directory.appendingPathComponent(id+".jpg"))
        }
    }

    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        if CommandLine.arguments.contains("--reference") { return try referenceViews(directory) }
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race)
        s.pickTrack(.kart(.hindmarsh))
        s.enterGarage()
        s.raceFormat = .laps(3)
        s.startEvent()
        s.fieldSeed = 78
        s.restartEvent()
        print("frame,station,speed,steering,brake")
        for tick in 0..<720 {
            guard let race = s.raceEvent else { throw CocoaError(.fileReadCorruptFile) }
            s.advanceDrive(1/60,ReviewPilot.command(s.drive,race),digital:false)
            if tick < 120 || tick%4 != 0 { continue }
            let frame = (tick-120)/4
            s.camera = frame < 90 ? .driver : .chase
            let view = s.drivingScene, p = view.pose
            print("\(frame),\(p.station),\(p.speed),\(p.input.steering),\(p.input.brake)")
            try autoreleasepool {
                let bitmap = NSBitmapImageRep(cgImage:view.preview(960,540))
                let filename = String(format:"%03d.png",frame)
                guard let data = bitmap.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to:directory.appendingPathComponent(filename))
            }
        }
    }
}
