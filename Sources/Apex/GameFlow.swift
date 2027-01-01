import Foundation
import RacingCore

func clockText(_ t: Float) -> String {
    let ms = Int((t*1000).rounded())
    return String(format:"%d:%02d.%03d",ms/60000,ms/1000%60,ms%1000)
}

struct GameFeatures {
    enum Edition { case development, internalTest, circuitPreview, consumer, venue }
    let edition: Edition
    static let shipping = Self(edition:.consumer)
    // A review archive has its own preferences and event saves. A copied
    // review flag alone must never expand a consumer build's roster.
    static func mobileEdition(identifier: String?, review: Bool) -> Self {
        guard review, identifier == "local.apex.kartlab.indoorpreview" else { return .shipping }
        return Self(edition:.circuitPreview)
    }
    static let mobile = mobileEdition(identifier:Bundle.main.bundleIdentifier,
        review:Bundle.main.object(forInfoDictionaryKey:"EmuInternalCircuitReview") as? Bool == true)

    static let development = Self(edition:.development)
    var twoPlayer: Bool { edition == .development }
    var network: Bool { edition == .development }
    var practice: Bool { edition == .development }
    var researchAccess: Bool { edition == .development || edition == .internalTest }

    // Positive list. Expanding the research registry cannot publish content.
    // Compare against coverage.json in ShippingTests before admitting additions.
    static let candidates: Set<String> = [
        "P1 Hindmarsh", "Auscarts Port Melbourne", "Power Kart Raceway · Canberra",
        "OZ EKARTS · Holden Hill · Indoor", "Kingston · Indoor Sprint"
    ]
    var electricOnly: Bool { edition == .consumer || edition == .circuitPreview }
    func kart(for track: EventTrack) -> Vehicle { electricOnly ? .electric : track.recommended }
    static let legacyRoutes: Set<String> = [
        "Nuriootpa · Robinson Park",
        "Monarto · A Track", "Monarto · B Track", "Monarto · C Track", "Monarto · D Track"
    ]
    func admits(_ track: EventTrack, reverse: Bool = false) -> Bool {
        guard !track.isGP, track.admission.released, !reverse || track.allowsReverse else { return false }
        return researchAccess || (!reverse && Self.candidates.contains(track.name))
    }
    // Offline catalogue shared by every consumer and playtest build. Keep
    // these fixed configurations separate from mastery and network eligibility.
    static let offlineAdditions: Set<EventTrack> = [
        .world(.oxley), .world(.thomastown), .world(.bayswater),
        .world(.moorePark), .world(.mooreInfield), .world(.mooreSprint),
        .deck(.bibraLake), .deck(.joondalup), .deck(.malaga),
        .deck(.braybrook), .deck(.campbellfield), .deck(.moorabbin)
    ]
    // The user-supplied filmed loop is explicitly selectable offline.
    // Keep it outside candidate counts, online play, mastery and auto-resume.
    func admitsOffline(_ track: EventTrack, reverse: Bool = false) -> Bool {
        if electricOnly && Self.offlineAdditions.contains(track) { return !reverse && track.admission.released }
        if electricOnly && !reverse && track == .deck(.driftCity) && track.admission == .study {
            return true
        }
        return admits(track,reverse:reverse)
    }
    func allows(_ mode: GameMode) -> Bool {
        switch mode {
        case .race, .trial: true
        case .online: network
        case .duel: twoPlayer
        case .practice: practice
        }
    }
}

enum GameMode: String, CaseIterable, Codable {
    case trial = "Time Trial", race = "Race", duel = "Two-player race", online = "Online race", practice = "Practice"
    var isRace: Bool { self == .race || self == .duel || self == .online }
}
enum GamePage { case home, online, tracks, clubRecords, vehicles, kartPicker, kartSetup, pause, settings, audio, display, assists, ghosts, sessionInfo, finish }

enum EventMenuAction: String {
    case sessionInfo = "Session details", resume = "Resume", settings = "Settings", assists = "Assists", tools = "Practice tools", drills = "Formula drills"
    case nextRound = "Next race"
    case garage = "Race setup"
    case ghosts = "Choose ghost"
    case restart = "Restart", lobby = "Return to lobby", exit = "Main Menu"

    static let pauseRows: [Self] = [.resume,.settings,.restart,.exit]

    static let quickFinish: [Self] = [.restart,.garage,.exit]

    static func finishRows(quick: Bool, hasNext: Bool) -> [Self] {
        if hasNext { return [.nextRound,.restart,.exit] }
        return quick ? quickFinish : [.restart,.exit]
    }

    var quickTitle: String { self == .restart ? "Race again" : rawValue }

    func moving(_ delta: Int, in rows: [Self]) -> Self {
        guard let i = rows.firstIndex(of:self) else { return rows.first ?? self }
        return rows[min(rows.count-1,max(0,i+delta))]
    }

    func title(in meeting: RaceMeeting?) -> String {
        if let meeting {
            if self == .restart { return "Retry "+meeting.rounds[meeting.index].title.lowercased() }
            if self == .nextRound, let next = meeting.rounds.dropFirst(meeting.index+1).first {
                return "Start "+next.title.lowercased()
            }
        }
        return rawValue
    }

    var icon: String {
        switch self {
        case .resume: return "play.fill"
        case .assists: return "steeringwheel"
        case .settings: return "slider.horizontal.3"
        case .sessionInfo: return "chart.bar.xaxis"
        case .ghosts: return "timer"
        case .tools: return "steeringwheel"
        case .drills: return "flag.2.crossed"
        case .nextRound: return "flag.checkered"
        case .garage: return "steeringwheel"
        case .restart: return "arrow.counterclockwise"
        case .exit: return "rectangle.portrait.and.arrow.right"
        case .lobby: return "person.3"
        }
    }
}

extension WorldCircuit {
    var localRoutes: [WorldCircuit] {
        if isMoorePark { return [.moorePark,.mooreInfield,.mooreSprint] }
        if southern { return [.bolivar,.bolivarClassic] }
        if evanston { return [.xkarts,.xkartsJunior] }
        return [self]
    }
    var routeLabel: String {
        switch self {
        case .moorePark: "Main 2024"
        case .mooreInfield: "Infield"
        case .mooreSprint: "Sprint"
        case .bolivar: "Championship"
        case .bolivarClassic: "Classic"
        case .xkarts: "Adult"
        case .xkartsJunior: "Junior"
        default: rawValue
        }
    }
}

typealias EventTrack = CircuitID

extension EventTrack {
    static let sites = all.filter { item in
        if case .world(let route) = item { return route == route.localRoutes.first }
        if case .deck(let route) = item { return route == route.venue.deckRoutes.first }
        if case .layout(let route) = item { return route == route.venue.kartLayouts.first }
        return true
    }
    var isVictorianPlan: Bool { self == .world(.thomastown) || self == .world(.bayswater) }
    var isMoorePark: Bool {
        if case .world(let route) = self { return route.isMoorePark }
        return false
    }
    var siteName: String {
        switch self {
        case .deck(let route): route.venue.rawValue
        case .layout(let route): route.venue.rawValue
        case .world(let route) where route.isMoorePark: "Moore Park"
        case .world(let route) where route.southern: "Southern Go Kart Club"
        case .world(let route) where route.evanston: "X Karts · Evanston South"
        default: name
        }
    }
    func directionName(reverse: Bool) -> String {
        if self == .world(.bayswater) { return "Custom anticlockwise" }
        if isMoorePark || self == .world(.thomastown) || self == .world(.ozEkarts) { return "Clockwise" }
        if self == .world(.oxley) { return "Custom clockwise" }
        if self == .deck(.campbellfield) { return "Clockwise" }
        if isPowerPlay || self == .world(.kingston) || self == .world(.powerKart) { return "Anticlockwise" }
        if self == .world(.mallala) { return reverse ? "Custom reverse" : "Clockwise" }
        if isMonarto { return reverse ? "Anticlockwise" : "Clockwise" }
        if case .world(let route) = self, route.southern { return reverse ? "Clockwise" : "Anticlockwise" }
        return reverse ? (admission == .original ? "Reverse" : "Custom reverse") : "Forward"
    }
    // Keep geography independent of the display name and the surface.
    var isPerth: Bool {
        if case .deck(let route) = self { return route.isPerth }
        return false
    }
    var isVictorianRental: Bool {
        if case .deck(let route) = self { return route.isVictorianRental }
        return false
    }
    var isPowerPlay: Bool {
        if case .deck(let route) = self { return route.isPowerPlay }
        return false
    }
    var australianState: String? {
        switch self {
        case .world(let site) where Self.northern.contains(site): "SA"
        case .world(.pooraka), .world(.kartmania), .deck(.driftCity),
             .kart(.hindmarsh), .world(.nuriootpa), .world(.portElliot): "SA"
        case .kart(.auscarts), .world(.bayswater), .world(.thomastown): "VIC"
        case .world(.powerKart): "ACT"
        case .world(.kingston): "TAS"
        case .deck(let route) where route.isPerth: "WA"
        case .deck(let route) where route.isVictorianRental: "VIC"
        case .world(let route) where route.isMoorePark: "NSW"
        case .world(.oxley): "QLD"
        case .layout(let layout) where layout.venue == .monarto || layout.venue == .theBend: "SA"
        default: nil
        }
    }

    var locationLabel: String? {
        switch self {
        case .deck(let route) where route.isPowerPlay: route.name + (route.isPerth ? ", WA" : ", VIC")
        case .deck(.driftCity): "Elizabeth South, SA"
        case .world(.kartmania): "Port Wakefield Road, SA"
        case .kart(.hindmarsh): "Hindmarsh, South Australia"
        case .kart(.auscarts): "Port Melbourne, Victoria"
        case .layout(let layout) where layout.venue == .theBend: "Tailem Bend, South Australia"
        case .layout(let layout) where layout.venue == .monarto: "Monarto, South Australia"
        case .world(let site): site.location
        default: nil
        }
    }

    var routeCount: Int {
        switch self {
        case .world(let route): route.localRoutes.count
        case .layout(let layout): layout.venue.kartLayouts.count
        case .deck(let route): route.venue.deckRoutes.count
        default: 1
        }
    }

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
        case .world(.kartmania): return "Hybrid"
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
        var track = makeCircuit(anticlockwise:reverse && isMonarto)
        track.terrain = hasTerrain ? terrain : nil
        return reverse && !isMonarto && allowsReverse ? track.reversed() : track
    }

}

enum CircuitFilter: String, CaseIterable {
    case all = "All", australia = "Australia", indoor = "Indoor", outdoor = "Outdoor"

    func includes(_ track: EventTrack) -> Bool {
        switch self {
        case .all: true
        case .australia: track.australianState != nil
        case .indoor, .outdoor: track.environment == rawValue || track == .world(.kartmania)
        }
    }
}

extension Circuit {
    static let melbourneRevision = ".layout3.rental2"
}

/// Restore only accepted session boundaries. Rebuild the rules and score
/// from validated results instead of trusting a persisted grid or points.
struct LocalMeetingSave: Codable {
    static let key = "apex.mobileMeeting.v1"
    let circuit: String
    let preset: RaceMeeting.Preset
    let rules: RaceMeeting.Rules?
    let timingLayout: String?
    let timed: Bool?
    let opponents: Int?
    let results: [[Int]]
    let times: [Int:Float]
    let difficulty: RaceDifficulty
    let laps: Int
    let night: Bool

    init?(_ meeting: RaceMeeting, track: CircuitID, difficulty: RaceDifficulty, laps: Int, night: Bool, timed: Bool = false) {
        guard let preset = meeting.preset, !meeting.complete, meeting.index > 0 else { return nil }
        self.circuit = track.name
        self.preset = preset
        self.timed = timed
        self.rules = meeting.customRules
        opponents = meeting.drivers.count-1
        timingLayout = track == .kart(.auscarts) ? Circuit.melbourneRevision : nil
        self.results = meeting.results
        self.times = meeting.qualifyingTimes
        self.difficulty = difficulty
        self.laps = laps
        self.night = night
    }
    static func load(from storage: UserDefaults) -> Self? {
        storage.data(forKey:key).flatMap { try? PropertyListDecoder().decode(Self.self,from:$0) }
    }

    // A retry replaces the preceding result. Only the final of this event
    // may consume its saved grid. Never remove a save on encoding failure.
    static func commit(_ result: RaceMeeting, after previous: RaceMeeting, track: CircuitID,
                         difficulty: RaceDifficulty, laps: Int, night: Bool, timed: Bool,
                         storage: UserDefaults) throws -> Self? {
        guard result.index == previous.index + 1, result.rounds == previous.rounds, result.drivers == previous.drivers,
              result.results.dropLast().elementsEqual(previous.results) else {
            throw CocoaError(.fileWriteUnknown)
        }
        if result.complete {
            let saved = load(from:storage)
            guard let saved, saved.rebuild(for:track) == previous,
                  saved.laps == laps, (saved.timed ?? false) == timed,
                  saved.night == night, saved.difficulty == difficulty else { return saved }
            storage.removeObject(forKey:key)
            return nil
        }
        guard let next = Self(result,track:track,difficulty:difficulty,laps:laps,night:night,timed:timed),
              next.rebuild(for:track) == result else { throw CocoaError(.fileWriteUnknown) }
        let data = try PropertyListEncoder().encode(next)
        storage.set(data,forKey:key)
        return next
    }

    func rebuild(for track: CircuitID) -> RaceMeeting? {
        if track == .kart(.auscarts), timingLayout != Circuit.melbourneRevision { return nil }
        guard track.name == circuit,
              RaceFormat.lengths.contains(laps) else { return nil }
        return RaceMeeting.resume(preset,rules:rules,opponents:opponents ?? 3,results:results,times:times)
    }
}

// Preserve existing Apple callers and the on-disk v1 key. Admission is a host policy.
typealias MobileMeetingSave = LocalMeetingSave

extension LocalMeetingSave {
    func resumeTrack(features: GameFeatures = .shipping) -> EventTrack? {
        EventTrack.all.first { $0.name == circuit && restore(for:$0,features:features) != nil }
    }

    static func classify(_ result: RaceMeeting, after previous: RaceMeeting, track: EventTrack,
                         difficulty: RaceDifficulty, laps: Int, night: Bool, timed: Bool,
                         storage: UserDefaults, features: GameFeatures = .shipping) throws -> Self? {
        guard features.electricOnly, features.admitsOffline(track) else { throw CocoaError(.fileWriteUnknown) }
        return try commit(result,after:previous,track:track,difficulty:difficulty,laps:laps,
                          night:night,timed:timed,storage:storage)
    }

    func restore(for track: EventTrack, features: GameFeatures = .shipping) -> RaceMeeting? {
        guard features.electricOnly, features.admitsOffline(track) else { return nil }
        return rebuild(for:track)
    }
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
        (mode == .race || mode == .trial) && circuit?.admission.released == true && vehicle != .formula && (1...99).contains(format.amount)
    }
}

#if os(macOS)
extension Session {
    static func mainMenu(storage: UserDefaults?, features: GameFeatures = .development) -> Session {
        let s = onGrid(storage:storage)
        s.features = features
        s.steadyView = storage?.bool(forKey:"apex.steadyView") ?? false
        s.showMinimap = storage?.object(forKey:"apex.minimap") as? Bool ?? true
        if let raw = storage?.string(forKey:"apex.camera"), let camera = Camera(rawValue:raw) {
            s.preferredCamera = features.researchAccess ? camera : camera.roadView
            s.camera = s.preferredCamera ?? .chase
        }
        if let raw = storage?.string(forKey:"apex.input"), let input = Source(rawValue:raw) {
            s.chooseInput(input,persist:false)
        } else if s.usb.hasSavedBindings {
            s.chooseInput(.usb,persist:false)
        }
        if let data = storage?.data(forKey:SavedKartEvent.key),
           let saved = try? PropertyListDecoder().decode(SavedKartEvent.self,from:data), saved.valid, !features.electricOnly || saved.vehicle == .electric,
           let route = saved.circuit, route.admission.released, features.admitsOffline(route,reverse:saved.reversed) {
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
        guard features.allows(mode) else { return }
        pause()
        meeting = nil
        eventMode = mode
        if mode == .trial, let storage = trial.storage {
            nightLighting = storage.bool(forKey:"apex.trialNight")
        }
        menu = mode == .online ? [.home,.online,.tracks] : [.home,.tracks]
        pickTrack(permitsTrack(eventTrack) ? eventTrack : .kart(.hindmarsh))
    }
    func pickTrack(_ choice: EventTrack) {
        guard permitsTrack(choice) else { return }
        if !features.researchAccess || !choice.allowsReverse || eventTrack.siteName != choice.siteName { reverseGrid = false }
        if !circuitFilter.includes(choice) { circuitFilter = .all }
        if circuitFilter != .australia || !national.includes(choice) { national = NationalSelection() }
        eventTrack = choice
        if choice.hasTerrain { terrainStore.load() }
    }
    func browseSite(_ site: EventTrack) {
        guard permitsTrack(site), eventTrack.siteName != site.siteName else { return }
        // Previewing another row must not discard a variant the driver
        // just chose. Direct event and network choices stay authoritative.
        browsedRoutes[eventTrack.siteName] = (eventTrack,reverseGrid)
        let saved = browsedRoutes[site.siteName].flatMap { permitsTrack($0.track) ? $0 : nil }
        pickTrack(saved?.track ?? site)
        if eventTrack.siteName == site.siteName, let saved {
            reverseGrid = saved.reversed && features.researchAccess && eventTrack.allowsReverse
        }
    }
    func filterCircuits(_ filter: CircuitFilter) {
        national = NationalSelection()
        circuitFilter = filter
        if let first = trackSites.first, !trackSites.contains(where:{ $0.siteName == eventTrack.siteName }) {
            browseSite(first)
        }
    }

    func driveAgain() {
        guard let saved = lastKartEvent, let circuit = saved.circuit, saved.valid, !features.electricOnly || saved.vehicle == .electric, features.admitsOffline(circuit,reverse:saved.reversed) else { return }
        chooseMode(saved.mode)
        circuitFilter = .all
        pickTrack(circuit)
        reverseGrid = saved.reversed && circuit.allowsReverse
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
        guard eventTrack.admission.released, let mode = eventMode, mode == .trial || mode == .race, !eventTrack.isGP, vehicle != .formula else { return }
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
    // The electric browser prepares a race-ready course on its preview worker.
    // Show setup immediately even when the driver beats the 65 ms debounce.
    func selectCatalogueCircuit(_ site: EventTrack) {
        guard features.electricOnly, menu.last == .tracks, permitsTrack(site) else { return }
        browseSite(site)
        selectedVehicle = .electric
        garageTrack = eventTrack
        awaitingCatalogueCourse = true
        if let ready = catalogueCourse { acceptCatalogueCourse(ready) }
        menu.append(.vehicles)
    }

    func acceptCatalogueCourse(_ ready: Course) {
        guard features.electricOnly, menu.contains(.tracks), ready.lap.vehicle == .electric,
              EventTrack.model(ready.lap.track) == eventTrack else { return }
        catalogueCourse = ready
        if awaitingCatalogueCourse {
            course = ready
            awaitingCatalogueCourse = false
        }
    }

    func enterGarage() {
        guard permitsTrack(eventTrack) else { return }
        if features.electricOnly || garageTrack != eventTrack {
            selectedVehicle = features.kart(for:eventTrack)
            garageTrack = eventTrack
        }
        prepareVehicle(selectedVehicle)
        menu.append(.vehicles)
    }
    func prepareVehicle(_ requested: Vehicle) {
        let v: Vehicle = features.electricOnly ? .electric : requested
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
        guard !features.electricOnly || selectedVehicle == .electric else { return }
        guard eventMode.map(features.allows) ?? false else { return }
        // Immediate Start must never launch the previously selected circuit.
        if awaitingCatalogueCourse {
            prepareVehicle(selectedVehicle)
            awaitingCatalogueCourse = false
        }
        guard features.researchAccess || (!reverseGrid && !track.isReversed && !track.anticlockwise) else { return }
        guard eventMode != .online, permitsTrack(eventTrack), permitsTrack(.model(track)) else { return }
        guard eventMode != .duel || enoughControllers else { return }
        guard !eventTrack.hasTerrain || !terrainStore.loading else { return }
        if eventMode == .duel && source != .gamepad {
            inputBeforeDuel = source
            chooseInput(.gamepad,persist:false)
        }
        pause()
        // A download can finish while the vehicle is on display. Freeze the
        // chosen surface for this entire event, including any restarts.
        if vehicle != selectedVehicle || track.kartSetup != selectedSetup || (vehicle == .electric && track.electricPower != electricPower) || track.conditions != track.sessionConditions(eventConditions) || (eventTrack.hasTerrain && track.terrain == nil && terrainStore.grid != nil) { prepareVehicle(selectedVehicle) }
        lab = nil; drill = nil; study = nil; practice = nil; repeatCorner = nil
        showData = false; cornerDetails = false; driving = true; panel = nil
        camera = preferredCamera ?? (selectedVehicle == .formula ? .driver : .chase)
        if !features.researchAccess { camera = camera.roadView }
        fieldSeed = UInt64.random(in:UInt64.min...UInt64.max)
        restartEvent()
        if meeting == nil { rememberKartEvent() }
    }
    func applyElectricPower(_ power: ElectricPower) {
        electricPower = power
        guard menu.contains(.pause), vehicle == .electric, track.electricPower != power else { return }
        var circuit = track
        circuit.electricPower = power
        course = Course(track:circuit,.electric,versus:other)
        restartEvent()
        if meeting == nil { rememberKartEvent() }
    }

    func restartEvent() {
        guard !features.electricOnly || vehicle == .electric else { return }
        guard eventMode.map(features.allows) ?? false else { return }
        guard eventMode != .online else { return }
        guard features.researchAccess || (features.admitsOffline(eventTrack,reverse:reverseGrid) && features.admitsOffline(.model(track),reverse:track.isReversed || track.anticlockwise)) else { return }
        if eventMode == .practice {
            menu = []
            retryDrive()
            return
        }
        pause()
        raceEvent = eventMode?.isRace == true ? SprintRace(course.lap,withRivals:eventMode != .duel,format:raceFormat.session(meeting),difficulty:raceDifficulty,seed:fieldSeed,setup:retainedLab?.setup ?? FormulaSetup(),damage:formulaDamage,grid:meeting?.grid,opponents:vehicle == .formula ? 3 : quickGrid.opponents) : nil
        flagTime = nil
        resetDrive(gridPosition:raceEvent?.startingOrder.firstIndex(of:27))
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
        guard menu.last == .pause else {
            return EventMenuAction.finishRows(quick:raceEvent != nil && meeting == nil,
                hasNext:meeting.map { $0.index+1 < $0.rounds.count } ?? false)
        }
        if features.electricOnly { return EventMenuAction.pauseRows }
        var actions: [EventMenuAction] = [.resume,.settings,.assists]
        if eventMode == .trial { actions.append(.ghosts) }
        if eventMode == .practice {
            actions.append(.tools)
            if formulaSelected { actions.append(.drills) }
        }
        if eventMode == .trial || eventMode == .race { actions.append(.sessionInfo) }
        return actions + [.restart,.exit]
    }

    func performEventAction(_ action: EventMenuAction) {
        switch action {
        case .nextRound:
            guard menu.last == .finish, eventMenuActions.contains(.nextRound), flagTime != nil else { return }
            guard let result = classifiedMeeting else {
                nextRoundQueued.toggle()
                playSound(nextRoundQueued ? .confirm : .back)
                return
            }
            guard !result.complete else { return }
            meeting = result
            restartEvent()
        case .resume: resumeEvent()
        case .assists: menu.append(.assists)
        case .sessionInfo: menu.append(.sessionInfo)
        case .ghosts: menu.append(.ghosts)
        case .settings: menu.append(.settings)
        case .tools: menu = []; openPanel(.tools)
        case .drills: menu = []; openLab()
        case .garage:
            guard menu.last == .finish, let mode = eventMode, mode != .online else { return }
            leaveEvent()
            chooseMode(mode)
            enterGarage()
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
        if features.electricOnly {
            nav.returningMode = meeting != nil ? .event : eventMode == .race ? .quick : .trial
        }
        meeting = nil; flagTime = nil
        lab = nil; trialField = nil; raceEvent = nil; second = nil; eventMode = nil; panel = nil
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
            if eventMode == .online { returnToOnlineLobby() }
            else if nextRoundQueued {
                nextRoundQueued = false
                playSound(.back)
            } else if meeting != nil && classifiedMeeting?.complete != true {
                // Back should never erase a multi-round event by itself.
                selectedEventAction = .exit
            } else { leaveEvent() }
        case .sessionInfo,.settings,.audio,.display,.assists,.ghosts,.tracks,.clubRecords,.vehicles,.kartPicker,.kartSetup: menu.removeLast()
        case .home,.none: break
        }
    }
    var playerDistance: Float { Float(drive.laps)*track.length + (raceEvent?.playerFinish == nil ? drive.distanceRun : 0) }
}

#endif

#if os(macOS)
extension Session {
    func chooseMeeting() {
        chooseMode(.race)
        let saved = trial.storage?.string(forKey:"apex.meetingPreset")
        configureMeeting(preset:saved.flatMap(RaceMeeting.Preset.init(rawValue:)) ?? .cup)
    }

    func setMeetingGrid(_ size: QuickGrid) {
        guard let meeting, let preset = meeting.preset, meeting.index == 0, menu.last == .vehicles else { return }
        trial.storage?.set(size.rawValue,forKey:"apex.meetingGrid")
        self.meeting = .make(preset,rules:meeting.customRules ?? .init(),opponents:size.opponents)
    }

    func configureMeeting(final: Bool) { configureMeeting(preset:final ? .cup : .sprint) }

    func configureMeeting(preset: RaceMeeting.Preset, rules: RaceMeeting.Rules? = nil) {
        guard eventMode == .race, menu.contains(.tracks) else { return }
        let key = "apex.eventRules.v1"
        let saved = trial.storage?.data(forKey:key).flatMap { try? PropertyListDecoder().decode(RaceMeeting.Rules.self,from:$0) }
        let savedGrid = trial.storage?.string(forKey:"apex.meetingGrid").flatMap(QuickGrid.init) ?? .four
        let opponents = meeting.map { $0.drivers.count-1 } ?? savedGrid.opponents
        meeting = .make(preset,rules:rules ?? saved ?? .init(),opponents:opponents)
        if let rules, let data = try? PropertyListEncoder().encode(rules) { trial.storage?.set(data,forKey:key) }
        trial.storage?.set(preset.rawValue,forKey:"apex.meetingPreset")
    }

    var modeTitle: String {
        if meeting != nil { return "Race Event" }
        return eventMode == .race ? "Quick Race" : eventMode?.rawValue ?? ""
    }

    // Finishers keep racing after the player crosses. A stranded rival must
    // never hold up the next grid. Previewing results cannot bank points.
    var classifiedMeeting: RaceMeeting? {
        guard let result = meeting, let race = raceEvent, let flagTime,
              menu.last == .finish else { return nil }
        return race.classify(result,flagTime:flagTime,playerDistance:playerDistance,retired:drive.retired,playerBest:drive.best)
    }
}
#endif
