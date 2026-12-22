import Foundation
import RacingCore

enum GameMode: String, CaseIterable, Codable {
    case trial = "Time Trial", race = "Race", duel = "Two-player race", online = "Online race", practice = "Practice"
    var isRace: Bool { self == .race || self == .duel || self == .online }
}
enum GamePage { case home, online, tracks, clubRecords, vehicles, kartSetup, pause, settings, assists, ghosts, finish }

enum EventMenuAction: String {
    case resume = "Resume", settings = "Settings", assists = "Assists", tools = "Practice tools", drills = "Formula drills"
    case ghosts = "Choose ghost"
    case restart = "Restart", lobby = "Return to lobby", exit = "Exit to main menu"

    var icon: String {
        switch self {
        case .resume: return "play.fill"
        case .assists: return "steeringwheel"
        case .settings: return "slider.horizontal.3"
        case .ghosts: return "timer"
        case .tools: return "steeringwheel"
        case .drills: return "flag.2.crossed"
        case .restart: return "arrow.counterclockwise"
        case .exit: return "rectangle.portrait.and.arrow.right"
        case .lobby: return "person.3"
        }
    }
}

enum EventTrack: Hashable {
    case kart(Venue), layout(KartLayout), deck(DeckRoute), world(WorldCircuit), gp(GrandPrix)
    static let all: [Self] = [.kart(.hindmarsh),.kart(.auscarts),.kart(.fortWayne),.kart(.indoor),.kart(.outdoor),.kart(.saltpan)]
        + KartLayout.allCases.map(Self.layout) + DeckRoute.allCases.map(Self.deck) + WorldCircuit.allCases.map(Self.world) + GrandPrix.allCases.map(Self.gp)
    var name: String {
        switch self {
        case .world(let circuit): return circuit.rawValue
        case .deck(let route): return route.name
        case .kart(let venue): return venue.rawValue
        case .layout(let layout): return layout.venue.rawValue+" · "+layout.rawValue
        case .gp(let gp): return gp.rawValue
        }
    }
    static let sites = all.filter { item in
        if case .deck(let route) = item { return route == route.venue.deckRoutes.first }
        if case .layout(let route) = item { return route == route.venue.kartLayouts.first }
        return true
    }
    var siteName: String { if case .deck(let route) = self { return route.venue.rawValue }; if case .layout(let route) = self { return route.venue.rawValue }; return name }
    var isMonarto: Bool { if case .layout(let k) = self { return k.venue == .monarto }; return false }
    var hasTerrain: Bool { if self == .world(.nuriootpa) { return true }; if case .layout = self { return true }; if case .gp(let race) = self { return race.isStreet }; return false }
    var isGP: Bool { if case .gp = self { return true }; return false }
    var recommended: Vehicle {
        if case .world(let site) = self { return site.kart }
        if case .deck(let route) = self { return route == .edmonton ? .four : .electric }
        if isGP { return .formula }
        if isMonarto { return .two }
        if case .layout = self { return .rt8 }
        return self == .kart(.hindmarsh) || self == .kart(.indoor) ? .electric : .four
    }
    var environment: String {
        switch self {
        case .world(let site): return site.indoor ? "Indoor" : "Outdoor"
        case .kart(let venue): return venue.label
        case .deck: return "Indoor"
        case .layout,.gp: return "Outdoor"
        }
    }
    var fleet: String { isGP ? "Formula" : recommended == .electric ? "Electric" : "Petrol" }

    func garageLabel(for vehicle: Vehicle) -> (name: String, detail: String) {
        guard vehicle == .four else { return (vehicle.rawValue,vehicle.category) }
        switch self {
        case .kart(.auscarts): return ("Sodi GT5 R","6.5 hp · 4-stroke")
        case .world(.genk): return ("Sodi RT8","270 cc · 4-stroke")
        case .deck(.edmonton): return ("Petrol rental","200 cc class · 4-stroke")
        case .kart(.fortWayne): return ("Clone 360","4-stroke · Oval")
        default: return ("Petrol rental","8.4 hp · 4-stroke")
        }
    }

    func circuit(reverse: Bool, terrain: TerrainGrid?) -> Circuit {
        var track: Circuit
        switch self {
        case .world(let site): track = Circuit(world:site)
        case .deck(let route): track = Circuit(deckRoute:route)
        case .kart(let venue): track = Circuit(venue)
        case .gp(let gp): track = Circuit(grandPrix:gp)
        case .layout(let layout): track = Circuit(kartLayout:layout,anticlockwise:reverse && isMonarto)
        }
        track.terrain = hasTerrain ? terrain : nil
        return reverse && !isMonarto && self != .world(.nuriootpa) ? track.reversed() : track
    }

}

enum CircuitFilter: String, CaseIterable {
    case all = "All", indoor = "Indoor", outdoor = "Outdoor"
}

struct SavedKartEvent: Codable {
    static let key = "apex.lastKartEvent.v1"
    let mode: GameMode
    let circuitName: String
    let vehicle: Vehicle
    let reversed: Bool
    let conditions: TrackConditions
    let power: ElectricPower
    let format: RaceFormat
    let difficulty: RaceDifficulty

    var circuit: EventTrack? { EventTrack.all.first { !$0.isGP && $0.name == circuitName } }
    var valid: Bool {
        (mode == .race || mode == .trial) && circuit != nil && vehicle != .formula && (1...99).contains(format.amount)
    }
}

extension Session {
    static func mainMenu(storage: UserDefaults?) -> Session {
        let s = onGrid(storage:storage)
        if let raw = storage?.string(forKey:"apex.camera"), let camera = Camera(rawValue:raw) {
            s.preferredCamera = camera
            s.camera = camera
        }
        if let raw = storage?.string(forKey:"apex.input"), let input = Source(rawValue:raw) {
            s.chooseInput(input,persist:false)
        } else if s.usb.hasSavedBindings {
            s.chooseInput(.usb,persist:false)
        }
        if let data = storage?.data(forKey:SavedKartEvent.key),
           let saved = try? PropertyListDecoder().decode(SavedKartEvent.self,from:data), saved.valid {
            s.lastKartEvent = saved
        }
        s.menu = [.home]
        return s
    }
    func selectGhost(_ pace: Pace) {
        trial.choose(pace)
        trial.storage?.set(pace.rawValue,forKey:"apex.trial.ghost")
    }
    func chooseMode(_ mode: GameMode) {
        pause()
        eventMode = mode
        menu = mode == .online ? [.home,.online,.tracks] : [.home,.tracks]
        pickTrack(mode == .online && eventTrack.isGP ? .kart(.hindmarsh) : eventTrack)
    }
    func pickTrack(_ choice: EventTrack) {
        guard !choice.isGP || (formulaTracksEnabled && eventMode != .online) else { return }
        if eventTrack != choice { reverseGrid = false }
        eventTrack = choice
        if choice.hasTerrain { terrainStore.load() }
    }
    func browseSite(_ site: EventTrack) {
        if eventTrack.siteName != site.siteName { pickTrack(site) }
    }
    func filterCircuits(_ filter: CircuitFilter) {
        circuitFilter = filter
        if let first = trackSites.first, !trackSites.contains(where:{ $0.siteName == eventTrack.siteName }) {
            pickTrack(first)
        }
    }

    func driveAgain() {
        guard let saved = lastKartEvent, let circuit = saved.circuit, saved.valid else { return }
        chooseMode(saved.mode)
        circuitFilter = .all
        pickTrack(circuit)
        reverseGrid = saved.reversed && circuit != .world(.nuriootpa)
        selectedVehicle = saved.vehicle
        garageTrack = circuit
        eventConditions = saved.conditions
        if saved.vehicle == .electric { electricPower = saved.power }
        if saved.mode == .race {
            raceFormat = saved.format
            raceDifficulty = saved.difficulty
        }
        enterGarage()
        startEvent()
    }

    private func rememberKartEvent() {
        guard let mode = eventMode, mode == .trial || mode == .race, !eventTrack.isGP, vehicle != .formula else { return }
        let saved = SavedKartEvent(mode:mode,circuitName:eventTrack.name,vehicle:vehicle,reversed:reverseGrid,
                                   conditions:track.conditions,power:track.electricPower,format:raceFormat,difficulty:raceDifficulty)
        lastKartEvent = saved
        if let data = try? PropertyListEncoder().encode(saved) { trial.storage?.set(data,forKey:SavedKartEvent.key) }
    }

    func chooseWeather(_ weather: TrackWeather) {
        guard weather != eventConditions.weather else { return }
        eventConditions.weather = weather
        eventConditions.tyres = weather.recommendedTyres
    }
    func enterGarage() {
        if garageTrack != eventTrack {
            selectedVehicle = eventTrack.recommended
            garageTrack = eventTrack
        }
        prepareVehicle(selectedVehicle)
        menu.append(.vehicles)
    }
    func prepareVehicle(_ v: Vehicle) {
        selectedVehicle = v
        var picked = previewCircuit
        picked.conditions = eventConditions
        picked.electricPower = electricPower
        picked.kartSetup = selectedSetup
        if picked.grandPrix != nil {
            if retainedLab == nil { openLab(); closeLab() }
            course = Course(formula:picked,setup:retainedLab?.setup ?? FormulaSetup())
        } else {
            course = Course(track:picked,v,versus:.formula)
        }
    }
    func startEvent() {
        guard eventMode != .online else { return }
        guard eventMode != .duel || enoughControllers else { return }
        guard !eventTrack.hasTerrain || !terrainStore.loading else { return }
        if eventMode == .duel && source != .gamepad {
            inputBeforeDuel = source
            chooseInput(.gamepad,persist:false)
        }
        pause()
        // A download can finish while the vehicle is on display. Freeze the
        // chosen surface for this entire event, including any restarts.
        if vehicle != selectedVehicle || track.kartSetup != selectedSetup || (vehicle == .electric && track.electricPower != electricPower) || (!track.venue.isIndoor && track.conditions != eventConditions) || (eventTrack.hasTerrain && track.terrain == nil && terrainStore.grid != nil) { prepareVehicle(selectedVehicle) }
        lab = nil; drill = nil; study = nil; practice = nil; repeatCorner = nil
        showData = false; cornerDetails = false; driving = true; panel = nil
        camera = preferredCamera ?? (selectedVehicle == .formula ? .driver : .chase)
        fieldSeed = UInt64.random(in:UInt64.min...UInt64.max)
        restartEvent()
        rememberKartEvent()
    }
    func applyElectricPower(_ power: ElectricPower) {
        electricPower = power
        guard menu.contains(.pause), vehicle == .electric, track.electricPower != power else { return }
        var circuit = track
        circuit.electricPower = power
        course = Course(track:circuit,.electric,versus:other)
        restartEvent()
        rememberKartEvent()
    }

    func restartEvent() {
        guard eventMode != .online else { return }
        if eventMode == .practice {
            menu = []
            retryDrive()
            return
        }
        pause()
        raceEvent = eventMode?.isRace == true ? SprintRace(course.lap,withRivals:eventMode != .duel,format:raceFormat,difficulty:raceDifficulty,seed:fieldSeed,setup:retainedLab?.setup ?? FormulaSetup(),damage:formulaDamage) : nil
        resetDrive(gridPosition:raceEvent?.entrants.count)
        if eventMode == .trial, let saved = trial.storage?.string(forKey:"apex.trial.ghost"), let pace = Pace(rawValue:saved) {
            trial.choose(pace)
        }
        second = nil
        if eventMode == .duel {
            let next = track.gridBox(1)
            var rival = drive
            rival.gridLane(next.lane,station:next.station)
            rival.thumbstickSteering = true
            rival.startClock()
            second = LocalDriver(drive:rival,camera:camera,timing:TimeTrial(rival,pace:.solo,storage:trial.storage,race:true,player:2))
        }
        if raceEvent != nil {
            drive.startClock()
        }
        menu = []
        if raceEvent != nil || runInRemaining > 0 { playSound(.countdown) }
        playing = true
    }
    var eventMenuActions: [EventMenuAction] {
        if eventMode == .online { return menu.last == .pause ? [.resume,.exit] : [.lobby,.exit] }
        guard menu.last == .pause else { return [.restart,.exit] }
        var actions: [EventMenuAction] = [.resume,.settings,.assists]
        if eventMode == .trial { actions.append(.ghosts) }
        if eventMode == .practice {
            actions.append(.tools)
            if formulaSelected { actions.append(.drills) }
        }
        return actions + [.restart,.exit]
    }

    func performEventAction(_ action: EventMenuAction) {
        switch action {
        case .resume: resumeEvent()
        case .assists: menu.append(.assists)
        case .ghosts: menu.append(.ghosts)
        case .settings: menu.append(.settings)
        case .tools: menu = []; openPanel(.tools)
        case .drills: menu = []; openLab()
        case .restart: restartEvent()
        case .exit: leaveEvent()
        case .lobby: returnToOnlineLobby()
        }
    }

    func pauseMenu() {
        if eventMode == .online {
            guard online.phase == .racing, menu.isEmpty else { return }
            usb.feedback.suspend()
            menu = [.pause]
            return
        }
        if eventMode == nil { pause(); return }
        if menu.last == .pause { return }
        resumeEventOnBack = running
        pause()
        menu = [.pause]
    }
    func resumeEvent() {
        if eventMode == .online {
            if online.phase == .racing { playing = true; menu = [] }
            return
        }
        guard second == nil || enoughControllers else { return }
        menu = []
        if !finished && resumeEventOnBack {
            if let lab { lab.active = true } else { playing = true }
        }
    }
    func leaveEvent() {
        if eventMode == .online { online.close(); online = OnlineRace() }
        pause()
        lab = nil; raceEvent = nil; second = nil; eventMode = nil; panel = nil
        if let previous = inputBeforeDuel {
            chooseInput(previous,persist:false)
            inputBeforeDuel = nil
        }
        practice = nil; study = nil; drill = nil; repeatCorner = nil
        showData = false; cornerDetails = false; driving = true
        menu = [.home]
    }
    func menuBack() {
        switch menu.last {
        case .online:
            if online.phase == .idle && online.panel != .main {
                online.panel = online.panel == .codeServer ? .join : .main
                online.status = ""
            }
            else { leaveEvent() }
        case .pause: resumeEvent()
        case .finish:
            if eventMode == .online { returnToOnlineLobby() } else { leaveEvent() }
        case .settings,.assists,.ghosts,.tracks,.clubRecords,.vehicles,.kartSetup: menu.removeLast()
        case .home,.none: break
        }
    }
    var playerDistance: Float { Float(drive.laps)*track.length + (raceEvent?.playerFinish == nil ? drive.distanceRun : 0) }
}
