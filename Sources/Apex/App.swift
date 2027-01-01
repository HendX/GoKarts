import SwiftUI
import ImageIO
import simd
import RacingCore

@main
enum Launcher {
    @MainActor static func main() throws {
        // Packaged consumer launches cannot enter review, replay or preview factories.
        if Bundle.main.bundleURL.pathExtension == "app" && !CommandLine.arguments.contains("--p1-benchmark") {
            Apex.main()
            return
        }
        if CommandLine.arguments.contains("--p1-benchmark") { P1Benchmark().report() }
        else if CommandLine.arguments.contains("--kart-performance") { KartPerformance.report() }
        else if let i = CommandLine.arguments.firstIndex(of:"--p1-accuracy") {
            do { try P1Accuracy().report(surveyFile:CommandLine.arguments.dropFirst(i+1).first) }
            catch { FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8)); exit(1) }
        }
        else if let i = CommandLine.arguments.firstIndex(of:"--line-check") {
            do { try LineComparison.report(Array(CommandLine.arguments.dropFirst(i+1))) }
            catch { FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8)); exit(1) }
        }
        else if let i = CommandLine.arguments.firstIndex(of:"--track-accuracy") {
            let args = CommandLine.arguments.dropFirst(i+1)
            do { try P1Accuracy.trackReport(args.first ?? "",surveyFile:args.dropFirst().first) }
            catch { FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8)); exit(1) }
        }
        else if let i = CommandLine.arguments.firstIndex(of:"--port-elliot-kart-review"),
                let folder = CommandLine.arguments.dropFirst(i+1).first {
            try KartAssetReview.run(in:URL(fileURLWithPath:folder,isDirectory:true))
        }
        else if let i = CommandLine.arguments.firstIndex(of:"--paddock-review"),
                let path = CommandLine.arguments.dropFirst(i+1).first {
            let folder = URL(fileURLWithPath:path,isDirectory:true)
            let circuits: [(String,Circuit,Vehicle)] = [
                ("Rental",Circuit(.auscarts),.four), ("Electric",Circuit(.hindmarsh),.electric),
                ("Sprint",Circuit(world:.nuriootpa),.two), ("RT8",Circuit(kartLayout:.bendGP),.rt8)
            ]
            for (name,track,vehicle) in circuits {
                try autoreleasepool { try KartAssetReview.run(in:folder.appendingPathComponent(name),track:track,vehicle:vehicle) }
            }
        }
        else if let i = CommandLine.arguments.firstIndex(of:"--metal-review"), let path = CommandLine.arguments.dropFirst(i+1).first {
            try GraphicsReview.run(URL(fileURLWithPath:path,isDirectory:true),metal:true)
        }
        else if let i = CommandLine.arguments.firstIndex(of:"--indoor-review"), let path = CommandLine.arguments.dropFirst(i+1).first {
            try GraphicsReview.run(URL(fileURLWithPath:path,isDirectory:true),metal:CommandLine.arguments.contains("--gpu"),indoor:true)
        }
        else if let i = CommandLine.arguments.firstIndex(of:"--graphics-review"), let path = CommandLine.arguments.dropFirst(i+1).first {
            try GraphicsReview.run(URL(fileURLWithPath:path,isDirectory:true))
        }
        else if CommandLine.arguments.contains("--preview-timing") { try previews(90..<93) }
        else if CommandLine.arguments.contains("--preview-venues") { try previews(80..<90) }
        else if CommandLine.arguments.contains("--preview-catalogue") { try previews(77..<80) }
        else if CommandLine.arguments.contains("--preview-uk") { try previews(74..<77) }
        else if CommandLine.arguments.contains("--preview") { try previews() }
        else if CommandLine.arguments.contains("--formula-replay") { try exportReplay(formula:true) }
        else if CommandLine.arguments.contains("--corner-replay") { try exportReplay(corner:true) }
        else if CommandLine.arguments.contains("--lean-replay") { try exportReplay(lean:true) }
        else if CommandLine.arguments.contains("--replay") {
            try exportReplay()
            try exportReplay(posture:true)
            try exportReplay(lean:true)
            try exportReplay(corner:true)
        }
        else { Apex.main() }
    }
}

struct Apex: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var playActivity = PlayActivity()
    @State private var session = Session.mainMenu(storage:.standard,features:
        Bundle.main.object(forInfoDictionaryKey:"EmuInternalCircuitReview") as? Bool == true
            ? GameFeatures(edition:.circuitPreview) : .shipping)
    @State private var showingIntro = true
    @State private var secondWindow = SecondPlayerWindow()
    var body: some SwiftUI.Scene {
        Window("Emu Karts",id:"main") {
            LaunchMenu(session:session,showingTitle:$showingIntro) {
                Dashboard(session:session)
            }
                .frame(minWidth:1000,minHeight:700)
                .preferredColorScheme(.dark)
                .background(FrameClock(session:session))
                .task { await ClubStore.shared.activate() }
                .onChange(of:ClubStore.shared.equipped) { _,look in session.identity = look }
                .onAppear { session.begin(); NSApp.activate(ignoringOtherApps:true) }
                .onChange(of:scenePhase == .active && session.needsPlayActivity,initial:true) { _,active in
                    playActivity.setActive(active)
                }
                .onOpenURL { url in
                    if let invite = RaceInvite(url:url) { session.offerRaceInvite(invite) }
                }
                .alert(item:$session.switchRoomInvite) { invite in
                    Alert(title:Text("Leave this session and join room "+invite.code.label+"?"),
                          message:Text(verbatim:invite.server),
                          primaryButton:.default(Text("Join room")) { session.joinRaceInvite(invite) },
                          secondaryButton:.cancel())
                }
                .onReceive(NotificationCenter.default.publisher(for:NSApplication.willResignActiveNotification)) { _ in
                    session.history.record("Application lost focus")
                    session.usb.menuButtons.discardPending()
                    playActivity.setActive(false)
                    if session.eventMode != nil && session.running && session.menu.isEmpty { session.pauseMenu() } else if session.eventMode != .online { session.pause() }
                    session.usb.feedback.suspend()
                }
                .onReceive(NotificationCenter.default.publisher(for:NSApplication.willTerminateNotification)) { _ in
                    playActivity.setActive(false)
                    session.stopPadRumble()
                    session.usb.feedback.suspend("app quitting")
                }
                .onChange(of:session.second != nil) { _,active in
                    if active { secondWindow.present(session) } else { secondWindow.dismiss() }
                }
                .onChange(of:session.menu.isEmpty) { _,driving in
                    if driving && session.second != nil { secondWindow.present(session) }
                }
                .onDisappear {
                    playActivity.setActive(false)
                    secondWindow.dismiss()
                    if session.eventMode == .online { session.leaveEvent() }
                    session.pause(); session.usb.feedback.suspend("window closed")
                }
        }
        .commands {
            CommandGroup(after:.help) {
                Button("Copy Diagnostics") { session.copyDiagnostics() }
                    .keyboardShortcut("c",modifiers:[.command,.option])
            }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width:1320,height:865)
        .windowResizability(.contentMinSize)
    }
}

@MainActor func previews(_ frames: Range<Int> = 0..<80) throws {
    var s = Session()
    for i in frames {
        switch i {
        case 90:
            s = Session.mainMenu(storage:nil)
            s.chooseMode(.trial); s.enterGarage(); s.startEvent()
            s.camera = .driver
            let lap = s.course.lap
            // Populate the display by driving through the real timing gates.
            for _ in 0..<36000 {
                let p = s.drive.pose
                let aim = lap.pose(at:p.station+2.4).point-p.point
                let steer = -atan(2*lap.vehicle.wheelbase*dot(aim,left(p.forward))/max(1,length_squared(aim)))/0.46
                let speed = Float(6.5)+Float(s.drive.laps%6)*0.28
                s.advanceDrive(1/60,Controls(steering:steer,gas:p.speed < speed ? 1 : 0),digital:false)
                if s.drive.laps >= 10 && s.trial.splits.count == 1 { break }
            }
            s.selectGhost(.personal)
            s.drive.carContact(displacement:.zero,impulse:.zero,closing:1)
        case 91: s.pauseMenu()
        case 92: s.performEventAction(.ghosts)
        case 80...87:
            s = Session.mainMenu(storage:nil)
            s.chooseMode(.trial)
            s.circuitLab = true
            s.pickTrack(.world([WorldCircuit.bahrain,.wackersdorf,.leMans,.granja][(i-80)%4]))
            if i>=84 {
                s.enterGarage(); s.startEvent(); s.camera = .driver; s.guide = false
                s.drive = Drive(rolling:s.course.lap,at:s.track.length-29)
            }
        case 88...89:
            s = Session.mainMenu(storage:nil)
            s.chooseMode(.trial); s.pickTrack(.kart(.hindmarsh)); s.enterGarage()
            if i == 88 {
                s.startEvent(); s.camera = .driver; s.guide = false
                s.drive = Drive(rolling:s.course.lap,at:s.track.corners[6].start)
            }
        case 77...79:
            s = Session.mainMenu(storage:nil)
            s.chooseMode(.race)
            s.circuitLab = true
            s.pickTrack(.world(.genk))
            s.reverseGrid = true
            if i > 77 {
                s.raceFormat = i == 78 ? .minutes(5) : .laps(1)
                s.enterGarage()
            }
            if i == 78 {
                s.chooseWeather(.wet)
                s.eventConditions.timeOfDay = .dusk
            }
            if i == 79 {
                s.startEvent()
                let lap = s.course.lap
                for _ in 0..<9000 where s.menu.isEmpty {
                    let p = s.drive.pose
                    let target = lap.pose(at:p.station+max(3.3,p.speed*0.27))
                    let d = target.point-p.point
                    let angle = atan(2*lap.vehicle.wheelbase*dot(d,left(p.forward))/max(1,length_squared(d)))
                    let error = target.speed*0.88-p.speed
                    s.advanceDrive(1/60,Controls(steering:-angle/0.46,gas:clamp(0.2+error),brake:clamp(-error-0.22)),digital:false)
                }
            }
        case 74...76:
            s = Session.mainMenu(storage:nil)
            let route: DeckRoute = i == 74 ? .combined : i == 75 ? .wandsworth : .warrington
            s.chooseMode(.trial)
            s.circuitLab = true
            s.pickTrack(.deck(route))
            if i != 74 {
                s.enterGarage(); s.startEvent()
                s.drive = Drive(rolling:s.course.lap,at:i == 75 ? s.track.length-7 : 390)
                s.trial.choose(.solo)
                s.camera = i == 75 ? .driver : .chase
                s.guide = false
            }
        case 73:
            s.pauseMenu(); s.performEventAction(.assists)
        case 72:
            s = Session.mainMenu(storage:nil)
            s.chooseMode(.trial); s.pickTrack(.kart(.hindmarsh)); s.enterGarage(); s.startEvent()
            s.camera = .driver; s.guide = true; s.trial.choose(.solo)
            s.advanceDrive(0.8,Controls(gas:0.65),digital:false)
            s.advanceDrive(0.2,Controls(steering:0.30,gas:0.65),digital:false)
        case 70:
            s = Session.mainMenu(storage:nil)
            s.circuitLab = true
            s.chooseMode(.trial); s.pickTrack(.deck(.driftCity))
        case 71: s.enterGarage()
        case 63: s = Session.mainMenu(storage:nil)
        case 64: s.chooseMode(.trial); s.pickTrack(.layout(.bendGP))
        case 65: s.enterGarage()
        case 66: s.startEvent(); s.pauseMenu()
        case 67: s.leaveEvent(); s.chooseMode(.race); s.enterGarage(); s.startEvent()
        case 69:
            s = Session.onGrid()
            s.select(.monarto,vehicle:.two,layout:.monartoA)
            s.eventMode = .trial
            s.restartEvent()
            s.camera = .map
        case 68: s.advanceDrive(3,Controls(),digital:false); s.advanceDrive(0.04,Controls(gas:1),digital:false)
        case 1: s.channel = .brake; s.camera = .high; s.seek(77)
        case 2: s.select(.hindmarsh,vehicle:.electric); s.camera = .chase; s.seek(11)
        case 3: s.select(vehicle:.formula); s.camera = .driver; s.seek(26)
        case 4: s.select(.monarto,vehicle:.two); s.camera = .map; s.setMode(true)
        case 5...8:
            s.setMode(false)
            s.select(.monarto,vehicle:.four,versus:.formula)
            s.startLesson(Topic.allCases[i-5],turn:s.track.corners[0])
        case 9:
            s.setMode(false)
            s.select(.hindmarsh,vehicle:.electric,versus:.formula)
            s.camera = .map
            s.guide = false
            s.compare = false
            s.seek(0)
        case 10:
            s.camera = .chase
            s.seek(-10)
            s.playing = true
        case 11:
            s.startLesson(.line,turn:s.track.corners[5])
        case 12:
            s.startLesson(.line,turn:s.track.corners[0])
        case 13:
            s.startLesson(.line,turn:s.track.corners[12])
            s.sameKart = true
        case 14:
            s.sameKart = false
            s.startLesson(.line,turn:s.track.corners[0])
            s.scrubLesson(0)
        case 15:
            let run = s.study!
            s.scrubLesson((run.turn.start-run.start)/(run.end-run.start))
        case 16:
            s.lineCameras = true
        case 17:
            s.lineCameras = false
            s.sameKart = true
            s.startLesson(.line,turn:s.track.corners[12])
        case 18...21:
            if i == 18 {
                s.setMode(true)
                s.camera = .chase
                s.guide = false
            }
            if i == 19 { s.camera = .driver }
            if i == 20 { s.camera = .chase; s.guide = true }
            if i == 21 { s.reset(); s.guide = false }
            let frames = [210,270,2700,0][i-18]
            for _ in 0..<frames {
                if s.drive.laps > 0 { break }
                let p = s.pose, d = s.course.lap.pose(at:p.station+3.5).point-p.point
                let curve = 2*dot(left(p.forward),d)/max(1,length_squared(d))
                let steer = -atan(curve*s.vehicle.wheelbase)/0.46
                s.advanceDrive(1/60,Controls(steering:steer,gas:p.speed < 7.7 ? 1 : 0),digital:false)
            }
        case 22...24:
            if i == 22 {
                s.startPractice()
                s.freezeApex()
                s.practice?.pointer = 1
                s.advance(0.6)
            } else if i == 23 {
                s.practice?.camera = .chase
                s.practice?.advance(1,-0.25)
            } else {
                s.setMode(true)
                s.showData = true
            }
        case 25,26:
            if i == 25 {
                s.startPractice()
                s.jump(s.track.corners[3])
                s.showLeanExample()
                for _ in 0..<38 { s.advance(0.1) }
            } else {
                s.jump(s.track.corners[0])
                s.freezeApex()
            }
        case 27,28:
            let apex = s.course.lap.time(at:s.course.apex(s.track.corners[0]))
            s.playing = true
            s.practice?.pointer = 1
            s.clock = apex - (i == 27 ? 0.55 : 0.29)
            for _ in 0..<36 { s.advance(1/60) }
        case 29...35:
            if i == 29 {
                s.startDrill(s.track.corners[0],mode:.manual)
                s.guide = true
            } else if i == 30 || i == 31 {
                s.playing = true
                for _ in 0..<(i == 30 ? 85 : 600) {
                    if !s.playing { break }
                    replayCornerInputs(s)
                }
                if i == 31 { s.viewDetails() }
            } else if i == 32 {
                s.startDrill(s.track.corners[3],mode:.manual)
                s.playing = true
                for _ in 0..<600 {
                    if !s.playing { break }
                    s.advanceDrive(1/60,Controls(steering:s.pose.station >= s.corner.start ? 1 : 0,gas:1),digital:true)
                }
            } else if i == 33 { s.reset() }
            else if i == 34 { s.endDrill() }
            else { s.startLesson(.line,turn:s.track.corners[0]) }
        case 36...42:
            if i == 36 { s = Session.onGrid(); s.openLab() }
            if let lab = s.lab {
                switch i {
                case 37:
                    lab.start()
                    for _ in 0..<355 { lab.advance(1/120,input:lab.run.target,keyboard:false) }
                case 38:
                    while lab.active { lab.advance(1/120,input:lab.run.target,keyboard:false) }
                    lab.details = true
                case 39: lab.details = false
                case 40: lab.reset(); lab.page = .xbox
                case 41: lab.page = .programme
                case 42: lab.page = .comparison
                default: break
                }
            }
        case 43: s = Session.onGrid()
        case 44: s.openPanel(.options)
        case 45: s.panel = nil; s.toggleDrive(); s.advanceDrive(1.6,Controls(gas:1),digital:true)
        case 46: s.pause(); s.openPanel(.track)
        case 47: s.panel = nil; s.startDrill(s.track.corners[0])
        case 48: s.openLab(); s.lab?.start(.reference)
        case 49: s.back(); s.openPanel(.car)
        case 50: s.openPanel(.tools)
        case 51: s.panel = nil; s.menu = [.settings,.display]
        case 54:
            if let lab = s.lab {
                var alt = lab.setup
                alt[.rearWing] = 15
                lab.applyCar(lab.setup,spare:alt,slotB:false)
            }
        case 55:
            s.panel = nil
            if let lab = s.lab {
                lab.start()
                while lab.active { lab.advance(1/120,input:lab.run.target,keyboard:false) }
                lab.details = true
                lab.showTyres = true
            }
        case 59...62:
            s = Session.onGrid()
            let layout: KartLayout = i < 61 ? .bendGP : .monartoA
            s.chooseKartTrack(layout.venue,layout:layout)
            s.setMode(false)
            s.camera = i.isMultiple(of:2) ? .map : .chase
            s.guide = false
            s.compare = false
            s.seek(-8)
        case 56...58:
            s = Session.onGrid()
            s.chooseWorldCircuit([.pooraka,.portElliot,.nuriootpa][i-56])
        case 53: s.changeDiscipline(formula:true); s.openPanel(.car)
        case 52:
            s = Session.onGrid()
            s.toggleDrive()
            s.advanceDrive(1.6,Controls(gas:1),digital:true)
            s.advanceDrive(0.24,Controls(brake:1),digital:true)
            s.advanceDrive(0.25,Controls(steering:-1,brake:1),digital:true)
        default: break
        }
        if i==88 || i==89 {
            var scene = Scene(course:s.course,pose:i==88 ? s.drive.pose : s.course.lap.pose(at:0),
                              camera:i==88 ? .driver : .chase,guide:false,compare:false,motion:Motion())
            scene.showroom = i==89
            let still = NSBitmapImageRep(cgImage:scene.preview(1600,960))
            let name = i==88 ? "p1-driver" : "p1-kart"
            try still.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/"+name+".png"))
        }
        let size = i == 4 || i == 8 || i == 11 || (14...17).contains(i) || i == 21 || (23...28).contains(i) || (32...35).contains(i) || (38...40).contains(i) || (43...47).contains(i) || i >= 49 ? CGSize(width:1000,height:700) : CGSize(width:1320,height:865)
        let view = Dashboard(session:s,preview:true,previewGroup:i == 53 ? .suspension : nil,previewTest:i == 54).frame(width:size.width,height:size.height).preferredColorScheme(.dark)
        let renderer = ImageRenderer(content:view)
        renderer.proposedSize = ProposedViewSize(size)
        let rep = NSBitmapImageRep(cgImage:renderer.cgImage!)
        try rep.representation(using:.png,properties:[:])!.write(to: URL(fileURLWithPath:".build/demo-\(i).png"))
    }
}

@MainActor private func replayCornerInputs(_ s: Session) {
    guard let input = s.drill?.benchmarkInput(for:s.drive) else { return }
    s.advanceDrive(1/60,input,digital:false)
}

@MainActor func exportReplay(posture: Bool = false, lean: Bool = false, corner: Bool = false, formula: Bool = false) throws {
    let url = URL(fileURLWithPath:formula ? "dist/Formula-Lab.gif" : corner ? "dist/Corner-Practice.gif" : lean ? "dist/Lean-Practice.gif" : posture ? "dist/Body-position.gif" : "dist/Summit.gif") as CFURL
    let frames = formula ? 145 : lean ? 105 : posture ? 88 : 90
    guard let gif = CGImageDestinationCreateWithURL(url,"com.compuserve.gif" as CFString,frames,nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    CGImageDestinationSetProperties(gif,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
    let s = Session(learn:lean || corner)
    if formula { s.openLab() } else if corner {
        s.startDrill(s.track.corners[0],mode:.manual)
    } else if lean {
        s.startPractice()
        s.showLeanExample()
    } else if posture {
        s.startLesson(.body)
        s.playPause()
    } else {
        s.rate = 0.5
        s.seek(48)
        s.playing = true
    }
    let delay: Float = formula ? 0.14 : lean || corner ? 0.10 : 0.08
    let settings = [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:delay]] as CFDictionary
    for i in 0..<frames {
        if lean && i == 55 {
            s.reset()
            s.clock = s.course.lap.time(at:s.course.apex(s.track.corners[0]))-1.3
        }
        if lean && i >= 55 {
            s.practice?.pointer = s.scene.lean?.cue == .shift ? 1 : 0
        }
        if formula && i == 12 { s.lab?.start() }
        if corner && i == 14 { s.playPause() }
        if !corner && !lean && !posture && i == 41 { s.camera = .high }
        autoreleasepool {
            let view = Dashboard(session:s,preview:true).frame(width:1160,height:788).preferredColorScheme(.dark)
            let renderer = ImageRenderer(content:view)
            renderer.scale = 0.8
            CGImageDestinationAddImage(gif,renderer.cgImage!,settings)
        }
        if formula, let lab = s.lab {
            for _ in 0..<17 where lab.active {
                lab.advance(1/120,input:lab.run.target,keyboard:false)
            }
        } else if corner {
            for _ in 0..<6 where s.playing { replayCornerInputs(s) }
        } else { s.advance(delay) }
    }
    guard CGImageDestinationFinalize(gif) else { throw CocoaError(.fileWriteUnknown) }
}
