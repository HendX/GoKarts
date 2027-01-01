import AppKit
import simd
@testable import Apex
import RacingCore

// Fixed input overrides isolate optical changes without changing grid spacing.
@main struct LightReview {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        if CommandLine.arguments.contains("--bench") { return try bench(directory) }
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

// Isolated material swatches outside the venue, never included in a course.
private extension LightReview {
    static func bench(_ directory: URL) throws {
        func control(_ name: String) -> Float {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of:"--"+name), i+1 < args.count,
                  let x = Float(args[i+1]), x.isFinite else { return 1 }
            return min(4,max(0,x))
        }
        let course = Course(.hindmarsh,.electric,versus:.electric)
        let m = course.roof
        let base = V(300,300)
        m.place(base)
        for side: Float in [-1,1] {
            m.box(P(side*4,2,-0.06),P(8,20,0.12),rgb(0x77787b),side < 0 ? 1 : 16)
            m.box(P(side*3,4,0.3),P(1.7,0.44,0.60),red,side < 0 ? 13 : 23)
        }
        m.box(P(0,6,1.5),P(18,0.2,5),rgb(0x555962),8)
        for i in 0..<4 {
            let x = Float(i)*2.12-3.18
            m.box(P(x,5,1.55),P(2.04,0.16,0.91),ink,23)
            if i < 3 {
                m.word(["PRINT","LIGHT","35.91"][i],P(x,4.90,1.55),0.35,i == 2 ? cyan : white,material:[0,15,22][i])
            } else {
                for j in 0...1 {
                    let a = P(x+0.55-Float(j)*0.67,4.89,1.21)
                    let b = a+P(-0.33,0,0.34), c = a+P(0,0,0.68), w = P(-0.23,0,0)
                    m.quad(a,b,b+w,a+w,cyan,26+Float(j))
                    m.quad(b,c,c+w,b+w,cyan,26+Float(j))
                }
                m.emitters.append(VenueEmitter(m.world(P(x,4.88,1.55)),26,m.forward,0.75))
            }
        }
        for i in -12..<12 {
            m.box(P((Float(i)+0.5)*0.33,2,0.01),P(0.33,0.33,0.02),i%2 == 0 ? white : ink,i%2 == 0 ? 25 : 0)
        }
        m.emitters.append(VenueEmitter(m.world(P(0,2,0.05)),25,m.forward,4))
        m.place()
        var pose = course.lap.pose(at:0)
        pose.point = base
        pose.forward = V(0,1)
        var scene = Scene(course:course,pose:pose,camera:.chase,guide:false,compare:false,motion:Motion())
        scene.nightLighting = true
        scene.weatherTime = 0.45
        var f = scene.frame(2)
        f.eye = Q(300,296,2.1,1.55)
        f.ahead = Q(normalize(P(0,1,-0.14)),0)
        f.right = Q(1,0,0,2)
        f.above = Q(0,-f.ahead.z,f.ahead.y,f.above.w)
        f.optics = Q(control("exposure"),control("emission"),control("glare"),control("spill"))
        f.bounce = Q(control("reflections"),0,0,0)
        f.selectEmitters(m.emitters)
        let image = scene.preview(1440,720,from:f)
        try NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent("bench.png"))
    }
}
