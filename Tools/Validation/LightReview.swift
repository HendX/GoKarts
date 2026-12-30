import AppKit
import simd
@testable import Apex
import RacingCore

// Fixed input overrides isolate optical changes without changing grid spacing.
@main struct LightReview {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let victoria = CommandLine.arguments.contains("--victoria")
        let powerPlay = CommandLine.arguments.contains("--perth") || victoria
        let sites: [(String,EventTrack)] = powerPlay ? EventTrack.all.filter { victoria ? $0.isVictorianRental : $0.isPerth }.map { ($0.name,$0) } : [("hindmarsh",EventTrack.kart(.hindmarsh)),("canberra",.world(.powerKart)),("melbourne",.kart(.auscarts)),("elizabeth",.deck(.driftCity)),("holden",.world(.ozEkarts))]
        for (name,route) in sites {
            if powerPlay && CommandLine.arguments.contains("--bridges") {
                let track = route.circuit(reverse:false,terrain:nil)
                let course = Course(track:track,.electric,versus:.electric,previewOnly:true)
                // Capture the actual crest bends and the approach to each lower crossing.
                var stations: Set<Float> = [29,55,82,126,163]
                for bend in track.corners where track.height(at:track.section(bend.apex).point,station:bend.apex)>3 {
                    stations.insert(bend.apex.rounded())
                }
                for s in track.overpasses {
                    let bridge = track.section(s).point
                    let lower = track.road.indices.filter { i in
                        track.height(at:track.road[i].point,station:track.station(i))<0.1
                    }
                    if let i = lower.min(by:{ distance_squared(track.road[$0].point,bridge) < distance_squared(track.road[$1].point,bridge) }) {
                        stations.insert((track.station(i)-5).rounded())
                    }
                }
                for station in stations.sorted() {
                    try autoreleasepool {
                        var scene = Scene(course:course,pose:course.lap.pose(at:station),camera:.driver,guide:false,compare:false,motion:Motion())
                        scene.nightLighting = CommandLine.arguments.contains("--night")
                        let bitmap = NSBitmapImageRep(cgImage:scene.preview(960,540))
                        let file = name+"-"+String(Int(station))+".png"
                        try bitmap.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(file))
                    }
                }
                continue
            }
            if CommandLine.arguments.contains("--home") {
                let track = route.circuit(reverse:false,terrain:nil)
                let course = Course(track:track,.electric,versus:.electric,previewOnly:true)
                var scene = Scene(course:course,pose:course.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
                scene.showroom = true
                scene.hero = true
                scene.showroomVehicle = .electric
                scene.nightLighting = CommandLine.arguments.contains("--night")
                for shot in HomeShot.allCases {
                    scene.showroomShot = shot.camera
                    try autoreleasepool {
                        let bitmap = NSBitmapImageRep(cgImage:scene.preview(600,420))
                        try bitmap.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(name+"-"+String(describing:shot)+".png"))
                    }
                }
                continue
            }
            let s = Session.mainMenu(storage:nil,features:powerPlay ? GameFeatures(edition:.circuitPreview) : .shipping)
            s.identity = DriverLook()
            s.chooseMode(.race)
            s.pickTrack(route)
            s.enterGarage()
            s.startEvent()
            s.fieldSeed = 78
            s.restartEvent()
            for camera in [Camera.chase,.driver] {
                s.camera = camera
                for braking in [true,false] {
                    var scene = s.drivingScene
                    scene.nightLighting = CommandLine.arguments.contains("--night")
                    if CommandLine.arguments.contains("--phase") {
                        scene.weatherTime = 9.5
                    }
                    let brake: Float = braking ? 1 : 0
                    scene.pose.input.brake = brake
                    scene.pose.reverseGear = braking && CommandLine.arguments.contains("--reverse")
                    for i in scene.racers.indices { scene.racers[i].pose.input.brake = brake }
                    let file = (scene.pose.reverseGear ? "reverse-" : "")+"\(name)-\(camera)-\(braking ? "on" : "off").png"
                    print(file,scene.racers.count,scene.pose.point)
                    try autoreleasepool {
                        let bitmap = NSBitmapImageRep(cgImage:scene.preview(1280,720))
                        try bitmap.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(file))
                    }
                }
            }
        }
    }
}
