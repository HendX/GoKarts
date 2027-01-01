import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif
#if os(Windows) || TRIAL_ADAPTER
import EmuXInput
#endif

// One fixed-step time trial. No mock motion or second handling model.
struct TrialSession {
    enum Phase { case ready, running, paused, finished }
    private(set) var drive = Drive(Lap(Circuit(.hindmarsh),.electric))
    private(set) var phase = Phase.ready
    private var accumulator = 0.0
    private(set) var ticks = 0

    mutating func confirm() {
        switch phase {
        case .ready: drive.startClock(); phase = .running
        case .running: suspend()
        case .paused: phase = .running
        case .finished: self = Self(); confirm()
        }
    }
    mutating func suspend() {
        if phase == .running { phase = .paused }
        accumulator = 0
    }
    mutating func update(_ seconds: Double, _ controls: Controls, digital: Bool = false, gamepad: Bool = false) {
        guard phase == .running, seconds.isFinite, seconds > 0 else { return }
        guard seconds <= 0.25 else { suspend(); return }
        drive.thumbstickSteering = gamepad
        accumulator += seconds * 120
        while accumulator >= 1 {
            drive.advance(1/120,controls,digital:digital)
            accumulator -= 1
            ticks += 1
            if drive.laps >= 1 { phase = .finished; break }
        }
    }
}

/// Logical 1280x720 display list, replayed by the Windows adapter and SVG checks.
struct TrialFrame {
    enum Mark {
        case stroke([V],Int,UInt32)
        case label(String,Int,Int,Int,UInt32)
    }
    var marks = [Mark]()
    static let cream: UInt32 = 0xfff2d8, lime: UInt32 = 0xccff39, orange: UInt32 = 0xff6316
    static let dark: UInt32 = 0x041510, cyan: UInt32 = 0x47ddf4
    let polyline: [V]
    let mapCentre: V
    let mapScale: Float

    let north:V
    func projectMap(_ p:V) -> V { V(dot(p,-left(north)),dot(p,north)) }

    init(_ track: Circuit,north:V = V(0,1)) {
        self.north = north
        let points = (0...384).map { track.section(track.length*Float($0)/384).point }
        polyline = points
        let projected = points.map { V(dot($0,-left(north)),dot($0,north)) }
        let low = projected.reduce(projected[0],simd_min), high = projected.reduce(projected[0],simd_max)
        mapCentre = (high+low)/2
        mapScale = 180 / max(1,max(high.x-low.x,high.y-low.y))
    }

    mutating func draw(_ session: TrialSession, hudOnly: Bool = false) {
        marks.removeAll(keepingCapacity:true)
        let drive = session.drive, car = drive.pose, track = drive.lap.track
        let right = -left(car.forward)
        let origin = V(640,492)
        let scale: Float = 33
        func project(_ point: V) -> V {
            let d = point-car.point
            return origin + V(dot(d,right),-dot(d,car.forward))*scale
        }
        let cream = Self.cream, lime = Self.lime, dark = Self.dark, orange = Self.orange, cyan = Self.cyan
        if !hudOnly {
            let road = polyline.map(project)
            let width = Int(track.width*scale)
            for (w,c) in [(width+27,dark),(width+18,orange),(width+10,cream),(width,UInt32(0x293b40))] {
                marks.append(.stroke(road,w,c))
            }
            let beam = track.section(0)
            for j in 0..<2 {
                for i in 0..<14 {
                    let a = beam.point+beam.forward*Float(j)*0.33
                    let stride = track.width/14
                    let p = a+left(beam.forward)*(Float(i)-7)*stride
                    marks.append(.stroke([project(p),project(p+left(beam.forward)*stride)],11,(i+j)%2 == 0 ? dark : cream))
                }
            }
            // Local kart coordinates, wheels, bumpers, nose, seat and helmet.
            func line(_ x: Float,_ y: Float,_ dx: Float,_ dy: Float,_ w: Int,_ c: UInt32) -> Mark {
                .stroke([origin+V(x,y),origin+V(dx,dy)],w,c)
            }
            marks.append(line(-16,1,16,1,49,0x0a2123))
            marks.append(line(-18,-27,18,-27,7,dark))
            marks.append(line(-18,27,18,27,7,dark))
            for side: Float in [-1,1] {
                let x = side*17
                marks.append(line(x,-22,x,-12,10,0x010708))
                marks.append(line(x,12,x,22,11,0x010708))
                marks.append(line(x,-8,x,9,7,lime))
            }
            marks.append(line(-11,-22,11,-22,9,lime))
            marks.append(line(0,-21,0,16,15,orange))
            marks.append(line(0,1,0,5,22,dark))
            marks.append(line(0,1,0,5,16,cream))
            marks.append(line(-6,-2,6,-2,5,0x05504c))
            marks.append(line(-11,24,11,24,4,drive.pose.input.brake > 0 ? 0xff3246 : 0x8a2631))
        }
        func map(_ p: V) -> V { V(1135,570)+(projectMap(p)-mapCentre)*V(mapScale,-mapScale) }
        let inset = polyline.map(map)
        marks.append(.stroke(inset,12,dark))
        marks.append(.stroke(inset,5,cream))
        marks.append(.stroke([map(car.point),map(car.point)+V(0,1)],15,lime))
        func bar(_ x: Float,_ y: Float,_ end: Float,_ h: Int) -> Mark { .stroke([V(x,y),V(end,y)],h,dark) }
        marks.append(bar(65,70,336,90))
        marks.append(.label("HINDMARSH",50,33,33,cream))
        marks.append(.label("TIME TRIAL   /   1 LAP",50,75,21,cyan))
        marks.append(bar(1040,70,1210,90))
        let ms = Int(((drive.lastTime ?? drive.elapsed)*1000).rounded())
        let time = String(format:"%d:%02d.%03d",ms/60000,ms/1000%60,ms%1000)
        marks.append(.label(time,1021,43,44,cream))
        marks.append(bar(70,634,226,96))
        marks.append(.label(String(Int(abs(car.speed)*3.6)),53,591,68,lime))
        marks.append(.label(drive.inReverse ? "R   KM/H" : "KM/H",155,630,21,cream))
        if session.phase == .running {
            if drive.invalidNoticeRemaining > 0 { marks.append(.label("LAP INVALID",540,45,30,orange)) }
            return
        }
        let title: String, action: String
        switch session.phase {
        case .ready: title = "EMU KARTS"; action = "Start"
        case .paused: title = "PAUSED"; action = "Resume"
        case .finished: title = drive.lastWasClean ? "FINISH   "+time : "LAP INVALID"; action = "Retry"
        case .running: return
        }
        marks.append(bar(402,284,878,196))
        if hudOnly { marks.append(.label("C / Y    Change camera",492,403,24,cream)) }
        marks.append(.label(title,382,206,55,cream))
        marks.append(.label("ENTER / A   "+action+"      R / B   Reset",386,287,26,lime))
        marks.append(.label("Steer  Arrows / Stick    Gas  Up / RT    Brake  Down / LT",386,330,21,cyan))
    }
}

extension TrialFrame {
    func svg() -> String {
        var svg = "<svg xmlns='http://www.w3.org/2000/svg' width='1280' height='720'><rect width='1280' height='720' fill='#0b2926'/>"
        for mark in marks {
            switch mark {
            case let .stroke(points,width,color):
                let path = points.map { "\(Int($0.x)),\(Int($0.y))" }.joined(separator:" ")
                svg += "<polyline fill='none' stroke='#\(String(format:"%06x",color))' stroke-linejoin='round' stroke-linecap='round' stroke-width='\(width)' points='\(path)'/>"
            case let .label(text,x,y,height,color):
                svg += "<text font-family='Arial,sans-serif' font-style='italic' font-weight='900' font-size='\(height)' x='\(x)' y='\(y+height)' fill='#\(String(format:"%06x",color))'>\(text)</text>"
            }
        }
        return svg+"</svg>"
    }
}

extension CoreSmoke {
    static func checkTrial() throws {
        var trial = TrialSession()
        var frame = TrialFrame(trial.drive.lap.track)
        let folder = ProcessInfo.processInfo.environment["EMU_TRIAL_CAPTURE"].map { URL(fileURLWithPath:$0,isDirectory:true) }
        if let folder { try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true) }
        func capture(_ name: String) throws {
            frame.draw(trial)
            if let folder {
                try frame.svg().write(to:folder.appendingPathComponent(name+".svg"),atomically:true,encoding:.utf8)
            }
        }
        try capture("ready")
        trial.confirm()
        let film = ProcessInfo.processInfo.environment["EMU_TRIAL_FILM"] == "1"
        var trace = ""
        var drawTime = 0.0
        for i in 0..<5400 where trial.phase == .running {
            if i == 120 {
                let ticks = trial.ticks
                trial.suspend()
                trial.update(0.1,Controls(gas:1))
                precondition(trial.ticks == ticks)
                try capture("paused")
                trial.confirm()
            }
            trial.update(1/60,pilot(trial.drive))
            let start = ProcessInfo.processInfo.systemUptime
            frame.draw(trial)
            drawTime += ProcessInfo.processInfo.systemUptime-start
            if folder != nil {
                let p = trial.drive.pose
                trace += "\(p.point.x) \(p.point.y) \(p.forward.x) \(p.forward.y) \(trial.drive.motion.roadAngle/0.46) \(trial.drive.lastTime ?? trial.drive.elapsed) \(abs(p.kmh))\n"
            }
            if film && i % 3 == 0 { try capture(String(format:"frame-%04d",i/3)) }
            if i == 370 { try capture("driving") }
        }
        guard trial.phase == .finished, trial.drive.laps == 1 else { throw Failure("Trial failed to cross finish") }
        try capture("finish")
        if let folder {
            try trace.write(to:folder.appendingPathComponent("lap.trace"),atomically:true,encoding:.utf8)
        }
        report("Trial finished after \(trial.ticks) ticks, \(drawTime*2000/Double(trial.ticks)) ms per display list")
        trial.confirm()
        precondition(trial.phase == .running && trial.ticks == 0)
    }
}

#if os(Windows) || TRIAL_ADAPTER
extension CoreSmoke {
    static func playTrial() throws {
        guard let window = emuCreate() else { throw Failure("Could not open Windows trial") }
        defer { emuDispose(window) }
        #if os(Windows)
        try loadScene()
        #else
        if ProcessInfo.processInfo.environment["EMU_EGL"] != nil { try loadScene() }
        #endif
        #if os(Windows)
        // Play.cmd compiles to a unique temporary executable on every launch.
        let game = Weekend(UserDefaults(suiteName:"EmuKarts.Windows.Development"))
        #else
        let game = Weekend()
        #endif
        let path = URL(fileURLWithPath:CommandLine.arguments[2]).appendingPathComponent("interface.bin")
        let overlay = try Overlay(path,track:game.course.lap.track)
        let root = path.deletingLastPathComponent()
        let directory = root.deletingLastPathComponent().appendingPathComponent("Validation/Portable")
        let entries = try Routes.entries(directory.appendingPathComponent("venues.json"))
        overlay.outlines = try VenueProof(directory:directory,entries:entries).maps
        overlay.previews = try JSONDecoder().decode([String:Routes.Preview].self,from:Data(contentsOf:root.appendingPathComponent("previews.json")))
        guard Set(overlay.previews.keys) == Set(overlay.outlines.keys),
              overlay.previews.values.allSatisfy({ $0.elevated.count == 192 }) else {
            throw Failure("Map metadata and venue catalogue differ")
        }
        overlay.map = TrialFrame(game.course.lap.track,north:overlay.previews[game.layout]!.north)
        let kits = try JSONDecoder().decode([[String]].self,from:Data(contentsOf:root.appendingPathComponent("garage.json")))
        guard !kits.isEmpty, kits.allSatisfy({ $0.count == 6 && !$0[0].isEmpty && $0[0].allSatisfy(\.isLetter) }) else {
            throw Failure("Invalid garage catalogue")
        }
        overlay.swatches = try JSONDecoder().decode([[UInt32]].self,from:Data(contentsOf:root.appendingPathComponent("swatches.json")))
        guard overlay.swatches.count == kits.count, overlay.swatches.allSatisfy({ $0.count == 3 }) else {
            throw Failure("Garage swatches and parts differ")
        }
        let stage = try Data(contentsOf:root.appendingPathComponent("studio.ekp"))
        guard stage.withUnsafeBytes({ ekPart(3,$0.bindMemory(to:UInt8.self).baseAddress,$0.count) }) != 0 else {
            throw Failure("Could not load inspection stage")
        }
        let paint = try JSONDecoder().decode(PaintCatalogue.self,from:Data(contentsOf:root.appendingPathComponent("paint-v1.json")))
        let stream = try Data(contentsOf:root.appendingPathComponent("paint-v1.bin"),options:.mappedIfSafe)
        guard !paint.regions.isEmpty, paint.chips.count == paint.colours.count,
              paint.regions.allSatisfy({ region in
                  let names = region.palette?.names ?? paint.colours
                  return (0..<3).contains(region.part) && region.defaults.count == kits.count &&
                      names.count == (region.palette?.chips ?? paint.chips).count &&
                      region.defaults.allSatisfy(names.contains)
              }) else { throw Failure("Invalid paint catalogue") }
        game.paint = paint
        game.configure(entries,kits)
        var installed = [-1,-1,-1]
        var installedTints = [String:String]()
        var world = Venue.hindmarsh.rawValue
        func prepare(_ game:Weekend) throws {
            if world != game.sceneID {
                let blob = try Data(contentsOf:root.appendingPathComponent(Routes.file(game.sceneID)),options:.mappedIfSafe)
                guard blob.withUnsafeBytes({ emuWorld($0.bindMemory(to:UInt8.self).baseAddress,$0.count) }) != 0 else {
                    throw Failure("Could not load "+game.sceneID)
                }
                world = game.sceneID
                overlay.map = TrialFrame(game.sceneCourse.lap.track,north:overlay.previews[game.sceneID]!.north)
            }
            let colours = game.displayedTints
            if installed == game.displayedKit && colours == installedTints { return }
            for (part,index) in game.displayedKit.enumerated() {
                let regions = paint.regions.indices.filter { paint.regions[$0].part == part }
                guard installed[part] != index || regions.contains(where:{
                    let name = paint.regions[$0].id
                    return colours[name] != installedTints[name]
                }) else { continue }
                let file = kits[index][0]+"-\(part).ekp"
                // Recolour a private copy. Mapped asset pages may be read-only.
                var blob = try Data(contentsOf:root.appendingPathComponent(file))
                for region in regions {
                    let info = paint.regions[region]
                    if let value = colours[info.id], value != info.defaults[index] {
                        try paint.apply(paint.key(index,region,value),stream:stream,to:&blob)
                    }
                }
                guard blob.withUnsafeBytes({ ekPart(Int32(part),$0.bindMemory(to:UInt8.self).baseAddress,$0.count) }) != 0 else {
                    throw Failure("Could not load "+file)
                }
                installed[part] = index
            }
            installedTints = colours
        }
        try prepare(game)
        func submitRival(_ number:Int, _ p:Pose, _ motion:Motion?, _ gaze:DriverAttention, _ vehicle:Vehicle) {
            let m = motion ?? Motion()
            let steer = motion.map { $0.roadAngle/0.46 } ?? p.input.steering
            let head = HelmetFrame(gaze:gaze.yaw,lean:m.lean(vehicle,.neutral),support:0,
                                   pitch:m.riderPitch(vehicle),attention:gaze)
            // Three padded shader columns in one fixed-size stack value.
            var axes = (SIMD4<Float>(head.right,0), SIMD4<Float>(head.forward,0), SIMD4<Float>(head.up,0))
            withUnsafeBytes(of:&axes) { bytes in
                ekRival(Int32(number),p.point.x,p.point.y,p.forward.x,p.forward.y,steer,
                        bytes.bindMemory(to:Float.self).baseAddress)
            }
        }
        func submit(_ game:Weekend,_ padHints:Bool) {
            overlay.draw(game,pad:padHints)
            ekOverlay(overlay.pixels)
            func road(_ index:Int,_ p:Pose) {
                let track = game.sceneCourse.lap.track
                let slope = track.gradient(at:p.point,station:p.station)
                ekRoad(Int32(index),track.height(at:p.point,station:p.station),slope.x,slope.y,game.angle,Int32(game.displayedNumber))
            }
            if game.page == .garage { ekRoad(0,0,0,0,game.angle,Int32(game.displayedNumber)); return }
            road(0,game.visiblePose)
            if game.preview {
                let n = game.page != .home && game.mode == .trial ? TrialTraffic.allCases[game.traffic].opponents : QuickGrid.allCases[game.grid].opponents
                for i in 0..<n {
                    let p = game.previewPose(Float(i+1)*4.8)
                    road(i+1,p)
                    ekRival(Int32(i+1),p.point.x,p.point.y,p.forward.x,p.forward.y,p.input.steering,nil)
                }
                return
            }
            for rival in game.run.mapCars {
                let p = rival.pose
                road(rival.number,p)
                submitRival(rival.number,p,rival.motion,rival.attention,game.course.lap.vehicle)
            }
        }
        #if TRIAL_ADAPTER
        if ProcessInfo.processInfo.environment["EMU_GAME_CAPTURE"] != nil && ProcessInfo.processInfo.environment["EMU_EGL"] != nil {
            func snap(_ g:Weekend,_ id:Int) throws {
                try prepare(g)
                submit(g,false)
                let p = g.visiblePose
                emuCapture(Int32(id),g.cameraMode,p.point.x,p.point.y,p.forward.x,p.forward.y,0,0,0)
            }
            if ProcessInfo.processInfo.environment["EMU_GAZE_CHECK"] != nil {
                // Hold the camera, chassis and steering fixed. The only input
                // that changes is the lane planner's neighbour observation.
                let viewer = game.run.drive.pose
                var peer = viewer
                peer.point += viewer.forward*1.85
                peer.forward = -viewer.forward*0.8 + left(viewer.forward)*0.6
                for (index,side) in [Float(0),-1,1,0].enumerated() {
                    var gaze = DriverAttention()
                    for _ in 0..<24 {
                        gaze.advance(1/120,road:0,speed:10,braking:0,overlap:side == 0 ? nil : 2,
                                     lateral:side*1.4,aggression:0.6,contacts:0,impulse:0,pan:0)
                    }
                    ekOverlay(overlay.pixels)
                    ekRoad(0,0,0,0,0,27)
                    ekRoad(1,0,0,0,0,1)
                    submitRival(1,peer,nil,gaze,.electric)
                    emuCapture(Int32(700+index),0,viewer.point.x,viewer.point.y,viewer.forward.x,viewer.forward.y,0,0,0)
                }
            }
            let suite = "EmuKarts.Adapter." + UUID().uuidString
            let preferences = UserDefaults(suiteName:suite)!
            defer { preferences.removePersistentDomain(forName:suite) }
            let test = Weekend(preferences)
            test.paint = paint
            test.configure(entries,kits)
            test.act(.up); test.act(.up); test.act(.confirm)
            try snap(test,80)
            test.act(.right); test.act(.down); test.act(.down); test.act(.right)
            test.act(.down); test.act(.right); test.act(.right)
            test.angle = -0.85
            try snap(test,81)
            test.act(.camera)
            try snap(test,82)
            test.act(.down); test.act(.confirm)
            try snap(test,83)
            if ProcessInfo.processInfo.environment["EMU_GARAGE_MOVIE"] != nil {
                for i in 0..<120 {
                    test.angle = .pi/2 + Float(i)*2 * .pi/120
                    try snap(test,2000+i)
                }
            }
            test.act(.down); test.act(.confirm)
            precondition(test.editing)
            for page in test.editorPages.indices {
                precondition(test.editorPage == page && test.editorRow == 0)
                for id in test.editorParts {
                    test.act(.down)
                    precondition(test.editorPart == id)
                    if Weekend.styles[id] != nil {
                        let before = test.displayedKit
                        test.act(.right)
                        precondition(test.displayedKit != before)
                        try snap(test,[1:830,14:831,19:832][id]!)
                        test.act(.left)
                        precondition(test.displayedKit == before)
                    } else {
                        let channel = test.channelForPart(id)!
                        let original = test.tint(channel)
                        test.act(.right)
                        precondition(test.tint(channel) != original && test.cockpit == channel.cockpit)
                        let channelIndex = paint.regions.firstIndex { $0.id == channel.id }!
                        try snap(test,channelIndex < 8 ? 810+channelIndex : 840+channelIndex)
                        if let palette = channel.palette {
                            for _ in palette.names.dropFirst() { test.act(.right) }
                            precondition(test.tint(channel) == original)
                            test.act(.right)
                        }
                    }
                }
                test.act(.down)
                precondition(test.editorRow == test.editorParts.count+1)
                test.act(.down); test.act(.right)
            }
            precondition(test.editorPage == 0)
            test.act(.up)
            try snap(test,818)
            test.act(.confirm)
            try snap(test,819)
            precondition(!test.editing && test.items[test.focus] == .details)
            test.act(.back); test.act(.up); test.act(.confirm)
            precondition(test.page == .home && test.exitChoice == nil)
            precondition(test.savedTints.count == paint.regions.count)
            precondition(test.equipped == [1,3,2] && test.displayedNumber == 28)
            test.act(.confirm); test.act(.right); test.act(.left)
            precondition(test.displayedKit == [1,3,2] && !test.garageDirty)
            test.act(.right); test.act(.back)
            precondition(test.page == .garage && test.exitChoice == .keep && test.garageDirty)
            try snap(test,84)
            test.act(.confirm)
            precondition(test.garageDirty && test.exitChoice == nil)
            test.act(.back); test.act(.down); test.act(.confirm)
            precondition(test.page == .home && !test.garageDirty && test.displayedKit == [1,3,2])
            test.act(.up); test.act(.up); test.act(.confirm)
            precondition(test.page == .venues)
            for (i,key) in entries.flatMap(\.layouts).enumerated() {
                let venue = entries.first { $0.layouts.contains(key) }!
                test.browser.send(.preview(venue.key))
                test.browser.send(.layout(key))
                if i == 0 || i == 14 { try snap(test,90+i) }
                if key == WorldCircuit.moorePark.rawValue {
                    // Exercise the same direction and Back route as a player.
                    test.act(.up); test.act(.right)
                    precondition(test.browser.choosingLayout && test.browser.layout == venue.layouts[1])
                    let saved = preferences.string(forKey:"garage.layout.v1")
                    test.advance(0.08,Controls(),digital:false)
                    precondition(test.sceneID == test.layout)
                    test.advance(0.09,Controls(),digital:false)
                    precondition(test.sceneID == venue.layouts[1] && test.sceneID != test.layout)
                    precondition(preferences.string(forKey:"garage.layout.v1") == saved)
                    let began = ProcessInfo.processInfo.systemUptime
                    try snap(test,608)
                    report("Preview world upload and offscreen capture ms "+String((ProcessInfo.processInfo.systemUptime-began)*1000))
                    precondition(world == venue.layouts[1])
                    test.act(.confirm)
                    precondition(test.page == .setup && test.layout == venue.layouts[1])
                    test.act(.back)
                    precondition(test.page == .venues && !test.browser.choosingLayout && test.browser.layout == test.layout)
                    try snap(test,609)
                    test.act(.up); test.act(.up)
                    precondition(test.browser.filter == .state)
                    try snap(test,610)
                    for _ in test.browser.options(.state) where test.browser.choices[.state] != "NSW" {
                        test.act(.confirm)
                    }
                    precondition(test.browser.choices[.state] == "NSW" && test.browser.layout == test.layout)
                    try snap(test,611)
                    test.act(.back)
                    precondition(test.page == .venues && test.browser.filter == nil)
                    test.act(.confirm); test.act(.back)
                    precondition(test.page == .venues && test.browser.choices[.state] == "NSW")
                    try snap(test,612)
                    for _ in test.browser.options(.state) where test.browser.choices[.state] != nil {
                        test.browser.send(.cycle(.state,1))
                    }
                    test.browser.restore(layout:key)
                }
                test.act(.confirm)
                precondition(test.layout == key && test.page == .setup)
                if i == 14 { try snap(test,109) }
                precondition(test.items[test.focus] == .start)
                test.act(.confirm)
                precondition(test.page == .driving && test.run.mapCars.count == 3)
                try snap(test,110+i)
                test.act(.back); test.act(.up); test.act(.confirm); test.act(.confirm)
            }
            let restored = Weekend(preferences)
            restored.paint = paint
            restored.configure(entries,kits)
            precondition(restored.savedTints == test.savedTints)
            precondition(restored.displayedNumber == 28 && restored.equipped == [1,3,2] && restored.layout == test.layout)
            report("Restored mixed kit, number 28 and last layout")
            report("Loaded and rendered all \(entries.flatMap(\.layouts).count) layouts with mixed garage parts")
            try prepare(game)
            try journeys(entries) { game,id in
                // Journeys can now switch scenes before a race. Bind the same
                // world as the interactive frame before submitting the camera.
                do { try prepare(game) }
                catch { preconditionFailure("Journey frame \(id) failed to load \(game.sceneID): \(error)") }
                precondition(world == game.sceneID)
                submit(game,false)
                let d = game.run.drive, p = game.visiblePose
                emuCapture(Int32(id),game.cameraMode,p.point.x,p.point.y,p.forward.x,p.forward.y,d.motion.roadAngle/0.46,d.elapsed,Float(abs(p.kmh)))
            }
        }
        #endif
        var pcm = [Int16](repeating:0,count:1024)
        var padHints = false
        let clock = ProcessInfo.processInfo
        var previous = clock.systemUptime
        var direction = PadDirection()
        direction.requireNeutral()
        var held = true
        var slot: UInt32?
        while true {
            let keys = emuPump(window)
            if keys < 0 { return }
            let now = clock.systemUptime
            #if TRIAL_ADAPTER
            let delta: Float = 1/60
            #else
            let delta = Float(now-previous)
            #endif
            previous = now
            if keys == 0 {
                game.suspend()
                emuAudio(window,nil)
                held = true
                direction.requireNeutral()
                Thread.sleep(forTimeInterval:0.05)
                continue
            }
            var raw = EmuPadSample()
            if let id = slot {
                if emuReadPad(id,&raw) == 0 { slot = nil; game.suspend(); held = true; direction.requireNeutral(); padHints = false }
            } else {
                slot = (UInt32(0)..<4).first { emuReadPad($0,&raw) != 0 }
                if slot != nil { held = true; direction.requireNeutral() }
            }
            let pad = XboxSample(raw.buttons,x:raw.x,y:raw.y,lt:raw.brake,rt:raw.throttle)
            let p = pad.pad
            let action: Weekend.Action?
            if keys & 256 != 0 || p.back { action = .back }
            else if keys & 2 != 0 || p.confirm || p.menu { action = .confirm }
            else if keys & 128 != 0 || p.upshift { action = .camera }
            else if keys & 4 != 0 { action = .restart }
            else { action = nil }
            // Buttons activate once. Directions share the Apple stick hysteresis
            // and repeat cadence, with a neutral gate on focus or device change.
            let hx:Float = keys & 8 != 0 ? -1 : keys & 16 != 0 ? 1 : p.x
            let hy:Float = keys & 32 != 0 ? 1 : keys & 64 != 0 ? -1 : p.y
            var nav = p
            nav.x = hx
            nav.y = hy
            if held || action != nil || game.page == .driving {
                direction.waitForNewDirection(nav)
                if !held, let action {
                    padHints = keys == 1
                    game.act(action)
                }
            } else if let step = direction.movement(x:hx,y:hy,time:now) {
                padHints = keys == 1
                game.act(step.x < 0 ? .left : step.x > 0 ? .right : step.y < 0 ? .up : .down)
            }
            if game.page == .garage {
                let turn: Float = (keys & 512 != 0 || p.left ? -1 : 0)+(keys & 1024 != 0 || p.right ? 1 : 0)
                if turn != 0 { game.angle += turn*min(delta,0.1)*2.7 }
            }
            held = action != nil
            let arrow: Float = (keys & 16 != 0 ? 1 : 0) - (keys & 8 != 0 ? 1 : 0)
            let stick = abs(pad.steering) < 0.12 ? 0 : pad.steering
            game.advance(delta,Controls(steering:arrow == 0 ? stick : arrow,
                         gas:keys & 32 != 0 ? 1 : pad.gas,brake:keys & 64 != 0 ? 1 : pad.brake),
                         digital:arrow != 0 || (slot == nil && stick == 0),thumbstick:slot != nil && arrow == 0)
            for _ in 0..<4 {
                if emuAudioReady(window) == 0 { break }
                game.mix(&pcm)
                emuAudio(window,pcm)
            }
            try prepare(game)
            submit(game,padHints)
            let d = game.run.drive, car = game.visiblePose
            guard emuShow(window,car.point.x,car.point.y,car.forward.x,car.forward.y,
                          game.preview ? car.input.steering : d.motion.roadAngle/0.46,game.preview ? game.previewSeconds : d.elapsed,game.cameraMode,Float(abs(car.kmh))) != 0
            else { throw Failure("3D frame submission failed") }
            Thread.sleep(forTimeInterval:max(0,1.0/60-(clock.systemUptime-now)))
        }
    }
}
#endif

#if os(Windows) || TRIAL_ADAPTER
extension CoreSmoke {
    static func loadScene() throws {
        guard CommandLine.arguments.count == 3 else { throw Failure("Expected 3D scene directory") }
        let root = URL(fileURLWithPath:CommandLine.arguments[2],isDirectory:true)
        let vertex = try String(contentsOf:root.appendingPathComponent("track.vert"),encoding:.utf8)
        let fragment = try String(contentsOf:root.appendingPathComponent("track.frag"),encoding:.utf8)
        let data = try Data(contentsOf:root.appendingPathComponent("track.ek3"),options:.mappedIfSafe)
        let success = data.withUnsafeBytes { bytes in
            emuLoad(vertex,fragment,bytes.bindMemory(to:UInt8.self).baseAddress,bytes.count)
        }
        guard success != 0 else { throw Failure("Check the scene pack and OpenGL 3.3 driver") }
    }
}
#endif
