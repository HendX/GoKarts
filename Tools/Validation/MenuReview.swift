import SwiftUI
import RacingCore
@testable import Apex

private final class SilentReviewOutput: GameAudioOutput {
    func update(_ state: SoundState) {}
    func setVolume(_ volume: Float) {}
    func play(_ cue: SoundCue,strength: Float) {}
}

@main struct MenuReview {
    enum CaptureError: Error { case rendering }
    @MainActor static func main() throws {
        let dir = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let moore = CommandLine.arguments.contains("--moore")
        let victoria = CommandLine.arguments.contains("--victoria")
        let powerPlay = CommandLine.arguments.contains("--perth") || victoria
        let s = Session.mainMenu(storage:nil,features:moore || powerPlay || CommandLine.arguments.contains("--oxley") ? GameFeatures(edition:.circuitPreview) : CommandLine.arguments.contains("--shipping") ? .shipping : .development)
        s.nav.showPadHints = true
        let padOnly = CommandLine.arguments.contains("--stick")
        let rigOnly = CommandLine.arguments.contains("--rig")
        let room = CommandLine.arguments.contains("--room")
        let results = CommandLine.arguments.contains("--results")
        let layout = CommandLine.arguments.contains("--layout")
        let catalogue = CommandLine.arguments.contains("--catalogue")
        let rentals = CommandLine.arguments.contains("--rentals")
        let selectedSizes = CommandLine.arguments.dropFirst(2).filter { $0 != "--setup-tour" && $0 != "--moore" && $0 != "--settings" && $0 != "--victoria" && $0 != "--perth" && $0 != "--oxley" && $0 != "--custom" && $0 != "--gp" && $0 != "--timed" && $0 != "--meeting" && $0 != "--full-grid" && $0 != "--paused" && $0 != "--indoor" && $0 != "--consumer" && $0 != "--shipping" && $0 != "--canberra" && $0 != "--national" && $0 != "--circuit-lab" && $0 != "--mallala" && $0 != "--north" && $0 != "--rentals" && $0 != "--stick" && $0 != "--rig" && $0 != "--room" && $0 != "--layout" && $0 != "--results" && $0 != "--catalogue" }
        let sizes: [(String,CGFloat,CGFloat,CGFloat)] = [
            ("small",1000,700,1),("tv",3840,2160,1),("wide",3440,1440,1),
            ("hd",1920,1080,1),("retina",1920,1080,2),("qhd",2560,1440,1)]
        @MainActor func capture(_ key: String) throws {
            for (name,w,h,scale) in sizes {
                if !selectedSizes.isEmpty && !selectedSizes.contains(name) { continue }
                try autoreleasepool {
                    let content = Dashboard(session:s,preview:true).frame(width:w,height:h)
                        .environment(\.displayScale,scale).preferredColorScheme(.dark)
                    let renderer = ImageRenderer(content:content)
                    renderer.proposedSize = ProposedViewSize(width:w,height:h)
                    renderer.scale = scale
                    guard let image = renderer.cgImage,
                          let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
                    else { throw CaptureError.rendering }
                    try png.write(to:dir.appendingPathComponent(key+"-"+name+".png"))
                }
            }
        }
        if CommandLine.arguments.contains("--setup-tour") {
            precondition(CommandLine.arguments.contains("--shipping"))
            for mode in [GameMode.race,.trial] {
                s.chooseMode(mode)
                s.pickTrack(.kart(.hindmarsh))
                s.enterGarage()
                if mode == .race {
                    s.raceFormat = .laps(3)
                    try capture("race")
                    s.raceFormat = .minutes(5)
                    try capture("timed")
                } else {
                    try capture("trial")
                }
                s.menu = [.home]
            }
            s.chooseMeeting()
            s.pickTrack(.kart(.hindmarsh))
            s.enterGarage()
            s.configureMeeting(preset:.cup)
            s.raceDifficulty = .club
            s.raceFormat = .laps(3)
            try capture("event")
            s.configureMeeting(preset:.custom,rules:.init())
            try capture("rules")
            return
        }
        if moore && !CommandLine.arguments.contains("--meeting") {
            s.chooseMode(.trial)
            for layout in WorldCircuit.moorePark.localRoutes {
                s.pickTrack(.world(layout))
                precondition(s.eventTrack == .world(layout))
                try capture("moore-"+layout.routeLabel)
            }
            return
        }
        if CommandLine.arguments.contains("--settings") {
            s.menu = [.home,.settings]
            try capture("settings")
            for (page,key) in [(GamePage.display,"display"),(.audio,"audio"),(.assists,"assists")] {
                s.menu.append(page)
                try capture(key)
                s.menuBack()
                precondition(s.menu == [.home,.settings])
            }
            s.settings = true
            for input in Session.Source.allCases {
                s.source = input
                try capture("controls-"+input.rawValue)
            }
            s.backFromControls()
            s.menuBack()
            precondition(!s.settings && s.menu == [.home])
            return
        }
        if CommandLine.arguments.contains("--spin") {
            for site in EventTrack.all where GameFeatures.shipping.admitsOffline(site) {
                let track = site.circuit(reverse:false,terrain:nil)
                guard track.deckRoute == nil else { continue }
                let strip = HStack(spacing:0) {
                    ForEach([Float(0),0.85,1.57],id:\.self) { a in
                        CircuitDiagram(track:track,angle:a).frame(width:280,height:235)
                    }
                }.background(.black)
                guard let image = ImageRenderer(content:strip).cgImage,
                      let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
                else { throw CaptureError.rendering }
                try png.write(to:dir.appendingPathComponent("rotate-"+site.consumerTitle+".png"))
            }
            return
        }
        if CommandLine.arguments.contains("--meeting") {
            try capture("home")
            let timed = CommandLine.arguments.contains("--timed")
            let featured: EventTrack = moore ? .world(.moorePark) : victoria ? .deck(.campbellfield) : powerPlay ? .deck(.malaga) : CommandLine.arguments.contains("--oxley") ? .world(.oxley) : .kart(.hindmarsh)
            let roster = moore ? EventTrack.all.filter { $0.isMoorePark } : powerPlay ? EventTrack.all.filter { victoria ? $0.isVictorianRental : $0.isPerth } : timed ? [EventTrack.kart(.hindmarsh),.world(.powerKart)] :
                EventTrack.all.filter { GameFeatures.shipping.admitsOffline($0) || $0 == featured }
            for track in roster {
                s.chooseMeeting()
                if CommandLine.arguments.contains("--custom") {
                    s.configureMeeting(preset:.custom,rules:.init(qualifier:.three,second:.pair,finale:.double,scoring:.wins))
                } else {
                    s.configureMeeting(preset:CommandLine.arguments.contains("--gp") ? .grandPrix : timed ? .sprint : .cup)
                }
                s.pickTrack(track)
                s.enterGarage()
                if CommandLine.arguments.contains("--full-grid") {
                    s.setMeetingGrid(.eight)
                    precondition(s.meeting?.grid.count == 8)
                }
                s.raceFormat = timed ? .minutes(1) : .laps(1)
                precondition(s.eventTrack == track)
                if track == featured { try capture("event-setup") }
                s.startEvent()
                s.fieldSeed = 78
                s.restartEvent()
                for round in s.meeting!.rounds.indices {
                    guard s.meeting?.index == round, s.raceEvent?.startingOrder == s.meeting?.grid else { throw CaptureError.rendering }
                    if CommandLine.arguments.contains("--full-grid") {
                        let prior = s.meeting
                        s.pauseMenu()
                        for _ in 0..<2 { s.moveMenuFocus(SIMD2(0,1)) }
                        precondition(s.selectedEventAction == .restart)
                        if track == featured { try capture("retry-"+String(round)) }
                        s.activateMenuItem()
                        precondition(s.menu.isEmpty && s.meeting == prior && s.raceEvent?.startingOrder == prior?.grid)
                    }
                    var inspectedQualifying = false
                    for _ in 0..<18000 where s.menu.isEmpty {
                        if track == featured, s.meeting?.qualifying == true, !inspectedQualifying, s.drive.laps == 2 {
                            s.pauseMenu()
                            try capture("live-qualifying")
                            s.activateMenuItem()
                            precondition(s.menu.isEmpty)
                            inspectedQualifying = true
                        }
                        guard let race = s.raceEvent else { throw CaptureError.rendering }
                        s.advanceDrive(1/60,ReviewPilot.command(s.drive,race),digital:false)
                    }
                    guard s.menu.last == .finish, let race = s.raceEvent,
                          let finish = race.playerFinish else { throw CaptureError.rendering }
                    let start = ProcessInfo.processInfo.systemUptime
                    for i in 0..<1800 where s.classifiedMeeting == nil { s.tick(start+Double(i)/60,pollPad:false) }
                    guard let result = s.classifiedMeeting else { throw CaptureError.rendering }
                    print(result.qualifyingTimes,track.consumerTitle,round,finish,race.startingOrder,result.results[round],result.standings,result.scores)
                    if track == featured { try capture("result-"+String(round)) }
                    if !result.complete { s.activateMenuItem() }
                }
                s.leaveEvent()
            }
            return
        }
        if CommandLine.arguments.contains("--paused") {
            if powerPlay {
                for track in EventTrack.all.filter({ victoria ? $0.isVictorianRental : $0.isPerth }) {
                    s.chooseMode(.trial)
                    s.pickTrack(track)
                    s.enterGarage()
                    s.startEvent()
                    precondition(s.drive.lap.track.name == track.name)
                    let guide = SprintRace(s.drive.lap,difficulty:.sport,seed:78)
                    for _ in 0..<10800 where s.drive.laps < 2 {
                        s.advanceDrive(1/60,ReviewPilot.command(s.drive,guide,traffic:false),digital:false)
                    }
                    precondition(s.drive.laps == 2 && s.drive.lastTime != nil)
                    print(track.name,s.drive.laps,s.drive.lastTime!)
                    s.pauseMenu()
                    try capture(track.name+"-trial")
                    s.leaveEvent()
                }
                return
            }
            for mode in [GameMode.trial,.race] {
                s.chooseMode(mode)
                s.pickTrack(.deck(.driftCity))
                s.enterGarage()
                try capture(mode == .trial ? "trial-setup" : "race-setup")
                s.startEvent()
                if mode == .trial {
                    try capture("hud")
                    // Drive the actual trial to populate the pause summary.
                    let guide = SprintRace(s.drive.lap,difficulty:.sport,seed:78)
                    for _ in 0..<10800 where s.drive.laps < 2 {
                        s.advanceDrive(1/60,ReviewPilot.command(s.drive,guide,traffic:false),digital:false)
                    }
                    precondition(s.drive.lastTime != nil)
                }
                s.pauseMenu()
                let label = mode == .trial ? "trial" : "race"
                try capture(label+"-pause")
                if s.features.electricOnly {
                    precondition(s.eventMenuActions == [.resume,.settings,.restart,.exit])
                    s.moveMenuFocus(SIMD2(0,1))
                    s.activateMenuItem()
                    precondition(s.menu == [.pause,.settings])
                    try capture(label+"-settings")
                    s.menuBack()
                    precondition(s.selectedEventAction == .settings)
                    s.moveMenuFocus(SIMD2(0,1))
                    precondition(s.selectedEventAction == .restart)
                    s.activateMenuItem()
                    precondition(s.menu.isEmpty && s.drive.laps == 0)
                    s.leaveEvent()
                    continue
                }
                precondition(s.eventMenuActions.contains(.sessionInfo))
                s.performEventAction(.sessionInfo)
                precondition(s.menu.last == .sessionInfo)
                try capture(label+"-details")
                s.menuBack()
                s.leaveEvent()
            }
            return
        }
        if CommandLine.arguments.contains("--indoor") {
            s.chooseMode(.race)
            s.filterCircuits(.australia)
            if powerPlay {
                for track in EventTrack.all.filter({ victoria ? $0.isVictorianRental : $0.isPerth }) {
                    s.pickTrack(track)
                    precondition(s.eventTrack == track)
                    try capture(track.name)
                }
                return
            }
            if s.features.edition == .circuitPreview {
                s.pickTrack(.world(.oxley))
                precondition(s.eventTrack == .world(.oxley))
                try capture("oxley")
                return
            }
            for (name,route) in [("melbourne",EventTrack.kart(.auscarts)),("elizabeth",.deck(.driftCity)),("holden",.world(.ozEkarts)),("canberra",.world(.powerKart)),("kingston",.world(.kingston))] {
                s.pickTrack(route)
                precondition(s.eventTrack == route)
                try capture(name)
            }
            return
        }
        if CommandLine.arguments.contains("--consumer") {
            precondition(!s.features.researchAccess)
            try capture("home")
            s.audio = SilentReviewOutput()
            s.menu.append(.settings)
            try capture("settings")
            s.menu.removeLast()
            s.chooseMode(.race)
            s.pickTrack(.kart(.auscarts))
            try capture("tracks")
            s.pickTrack(.deck(.driftCity))
            try capture("levels")
            s.pickTrack(.kart(.auscarts))
            s.enterGarage()
            try capture("garage")
            s.menu.append(.kartSetup)
            try capture("kart-setup")
            s.menuBack()
            s.startEvent()
            s.pauseMenu()
            try capture("pause")
            return
        }
        if CommandLine.arguments.contains("--national") {
            s.chooseMode(.race)
            s.filterCircuits(.australia)
            try capture("australia")
            s.cycleNational(.state)
            s.cycleNational(.use)
            s.cycleNational(.setting)
            s.pickTrack(.layout(.monartoB))
            try capture("club")
            s.filterCircuits(.australia)
            s.cycleNational(.state)
            s.cycleNational(.state)
            s.cycleNational(.use)
            s.cycleNational(.power)
            try capture("victoria")
            return
        }
        if rentals {
            let sites: [(String,EventTrack)] = CommandLine.arguments.contains("--canberra") ? [("Canberra",.world(.powerKart))] : CommandLine.arguments.contains("--mallala") ? [
                ("mallala",.world(.mallala))] : CommandLine.arguments.contains("--north") ? [
                ("holden",.world(.ozEkarts)),
                ("championship",.world(.bolivar)),
                ("classic",.world(.bolivarClassic)),
                ("adult",.world(.xkarts)),
                ("junior",.world(.xkartsJunior))] : [("pooraka",.world(.pooraka)),("kartmania",.world(.kartmania)),("drift",.deck(.driftCity))]
            for (key,event) in sites where s.circuitLab || event.admission != .prototype {
                s.chooseMode(.race)
                s.filterCircuits(.australia)
                s.pickTrack(event)
                guard s.eventTrack == event else { throw CaptureError.rendering }
                try capture(key)
                s.enterGarage()
                s.raceFormat = .laps(3)
                try capture(key+"-grid")
                s.startEvent()
                s.fieldSeed = 78
                s.restartEvent()
                for _ in 0..<18000 where s.menu.isEmpty {
                    guard let race = s.raceEvent else { throw CaptureError.rendering }
                    s.advanceDrive(1/60,ReviewPilot.command(s.drive,race),digital:false)
                }
                guard s.menu.last == .finish, let time = s.raceEvent?.playerFinish,
                    s.trial.raceLaps.count == 3 else { throw CaptureError.rendering }
                print(key,time,s.drive.laps,s.trial.raceLaps.filter(\.clean).count)
                try capture(key+"-flag")
                s.performEventAction(.restart)
                guard s.menu.isEmpty, s.playing, s.drive.laps == 0, s.eventTrack == event else { throw CaptureError.rendering }
                s.leaveEvent()
            }
            return
        }
        if results {
            s.chooseMode(.race)
            s.pickTrack(.kart(.hindmarsh))
            s.enterGarage()
            s.raceFormat = RaceFormat.laps(3).selecting(timed:true)
            try capture("timed-setup")
            s.raceFormat = s.raceFormat.selecting(timed:false)
            s.startEvent()
            s.fieldSeed = 78
            s.restartEvent()
            @MainActor func panel<V: View>(_ key: String,_ view: V) throws {
                let renderer = ImageRenderer(content:view.padding(12).background(Color.base).preferredColorScheme(.dark))
                renderer.scale = 2
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
                else { throw CaptureError.rendering }
                try png.write(to:dir.appendingPathComponent(key+".png"))
            }
            @MainActor func summary(_ key: String,_ race: SprintRace) throws {
                let order = RaceOrder(race:race,drive:s.drive)
                for (width,size) in [(276,14),(560,19),(820,26)] {
                    try panel(key+"-summary-\(width)",QuickRaceSummary(order:order,size:CGFloat(size)).frame(width:CGFloat(width)))
                }
            }
            // Enter the actual finish flow through the same clock and gates as a player.
            for tick in 0..<14400 where s.menu.isEmpty {
                guard let race = s.raceEvent else { throw CaptureError.rendering }
                if tick == 1200 {
                    let header = RaceHeader(race:race,drive:s.drive,trial:s.trial,driver:"",
                        position:race.position(playerDistance:s.playerDistance),fieldSize:race.entrants.count+1,finished:false)
                    try panel("race-hud",header.frame(width:800))
                }
                s.advanceDrive(1/60,ReviewPilot.command(s.drive,race),digital:false)
            }
            guard s.menu.last == .finish, let finish = s.raceEvent?.playerFinish else { throw CaptureError.rendering }
            print("P1 finish",finish,"laps",s.drive.laps,"clean",s.trial.sessionBests.fastest.count)
            guard let race = s.raceEvent, RaceOrder(s,race:race).provisional,
                  s.trial.raceLaps.count == 3, s.reviewedLap == 2,
                  s.trial.raceLaps.contains(where:\.clean), s.trial.raceLaps.contains(where:{ !$0.clean }) else { throw CaptureError.rendering }
            try summary("flag",race)
            try capture("flag")
            let start = ProcessInfo.processInfo.systemUptime
            for i in 0..<1800 where s.raceEvent?.entrants.contains(where: { $0.finish == nil }) == true {
                s.tick(start+Double(i)/60,pollPad:false)
            }
            try capture("classified")
            guard let settled = s.raceEvent, !RaceOrder(s,race:settled).provisional else { throw CaptureError.rendering }
            try summary("classified",settled)
            let wheel = WheelMenuInput()
            wheel.use(vendor:0x346e,product:5,storage:nil)
            var stamp = start+31
            @MainActor func send(_ pad: PadState, fromWheel: Bool = false) {
                s.handlePad(pad,time:stamp,dt:1/60,wheelConfirm:fromWheel)
                stamp += 0.2
            }
            @MainActor func hat(_ position: Int) {
                for value in [position,8] {
                    wheel.receive(page:1,usage:0x39,value:value,minimum:0,maximum:7,now:stamp)
                    send(wheel.nextFrame(now:stamp),fromWheel:true)
                }
            }
            var left = PadState()
            left.x = -1
            for i in [1,0,2] {
                send(left)
                send(PadState())
                guard s.reviewedLap == i, s.selectedEventAction == .restart else { throw CaptureError.rendering }
                if i < 2 { try capture("lap"+String(i+1)) }
            }
            hat(2)
            guard s.reviewedLap == 0 else { throw CaptureError.rendering }
            hat(6)
            guard s.reviewedLap == 2 else { throw CaptureError.rendering }
            print("Pad and wheel lap selection wrapped both ways")
            // Synthetic relay standings exercise the maximum roster, ties,
            // timed lap deficits, DNF and a non-host viewer.
            s.eventMode = .online
            s.online.seats = Array(0..<8)
            s.online.seat = 4
            s.online.phase = .complete
            s.raceEvent = SprintRace(s.course.lap,withRivals:false,format:.minutes(1))
            s.raceEvent?.time = finish
            s.raceEvent?.playerFinish = finish
            for seat in 0..<8 {
                let laps: Float = seat < 6 ? 3 : 2
                let time = seat == 7 ? nil : finish+Float(max(seat,1)-4)*0.578
                s.online.results[seat] = OnlineFinish(distance:s.track.length*laps,time:time)
            }
            s.selectedEventAction = .lobby
            s.nav.wheelHints = true
            try capture("room")
            s.eventMode = .race
            s.raceEvent = settled
            s.selectedEventAction = .restart
            hat(4)
            guard s.selectedEventAction == .garage else { throw CaptureError.rendering }
            for value in [1,0] {
                wheel.receive(page:9,usage:1,value:value,minimum:0,maximum:1,now:stamp)
                send(wheel.nextFrame(now:stamp),fromWheel:true)
            }
            guard s.menu.last == .vehicles, s.eventMode == .race, s.eventTrack == .kart(.hindmarsh),
                  s.raceFormat == .laps(3) else { throw CaptureError.rendering }
            // ImageRenderer does not install the garage's preference targets.
            // Lay out the actual view before delivering a controller press.
            _ = NSApplication.shared
            let host = NSHostingView(rootView:Dashboard(session:s).frame(width:3840,height:2160))
            host.frame = CGRect(x:0,y:0,width:3840,height:2160)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.08))
            host.layoutSubtreeIfNeeded()
            guard s.nav.focus != nil else { throw CaptureError.rendering }
            var select = PadState()
            select.confirm = true
            send(select)
            guard s.menu.isEmpty, s.playing, s.trial.raceLaps.isEmpty, s.drive.laps == 0 else { throw CaptureError.rendering }
            print("Wheel setup and pad confirmation started a fresh P1 race")
            return
        }
        if catalogue {
            s.chooseMode(.race)
            s.pickTrack(.world(.nuriootpa))
            try capture("tracks")
            s.nav.wheelHints = true
            s.filterCircuits(.australia)
            try capture("barossa")
            for (key,choice): (String,EventTrack) in [("pooraka",.world(.pooraka)),("kartmania",.world(.kartmania)),("drift",.deck(.driftCity))] {
                guard s.permitsTrack(choice) else { continue }
                s.browseSite(choice)
                guard s.eventTrack == choice else { throw CaptureError.rendering }
                try capture(key)
            }
            s.pickTrack(.layout(.monartoD))
            s.reverseGrid = true
            try capture("monarto")
            s.browseSite(.kart(.hindmarsh))
            try capture("p1")
            return
        }
        if layout {
            s.chooseMode(.race)
            for route in KartLayout.allCases {
                s.pickTrack(.layout(route))
                s.reverseGrid = route == .monartoD
                try capture(String(describing:route))
            }
            return
        }
        if room {
            s.openOnlineMenu()
            let m = s.online
            try capture("online")
            m.panel = .join
            s.nav.wheelHints = true
            try capture("join")
            m.panel = .server
            try capture("server")
            let code = RoomCode("B23X-8W7V-MHR9")!
            let invite = RaceInvite(code:code,server:"https://grid.example.org")!
            s.nav.wheelHints = false
            m.panel = .invite(invite)
            try capture("invite")
            m.panel = .main
            m.host = true
            m.phase = .lobby
            m.invite = invite
            m.code = code
            m.seats = [0,1,3,6]
            s.saveOnlineGrid()
            try capture("host")
            m.host = false
            m.seat = 3
            m.seats = Array(0..<8)
            try capture("guest")
            return
        }
        if padOnly {
            s.source = .gamepad
            s.stickResponse = .circuit
            s.menu.append(.settings)
            try capture("settings")
            s.settings = true
            try capture("gamepad")
            return
        }
        if !rigOnly { try capture("home") }
        s.menu.append(.settings)
        if !rigOnly { try capture("settings") }
        s.source = .usb
        s.nav.wheelHints = true
        s.settings = true
        try capture("bindings")
        s.tuningWheel = true
        s.usb.feedback.selectProfile(.column)
        try capture("steering")
        if rigOnly {
            s.usb.feedback.selectProfile(.classic)
            s.reading = s.calibratedWheelControls(Controls(steering:-0.51,gas:0.19,brake:0.47))
            try capture("classic")
            s.source = .gamepad
            s.tuningWheel = false
            s.nav.wheelHints = false
            s.reading = Controls(steering:-0.51,gas:0.19,brake:0.47)
            s.deviceLabel = "Xbox Wireless Controller"
            try capture("pad")
            s.source = .keyboard
            try capture("keys")
            return
        }
        s.settings = false
        s.nav.wheelHints = false
        s.source = .keyboard
        s.menuBack()
        s.chooseMode(.race)
        s.pickTrack(.world(.nuriootpa))
        try capture("tracks")
        s.enterGarage()
        try capture("garage")
        s.startEvent()
        s.pauseMenu()
        try capture("pause")
        s.leaveEvent()
        try capture("again")
    }
}
