import SwiftUI
import RacingCore
@testable import Apex
@main struct GridReview {
    @MainActor static func main() throws {
        let dir = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let moving = CommandLine.arguments.contains("--moving")
        let prefs = UserDefaults(suiteName:UUID().uuidString)!
        prefs.set(moving ? "mph" : "km/h",forKey:SpeedDisplay.key)
        defer { prefs.removeObject(forKey:SpeedDisplay.key) }
        for (i,route) in [EventTrack.kart(.hindmarsh),.world(.powerKart),.layout(.monartoA)].enumerated() {
            let s = Session.mainMenu(storage:nil,features:.shipping)
            s.chooseMode(i == 1 ? .trial : .race)
            s.pickTrack(route)
            s.enterGarage()
            s.startEvent()
            if moving {
                for _ in 0..<246 { s.advanceDrive(1/60,Controls(gas:0.65),digital:false) }
                precondition(s.runInLights == nil && s.raceEvent?.startLights == nil)
            }
            for (j,view) in [Camera.chase,.driver].enumerated() {
                s.camera = view
                let content = Dashboard(session:s,preview:true).defaultAppStorage(prefs).frame(width:1280,height:720).environment(\.colorScheme,.dark)
                let renderer = ImageRenderer(content:content)
                let png = NSBitmapImageRep(cgImage:renderer.cgImage!).representation(using:.png,properties:[:])!
                try png.write(to:dir.appendingPathComponent("\(i)-\(j).png"))
            }
        }
    }
}
