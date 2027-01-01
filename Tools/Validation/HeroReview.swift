import AppKit
import struct SwiftUI.Image
import class SwiftUI.ImageRenderer
import protocol SwiftUI.View
@testable import RacingCore
import simd
@testable import Apex

/// Link with the release Apex objects as for StudioReview. Frames use the
/// CPU rasteriser for reproducible comparisons on hosts without a display.
@main struct HeroReview {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        func save(_ image:CGImage,_ name:String) throws {
            let bytes = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
            try bytes.write(to:root.appendingPathComponent(name+".png"))
        }
        let c = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        let look = DriverLook(body:.blue,wrap:.apex,decal:.clean,secondary:.graphite,pin:.white,finish:.gloss,visor:.copper,graphic:.twin,suitTrim:.blue)
        if CommandLine.arguments.contains("--queue") {
            let lap = c.lap, apex = lap.track.corners[7].apex
            var group = SprintRace.traffic(.busy,lap:lap,difficulty:.pro,release:0)!
            var dummy = Drive(lap)
            for i in group.entrants.indices {
                let station = apex-Float(i)*2.45
                let drive = Drive(lab:lap,station:station,offset:0,heading:i == 0 ? -2.5 : 0,speed:0,fourContact:false)
                group.entrants[i].sync(drive)
                group.entrants[i].distance = station
            }
            for tick in 0..<1440 {
                group.advance(1/120)
                group.resolveContacts(with:&dummy,playerActive:false)
                if tick%15 == 0 {
                    let follower = group.entrants[3]
                    var scene = Scene(course:c,pose:follower.pose,camera:.chase,guide:false,compare:false,motion:follower.motion ?? Motion())
                    scene.running = true
                    scene.racers = Array(group.entrants.prefix(3))
                    scene.driverNumber = follower.number
                    scene.driverPaint = rgb(follower.paint)
                    let frame = scene.preview(480,300)
                    let warning = scene.racers.contains { $0.obstructs(follower.pose,on:lap.track) }
                    // Isolate the actual warning component over the chase camera.
                    let overlay = Image(decorative:frame,scale:1).overlay(alignment:.top) {
                        if warning { LocalCaution().scaleEffect(0.75).padding(.top,6) }
                    }
                    try save(ImageRenderer(content:overlay).cgImage!,String(format:"queue-%03d",tick/15))
                }
            }
            print("m from T8",group.entrants.map { $0.distance-apex })
            return
        }
        if CommandLine.arguments.contains("--impact") {
            // Feed the same contact data used in traffic to an isolated
            // rival. Record at 60 Hz to see the rise and release separately.
            var rival = SprintRace(c.lap,format:.laps(1),opponents:1).entrants[0]
            var drive = Drive(lab:c.lap,station:4,offset:0,heading:0.42,speed:10)
            for i in 0..<75 {
                for _ in 0..<2 {
                    drive.advance(1/120,Controls(),digital:false)
                    rival.attention.advance(1/120,road:0,speed:drive.pose.speed,braking:0,
                        overlap:nil,lateral:0,aggression:0.5,contacts:drive.impactCount,
                        impulse:drive.impactSpeed,pan:drive.impactPan)
                }
                var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
                rival.pose = scene.pose
                scene.racers = [rival]
                scene.pose.point += scene.pose.forward*2.25
                scene.lookingBack = true
                scene.showroom = true
                scene.studioRear = false
                try save(scene.preview(420,360),String(format:"hit-%03d",i))
                print(i,drive.impactCount,rival.attention.kick,rival.attention.bank)
            }
            precondition(drive.impactCount > 0)
            return
        }
        if CommandLine.arguments.contains("--contacts") {
            for wall in [true,false] {
                let course = wall ? c : Course(track:Circuit(kartLayout:.monartoA),.two,versus:.two,previewOnly:true)
                let track = course.lap.track
                let turn = track.corners[0]
                let station: Float = wall ? 4 : turn.apex
                let offset: Float = wall ? 0 : turn.sign*(track.width(at:station)/2+0.25-0.68)
                var drive = Drive(lab:course.lap,station:station,offset:offset,heading:wall ? 0.42 : 0,speed:wall ? 10 : 8)
                var peak: Float = 0
                let prefix = wall ? "wall" : "kerb"
                for i in 0..<30 {
                    for _ in 0..<4 {
                        drive.advance(1/120,Controls(),digital:false)
                        peak = max(peak,drive.kerb)
                    }
                    var scene = Scene(course:course,pose:drive.pose,camera:.driver,guide:false,compare:false,motion:drive.motion)
                    scene.wear(look)
                    try save(scene.preview(480,300),String(format:prefix+"-%03d",i))
                }
                print(prefix,drive.touchedWall,peak,drive.impactCount)
            }
            return
        }
        if CommandLine.arguments.contains("--reach") {
            let course = Course(track:Circuit(kartLayout:.monartoA),.rt8,versus:.rt8,previewOnly:true)
            for side: Float in [-1,1] {
                for i in 0..<48 {
                    var v = Scene(course:course,pose:course.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
                    v.wear(look)
                    v.showroom = true
                    v.studioRear = false
                    v.studioOrbit = 0.32
                    v.seatOffset = side*0.06
                    let wave = sin(2*Float.pi*Float(i)/48)
                    v.motion.roadAngle = wave*0.46
                    v.pose.input = Controls(steering:wave,gas:max(0,wave),brake:max(0,-wave))
                    let frame = i+(side > 0 ? 48 : 0)
                    try save(v.preview(560,400),String(format:"reach-%03d",frame))
                    if CommandLine.arguments.contains("--onboard") {
                        var eye = Scene(course:course,pose:v.pose,camera:.driver,guide:false,compare:false,motion:v.motion)
                        eye.wear(look)
                        eye.seatOffset = v.seatOffset
                        eye.showroom = true
                        eye.studioRear = false
                        try save(eye.preview(560,400),String(format:"seat-%03d",frame))
                    }
                }
            }
            return
        }
        if CommandLine.arguments.contains("--liveries") {
            for (wrap,graphic) in zip(KartWrap.allCases.suffix(4),HelmetGraphic.allCases.suffix(4)) {
                var profile = DriverLook(body:.blue,helmet:.blue,stripe:.gold,wrap:wrap,decal:.clean,secondary:.graphite,pin:.white,graphic:graphic)
                profile = try JSONDecoder().decode(DriverLook.self,from:JSONEncoder().encode(profile))
                for (name,orbit,detail) in [("nose",Float(0),Float(0)),("rear",1,0),("helmet",0,2),("shell",0.60,2)] {
                    var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
                    scene.wear(profile)
                    scene.showroom = true
                    scene.studioRear = false
                    scene.studioOrbit = orbit
                    scene.studioDetail = detail
                    try save(scene.preview(750,650),wrap.rawValue+"-"+name)
                }
            }
            return
        }
        if CommandLine.arguments.contains("--kits") {
            for kit in TeamKit.allCases {
                var flow = StudioFlow(draft:DriverLook(),part:18)
                flow.send(.accept,count:0,owned:false)
                flow.preview(TeamKit.allCases.firstIndex(of:kit)!)
                flow.send(.accept,count:0,owned:false)
                precondition(flow.send(.equip,count:0,owned:false) == .save)
                let saved = try JSONEncoder().encode(flow.draft)
                let profile = try JSONDecoder().decode(DriverLook.self,from:saved).validated(count:0,owned:false)
                precondition(profile.teamKit == kit)
                let run = Session.mainMenu(storage:nil)
                run.chooseMode(.race)
                run.enterGarage()
                run.identity = profile
                run.startEvent()
                run.restartEvent()
                precondition(run.drivingScene.appearance == profile)
                for (name,orbit,detail) in [("nose",Float(0),Float(0)),("rear",1,0),("helmet",0,2)] {
                    var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
                    scene.wear(profile)
                    scene.showroom = true
                    scene.studioRear = false
                    scene.studioOrbit = orbit
                    scene.studioDetail = detail
                    try save(scene.preview(750,650),kit.rawValue+"-"+name)
                }
                run.camera = .driver
                try save(run.drivingScene.preview(900,540),kit.rawValue+"-race")
            }
            return
        }
        func view(_ camera:Camera) -> Scene {
            var v = Scene(course:c,pose:c.lap.pose(at:4),camera:camera,guide:false,compare:false,motion:Motion())
            v.wear(look)
            v.lapElapsed = 24.82
            return v
        }
        if CommandLine.arguments.contains("--rims") {
            let staging = Mesh()
            for (n,rim) in KartRim.allCases.enumerated() {
                var v = view(.driver)
                var profile = look
                profile.rim = rim
                profile.gloves = n%2 == 0 ? .white : .graphite
                v.wear(profile)
                v.showroom = true
                v.studioRear = false
                v.pose = c.lap.pose(at:0)
                var ms = [Double]()
                for i in 0..<125 {
                    let input = sin(Float(i)*Float.pi/60)
                    v.motion.roadAngle = input*0.46
                    v.pose.input.steering = input
                    let start = ProcessInfo.processInfo.systemUptime
                    _ = v.vehicle(into:staging)
                    let interval = ProcessInfo.processInfo.systemUptime-start
                    if i >= 5 { ms.append(interval*1000) }
                    if [0,30,90].contains(i) { try save(v.preview(600,420),"rim-\(n)-\(i)") }
                }
                ms.sort()
                print(rim,"CPU vehicle only, ms median/p95",ms[60],ms[113],"vertices",staging.vertices.count)
            }
            return
        }
        for (name,camera) in [("eye",Camera.driver),("body",.balance),("chase",.chase)] {
            try save(view(camera).preview(1200,720),name)
        }
        for (name,angle) in [("front",Float(0)),("side",0.384),("rear",1),("wheel",0)] {
            var v = view(name == "wheel" ? .driver : .chase)
            v.pose = c.lap.pose(at:0)
            v.showroom = true
            v.studioRear = false
            v.studioOrbit = angle
            try save(v.preview(850,720),name)
        }
        if CommandLine.arguments.contains("--sweep") {
            for index in 0..<64 {
                var v = view(.driver)
                v.showroom = true
                v.studioRear = false
                v.pose = c.lap.pose(at:0)
                let phase = 2*Float.pi*Float(index)/64
                v.motion.roadAngle = sin(phase)*0.46*(index < 32 ? 0.24 : 1)
                v.pose.input.steering = v.motion.roadAngle/0.46
                try save(v.preview(520,420),String(format:"sweep-%03d",index))
            }
        }
        let close = CommandLine.arguments.contains("--driver-close")
        let attention = close || CommandLine.arguments.contains("--attention")
        let hands = CommandLine.arguments.contains("--hands")
        let handSegment = ProcessInfo.processInfo.environment["HERO_HAND_SEGMENT"].flatMap(Int.init)
        let traceOnly = hands || CommandLine.arguments.contains("--trace")
        let matrix = CommandLine.arguments.contains("--matrix")
        if attention || traceOnly || matrix || CommandLine.arguments.contains("--race") {
            let cockpit = Mesh()
            if matrix { print("Display",SpeedDisplay.current.rawValue) }
            let s = Session.mainMenu(storage:nil)
            s.chooseMode(.race)
            s.raceFormat = .laps(1)
            s.enterGarage()
            s.startEvent()
            s.fieldSeed = 141
            s.restartEvent()
            s.identity = look
            s.camera = .driver
            var joints = "frame,brace,neckRoll,dive,headX,headY,headZ,leftElbow,rightElbow\n"
            var trace = "frame,yaw,steer,overlaps,brake\n"
            var log = "frame,station,speed,rack,braking,lateral,impacts\n"
            for i in 0..<3600 where s.menu.isEmpty {
                let d = s.drive, p = d.pose, lap = d.lap
                let diff = lap.pose(at:p.station+3.6).point-p.point
                let angle = atan(2*lap.vehicle.wheelbase*dot(diff,left(p.forward))/max(1,length_squared(diff)))
                let error = lap.pose(at:p.station+p.speed*0.15).speed*0.9-p.speed
                let input = Controls(steering:-angle/0.46,gas:clamp(0.2+error),brake:clamp(-error-0.22))
                s.advanceDrive(1/60,input,digital:false)
                if hands && (330..<510).contains(i), handSegment == nil || handSegment == (i-330)/30 {
                    try save(s.drivingScene.preview(720,450),String(format:"hands-%03d",i-330))
                }
                if close && (330..<630).contains(i), var rival = s.drivingScene.racers.first {
                    let m = rival.motion!
                    let a = rival.attention
                    let driver = Driver(m,lap.vehicle,.neutral,steering:m.roadAngle/0.46,attention:a)
                    let wheel = KartSteeringPose(angle:driver.handwheel)
                    func elbow(_ side: Float) -> Float {
                        let arm = driver.kartArm(side,wheel:wheel)
                        let upper = normalize(arm.shoulder-arm.elbow)
                        let lower = normalize(arm.wrist-arm.elbow)
                        return acos(clamp(dot(upper,lower),-1,1))*180 / .pi
                    }
                    let h = driver.head
                    joints += "\(i),\(a.brace),\(a.neckRoll),\(a.dive),\(h.x),\(h.y),\(h.z),\(elbow(-1)),\(elbow(1))\n"
                    var v = view(.chase)
                    v.pose = c.lap.pose(at:0)
                    let input = rival.pose.input
                    rival.pose = v.pose
                    rival.pose.input = input
                    v.racers = [rival]
                    v.pose.point += v.pose.forward*1.48
                    v.lookingBack = true
                    v.showroom = true
                    v.studioRear = false
                    try save(v.preview(480,380),String(format:"close-%03d",i-330))
                }
                if i%6 == 0 {
                    log += "\(i/6),\(p.station),\(p.speed),\(d.motion.roadAngle),\(d.motion.braking),\(d.motion.lateral),\(d.impactCount)\n"
                    if traceOnly { continue }
                    if matrix {
                        // Feed all rims the same recorded steering and pedal inputs.
                        // Use -apex.speedUnits mph for a process-local units override.
                        for (n,rim) in KartRim.allCases.enumerated() {
                            var scene = s.drivingScene
                            var profile = TeamKit.allCases[n+4].applying(to:look)
                            profile.rim = rim
                            scene.wear(profile)
                            _ = scene.vehicle(into:cockpit)
                            precondition(cockpit.vertices.contains { $0.color.w == 22 })
                            if [45,145].contains(i/6) {
                                for night in [false,true] {
                                    scene.nightLighting = night
                                    let suffix = night ? "night" : "day"
                                    try save(scene.preview(640,360),"\(rim.rawValue)-\(suffix)-\(i/6)")
                                }
                            }
                        }
                        continue
                    }
                    if attention, var rival = s.drivingScene.racers.first {
                        trace += "\(i/6),\(rival.attention.yaw),\(rival.pose.input.steering),\(rival.alongsideSides.count),\(rival.pose.input.brake)\n"
                        if !close && i < 1200 {
                            var v = view(.chase)
                            v.pose = c.lap.pose(at:0)
                            let input = rival.pose.input
                            rival.pose = v.pose
                            rival.pose.input = input
                            v.racers = [rival]
                            v.pose.point = v.pose.point + v.pose.forward*2.25
                            v.lookingBack = true
                            v.showroom = true
                            v.studioRear = false
                            try save(v.preview(420,360),String(format:"driver-%04d",i/6))
                        }
                    } else {
                        try save(s.drivingScene.preview(640,360),String(format:"lap-%04d",i/6))
                    }
                }
            }
            if close { try joints.write(to:root.appendingPathComponent("joints.csv"),atomically:true,encoding:.utf8) }
            if attention { try trace.write(to:root.appendingPathComponent("attention.csv"),atomically:true,encoding:.utf8) }
            try log.write(to:root.appendingPathComponent("motion.csv"),atomically:true,encoding:.utf8)
            print("laps",s.drive.laps,"flag",s.raceEvent?.playerFinish as Any)
        }
    }
}
