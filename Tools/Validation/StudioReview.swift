import SwiftUI
import RacingCore
@testable import Apex
@main struct StudioReview {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        func save(_ image:CGImage,_ name:String) throws {
            let bytes = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
            try bytes.write(to:root.appendingPathComponent(name+".png"))
        }
        let c = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        if CommandLine.arguments.contains("--attention") {
            // Same inspection pose and gaze stimulus as the portable adapter.
            let viewer = Drive(c.lap).pose
            var peer = SprintRace(c.lap,difficulty:.club,opponents:7).entrants.first { $0.number == 1 }!
            peer.pose = viewer
            peer.pose.point += viewer.forward*1.85
            peer.pose.forward = -viewer.forward*0.8 + left(viewer.forward)*0.6
            peer.pose.input.steering = 0
            peer.motion = Motion()
            var scene = Scene(course:c,pose:viewer,camera:.driver,guide:false,compare:false,motion:Motion())
            for (index,side) in [Float(0),-1,1,0].enumerated() {
                peer.attention = DriverAttention()
                for _ in 0..<24 {
                    peer.attention.advance(1/120,road:0,speed:10,braking:0,overlap:side == 0 ? nil : 2,
                                           lateral:side*1.4,aggression:0.6,contacts:0,impulse:0,pan:0)
                }
                scene.racers = [peer]
                try save(scene.preview(960,540),"frame-\(700+index)")
            }
            let store = ClubStore()
            var flow = StudioFlow(overview:true,entry:.details,draft:DriverLook(name:"WWilliams-McKenzie"))
            flow.send(.accept,count:0,owned:false)
            flow.select(.name)
            for (w,h) in [(568,320),(1280,720)] {
                let view = DriverStudio(store:store,reviewCourse:c,reviewFlow:flow).frame(width:CGFloat(w),height:CGFloat(h))
                try save(ImageRenderer(content:view).cgImage!,"name-\(w)")
            }
            return
        }
        if CommandLine.arguments.contains("--overview") {
            let store = ClubStore()
            store.saved = TeamKit.reef.applying(to:DriverLook())
            // ImageRenderer omits native scroll views. Host the compact list
            // in an offscreen window so the focus anchors actually settle.
            _ = NSApplication.shared
            func capture(_ screen: some View, _ name:String, _ w:Int, _ h:Int) throws {
                if h > 475 {
                    try save(ImageRenderer(content:screen).cgImage!,name)
                    return
                }
                let view = NSHostingView(rootView:screen)
                let rect = NSRect(x:-3000,y:-3000,width:CGFloat(w),height:CGFloat(h))
                let window = NSWindow(contentRect:rect,styleMask:.borderless,backing:.buffered,defer:false)
                window.contentView = view
                window.orderBack(nil)
                defer { window.orderOut(nil) }
                RunLoop.main.run(until:Date().addingTimeInterval(0.35))
                let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
                view.cacheDisplay(in:view.bounds,to:rep)
                try save(rep.cgImage!,name)
            }
            var compact = StudioFlow(overview:true,draft:store.equipped)
            for name in ["first","last","graphics","done","returned"] {
                switch name {
                case "last": compact.send(.move(0,-1),count:0,owned:false)
                case "graphics":
                    compact.select(.details)
                    compact.send(.accept,count:0,owned:false)
                    compact.select(.part(14))
                case "done": compact.select(.done)
                case "returned": compact.send(.accept,count:0,owned:false)
                default: break
                }
                for (width,height) in [(568,320),(844,390)] {
                    let screen = DriverStudio(store:store,reviewCourse:c,reviewFlow:compact)
                        .frame(width:CGFloat(width),height:CGFloat(height))
                    try capture(screen,name+"-"+String(width),width,height)
                }
            }
            let regions = [("kart",0),("wrap",1),("secondary",9),("accent",10),("helmetpaint",4),
                           ("stripe",5),("helmet",14),("suitpaint",6),("trim",15),("suit",19),
                           ("gloves",7),("visor",13),("binding",21),("plate",12),("wheel",8),("name",0),("number",0)]
            for (name,id) in regions {
                var state = StudioFlow(overview:true,draft:store.equipped)
                if name == "number" {
                    state.select(.field(.number))
                } else {
                    state.select(.details)
                    state.send(.accept,count:0,owned:false)
                    state.select(.part(id))
                    if name == "name" { state.select(.name) }
                }
                let screen = DriverStudio(store:store,reviewCourse:c,reviewFlow:state).frame(width:844,height:390)
                try capture(screen,"phone-"+name,844,390)
            }
            var flow = StudioFlow(overview:true,draft:store.equipped)
            for (name,w,h) in [("reef",1280,720),("compact",568,320),("studio",1000,700),("tablet",1194,834),("tv",1920,1080),("mix",1280,720),("onboard",1280,720)] {
                if name == "mix" {
                    for action: StudioCommand in [.move(1,0),.move(0,1),.move(0,1),.move(1,0),.move(1,0),.move(0,1),.move(1,0)] {
                        flow.send(action,count:0,owned:false)
                    }
                }
                if name == "onboard" { flow.send(.rotate,count:0,owned:false) }
                let screen = DriverStudio(store:store,reviewCourse:c,reviewFlow:flow).frame(width:CGFloat(w),height:CGFloat(h))
                try capture(screen,name,w,h)
            }
            flow.select(.details)
            flow.send(.accept,count:0,owned:false)
            for (name,w,h,part) in [("kart",1000,700,0),("helmet",1280,720,14),("handheld",568,320,14),("wheel-editor",1194,834,8),("suit",1920,1080,19)] {
                flow.select(.part(part))
                let screen = DriverStudio(store:store,reviewCourse:c,reviewFlow:flow).frame(width:CGFloat(w),height:CGFloat(h))
                try capture(screen,name,w,h)
            }
            let car = Drive(c.lap)
            let timing = TimeTrial(car,pace:.solo)
            for step in -1...1 {
                var scene = Scene(course:c,pose:car.pose,camera:.driver,guide:false,compare:false,motion:Motion())
                scene.motion.roadAngle = Float(step)*0.23
                scene.pose.input.steering = Float(step)*0.5
                let frame = Image(decorative:scene.preview(1000,700),scale:1)
                    .overlay(alignment:.topLeading) { LapComparison(trial:timing,lap:car.laps+1).padding(24) }
                try save(ImageRenderer(content:frame).cgImage!,"wheel-\(step)")
            }
            return
        }
        if CommandLine.arguments.contains("--journey") {
            let club = ClubStore()
            club.saved = DriverLook()
            var flow = StudioFlow(draft:club.equipped)
            if CommandLine.arguments.contains("--pad") {
                let session = Session.mainMenu(storage:nil,features:.shipping)
                var saves = 0
                session.studioCommand = {
                    if flow.send($0,count:0,owned:false,dirty:flow.draft != club.equipped) == .save {
                        club.saved = flow.draft
                        saves += 1
                    }
                }
                let presses: [(inout PadState)->Void] = [
                    { _ in }, { $0.confirm = true }, { $0.rt = true },
                    { $0.y = -1 }, { $0.y = -1 }, { $0.y = -1 },
                    { $0.x = 1 }, { $0.confirm = true }, { $0.left = true },
                    { $0.rt = true }, { $0.confirm = true }, { $0.x = 1 },
                    { $0.downshift = true }, { $0.confirm = true }, { $0.menu = true }
                ]
                for (i,press) in presses.enumerated() {
                    var pad = PadState()
                    press(&pad)
                    session.handlePad(pad,time:Double(i),dt:1/60)
                    session.handlePad(PadState(),time:Double(i)+0.1,dt:1/60)
                    print(i,flow.part,flow.focus,flow.index,saves)
                    let view = DriverStudio(store:club,reviewCourse:c,reviewFlow:flow).frame(width:1000,height:700)
                    try save(ImageRenderer(content:view).cgImage!,String(format:"step-%03d",i))
                }
                precondition(saves == 1 && club.saved.wrap != nil && club.saved.binding != nil)
                return
            }
            let inputs: [StudioCommand] = CommandLine.arguments.contains("--gear") ?
                [.group(1),.group(1),.move(1,0),.move(1,0),.move(1,0),.accept,.move(1,0),.accept,
                 .group(1),.move(1,0),.accept,.move(0,1),.rotate,.rotate,.rotate,.rotate,.accept,
                 .group(-1),.move(-1,0),.accept,.move(1,0),.rotate,.rotate,.accept,.move(0,1),.accept] : [
                    .move(1,0),.accept,.move(0,1),.move(0,1),.move(1,0),.accept,
                    .move(0,-1),.move(1,0),.move(0,1),.move(1,0),.move(1,0),.move(1,0),
                    .accept,.move(0,1),.move(1,0),.rotate,.accept,.cancel,.move(0,-1),.accept]
            let binding: [StudioCommand] = [
                .group(1),.group(1),.move(1,0),.move(1,0),.move(1,0),.accept,
                .move(0,1),.move(1,0),.accept,.group(-1),.rotate,.rotate,.rotate,.rotate,
                .group(-1),.group(-1),.move(1,0),.accept,.move(1,0),.rotate,.rotate,
                .accept,.move(0,1),.accept]
            let route = CommandLine.arguments.contains("--binding") ? binding : inputs
            for (i,input) in route.enumerated() {
                if flow.send(input,count:0,owned:false,dirty:flow.draft != club.equipped) == .save { club.saved = flow.draft }
                let view = DriverStudio(store:club,reviewCourse:c,reviewFlow:flow).frame(width:1000,height:700)
                try save(ImageRenderer(content:view).cgImage!,String(format:"step-%03d",i))
            }
            precondition(club.saved == flow.draft)
            return
        }
        for (index,look) in [DriverLook(),DriverLook(name:"Jo",number:58,body:.red,helmet:.blue,stripe:.white,suit:.blue),DriverLook(name:"Jo",number:58,body:.gold,helmet:.lagoon,stripe:.gold,suit:.lagoon)].enumerated() {
            var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
            scene.showroom = true
            scene.showroomVehicle = .electric
            scene.wear(look)
            scene.studioRear = false
            try save(scene.preview(780,900),"finish-\(index)")
            scene.studioRear = true
            try save(scene.preview(780,900),"rear-\(index)")
        }
        for (name,w,h) in [("studio",1000,700),("compact",568,320),("tablet",1194,834)] {
            let screen = DriverStudio(store:ClubStore(),reviewCourse:c).frame(width:CGFloat(w),height:CGFloat(h))
            try save(ImageRenderer(content:screen).cgImage!,name)
        }
        for part in StudioFlow.parts.indices {
            let club = ClubStore()
            club.saved = DriverLook(body:.blue,wrap:.chequer,decal:.clean,glow:.pink,secondary:.graphite,pin:.white,finish:.gloss,board:.black,visor:.copper,graphic:.twin,suitTrim:.blue)
            let screen = DriverStudio(store:club,reviewCourse:c,reviewFlow:StudioFlow(draft:club.equipped,part:part,focus:.items)).frame(width:1000,height:700)
            try save(ImageRenderer(content:screen).cgImage!,"shop-\(part)")
        }
        for (i,model) in InspectionKart.allCases.enumerated() {
            let club = ClubStore()
            club.saved = DriverLook(body:.red,wrap:.apex,decal:.clean,secondary:.graphite,pin:.white,visor:.glacier)
            let flow = StudioFlow(model:model,draft:club.equipped,part:16)
            let view = DriverStudio(store:club,reviewCourse:c,reviewFlow:flow).frame(width:1000,height:700)
            try save(ImageRenderer(content:view).cgImage!,"model-\(i)")
        }
        let raceSession = Session.mainMenu(storage:nil)
        raceSession.chooseMode(.race)
        raceSession.raceFormat = .minutes(5)
        raceSession.enterGarage()
        raceSession.startEvent()
        var race = SprintRace(c.lap,format:.minutes(5),opponents:7)
        race.time = 180
        race.countdown = 0
        race.playerPassages.record(from:-1,to:0,time:1.4,dt:0.01)
        for i in race.entrants.indices {
            race.entrants[i].distance = Float(4-i)*4-1
            race.entrants[i].passages.record(from:-1,to:0,time:Float(i)*0.36,dt:0.01)
        }
        var car = Drive(c.lap)
        car.gridLane(0,station:0)
        let header = RaceHeader(race:race,drive:car,trial:raceSession.trial,driver:"",position:5,fieldSize:8,finished:false)
            .frame(width:1120).padding().background(Color.gray).environment(\.colorScheme,.dark)
        try save(ImageRenderer(content:header).cgImage!,"tower")
        if CommandLine.arguments.contains("--offscreen") { return }
        for (name,commands) in [("preview",[StudioCommand.accept,.move(1,0)]),
                                ("selected",[.accept,.move(1,0),.accept]),
                                ("locked",[.pick(8)]),("unlock",[.pick(8),.accept])] {
            var flow = StudioFlow(draft:DriverLook())
            for command in commands { flow.send(command,count:0,owned:false) }
            let view = DriverStudio(store:ClubStore(),reviewCourse:c,reviewFlow:flow)
            // ImageRenderer omits native scroll content. Capture the hosted shop instead.
            if name == "unlock" {
                _ = NSApplication.shared
                let host = NSHostingView(rootView:view.frame(width:1000,height:700))
                host.frame = CGRect(x:0,y:0,width:1000,height:700)
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until:Date(timeIntervalSinceNow:0.2))
                host.layoutSubtreeIfNeeded()
                let bitmap = host.bitmapImageRepForCachingDisplay(in:host.bounds)!
                host.cacheDisplay(in:host.bounds,to:bitmap)
                try save(bitmap.cgImage!,name)
            } else {
                try save(ImageRenderer(content:view.frame(width:1000,height:700)).cgImage!,name)
            }
        }
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.identity = DriverLook(name:"Jo",number:58)
        let screen = Dashboard(session:s,preview:true).frame(width:1000,height:700).preferredColorScheme(.dark)
        let renderer = ImageRenderer(content:screen)
        try save(renderer.cgImage!,"home")
    }
}
