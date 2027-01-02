import SwiftUI
@testable import struct Apex.Scene
import simd
@testable import RacingCore
@testable import Apex

/// Host-only views with a staged rolling opponent or scripted pit approach.
/// These exercise the production overlays and CPU shader without a GPU.
@main enum PitReview {
    // Sweep a kart through the merge at 12 m/s while the player holds
    // throttle. A held button must neither creep into traffic nor select reverse.
    static func exerciseMerge(_ lap: Lap) {
        for axis: Float in [-0.3,0,0.3] {
            var race = SprintRace(lap,grid:[27,1,2,3,4,5,6,7],qualifying:true)
            let pits = race.pits!
            var d = Drive(lap)
            race.preparePlayer(&d)
            d.thumbstickSteering = true
            var held = false, resumed = false
            var largestStep: Float = 0
            for tick in 0..<1800 {
                // Seven through karts in a close train. Stay in the lane
                // until the rear of the pack has cleared the mouth.
                let front = -22+Float(tick)*0.1
                for index in race.entrants.indices {
                    let at = pits.exit+front-Float(index)*6
                    let section = lap.track.section(at)
                    race.entrants[index].dynamics = nil
                    race.entrants[index].pose.point = section.point
                    race.entrants[index].pose.forward = section.forward
                    race.entrants[index].pose.station = wrap(at,lap.track.length)
                    race.entrants[index].pose.speed = 12
                }
                let offset = front-Float(race.entrants.count-1)*6
                race.time = Float(tick)/120
                let previous = d.pose.input.steering
                race.advancePlayer(&d,Controls(steering:axis,gas:1),dt:1/120,digital:false)
                if race.waitingForTraffic { held = true }
                if offset < 5 { precondition(d.inPitLane && !d.inReverse) }
                if !d.inPitLane {
                    largestStep = max(largestStep,abs(previous-d.pose.input.steering))
                    if lap.track.delta(pits.exit,d.pose.station) > 6 { resumed = true; break }
                }
            }
            print("Merge",lap.track.length,axis,held,resumed,d.impactCount,largestStep)
            precondition(held && resumed && d.impactCount == 0 && d.thumbstickSteering)
        }
    }

    struct Result: Equatable {
        let score: RaceMeeting
        let finish: Float
        let best: Float?
        let deadline: Float?
        let rivalTimes: [Float?]
        let trace: String
    }

    struct PilotTimeout: Error, Equatable {
        let trace: String
    }

    // Keep the original stall as a parity probe. Only the observed
    // reference stalls can retry, and both traces must match before retrying.
    @MainActor static func paired(_ key: String, retry: Bool,
                                  _ run: (Bool,Bool) throws -> Result) throws -> Result {
        let control: Result
        do {
            control = try run(false,false)
        } catch let stall as PilotTimeout where retry {
            do {
                _ = try run(true,false)
                throw TrackDocument.Issue(key+" candidate alone completed")
            } catch let other as PilotTimeout where other == stall {
                print("Paired stall",key,stall.trace)
            }
            control = try run(false,true)
            let candidate = try run(true,true)
            guard control == candidate, control.score.report == candidate.score.report else { throw TrackDocument.Issue(key+" retry drift") }
            return control
        }
        let candidate = try run(true,false)
        guard control == candidate, control.score.report == candidate.score.report else { throw TrackDocument.Issue(key+" session drift") }
        return control
    }

    @discardableResult
    @MainActor static func session(_ course: Course, timed: Bool = false, miss: Bool = false,
                                   capture: URL? = nil, expectPits: Bool = true, pace: Float = 0.70, lateSlots: [Int] = []) throws -> Result {
        let rules = RaceMeeting.make(.custom,rules:.init(qualifier:.five),opponents:7)
        let meeting = timed ? rules : RaceMeeting.make(.grandPrix,opponents:7)
        let run = SoloRun(course:course,racing:true,laps:timed ? 5 : 2,difficulty:.club,storage:nil,
                          grid:meeting.grid,timed:timed,qualifying:true)
        precondition((run.field?.pits != nil) == expectPits)
        // The pilot outputs rack angles. The moving merge check covers sticks separately.
        run.drive.thumbstickSteering = false
        var trace = [Float]()
        for tick in 0..<32400 {
            guard let field = run.field, field.playerFinish == nil else { break }
            let d = run.drive
            if tick.isMultiple(of:6) {
                trace += [d.pose.point.x,d.pose.point.y,d.pose.speed,d.elapsed,d.best ?? -1,Float(d.laps),
                          d.inPitLane ? 1 : 0,d.awaitingTimingLine ? 1 : 0,field.returnBy ?? -1]
                for rival in field.entrants {
                    trace += [rival.pose.point.x,rival.pose.point.y,rival.finish ?? -1,rival.returned ? 1 : 0]
                }
            }
            let turn = !miss && field.returnBy != nil ? field.pits?.approach(d) : nil
            let command = d.inPitLane && d.awaitingTimingLine ? Controls(gas:1) :
                turn ?? ReviewPilot.command(d,field,traffic:false,pace:timed ? 0.86 : pace,sprintPace:pace == 0.65 ? 0.78 : 0.88)
            run.advance(1/60,input:command)
        }
        guard run.field?.playerFinish != nil else { throw PilotTimeout(trace:signature(trace)) }
        let prior = run.field!.returnProgress
        if let capture {
            let s = Session.mainMenu(storage:nil,features:.shipping)
            s.chooseMeeting()
            s.pickTrack(.kart(.hindmarsh))
            s.enterGarage()
            s.startEvent()
            s.meeting = meeting
            s.raceEvent = run.field
            s.drive = run.drive
            s.flagTime = run.field!.playerFinish
            s.menu = [.finish]
            let screen = Dashboard(session:s,preview:true).frame(width:1000,height:700).preferredColorScheme(.dark)
            let image = NSBitmapImageRep(cgImage:ImageRenderer(content:screen).cgImage!)
            try image.representation(using:.png,properties:[:])!.write(to:capture)
        }
        var score: RaceMeeting?
        var checkedDeadline = lateSlots.isEmpty
        for _ in 0..<run.field!.settlementBatches {
            score = run.resolveMeeting(meeting)
            if !checkedDeadline, let field = run.field, let flag = field.playerFinish, field.time-flag >= 25 {
                let late = field.entrants.indices.filter { field.entrants[$0].finish == nil }
                guard late == lateSlots else { throw TrackDocument.Issue("Former deadline slots changed") }
                checkedDeadline = true
            }
            if score != nil { break }
        }
        // A provisional view must neither advance the original event
        // nor lose a penalty when the last kart parks.
        let preview = run.field!.provisionalGrid(meeting,best:run.drive.best)
        precondition(score != nil && meeting.qualifying && meeting.report == nil)
        precondition(preview?.report == score?.report)
        precondition((preview?.report.pitDrop ?? 0) == (miss ? 3 : 0))
        print("Return progress",prior as Any,run.field!.returnProgress as Any)
        let field = run.field!
        print("Session",course.lap.track.length,field.playerFinish as Any,field.missedReturn,
              run.drive.best as Any,field.entrants.filter { $0.returned }.count)
        precondition(field.playerFinish != nil && field.missedReturn == miss)
        if expectPits { precondition(run.drive.best != nil) } else { precondition(field.returnBy == nil) }
        // Retain the old 25 s boundary as an observation only. Every
        // non-timed control must now finish both laps before classification.
        guard checkedDeadline, timed || field.entrants.allSatisfy({ $0.dynamics?.laps == 2 && $0.finish != nil })
        else { throw TrackDocument.Issue("Incomplete qualifying field") }
        precondition(!expectPits || field.entrants.allSatisfy { $0.returned })
        return Result(score:score!,finish:field.playerFinish!,best:run.drive.best,deadline:field.returnBy,
                      rivalTimes:field.entrants.map(\.finish),trace:signature(trace))
    }

    // Drive each scoring round independently. Restore only the document side
    // between races so a checkpoint bug cannot cancel out in both controls.
    @MainActor static func race(_ course: Course, _ meeting: RaceMeeting, follow: Bool, retryPace: Float) throws -> Result {
        let run = SoloRun(course:course,racing:true,laps:2,difficulty:.club,storage:nil,grid:meeting.grid)
        run.drive.thumbstickSteering = false
        guard run.field?.startingOrder == meeting.grid else { throw TrackDocument.Issue("Starting grid drift") }
        var trace = [Float]()
        for tick in 0..<32400 {
            guard let field = run.field, field.playerFinish == nil else { break }
            let d = run.drive
            if tick.isMultiple(of:6) {
                trace += [d.pose.point.x,d.pose.point.y,d.pose.speed,d.elapsed,Float(d.laps),Float(d.impactCount)]
                for rival in field.entrants {
                    trace += [rival.pose.point.x,rival.pose.point.y,rival.speed,rival.finish ?? -1]
                }
            }
            // Keep the pilot on the guide. The gap follower can yield forever
            // to a stopped car. Contact resolution and rival AI remain active.
            run.advance(1/60,input:ReviewPilot.command(d,field,traffic:follow && d.lap.vehicle != .two,pace:0.84,sprintPace:follow ? 0.88 : retryPace))
        }
        guard let flag = run.field?.playerFinish else { throw PilotTimeout(trace:signature(trace)) }
        for _ in 0..<run.field!.settlementBatches {
            if let scored = run.resolveMeeting(meeting) {
                guard scored.index == meeting.index+1, scored.results.last?.contains(27) == true else {
                    throw TrackDocument.Issue("Incomplete classification")
                }
                return Result(score:scored,finish:flag,best:run.drive.best,deadline:nil,
                              rivalTimes:run.field!.entrants.map(\.finish),trace:signature(trace))
            }
        }
        throw TrackDocument.Issue("Field did not settle")
    }

    @MainActor static func compareRounds(_ a: Course, _ b: Course, after qualifying: RaceMeeting, key: String) throws {
        // GP has a single final. Also exercise the full reverse-grid Cup
        // on these layouts. Custom carries the real qualifying penalty through.
        var events = [qualifying]
        if qualifying.preset == .grandPrix { events.append(.make(.cup,opponents:7)) }
        for var event in events {
            while !event.complete {
                var restored = event
                if event.index > 0 {
                    guard let checkpoint = RaceMeeting.resume(event.preset!,rules:event.customRules,opponents:7,
                          results:event.results,times:event.qualifyingTimes,pitDrop:event.pitDrop), checkpoint == event else {
                        throw TrackDocument.Issue("Checkpoint drift at "+key)
                    }
                    restored = checkpoint
                }
                let cupRetries = [CircuitID.deck(.edmonton).layoutID:2, "k1-speed-canary-wharf":2,
                                  "south-garda-karting":0, "suzuka-south-course-reverse":1]
                let canRetry = (event.preset == .cup && cupRetries[key] == event.index)
                    || (event.preset == .grandPrix && key == "granja-viana-tracado-110" && event.index == 1)
                let control = try paired(key,retry:canRetry) { candidate, retry in
                    try race(candidate ? b : a,candidate ? restored : event,follow:!retry,
                             retryPace:key == "suzuka-south-course-reverse" ? 0.70 : 0.78)
                }
                print("Round",key,event.rounds[event.index].title,control.finish,control.score.standings)
                event = control.score
            }
            guard event.grid.isEmpty, event.winner != nil else { throw TrackDocument.Issue("Missing winner") }
        }
    }

    // The same player, input policy, deadline and penalty checks as the tour.
    // The candidate must reach the next grid without inheriting a control lap.
    @MainActor static func compareSessions() throws {
        let requested = Set(CommandLine.arguments.dropFirst(2).filter { $0 != "--rounds" })
        let events = CircuitID.migrationInventory.filter { !$0.isGP }
        guard !events.isEmpty, requested.isSubset(of:Set(events.map(\.siteID))) else {
            throw TrackDocument.Issue("Unknown migration site or empty manifest")
        }
        for event in events where requested.isEmpty || requested.contains(event.siteID) {
            let path = "Tracks/Venues/"+event.siteID+".json"
            let doc = try TrackDocument.load(Data(contentsOf:URL(fileURLWithPath:path)))
            let timed = event == .kart(.hindmarsh)
            for reverse in event.directions {
                let reference = makeCourse(event.referenceCircuit(reverse),event)
                let track = try doc.comparisonCircuit(layout:event.layoutID,reverse:reverse)
                let candidate = makeCourse(track,event)
                for miss in timed ? [false,true] : [false] {
                    let key = event.layoutID+(reverse ? "-reverse" : "")
                    let late = ["kartodromo-do-algarve":[0,2],"le-mans-karting-international":[2],
                                "le-mans-karting-international-reverse":[2],"kartodromo-do-algarve-reverse":[2]][key] ?? []
                    if !late.isEmpty {
                        _ = try paired(key,retry:false) { useDocument, _ in
                            try session(useDocument ? candidate : reference,expectPits:false,lateSlots:late)
                        }
                        print("Deadline matched",key,late)
                    }
                    let control = try paired(key,retry:["killarney-kart-circuit","prokart-raceland-reverse"].contains(key)
                        || event == .deck(.warrington) && reverse) { candidateRun, retry in
                        try session(candidateRun ? candidate : reference,timed:timed,miss:miss,
                                    expectPits:reference.lap.track.hasPitStart,pace:retry || !late.isEmpty ? 0.65 : 0.70)
                    }
                    // Retain no-time classifications and check the actual starting order.
                    let noTime = event == .world(.powerKart) || event == .world(.kartmania)
                        || event == .layout(.bendGP) || event == .layout(.bendChallenge)
                        || (event == .world(.pooraka) && reverse) || event == .deck(.malaga) || event == .deck(.combined) || (event == .deck(.warrington) && !reverse)
                        || (reverse && [CircuitID.deck(.space),.deck(.edmonton)].contains(event))
                        || ["asum-ring-reverse","bahrain-international-karting-circuit",
                            "bahrain-international-karting-circuit-reverse","bayswater-custom-anticlockwise",
                            "dubai-kartdrome-indoor-reverse","granja-viana-tracado-110","killarney-kart-circuit-reverse",
                            "kingston-indoor-sprint","moore-park-infield","oxley-may-2026-custom-clockwise",
                            "thomastown","trackhouse-motorplex-reverse","alpine-park","saltpan-kart-club",
                            "rumble-in-fort-wayne-reverse","mallala-kartdrome","mallala-kartdrome-reverse",
                            "southern-go-kart-club-classic","x-karts-junior-reverse"].contains(key)
                    precondition((control.best == nil) == noTime)
                    if control.best == nil { print("No time",key) }
                    if control.best == nil { precondition(control.score.grid.last == 27) }
                    if CommandLine.arguments.contains("--rounds") {
                        try compareRounds(reference,candidate,after:control.score,key:key)
                    }
                    print("Matched",event.layoutID,"reverse",reverse,"miss",miss,"grid",control.score.grid)
                }
            }
        }
    }

    @MainActor static func main() throws {
        // Keep diagnostics visible if a later venue fails its assertions.
        setbuf(stdout,nil)
        if CommandLine.arguments.contains("--migration") { try compareSessions(); return }
        let output = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        func save(_ scene: Scene,_ key: String,_ overlay: some View) throws {
            let frame = Image(decorative:scene.preview(1000,700),scale:1)
                .overlay { overlay }.foregroundStyle(Color.white).preferredColorScheme(.dark)
            let image = NSBitmapImageRep(cgImage:ImageRenderer(content:frame).cgImage!)
            try image.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(key+".png"))
        }
        let hall = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        if CommandLine.arguments.contains("--sessions") {
            let reverse = Course(track:Circuit(.hindmarsh).reversed(),.electric,versus:.electric,previewOnly:true)
            exerciseMerge(hall.lap)
            exerciseMerge(reverse.lap)
            exerciseMerge(Lap(Circuit(world:.portElliot).reversed(),WorldCircuit.portElliot.kart))
            for layout in Venue.monarto.kartLayouts {
                let track = Circuit(kartLayout:layout)
                if layout != .monartoA { exerciseMerge(Lap(track,.two)) }
                exerciseMerge(Lap(track.reversed(),.two))
            }
            try session(hall,timed:true,capture:output.appendingPathComponent("pitcount.png"))
            try session(reverse,timed:true)
            for course in [hall,reverse] { try session(course,timed:true,miss:true) }
        }
        var car = hall.lap.pose(at:0)
        car.point = hall.lap.track.section(0).point
        car.forward = hall.lap.track.section(0).forward
        var scene = Scene(course:hall,pose:car,camera:.driver,guide:false,compare:false,motion:Motion(),running:true)
        var peer = SprintRace(hall.lap).entrants[0]
        peer.dynamics = nil
        peer.pose = car
        for (name,along,side) in [("side",Float(0),Float(-1.7)),("quarter",-2,-1.7),("following",-5,0)] {
            peer.pose.point += car.forward*along+left(car.forward)*side
            scene.racers = [peer]
            try save(scene,name,SideWarnings(scene:scene,velocity:.zero,scale:1))
            if name == "quarter" {
                var rear = scene
                rear.lookingBack = true
                rear.rearTurn = 1
                try save(rear,"straight",EmptyView())
                rear.rearAim = SideTraffic.checkTarget([peer],from:car,track:hall.lap.track,retain:nil)!.angle
                try save(rear,"targeted",EmptyView())
            }
            peer.pose = car
        }
        if CommandLine.arguments.contains("--pack") {
            // Two alongside and three behind. A sixth queues directly
            // behind the central kart and must not obscure its warning.
            // Sweep a second follower across the centreline, using the
            // same projection as the live HUD at 120 samples per second.
            var sweep = [(String,[V])]()
            var previous: Float = 0
            var peak: Float = 0
            for tick in 0...240 {
                let x = Float(tick-120)*0.015
                let offsets = [V(0,1.65),V(0,-1.65),V(-2.6,0),V(-5.5,x)]
                var traffic = SideTraffic()
                for offset in offsets {
                    var other = car
                    other.point += car.forward*offset.x+left(car.forward)*offset.y
                    traffic.consider(other,velocity:.zero,from:car,travelling:.zero,vehicle:.electric,track:hall.lap.track)
                }
                let signals = traffic.signals(half:V(470,314))
                let opacity = signals.first { $0.along < -5 }?.opacity ?? 0
                if tick > 0 { peak = max(peak,abs(previous-opacity)) }
                previous = opacity
                if tick == 120 { precondition(signals.count == 3) }
                if CommandLine.arguments.contains("--sweep") ? tick % 4 == 0 : [0,50,120,190,240].contains(tick) { sweep.append(("move"+String(tick),offsets)) }
            }
            print("Peak secondary marker opacity step",peak)
            precondition(peak > 0 && peak < 0.06)
            for (key,offsets) in sweep + [("pack",[V(0,1.65),V(0,-1.65),V(-3,1.65),V(-3,-1.65),V(-3,0),V(-5.8,0)]),
                                  ("train",[V(-2.5,0),V(-5.3,0.1)])] {
                scene.racers = offsets.enumerated().map { i,offset in
                    var pose = car
                    pose.point += car.forward*offset.x+left(car.forward)*offset.y
                    pose.station = wrap(car.station+offset.x,hall.lap.track.length)
                    return RaceEntry(number:i+1,name:"Rival",paint:0xf28a39,pace:1,lane:0,
                                     distance:offset.x,speed:pose.speed,pose:pose)
                }
                try save(scene,key,SideWarnings(scene:scene,velocity:car.forward*car.speed,scale:1))
            }
        }
        if CommandLine.arguments.contains("--cockpit-only") { return }
        scene.racers = []
        scene = Scene(course:hall,pose:car,camera:.chase,guide:false,compare:false,motion:Motion(),running:true)
        scene.appearance = DriverLook(glow:.ice)
        try save(scene,"day",EmptyView())
        scene.nightLighting = true
        try save(scene,"night",EmptyView())

        for (name,track,vehicle) in [("port",Circuit(world:.portElliot),WorldCircuit.portElliot.kart),
                                     ("grid",Circuit(world:.nuriootpa),.two),
                                     ("monarto",Circuit(kartLayout:.monartoA),.two)] {
            let c = Course(track:track,vehicle,versus:vehicle,previewOnly:true)
            exerciseMerge(c.lap)
            if CommandLine.arguments.contains("--sessions") { try session(c) }
            var race = SprintRace(c.lap,format:.laps(1),grid:[27,1],qualifying:true)
            race.countdown = 0
            let pits = race.pits!
            var d = Drive(c.lap)
            race.preparePlayer(&d)
            d.thumbstickSteering = true
            let trial = TimeTrial(d,pace:.solo,race:true)
            func shot(_ step: String) throws {
                let view = Scene(course:c,pose:d.pose,camera:.driver,guide:false,compare:false,motion:d.motion,running:true,racers:race.entrants)
                let header = RaceHeader(race:race,drive:d,trial:trial,driver:"You",position:1,fieldSize:2,finished:false,qualifying:true)
                try save(view,name+step,header.padding(20).frame(maxHeight:.infinity,alignment:.top))
            }
            race.entrants[0].sync(Drive(rolling:c.lap,at:pits.exit-8))
            for _ in 0..<30 { race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false) }
            precondition(race.waitingForTraffic)
            try shot("hold")
            race.entrants[0].sync(Drive(rolling:c.lap,at:pits.exit+14))
            for _ in 0..<900 {
                race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false)
                if !d.inPitLane { break }
            }
            precondition(!d.inPitLane && d.impactCount == 0)
            try shot("merge")
            d = Drive(trialApproach:c.lap,at:pits.entry-14,speed:7)
            for _ in 0..<900 {
                guard let input = pits.approach(d) else { break }
                d.advance(1/120,input,digital:false)
                if pits.returned(d) { break }
            }
            precondition(pits.returned(d) && d.impactCount == 0)
            try save(Scene(course:c,pose:d.pose,camera:.driver,guide:false,compare:false,motion:d.motion),name+"return",EmptyView())
        }
    }
}
