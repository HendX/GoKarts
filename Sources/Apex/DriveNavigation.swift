import RacingCore
import Foundation

enum DrivePanel { case options, track, bend, tools, car, lapTimes }

extension Session {
    static func onGrid(storage: UserDefaults? = nil) -> Session {
        let s = Session(learn:true,storage:storage)
        s.setMode(true)
        s.pause()
        s.trial.choose(.solo)
        return s
    }

    var onTrack: Bool {
        if let lab {
            switch lab.page {
            case .prepare,.moving: return true
            case .review: return !lab.details
            default: return false
            }
        }
        return driving && !showData && !(drill?.ended == true && cornerDetails)
    }
    var running: Bool { lab?.active ?? playing }
    var needsPlayActivity: Bool {
        guard running, menu.isEmpty, !settings, panel == nil, !finished else { return false }
        return eventMode != .online || (online.phase == .racing && !online.sentFinish)
    }
    var finished: Bool { lab.map { $0.page == .review } ?? (drill?.ended == true) }
    var inProgress: Bool { lab.map { $0.page == .moving } ?? ((drill?.time ?? drive.elapsed) > 0 || drive.laps > 0) }
    var drivingScene: Scene {
        var view = lab?.scene ?? scene
        if lab == nil && driving {
            view.timingScreenData = TimingScreenData(drive,trial)
            if let race = raceEvent, eventMode == .race, second == nil {
                view.timingScreenData.update(race,position:race.position(playerDistance:playerDistance),
                                             qualifying:meeting?.qualifying == true,driver:drive)
            }
            view.lapElapsed = drive.awaitingTimingLine ? 0 : drive.elapsed
            view.emission = WheelEmission(drive)
            sampleKarts(&view,local:drive,other:second?.drive)
        }
        if let identity, eventMode == .race || eventMode == .trial { view.wear(identity) }
        if eventMode == .online {
            view.driverNumber = 27+online.seat
            view.driverPaint = rgb(OnlineRace.paints[online.seat])
        }
        view.nightLighting = nightLighting
        view.steadyView = steadyView
        view.driverLens = driverLens
        view.startLights = raceEvent?.startLights
        if !view.trackside {
            view.rearSide = rearSide
            view.rearAim = rearAim
            view.rearTurn = steadyView || view.camera.framesHUD ? (lookingBack ? 1 : 0) : rearTurn
            view.lookingBack = view.rearTurn >= 0.5
        }
        return view
    }

    func changeDiscipline(formula: Bool) {
        panel = nil
        pause()
        if formula {
            if lab == nil { openLab() }
        } else {
            closeLab()
            if let saved = kartBeforeGP {
                kartBeforeGP = nil
                select(vehicle:saved.1,circuit:saved.0)
                camera = saved.2
            }
            if !driving { setMode(true); pause() }
            if drill?.mode == .pedals { startDrill(corner,mode:.manual) }
            showData = false
        }
    }
    func toggleDrive() {
        if running { pause(); return }
        if finished { retryDrive(); return }
        if let lab {
            if lab.page == .moving { lab.active = true } else { lab.start() }
        } else { playPause() }
    }
    func retryDrive() {
        if eventMode == .trial || eventMode?.isRace == true { restartEvent(); return }
        pause()
        if let lab { lab.start(); return }
        reset()
        playing = true
    }
    func back() {
        if panel != nil { panel = nil; return }
        pause()
        if let lab {
            if lab.details { lab.details = false }
            else if lab.page != .prepare && lab.page != .moving { lab.reset() }
            else if lab.run.isDemo { lab.reset() }
            return
        }
        if cornerDetails { cornerDetails = false; return }
        if showData { showData = false; return }
        if !driving {
            if vehicle == .formula { select(vehicle:other) }
            setMode(true)
            pause()
            camera = .chase
            return
        }
        if drill?.ended == true { endDrill() }
    }
    func viewDetails() {
        pause()
        if let lab { lab.details = true }
        else if drill != nil { cornerDetails = true }
        else { showData = true }
    }
    func openPanel(_ page: DrivePanel) {
        guard page != .tools || features.practice else { return }
        pause()
        panel = page
    }
    func chooseRaceCircuit(_ race: GrandPrix) {
        guard permitsTrack(.gp(race)) else { return }
        pause()
        if track.grandPrix == nil { kartBeforeGP = (track,vehicle,camera) }
        closeLab()
        drill = nil
        study = nil
        practice = nil
        repeatCorner = nil
        if race.isStreet { adelaideTerrain.load() }
        course = Course(race,setup:retainedLab?.setup ?? FormulaSetup(),conditions:eventConditions,terrain:race.isStreet ? adelaideTerrain.grid : nil)
        driving = true
        showData = false
        clock = 0
        camera = .driver
        resetDrive()
        panel = nil
    }
    func reversePracticeCircuit() {
        guard features.researchAccess, EventTrack.model(track).allowsReverse else { return }
        if let gp = track.grandPrix {
            let next = track.reversed()
            course = Course(formula:next,setup:retainedLab?.setup ?? FormulaSetup())
            if eventTrack == .gp(gp) { reverseGrid = next.isReversed }
            resetDrive()
        } else {
            let next: Circuit
            if let layout = track.kartLayout, track.venue == .monarto {
                next = Circuit(kartLayout:layout,anticlockwise:!track.anticlockwise)
            } else { next = track.reversed() }
            select(vehicle:vehicle,circuit:next)
            reverseGrid = next.isReversed || next.anticlockwise
        }
        panel = nil
    }

    func chooseWorldCircuit(_ world: WorldCircuit) {
        guard permitsTrack(.world(world)) else { return }
        pickTrack(.world(world))
        reverseGrid = false
        select(vehicle:world.kart,circuit:previewCircuit)
        panel = nil
    }

    func chooseKartTrack(_ venue: Venue, layout: KartLayout? = nil, deck: DeckRoute? = nil, anticlockwise: Bool = false) {
        if !track.isReversed && track.worldCircuit == nil && track.grandPrix == nil && track.venue == venue && track.deckRoute == (deck ?? venue.deckRoutes.first) && track.kartLayout == (layout ?? venue.kartLayouts.first) && track.anticlockwise == anticlockwise {
            panel = nil
            return
        }
        if drill != nil { endDrill() }
        select(venue,layout:layout,deck:deck,anticlockwise:anticlockwise)
        panel = nil
    }
}
