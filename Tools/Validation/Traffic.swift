@testable import Apex
@testable import RacingCore
import SwiftUI
import simd

@main struct RaceReport {
    @MainActor static func main() throws {
        func directory(_ key: String) throws -> URL? {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of:key) else { return nil }
            guard i+1<args.count, !args[i+1].hasPrefix("--") else { throw CocoaError(.fileWriteInvalidFileName) }
            let folder = URL(fileURLWithPath:args[i+1],isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            return folder
        }
        let photos = try directory("--images"), sequence = try directory("--sequence")
        if let sequence {
            try "tick,station_m,speed_mps,steering,gas,brake,load_mps2,braking_mps2,roll_rad,vibration_m,kerb,contacts\n"
                .write(to:sequence.appendingPathComponent("loads.csv"),atomically:true,encoding:.utf8)
            if CommandLine.arguments.contains("--kerb") {
                try kerb(sequence)
                return
            }
        }
        // Select a single field using the first four columns of a race CSV.
        // Keep laps and the RNG stream identical to the parent run.
        let trace: String?
        if let start = CommandLine.arguments.firstIndex(of:"--trace") {
            guard let selector = CommandLine.arguments.dropFirst(start+1).first,
                  selector.split(separator:",").count == 4 else { throw CocoaError(.fileReadInvalidFileName) }
            trace = selector
        } else { trace = nil }
        let pair = photos != nil || sequence != nil || CommandLine.arguments.contains("--pair")
        let merge = CommandLine.arguments.contains("--merge")
        let impacts = CommandLine.arguments.contains("--impacts")
        let approach = CommandLine.arguments.contains("--approach")
        let challenge = merge || CommandLine.arguments.contains("--challenge")
        if trace != nil && (pair || impacts || approach || merge) { throw CocoaError(.fileReadInvalidFileName) }
        let reel = try directory("--incident-reel")
        let stress = CommandLine.arguments.contains("--indoor-stress")
        guard reel == nil || trace != nil else { throw CocoaError(.fileReadInvalidFileName) }
        var matchedTrace = false
        let moving = stress || pair || CommandLine.arguments.contains("--long") || approach || challenge
        let outdoor = CommandLine.arguments.contains("--outdoor")
        let laps = moving && !stress ? 3 : 1
        if trace != nil { print("tick,kart,station_m,lane_m,along_mps,cross_mps,yawRate_radps,slip_rad,steer,gas,brake,kerb,verge,impacts") }
        else if pair { print("level,tick,time,station,playerStation,lane,playerLane,gap,offset,closing,lateralClosing,speed,playerSpeed,heading,playerHeading,slip,playerSlip,gas,brake,playerBrake,impacts,playerImpacts,side,held,steer,playerSteer,leftCue,rightCue") }
        else if merge { print("tick,time,station,playerStation,lane,playerLane,bodyGap,offset,closing,lateralClosing,speed,playerSpeed,heading,playerHeading,slip,playerSlip,gas,brake,playerBrake,impacts,playerImpacts") }
        else if approach { print("venue,time,station,lane,limit,guide,speed,crossSpeed,slip,steer,gas,brake,impacts") }
        else if impacts { print("venue,conditions,difficulty,seed,number,time,kind,station,speed,impactSpeed,otherKarts") }
        else { print("venue,conditions,difficulty,seed,number,finish,distance,impacts,slowSeconds") }
        var tracks = [("P1",Circuit(.hindmarsh),Vehicle.electric),("Dock",Circuit(.indoor),.electric),
                                    ("Nuriootpa",Circuit(world:.nuriootpa),.two),("Monarto",Circuit(kartLayout:.monartoA),.two)]
        if CommandLine.arguments.contains("--monarto") {
            tracks = Venue.monarto.kartLayouts.flatMap { layout in
                [false,true].map { reverse in
                    let track = EventTrack.layout(layout).circuit(reverse:reverse,terrain:CircuitTerrainStore.bundledGrid(.monarto))
                    return ("\(layout)-"+(reverse ? "ccw" : "cw"),track,Vehicle.two)
                }
            }
        }
        if CommandLine.arguments.contains("--oxley") || CommandLine.arguments.contains("--kingston") || CommandLine.arguments.contains("--canberra") || CommandLine.arguments.contains("--pooraka") || CommandLine.arguments.contains("--pooraka-audit") || CommandLine.arguments.contains("--adelaide-rentals") || CommandLine.arguments.contains("--north") || CommandLine.arguments.contains("--mallala") {
            let sites: [(String,EventTrack)] = CommandLine.arguments.contains("--oxley") ? [("Oxley",.world(.oxley))] : CommandLine.arguments.contains("--kingston") ? [("Kingston",.world(.kingston))] : CommandLine.arguments.contains("--canberra") ? [("Canberra",.world(.powerKart))] : CommandLine.arguments.contains("--mallala") ? [
                ("Mallala",.world(.mallala))] : CommandLine.arguments.contains("--north") ? [
                ("Holden",.world(.ozEkarts)),
                ("Championship",.world(.bolivar)),
                ("Classic",.world(.bolivarClassic)),
                ("Adult",.world(.xkarts)),
                ("Junior",.world(.xkartsJunior))] : [("Pooraka",EventTrack.world(.pooraka)),("Kartmania",.world(.kartmania)),("Drift",.deck(.driftCity))]
            tracks = sites.flatMap { name,event in
                [false,true].filter { !$0 || event.allowsReverse }.map { back in
                    (back ? name+"-reverse" : name,event.circuit(reverse:back,terrain:nil),event.recommended)
                }
            }
        }
        let victoria = CommandLine.arguments.contains("--victoria")
        if CommandLine.arguments.contains("--perth") || victoria {
            tracks = DeckRoute.allCases.filter { victoria ? $0.isVictorianRental : $0.isPerth }.map { ($0.name,Circuit(deckRoute:$0),.electric) }
        }
        for (name,base,vehicle) in tracks {
            if (CommandLine.arguments.contains("--pooraka") || CommandLine.arguments.contains("--pooraka-audit")) && base.worldCircuit != .pooraka { continue }
            if CommandLine.arguments.contains("--drift") && base.deckRoute != .driftCity { continue }
            if stress && !base.venue.isIndoor { continue }
            if (pair || merge) && name != "Nuriootpa" { continue }
            let extra = CommandLine.arguments.contains("--starts")
            let holdout = CommandLine.arguments.contains("--holdout") && !extra
            let reserve = CommandLine.arguments.contains("--reserve")
            let seeds: [UInt64]
            if CommandLine.arguments.contains("--pooraka-audit") { seeds = Array(300..<312) }
            else if stress { seeds = Array(200..<320) }
            else if pair { seeds = [19] }
            else if approach { seeds = [100] }
            else if challenge { seeds = [107,113,128,139,151,163] }
            else { seeds = reserve ? [7,41,65,92] : extra ? [19,32,57,100] : holdout ? [3,5,11,17,49,82] : [1,78] }
            if outdoor ? base.venue.isIndoor : (holdout && !base.venue.isIndoor) { continue }
            for weather in base.dryOnly ? [TrackWeather.dry] : [.dry,.wet] {
                var track = base
                track.conditions = TrackConditions(weather,tyres:weather.recommendedTyres)
                let lap = Lap(track,vehicle)
                for level in RaceDifficulty.allCases {
                    if approach && !(level == .pro && (name == "Dock" || (name == "Nuriootpa" && weather == .wet))) { continue }
                    for seed in seeds {
                        if let selector = trace, selector != "\(name),\(weather),\(level),\(seed)" { continue }
                        if merge && (weather != .dry || level != .pro || seed != 107) { continue }
                        if pair && (weather != .wet || level == .pro) { continue }
                        if trace != nil { matchedTrace = true }
                        var race = SprintRace(lap,format:.laps(laps),difficulty:level,seed:seed)
                        var player = Drive(lap)
                        var replay: Course?
                        if reel != nil || (sequence != nil && level == .club) {
                            replay = Course(track:track,vehicle,versus:vehicle,previewOnly:true)
                        }
                        let box = track.gridBox(3)
                        player.gridLane(box.lane,station:box.station)
                        player.startClock()
                        var playerFinish: Float?, playerSlow: Float = 0
                        var counts = [Int](repeating:0,count:race.entrants.count+1)
                        var slow = [Float](repeating:0,count:race.entrants.count)
                        var gate: Float = 253
                        let dt: Float = 1/120
                        for tick in 0..<(14400*laps) {
                            if let reel, let replay, name == "Pooraka", CommandLine.arguments.contains("--exit-review") {
                                // Compare the first rival at matched stations on lap one.
                                if gate <= 265, let driver = race.entrants.first?.dynamics,
                                   driver.pose.station >= gate, driver.pose.station < 280 {
                                    try startReview(reel,Int(gate),driver,race,replay,exit:true)
                                    gate += 1
                                }
                            } else if let reel, let replay, tick >= 120 && tick < 1200 && tick%10 == 0 {
                                try startReview(reel,tick,player,race,replay)
                            }
                            if let sequence, let replay, (1440..<2040).contains(tick), tick%5 == 0 {
                                try film(sequence,index:(tick-1440)/5,tick:tick,player,replay)
                            }
                            if merge || pair {
                                if tick > (pair ? 2700 : 1440) { break }
                                if tick >= 900, let rival = race.entrants.first(where:{ $0.number == (pair ? 2:1) }),
                                   let d = rival.dynamics {
                                    let a = d.pose, b = player.pose
                                    let road = track.section(a.station), target = track.section(b.station)
                                    let delta = b.point-a.point, relative = d.velocity-player.velocity
                                    let f = a.forward, n = left(f)
                                    func heading(_ v: V,_ axis: V) -> Float {
                                        atan2(dot(v,left(axis)),dot(v,axis))*180/Float.pi
                                    }
                                    var values = [race.time,a.station,b.station,dot(a.point-road.point,left(road.forward)),
                                                  dot(b.point-target.point,left(target.forward)),dot(delta,f),dot(delta,n),
                                                  dot(relative,f),dot(relative,n),a.speed,b.speed,heading(f,road.forward),
                                                  heading(b.forward,target.forward),d.sideslip,player.sideslip,a.input.gas,
                                                  a.input.brake,b.input.brake,Float(d.impactCount),Float(player.impactCount)]
                                    if pair {
                                        var proximity = SideTraffic()
                                        proximity.consider(a,velocity:d.velocity,from:b,travelling:player.velocity,
                                                           vehicle:vehicle,track:track)
                                        func cue(_ side: SideTraffic.Signal?) -> Float { side.map { $0.urgent ? 2:1 } ?? 0 }
                                        values += [rival.alongsideSides[0] ?? 0,rival.alongsideLane ?? 0,
                                                   a.input.steering,b.input.steering,cue(proximity.port),cue(proximity.starboard)]
                                        if let photos, (level == .club ? [1710,1740,1776] : [2412,2460]).contains(tick) {
                                            try capture(photos,tick,player,race)
                                        }
                                    }
                                    print((pair ? "\(level)," : "")+String(tick)+","+values.map { String($0) }.joined(separator:","))
                                }
                            }
                            if approach && tick.isMultiple(of:6) {
                                let end = name == "Dock" ? 35 : 19
                                if tick >= 120*end { break }
                                if tick >= 120*(end-8), let drive = race.entrants[0].dynamics {
                                    let p = drive.pose, road = track.section(p.station)
                                    let normal = left(road.forward)
                                    let lane = dot(p.point-road.point,normal)
                                    let guide = dot(lap.pose(at:p.station).point-road.point,normal)
                                    let limit = track.width(at:p.station)*0.5-vehicle.clearance
                                    let values = [race.time,p.station,lane,limit,guide,p.speed,dot(drive.velocity,normal),
                                                  drive.sideslip,p.input.steering,p.input.gas,p.input.brake,Float(drive.impactCount)]
                                    print(name + "," + values.map { String($0) }.joined(separator:","))
                                }
                            }
                            let active = moving && playerFinish == nil
                            if trace != nil {
                                func sample(_ number: Int, _ d: Drive) {
                                    let p = d.pose, road = track.section(p.station)
                                    let n = left(road.forward)
                                    let state = [p.station, dot(p.point-road.point,n), dot(d.velocity,road.forward),
                                                 dot(d.velocity,n), d.yawRate, d.sideslip, p.input.steering, p.input.gas,
                                                 p.input.brake, d.kerb, d.verge, Float(d.impactCount)]
                                    print("\(tick),\(number),"+state.map { String($0) }.joined(separator:","))
                                }
                                if active { sample(0,player) }
                                for entry in race.entrants {
                                    if let car = entry.dynamics { sample(entry.number,car) }
                                }
                            }
                            let input = active ? ReviewPilot.command(player,race) : Controls()
                            race.advance(dt,player:active ? player.pose : nil,playerVelocity:active ? player.velocity : nil)
                            if active {
                                player.advance(dt,input,digital:false)
                                if player.pose.speed < 1 { playerSlow += dt }
                                if player.laps >= laps { playerFinish = race.time }
                            }
                            if impacts { report("wall") }
                            race.resolveContacts(with:&player,playerActive:active && playerFinish == nil)
                            if impacts { report("kart") }
                            func report(_ kind: String) {
                                func record(_ number: Int, _ d: Drive) {
                                    guard d.impactCount > counts[number] else { return }
                                    counts[number] = d.impactCount
                                    var others = race.entrants.filter { $0.number != number && distance($0.pose.point,d.pose.point)<5 }.map { String($0.number) }
                                    if active && number != 0 && distance(player.pose.point,d.pose.point)<5 { others.append("0") }
                                    let nearby = others.joined(separator:"+")
                                    print("\(name),\(weather),\(level),\(seed),\(number),\(race.time),\(kind),\(d.pose.station),\(d.pose.speed),\(d.impactSpeed),\(nearby)")
                                }
                                for e in race.entrants { record(e.number,e.dynamics!) }
                                if moving { record(0,player) }
                            }
                            for (i,car) in race.entrants.enumerated() where car.finish == nil && car.speed < 1 {
                                slow[i] += dt
                            }
                            if (!moving || playerFinish != nil) && race.entrants.allSatisfy({ $0.finish != nil }) { break }
                        }
                        if trace != nil || pair || impacts || approach || merge { continue }
                        if moving {
                            print("\(name),\(weather),\(level),\(seed),0,\(playerFinish ?? -1),\(Float(player.laps)*track.length+player.distanceRun),\(player.impactCount),\(playerSlow)")
                        }
                        for (i,car) in race.entrants.enumerated() {
                            print("\(name),\(weather),\(level),\(seed),\(car.number),\(car.finish ?? -1),\(car.distance),\(car.dynamics!.impactCount),\(slow[i])")
                        }
                    }
                }
            }
        }
        if trace != nil && !matchedTrace { throw CocoaError(.fileReadNoSuchFile) }
    }

    // Same approach as the wheel pulse regression. Force no pose offsets.
    static func kerb(_ folder: URL) throws {
        let track = Circuit(.outdoor)
        let course = Course(track:track,.four,versus:.four,previewOnly:true)
        let road = track.section(10)
        var p = course.lap.pose(at:10)
        p.point = road.across(track.kerbStart+0.28-0.68)
        p.forward = road.forward
        var drive = Drive(course.lap,start:p,speed:12)
        for tick in 0..<48 {
            if tick%2 == 0 { try film(folder,index:tick/2,tick:tick,drive,course) }
            drive.advance(1/120,Controls(steering:tick<19 ? 0:0.18),digital:false)
        }
    }

    /// Two cameras on the same 120 Hz simulated drive. The external
    /// camera uses the same kart-local transform as the stationary review.
    static func film(_ folder: URL,index: Int,tick: Int,_ car: Drive,_ course: Course) throws {
        let pose = car.pose, m = car.motion
        let values: [Float] = [pose.station,pose.speed,pose.input.steering,pose.input.gas,pose.input.brake,
                               m.lateral,m.braking,m.roll,m.vibration,car.kerb,Float(car.impactCount)]
        let row = String(tick)+","+values.map { String($0) }.joined(separator:",")+"\n"
        let log = try FileHandle(forWritingTo:folder.appendingPathComponent("loads.csv"))
        defer { try? log.close() }
        try log.seekToEnd()
        try log.write(contentsOf:Data(row.utf8))
        let fwd = ground(pose.forward), o = ground(pose.point,course.lap.track.height(at:pose.point,station:pose.station))
        let right = cross(fwd,up)
        for eye in [true,false] {
            try autoreleasepool {
                let scene = Scene(course:course,pose:pose,camera:eye ? .driver:.chase,guide:false,compare:false,
                                  motion:m,running:true,weatherTime:Float(tick)/120)
                var view = scene.frame(16/9)
                if !eye {
                    let camera = o+right*1.78+fwd*1.72+up*1.25
                    let f = normalize(o+up*0.55+fwd*0.06-camera), r = normalize(cross(f,up))
                    view.eye = Q(camera,3.6)
                    view.ahead = Q(f,0)
                    view.right = Q(r,16/9)
                    view.above = Q(normalize(cross(r,f)),view.above.w)
                }
                let bitmap = NSBitmapImageRep(cgImage:scene.preview(768,432,from:view))
                let file = String(format:"%@-%03d.png",eye ? "eye" : "side",index)
                try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(file))
            }
        }
    }

    // Capture the same scene with the isolated HUD layer on and off.
    // One pre-step instant per frame. The overhead camera follows a fixed
    // schedule along the road, so the field can diverge without moving it.
    static func startReview(_ folder: URL, _ tick: Int, _ driver: Drive, _ race: SprintRace, _ course: Course, exit: Bool = false) throws {
        try autoreleasepool {
            let camera: Camera = tick < 480 ? .driver : .chase
            let scene = Scene(course:course,pose:driver.pose,camera:camera,guide:false,compare:false,
                              motion:driver.motion,running:true,racers:exit ? [] : race.entrants,weatherTime:race.time)
            var view = scene.frame(16/9)
            if exit || (tick >= 480 && tick < 960) {
                let track = race.lap.track
                let station: Float = exit ? 260 : min(43,24+Float(tick-480)/14)
                let road = track.section(station)
                let target = ground(road.point,track.height(at:road.point,station:station))
                let f = normalize(ground(left(road.forward))*0.36-up)
                let r = normalize(cross(f,up))
                view.eye = Q(target-f*(exit ? 10 : 4.9),1.18)
                view.ahead = Q(f,0)
                view.right = Q(r,16/9)
                view.above = Q(normalize(cross(r,f)),view.above.w)
            }
            let bitmap = NSBitmapImageRep(cgImage:scene.preview(768,432,from:view))
            let file = folder.appendingPathComponent(String(format:"%03d.png",exit ? tick : (tick-120)/10))
            guard let data = bitmap.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to:file)
        }
    }

    @MainActor static func capture(_ folder: URL, _ tick: Int, _ car: Drive, _ race: SprintRace) throws {
        let course = Course(track:race.lap.track,.two,versus:.two,previewOnly:true)
        let scene = Scene(course:course,pose:car.pose,camera:.driver,guide:false,compare:false,motion:car.motion,
                          running:true,racers:race.entrants,weatherTime:race.time)
        let size = tick == 1776 ? CGSize(width:3840,height:2160) : CGSize(width:1280,height:720)
        let base = scene.preview(Int(size.width),Int(size.height))
        for enabled in [false,true] {
            let content = Image(decorative:base,scale:1).overlay {
                if enabled { SideWarnings(scene:scene,velocity:car.velocity,scale:RaceHUDSize.auto.scale(in:size)) }
            }
            let renderer = ImageRenderer(content:content.frame(width:size.width,height:size.height))
            renderer.proposedSize = ProposedViewSize(size)
            let path = folder.appendingPathComponent("\(tick)-\(enabled ? "on":"off").png")
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try data.write(to:path)
        }
    }
}
