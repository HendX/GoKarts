import AppKit
@testable import Apex
import RacingCore

// Fixed race start, matched inputs across camera cuts. Same geometry as
// gameplay. This path deliberately works without a Metal device.
@main struct FleetReview {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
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
