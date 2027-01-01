import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif
#if TRIAL_ADAPTER
import EmuXInput
#endif

extension CoreSmoke {
    static func pilot(_ d:Drive) -> Controls {
        let car = d.pose, v = car.speed
        let target = d.lap.pose(at:car.station+min(5,max(2.6,0.32*v)))
        let delta = target.point-car.point
        let travel = v > 0.1 ? d.velocity/v : car.forward
        let angle = atan(2*d.lap.vehicle.wheelbase*dot(delta,left(travel))/max(1,dot(delta,delta)))
        let front = atan2(v*sin(d.sideslip)+0.59*d.yawRate,max(2,v*cos(d.sideslip)))
        let steer = -min(front+0.055,max(front-0.055,angle))/0.46
        let error = d.lap.pose(at:car.station+v*0.10).speed*0.86-v
        return Controls(steering:steer,gas:min(1,max(0,0.2+error*1.2)),brake:min(1,max(0,(-error-0.2)*0.75)))
    }
    static func journeys(_ entries:[VenueEntry],_ capture:(Weekend,Int)->Void = {_,_ in}) throws {
        let suite = "EmuKarts.Journey." + UUID().uuidString
        let prefs = UserDefaults(suiteName:suite)!
        defer { prefs.removePersistentDomain(forName:suite) }
        var g = Weekend(prefs)
        // Follow the player route so setup reads the actual venue metadata.
        g.configure(entries,[])
        func reopen(_ expected:RaceMeeting) throws -> Weekend {
            let reopened = Weekend(UserDefaults(suiteName:suite))
            reopened.configure(entries,[])
            guard reopened.checkpoint?.event == expected else { throw Failure("Saved grid or points mismatch") }
            reopened.act(.up)
            reopened.act(.confirm)
            reopened.act(.back)
            precondition(reopened.items[reopened.focus] == .settings)
            reopened.act(.up)
            reopened.act(.up)
            precondition(reopened.items[reopened.focus] == .continueEvent)
            return reopened
        }
        func press(_ actions:Weekend.Action...) { for a in actions { g.act(a) } }
        func focusSetup(_ item:Weekend.Item) {
            precondition(g.page == .setup)
            for _ in g.items where g.items[g.focus] != item { press(.down) }
            precondition(g.items[g.focus] == item)
        }
        let first = Weekend()
        first.configure(entries,[])
        first.act(.down); first.act(.down); first.act(.confirm); first.act(.confirm)
        precondition(first.preset == .cup && first.items[first.focus] == .start)
        capture(first,615)
        for _ in first.items where first.items[first.focus] != .preset { first.act(.down) }
        first.act(.right); first.act(.right); first.act(.down); first.act(.confirm)
        precondition(first.page == .rules)
        capture(first,616)
        for _ in RaceMeeting.Rules.Field.allCases { first.act(.down) }
        first.act(.confirm)
        precondition(first.page == .setup && first.items[first.focus] == .rules)
        capture(first,617)
        press(.up,.confirm)
        precondition(g.items == [.controls,.audio,.display,.back])
        capture(g,600)
        press(.confirm,.right)
        precondition(g.page == .section(.controls) && g.response == .circuit)
        precondition(Weekend(UserDefaults(suiteName:suite)).response == .circuit)
        capture(g,605)
        press(.left,.back)
        precondition(g.items[g.focus] == .controls && g.response == .low)
        press(.down,.down,.confirm,.down,.right)
        precondition(g.page == .section(.display) && !g.hud)
        capture(g,606)
        press(.left,.back)
        precondition(g.items[g.focus] == .display)
        press(.up,.confirm,.down,.left)
        precondition(g.page == .section(.audio) && g.mixer.mix.kart == 0.9)
        let options = Weekend(UserDefaults(suiteName:suite))
        precondition(options.hud && options.mixer.mix.kart == 0.9)
        capture(g,33)
        press(.right,.back,.back,.down,.confirm)
        precondition(g.page == .venues)
        press(.confirm)
        precondition(g.page == .setup && g.mode == .trial)
        capture(g,601)
        precondition(g.items[g.focus] == .start)
        press(.confirm)
        precondition(g.page == .driving && g.mode == .trial)
        g.suspend()
        press(.down,.confirm,.confirm,.right,.back,.back,.up,.confirm)
        precondition(g.page == .driving && g.response == .circuit)
        g.advance(1/60,Controls(),digital:false,thumbstick:true)
        precondition(g.run.drive.stickResponse == .circuit)
        g.suspend()
        press(.down,.confirm,.confirm,.left,.back,.back,.up,.confirm)
        precondition(g.page == .driving && g.response == .low)
        func race(_ id:Int) throws {
            let start = ProcessInfo.processInfo.systemUptime
            var audio = Data()
            var pcm = [Int16](repeating:0,count:1600)
            let folder = ProcessInfo.processInfo.environment["EMU_PCM_CAPTURE"]
            #if TRIAL_ADAPTER
            let movie = ProcessInfo.processInfo.environment["EMU_GAME_MOVIE"] != nil
            #endif
            var sawExpiry = false, sawPending = false, sawReturn = false, sawEntry = false
            let timedSession = g.run.field?.timedQualifying == true
            for frame in 0..<(timedSession ? 25200 : 14400) {
                if timedSession && frame == 330 {
                    precondition(g.run.drive.awaitingTimingLine && g.run.drive.elapsed == 0)
                    capture(g,622)
                }
                if frame == 120 {
                    let pose = g.run.drive.pose.point
                    let originalRun = g.run
                    g.suspend()
                    precondition(g.items == [.resume,.settings,.restart,.home])
                    press(.down,.confirm)
                    precondition(g.page == .settings && g.settingsParent == .pause)
                    if id == 40 { capture(g,604) }
                    press(.back)
                    precondition(g.page == .pause && g.items[g.focus] == .settings)
                    if id == 30 { capture(g,603) }
                    if id == 40 { capture(g,607) }
                    press(.up)
                    precondition(g.items[g.focus] == .resume && g.run === originalRun)
                    g.advance(0.1,Controls(gas:1),digital:false)
                    precondition(pose == g.run.drive.pose.point)
                    press(.confirm)
                }
                let d = g.run.drive
                var input = (g.run.lights ?? 0)>0 ? Controls() : pilot(d)
                if let race = g.run.field, let pits = race.pits {
                    if d.inPitLane && d.awaitingTimingLine {
                        input = Controls(gas:1)
                        if timedSession && frame == 930 { capture(g,623) }
                    }
                    if race.returnBy != nil {
                        if !sawReturn { if timedSession { capture(g,620) }; sawReturn = true }
                        if let approach = pits.approach(d) {
                            if !sawEntry { if timedSession { capture(g,621) }; sawEntry = true }
                            input = approach
                        }
                    }
                }
                g.advance(1/60,input,digital:false)
                if !sawExpiry, let field = g.run.field, case .minutes(let minutes) = field.format,
                   field.time >= Float(minutes)*60, field.playerFinish == nil {
                    sawExpiry = true
                    capture(g,id+3)
                }
                if !sawPending && g.pending && (g.run.qualifying || id == 40) {
                    sawPending = true
                    capture(g,id+5)
                }
                if frame == 530 { capture(g,id) }
                if folder != nil && id == 40 && frame < 600 {
                    #if TRIAL_ADAPTER
                    if movie && frame%3 == 0 { capture(g,1000+frame/3) }
                    #endif
                    g.mix(&pcm)
                    pcm.withUnsafeBytes { audio.append(contentsOf:$0) }
                }
                if g.mode == .trial && g.run.drive.laps > 0 { break }
                if (g.page == .results || g.page == .standings) && !g.pending { break }
            }
            if let folder, !audio.isEmpty {
                try audio.write(to:URL(fileURLWithPath:folder).appendingPathComponent("race.pcm"))
            }
            if let field = g.run.field, field.pits != nil {
                report("Returned player \(!field.missedReturn), rivals \(field.entrants.filter { $0.returned }.count)")
                guard sawReturn, sawEntry, !field.missedReturn, field.entrants.allSatisfy({ $0.returned }) else { throw Failure("Pit return") }
            }
            let t = ProcessInfo.processInfo.systemUptime-start
            let d = g.run.drive
            report("Journey \(id) \(g.page) laps \(d.laps) wall \(t) flag \(g.run.field?.playerFinish ?? 0)")
            guard d.laps > 0 else { throw Failure("No lap at station "+String(d.pose.station)) }
            if g.mode != .trial {
                guard g.page == (g.run.qualifying ? .standings : .results), !g.pending,
                      let field = g.run.field, let f = field.playerFinish,
                      field.format.timed ? (sawExpiry && f>=Float(field.format.amount*60)) : d.laps == field.format.amount else { throw Failure("Race flag or classification") }
                capture(g,id+1)
            }
        }
        try race(30)
        g.suspend()
        capture(g,605)
        press(.confirm)
        press(.back,.up,.confirm,.down,.confirm)
        precondition(g.page == .venues)
        press(.confirm)
        precondition(g.page == .setup && g.mode == .quick)
        capture(g,602)
        precondition(g.items[g.focus] == .start)
        press(.down,.down,.confirm)
        precondition(g.page == .venues)
        let original = g.layout
        press(.right)
        g.advance(0.09,Controls(),digital:false)
        g.advance(0.09,Controls(),digital:false)
        precondition(g.sceneID != original && g.layout == original)
        capture(g,613)
        press(.back)
        precondition(g.sceneID == original && g.layout == original)
        capture(g,614)
        precondition(g.page == .setup && g.items[g.focus] == .circuit && g.browser.layout == g.layout)
        press(.confirm,.confirm)
        precondition(g.items[g.focus] == .circuit)
        press(.down,.right,.down)
        precondition(g.timeLimit && g.length == 5)
        capture(g,39)
        press(.left,.left,.left,.left,.left,.down,.down,.down,.confirm)
        precondition(g.timeLimit && g.length == 1)
        let setup = Weekend(UserDefaults(suiteName:suite))
        precondition(setup.timed && setup.length == 1)
        press(.camera)
        precondition(Weekend(UserDefaults(suiteName:suite)).chase)
        press(.camera)
        report("Restored camera, audio and timed setup after edits")
        try race(40)
        precondition(g.history.count == g.run.drive.laps && g.history.count > 1)
        for lap in g.history {
            precondition(lap.sectors.count == 3 && abs(lap.sectors.reduce(0,+)-lap.time)<0.001)
        }
        press(.left)
        precondition(g.reviewing == g.history.count-2 && g.focus == 0)
        capture(g,42)
        let finishedLayout = g.layout
        precondition(g.items.map(g.title) == EventMenuAction.quickFinish.map(\.quickTitle))
        press(.down,.confirm)
        precondition(g.page == .setup && g.layout == finishedLayout && g.timeLimit && g.length == 1)
        capture(g,46)
        press(.back,.back,.down,.confirm)
        precondition(g.page == .venues)
        press(.confirm)
        precondition(g.timeLimit && g.length == 1)
        precondition(g.preset == .cup)
        focusSetup(.preset); press(.left)
        precondition(g.preset == .sprint)
        focusSetup(.format); press(.left,.down,.left,.left)
        focusSetup(.start); press(.confirm)
        precondition(g.mode == .event && !g.timeLimit)
        try race(50)
        press(.confirm)
        precondition(g.page == .standings && g.meeting?.index == 1)
        let grid = g.meeting!.grid
        let copy = try reopen(g.meeting!)
        copy.act(.confirm)
        precondition(copy.run.field?.startingOrder == grid && !copy.timeLimit && copy.length == 1)
        press(.confirm)
        precondition(g.run.field?.startingOrder == grid)
        try race(60)
        press(.confirm)
        precondition(g.meeting?.complete == true)
        precondition(LocalMeetingSave.load(from:prefs) == nil)
        capture(g,62)
        press(.down,.confirm)
        precondition(g.page == .home && g.meeting == nil)
        press(.up,.confirm)
        precondition(g.page == .venues)
        press(.confirm,.up,.left,.down,.confirm)
        precondition(g.run.mapCars.count == 7)
        precondition(g.run.field?.tower(playerDistance:g.run.drive.distanceRun).count == 5)
        capture(g,70)

        // Repeat Sprint in timed mode, going through configuration and both grids.
        press(.back,.up,.confirm,.down,.confirm)
        precondition(g.page == .venues)
        press(.confirm)
        precondition(g.mode == .event && g.page == .setup)
        focusSetup(.format); press(.right,.down,.left,.left,.left,.left)
        focusSetup(.start); press(.confirm)
        precondition(g.timeLimit && g.length == 1)
        try race(130)
        press(.confirm)
        let timedGrid = g.meeting!.grid
        let saved = g.meeting!
        press(.back)
        g = try reopen(saved)
        capture(g,135)
        press(.confirm)
        precondition(g.run.field?.startingOrder == timedGrid && g.run.field?.format == .minutes(1))
        try race(140)
        press(.confirm)
        precondition(g.meeting?.complete == true)
        precondition(LocalMeetingSave.load(from:prefs) == nil)
        capture(g,142)
        press(.down,.confirm)
        precondition(g.page == .home && !g.items.contains(.continueEvent))
        // Start each weekend from home, including a timed GP whose qualifying is lap-based.
        for (i,preset) in [RaceMeeting.Preset.grandPrix,.cup,.custom].enumerated() {
            g = Weekend(prefs)
            g.configure(entries,[])
            press(.down,.down,.confirm)
            precondition(g.page == .venues)
            press(.confirm)
            precondition(g.page == .setup)
            if preset == .cup { focusSetup(.format); press(.left,.down,.left,.left) }
            focusSetup(.preset)
            for _ in RaceMeeting.Preset.allCases where g.preset != preset { press(.right) }
            precondition(g.items[g.focus] == .preset && g.preset == preset)
            capture(g,150+i*50)
            if preset == .custom {
                press(.down,.confirm,.right,.down,.right,.down,.right,.down,.right)
                capture(g,251)
                precondition(g.rules.qualifier == .three && g.rules.finale == .double)
                precondition(Weekend(prefs).rules == g.rules)
                press(.up,.up,.up,.right)
                precondition(g.rules.qualifier == .five)
                capture(g,252)
                press(.back)
                precondition(g.items[g.focus] == .rules)
            }
            let plan = g.plan
            focusSetup(.start); press(.confirm)
            for round in plan.rounds.indices {
                let id = 160+i*50+round*10
                guard let before = g.meeting, before.index == round else { throw Failure("Unexpected event session") }
                press(.restart)
                precondition(g.meeting == before && g.run.field?.startingOrder == before.grid)
                if before.qualifying { precondition(g.run.field?.format == before.qualifyingFormat) }
                else if preset == .grandPrix { precondition(g.run.field?.format == .minutes(1)) }
                try race(id)
                if !before.qualifying { press(.confirm) }
                guard let after = g.meeting, after.index == round+1, g.page == .standings else { throw Failure("Missing classification") }
                if before.qualifying {
                    precondition(after.scores.values.allSatisfy { $0 == 0 })
                    precondition(after.report?.rows.map(\.number) == after.grid)
                }
                if !after.complete { precondition(g.checkpoint?.event == after) }
                capture(g,id+2)
                if !after.complete {
                    press(.down,.confirm)
                    precondition(g.page == .driving && g.meeting == before)
                    precondition(g.run.field?.startingOrder == before.grid && g.checkpoint?.event == after)
                }
                if after.complete {
                    precondition(LocalMeetingSave.load(from:prefs) == nil)
                    press(.down,.confirm)
                    precondition(g.page == .home)
                } else {
                    g = try reopen(after)
                    capture(g,id+4)
                    press(.confirm)
                    precondition(g.run.field?.startingOrder == after.grid && g.preset == preset)
                }
            }
            report("Completed "+preset.rawValue+" including restart, classification and checkpoint checks")
        }
        prefs.set(Data([0,1,2]),forKey:LocalMeetingSave.key)
        g.configure(entries,[])
        precondition(!g.items.contains(.continueEvent))
        report("Lap and timed checkpoints restored, reverse grids and final cleanup verified")
    }
}
