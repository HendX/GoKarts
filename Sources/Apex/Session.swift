import AppKit
import GameController
import Observation
import RacingCore
import simd

enum Channel: String, CaseIterable {
    case speed = "Speed", brake = "Brake", throttle = "Throttle"
    func value(_ pose: Pose) -> Float {
        switch self {
        case .speed: pose.speed*SpeedDisplay.current.factor
        case .brake: pose.input.brake*100
        case .throttle: pose.input.gas*100
        }
    }
    var unit: String { self == .speed ? SpeedDisplay.current.rawValue : "%" }
}



@Observable final class Session {
    @ObservationIgnored var introAdvance: (() -> Void)?
    @ObservationIgnored var studioCommand: ((StudioCommand) -> Void)?
    var identity: DriverLook?
    var reviewedLap = 0
    func changeReviewLap(_ step: Int) {
        let count = trial.raceLaps.count
        guard menu.last == .finish, count > 1 else { return }
        reviewedLap = LapSelection.moving(reviewedLap,by:step,count:count)
        playSound(.browse)
    }
    var nextRoundQueued = false
    var selectedEventAction = EventMenuAction.resume {
        didSet {
            if oldValue != selectedEventAction {
                nextRoundQueued = false
                playSound(.browse)
            }
        }
    }
    var menu = [GamePage]() {
        didSet {
            guard oldValue.last != menu.last else { return }
            if !menu.contains(.tracks) { catalogueCourse = nil }
            if !menu.contains(.vehicles) { awaitingCatalogueCourse = false }
            nextRoundQueued = false
            if !menu.isEmpty { stopPadRumble() }
            history.record("Menu · "+(menu.last.map { String(describing:$0) } ?? "returned to game"))
            nav.changePage(from:oldValue,to:menu)
            nav.waitForNewDirection(previousPad)
            if menu.last == .pause && !oldValue.contains(.pause) { selectedEventAction = .resume }
            if menu.last == .finish {
                selectedEventAction = eventMode == .online ? .lobby : eventMenuActions.first ?? .restart
                reviewedLap = max(0,trial.raceLaps.count-1)
            }
            if menu.last == .finish { playSound(.finish) }
            else if menu.last == .pause { playSound(.pause) }
            else if !menu.isEmpty && (menu.count < oldValue.count || menu.last == .home) { playSound(.back) }
            else { playSound(.confirm) }
        }
    }
    var circuitLab = CommandLine.arguments.contains("--circuit-lab")
    var lastKartEvent: SavedKartEvent?
    var circuitFilter = CircuitFilter.all
    var national = NationalSelection()
    @ObservationIgnored var browsedRoutes: [String:(track: EventTrack, reversed: Bool)] = [:]
    var trackSites: [EventTrack] {
        let sites = features.electricOnly ? OfflineCircuits.sites : EventTrack.sites
        return sites.filter { permitsTrack($0) && circuitFilter.includes($0) && national.includes($0) }
    }
    var features = GameFeatures.development
    var eventMode: GameMode?
    var eventTrack: EventTrack = .kart(.hindmarsh)
    var eventConditions = TrackConditions()
    private(set) var weatherElapsed: Float = 0
    @ObservationIgnored private var circuitPreview: (site: EventTrack,reverse: Bool,track: Circuit)?
    var previewCircuit: Circuit {
        let terrain = eventTrack.hasTerrain ? terrainStore.grid : nil
        if let saved = circuitPreview, saved.site == eventTrack, saved.reverse == reverseGrid,
           (saved.track.terrain == nil) == (terrain == nil) { return saved.track }
        let circuit = eventTrack.circuit(reverse:reverseGrid,terrain:terrain)
        circuitPreview = (eventTrack,reverseGrid,circuit)
        return circuit
    }
    @ObservationIgnored var catalogueCourse: Course?
    var awaitingCatalogueCourse = false
    var garageTrack: EventTrack?
    var reverseGrid = false
    private var trialRunIn: TrialRunIn?
    var runInRemaining: Float { trialRunIn?.remaining ?? 0 }
    var runInLights: Int? { trialRunIn?.lights }
    var kartSetups = [Vehicle:KartSetup]()
    var selectedSetup: KartSetup { kartSetups[selectedVehicle] ?? KartSetup() }
    func setKartSetup(_ setup: KartSetup) {
        let value = setup.validated(for:selectedVehicle)
        kartSetups[selectedVehicle] = value
        if let data = try? JSONEncoder().encode(value) { trial.storage?.set(data,forKey:"apex.setup."+selectedVehicle.rawValue) }
    }
    var selectedVehicle = Vehicle.electric
    var resumeEventOnBack = false
    var raceFormat: RaceFormat = .laps(3)
    var raceDifficulty = RaceDifficulty.sport {
        didSet { trial.storage?.set(raceDifficulty.rawValue,forKey:"apex.raceDifficulty") }
    }
    var editingRules = false
    var meeting: RaceMeeting?
    var flagTime: Float?
    var fieldSeed: UInt64 = 1
    var quickGrid = QuickGrid.four {
        didSet { trial.storage?.set(quickGrid.rawValue,forKey:"apex.quickGrid") }
    }
    var trialTraffic = TrialTraffic.solo {
        didSet { trial.storage?.set(trialTraffic.rawValue,forKey:"apex.trialTraffic") }
    }
    var trialField: SprintRace?
    var raceEvent: SprintRace?
    var online = OnlineRace()
    var switchRoomInvite: RaceInvite?
    var roomHostKey = ""
    var second: LocalDriver?
    #if DEBUG
    @ObservationIgnored var lastPadReport = false
    #endif
    var padCount = 0
    var inputBeforeDuel: Source?
    @ObservationIgnored var seats = ControllerSeats<ObjectIdentifier>()
    @ObservationIgnored weak var firstPad: GCExtendedGamepad?
    @ObservationIgnored weak var secondPad: GCExtendedGamepad?
    let firstRumble: PadRumble
    let secondRumble: PadRumble
    var rumbleStrength = RumbleStrength.normal {
        didSet {
            trial.storage?.set(rumbleStrength.rawValue,forKey:"apex.rumbleStrength")
            if rumbleStrength == .off { stopPadRumble() }
        }
    }
    @ObservationIgnored var lastSecondPad = PadState()
    @ObservationIgnored var secondInput = Controls()
    @ObservationIgnored var secondLean: Float = 0
    var formulaDamage = true {
        didSet { trial.storage?.set(formulaDamage,forKey:"apex.formulaDamage") }
    }
    private let monartoTerrain = CircuitTerrainStore(.monarto), bendTerrain = CircuitTerrainStore(.bend)
    let adelaideTerrain = CircuitTerrainStore(.adelaide)
    private let nuriootpaTerrain = CircuitTerrainStore(.nuriootpa)
    var terrainStore: CircuitTerrainStore { eventTrack == .world(.nuriootpa) ? nuriootpaTerrain : eventTrack.isGP ? adelaideTerrain : eventTrack.isMonarto ? monartoTerrain : bendTerrain }
    var panel: DrivePanel?
    var cornerDetails = false
    var lab: FormulaLab?
    let xbox: XboxCapture
    private(set) var retainedLab: FormulaLab?
    var kartBeforeGP: (Circuit,Vehicle,Camera)?
    var formulaSelected: Bool { lab != nil || track.grandPrix != nil }
    func openLab() {
        pause()
        usb.feedback.suspend()
        if retainedLab == nil { retainedLab = FormulaLab(store:trial.storage) }
        lab = retainedLab
    }
    func closeLab() {
        pause()
        if lab?.run.isDemo == true { lab?.reset() }
        lab = nil
    }
    func labKey(_ key: UInt16) {
        guard let lab else { return }
        if key == 53 {
            if lab.page == .prepare { closeLab() } else { pause(); lab.reset() }
            return
        }
        if lab.page == .xbox || lab.page == .programme || lab.page == .comparison { return }
        switch key {
        case 49:
            if lab.active || lab.countdown > 0 { pause() }
            else if lab.page == .moving { lab.active = true }
            else { lab.start() }
        case 15: pause(); lab.start()
        case 8: lab.camera = lab.camera == .driver ? .chase : .driver
        case 37: lab.guided.toggle()
        case 12,14: if lab.active { lab.run.shift(key == 12 ? -1 : 1) }
        default: keys.insert(key)
        }
    }
    var course: Course
    var track: Circuit { course.lap.track }
    var vehicle: Vehicle { course.lap.vehicle }
    var other: Vehicle { course.reference.vehicle }
    var pose: Pose { driving ? (raceEvent?.playerCooldown?.pose ?? drive.pose) : course.lap.pose(time:clock) }
    var corner: Corner { drill?.turn ?? repeatCorner ?? track.corner(at:pose.station) }
    var study: GuidedRun?
    var sameKart = false
    var lineCameras = false
    var example: Posture = .outside
    var rewindLesson = false
    var lessonRate: Float = 0.5
    var posture: Posture = .neutral
    var sensitivity: Float = 1
    var stickResponse = StickResponse.low {
        didSet { trial.storage?.set(stickResponse.rawValue,forKey:"apex.stickResponse") }
    }
    var practice: LeanPractice?
    var leanAmount = 25
    var liveLean: Float {
        if source == .gamepad && vehicle != .formula { return bumperLean }
        guard source == .keyboard, vehicle != .formula else { return 0 }
        let left = keys.contains(12), right = keys.contains(14)
        return left == right ? 0 : Float(leanAmount)*(left ? -0.01 : 0.01)
    }
    var scene: Scene {
        if raceEvent?.playerCooldown != nil || (menu.last == .finish && raceEvent != nil) {
            return Scene(course:course,pose:pose,camera:.chase,guide:false,compare:false,
                         motion:course.lap.motion(at:pose.station),running:true,racers:racingField,trackside:true,weatherTime:weatherElapsed)
        }
        if let practice {
            let motion = practice.motion(course.lap,at:pose.station)
            var reading = LeanReading(motion,vehicle)
            if playing {
                reading.cue = course.leanTiming.cue(at:clock,lateral:motion.lateral,
                    insideLoad:reading.baseline,repeating:repeatCorner?.number)
            }
            return Scene(course:course,pose:pose,camera:practice.camera,guide:false,compare:false,
                         motion:motion,running:playing,lean:reading,seatOffset:seatOffset,weatherTime:weatherElapsed)
        }
        let motion = driving ? drive.motion : course.lap.motion(at:pose.station)
        let showGuide = guide && !(driving && drive.inPitLane)
        return Scene(course:course,pose:pose,camera:camera,guide:showGuide,compare:compare && !driving,
                     motion:motion,posture:driving ? drive.posture : posture,livePedals:driving && showGuide ? course.liveGuide(pose,time:drive.elapsed,tyreGrip:drive.tyreGrip) : nil,
                     running:playing,ghost:driving && !drive.awaitingTimingLine && drill == nil && raceEvent == nil ? trial.ghost(drive.elapsed) : nil,
                     racers:racingField,
                     gates:drill.map { course.gates(for:$0) },seatOffset:seatOffset,weatherTime:weatherElapsed)
    }
    var channel = Channel.brake
    var seatOffset: Float = 0
    var nightLighting = false {
        didSet {
            if eventMode == .trial { trial.storage?.set(nightLighting,forKey:"apex.trialNight") }
        }
    }
    var steadyView = false {
        didSet { trial.storage?.set(steadyView,forKey:"apex.steadyView") }
    }
    var showMinimap = true {
        didSet { trial.storage?.set(showMinimap,forKey:"apex.minimap") }
    }
    var preferredCamera: Camera?
    var camera = Camera.chase
    var guide = true {
        didSet { trial.storage?.set(guide,forKey:"apex.guide") }
    }
    var autoLean = AutoLean.off {
        didSet { trial.storage?.set(autoLean.rawValue,forKey:AutoLean.key) }
    }
    var automaticLean: Bool {
        get { autoLean != .off }
        set { autoLean = newValue ? .full : .off }
    }
    var electricPower = ElectricPower.full {
        didSet { trial.storage?.set(electricPower.rawValue,forKey:"apex.electricPower") }
    }
    var compare = true
    var driving = false
    var playing = false {
        didSet { if !playing { usb.feedback.suspend(); stopPadRumble() } }
    }
    var repeatCorner: Corner?
    let book: DrillBook
    var priorRecord = DrillRecord()
    var drillMode: CornerRun.Mode { drill?.mode ?? .manual }
    var drill: CornerRun?
    var trial: TimeTrial
    var showData = false
    var drive: Drive
    var rate: Float = 1
    var clock: Float
    var studying = false
    var tuningWheel = false {
        didSet {
            if tuningWheel != oldValue {
                nav.endAdjustment()
                usb.cancelLearning()
            }
        }
    }
    func backFromControls() {
        if nav.endAdjustment() { return }
        if usb.learning != nil { usb.cancelLearning() }
        else if usb.menuButtons.prompt != nil { usb.menuButtons.cancelMapping() }
        else if tuningWheel { tuningWheel = false }
        else { settings = false }
    }
    var settings = false {
        didSet {
            if settings != oldValue {
                nav.replaceButtons(acceptDirection:settings || menu.last == .settings)
                nav.waitForNewDirection(previousPad)
            }
            nav.endAdjustment()
            usb.cancelLearning()
            tuningWheel = false
            if settings { pause() }
            else {
                usb.menuButtons.cancelMapping()
                if usb.feedback.state != .armed { usb.feedback.suspend() }
            }
        }
    }
    let history: DiagnosticHistory
    let driveDiagnostics = DriveDiagnostics()
    @ObservationIgnored private(set) var lastAudioMeter: AudioPlaybackMeter?
    @ObservationIgnored private var wheelBeforeCurve = Controls()
    let usb: USB
    var source = Source.keyboard
    private(set) var fullBrakeTravel: Float = 1
    var progressiveWheelBrake = true {
        didSet { trial.storage?.set(progressiveWheelBrake,forKey:"apex.progressiveWheelBrake") }
    }
    private(set) var rawWheelBrake: Float = 0
    private(set) var rawWheelSteering: Float = 0
    private var chosenHUDHeight: RaceHUDHeight?
    var hudHeight: RaceHUDHeight {
        get { chosenHUDHeight ?? (source == .usb || source == .wheel ? .raised : .low) }
        set {
            chosenHUDHeight = newValue
            trial.storage?.set(newValue.rawValue,forKey:"apex.hudHeight")
        }
    }
    var driverLens = DriverLens.original {
        didSet { trial.storage?.set(driverLens.rawValue,forKey:"apex.driverLens") }
    }
    var hudSize = RaceHUDSize.auto {
        didSet { trial.storage?.set(hudSize.rawValue,forKey:"apex.hudSize") }
    }
    // Full hardware travel configured on the wheel base. It only converts
    // normalised travel to degrees and never changes the device's end stops.
    var wheelRange: Float = 900 {
        didSet { trial.storage?.set(wheelRange,forKey:"apex.wheelRange") }
    }
    var wheelResponse: WheelResponse {
        WheelResponse(gain:gain,deadZone:wheelDeadZone,curve:wheelCurve,
                      brakeTravel:fullBrakeTravel,progressiveBrake:progressiveWheelBrake)
    }
    var gain: Float = 1 {
        didSet { trial.storage?.set(gain,forKey:"apex.wheelSteeringGain") }
    }
    var wheelDeadZone: Float = 0.01 {
        didSet { trial.storage?.set(wheelDeadZone,forKey:"apex.wheelDeadZone") }
    }
    var wheelCurve: Float = 0.35 {
        didSet { trial.storage?.set(wheelCurve,forKey:"apex.wheelCurve") }
    }

    func useCalmSteering() {
        gain = 1
        wheelDeadZone = 0.01
        wheelCurve = 0.35
    }
    var deviceLabel = ""
    var reading = Controls()
    var trace = [Pose]()
    let nav = PadNavigator()
    @ObservationIgnored var ignoreBackUntilRelease = false
    @ObservationIgnored var previousPad = PadState()
    var bumperLean: Float = 0
    var lookingBack = false
    var rearSide: Float = 1
    var rearAim: Float = 0
    private var rearRival: Int?
    var rearTurn: Float = 0
    @ObservationIgnored private var wheel: GCRacingWheel?
    @ObservationIgnored private var keys = Set<UInt16>()
    var audio: (any GameAudioOutput)?
    @ObservationIgnored private var audibleGear: Int?
    @ObservationIgnored private var audibleImpacts = 0
    var soundError = ""
    var soundOutput = ""
    var raceMix = RaceMix() {
        didSet {
            (audio as? GameSound)?.setMix(raceMix)
            raceMix.save(trial.storage)
        }
    }
    var soundVolume: Float = 0.8 {
        didSet {
            audio?.setVolume(soundVolume)
            trial.storage?.set(soundVolume,forKey:"apex.volume")
        }
    }
    var soundEnabled: Bool { audio != nil }
    func playSound(_ cue: SoundCue, strength: Float = 1) { audio?.play(cue,strength:strength) }
    private func startAudio() {
        let output = GameSound(history:history)
        lastAudioMeter = output.meter
        output.outputChanged = { [weak self,weak output] name,error in
            guard let self, let output, self.audio === output else { return }
            self.soundOutput = name
            self.soundError = error
        }
        output.setMix(raceMix)
        output.setVolume(soundVolume)
        audio = output
        output.start()
    }
    func testSoundOutput() {
        history.record("Test sound requested")
        if let output = audio as? GameSound { output.testOutput() }
        else { playSound(.green) }
    }
    func toggleSound() {
        if soundEnabled { audio = nil; soundOutput = ""; soundError = "" }
        else { startAudio(); playSound(.confirm) }
        trial.storage?.set(soundEnabled,forKey:"apex.soundOn")
    }
    private func updateAudio(_ vehicleDrive: Drive?, pose p: Pose, vehicle: Vehicle, circuit: Circuit, active: Bool) {
        guard let audio else { return }
        var state = SoundState(vehicle:vehicle,speed:p.speed,throttle:p.input.driveThrottle(for:vehicle),
                               kerb:vehicleDrive?.kerb ?? 0,slide:vehicleDrive?.cornerScrub ?? 0,skid:vehicleDrive?.brakingSkid ?? 0,
                               level:active ? 1 : 0,rpm:vehicleDrive?.motion.engineRPM ?? 0,
                               wetness:circuit.conditions.weather.water,verge:vehicleDrive?.verge ?? 0,
                               scraping:vehicleDrive?.scraping ?? 0,
                               rainfall:circuit.conditions.weather.rainfall(at:weatherElapsed),indoor:circuit.venue.isIndoor)
        if active { state.ventilation = course.ventilation(at:p) }
        if let hall = course.acoustics {
            state.reflections = hall.returns(at:p)
        }
        if let d = vehicleDrive {
            if active, let gear = d.formula?.gear, let audibleGear, gear != audibleGear { playSound(.shift) }
            if active, d.impactCount > audibleImpacts { audio.hit(ImpactSound(d)) }
            audibleGear = d.formula?.gear
            audibleImpacts = d.impactCount
        }
        for rival in racingField where active {
            let sound = RivalSound(listener:p,rival:rival.pose,vehicle:vehicle,circuit:circuit,
                                   screen:course.acoustics?.screen,rpm:rival.motion?.engineRPM ?? 0,
                                   listenerVelocity:vehicleDrive?.velocity,rivalVelocity:rival.dynamics?.velocity)
            state.traffic.set(sound,number:rival.number)
        }
        audio.update(state)
    }
    @ObservationIgnored private var events: Any?
    @ObservationIgnored private var last = CACurrentMediaTime()
    @ObservationIgnored private var nextSample: Float = 0
    enum Source: String, CaseIterable { case keyboard = "Keyboard", gamepad = "Gamepad", wheel = "Racing wheel", usb = "USB axes" }

    init(learn: Bool = false, storage: UserDefaults? = nil) {
        let history = DiagnosticHistory()
        self.history = history
        firstRumble = PadRumble(history:history)
        secondRumble = PadRumble(history:history)
        usb = USB(storage:storage,history:history)
        let course = learn ? Course(.hindmarsh,.electric,versus:.formula) : Course(.auscarts,.four,versus:.formula)
        self.course = course
        book = DrillBook(storage)
        xbox = XboxCapture(storage)
        let initial = Drive(course.lap)
        drive = initial
        clock = course.lap.time(at:66)
        trial = TimeTrial(initial,storage:storage)
        if let value = storage?.object(forKey:"apex.fullWheelBrakeTravel") as? NSNumber, value.floatValue.isFinite {
            fullBrakeTravel = clamp(value.floatValue,0.1,1)
        }
        progressiveWheelBrake = storage?.object(forKey:"apex.progressiveWheelBrake") as? Bool ?? true
        chosenHUDHeight = storage?.string(forKey:"apex.hudHeight").flatMap(RaceHUDHeight.init(rawValue:))
        driverLens = DriverLens(rawValue:storage?.integer(forKey:"apex.driverLens") ?? 0) ?? .original
        hudSize = storage?.string(forKey:"apex.hudSize").flatMap(RaceHUDSize.init(rawValue:)) ?? .auto
        if let value = storage?.object(forKey:"apex.wheelRange") as? NSNumber, value.floatValue.isFinite {
            wheelRange = clamp(value.floatValue,180,2160)
        }
        if let value = storage?.object(forKey:"apex.wheelSteeringGain") as? NSNumber, value.floatValue.isFinite {
            gain = clamp(value.floatValue,0.5,6)
        }
        if let value = storage?.object(forKey:"apex.wheelDeadZone") as? NSNumber, value.floatValue.isFinite {
            wheelDeadZone = clamp(value.floatValue,0,0.12)
        }
        if let value = storage?.object(forKey:"apex.wheelCurve") as? NSNumber, value.floatValue.isFinite {
            wheelCurve = clamp(value.floatValue)
        } else if let previous = storage?.object(forKey:"apex.softWheelCentre") as? Bool {
            wheelCurve = previous ? 0.28 : 0
        }
        guide = storage?.object(forKey:"apex.guide") as? Bool ?? true
        autoLean = AutoLean.saved(storage)
        electricPower = storage?.string(forKey:"apex.electricPower").flatMap(ElectricPower.init) ?? .full
        quickGrid = storage?.string(forKey:"apex.quickGrid").flatMap(QuickGrid.init) ?? .four
        trialTraffic = storage?.string(forKey:"apex.trialTraffic").flatMap(TrialTraffic.init) ?? .solo
        raceDifficulty = storage?.string(forKey:"apex.raceDifficulty").flatMap(RaceDifficulty.init) ?? .sport
        formulaDamage = storage?.object(forKey:"apex.formulaDamage") as? Bool ?? true
        for kart in Vehicle.allCases where kart != .formula {
            if let data = storage?.data(forKey:"apex.setup."+kart.rawValue), let value = try? JSONDecoder().decode(KartSetup.self,from:data) {
                kartSetups[kart] = value.validated(for:kart)
            }
        }
        rumbleStrength = storage?.string(forKey:"apex.rumbleStrength").flatMap(RumbleStrength.init(rawValue:))
            ?? ((storage?.object(forKey:"apex.kerbRumble") as? Bool) == false ? .off : .normal)
        raceMix = RaceMix.load(storage)
        if let saved = storage?.object(forKey:"apex.volume") as? NSNumber { soundVolume = clamp(saved.floatValue) }
        nav.feedback = { [weak self] cue in self?.playSound(cue) }
        if let raw = storage?.string(forKey:"apex.stickResponse"), let saved = StickResponse(rawValue:raw) {
            stickResponse = saved
        }
        for store in [monartoTerrain,bendTerrain,adelaideTerrain,nuriootpaTerrain] {
            store.onLoad = { [weak self,weak store] in
                guard let self, let store, self.eventMode == nil, self.menu.isEmpty, !self.playing,
                      self.drive.elapsed == 0, self.track.terrain == nil, self.lab == nil else { return }
                if let gp = self.track.grandPrix, gp.isStreet && store === self.adelaideTerrain {
                    self.chooseRaceCircuit(gp)
                } else if self.track.worldCircuit == .nuriootpa && store === self.nuriootpaTerrain {
                    self.chooseWorldCircuit(.nuriootpa)
                } else if let layout = self.track.kartLayout,
                          store === (layout.venue == .monarto ? self.monartoTerrain : self.bendTerrain) {
                    self.select(layout:layout,anticlockwise:self.track.anticlockwise)
                }
            }
        }
        if learn { startLesson(.line,turn:track.corners[0]) }
    }
    func select(_ venue: Venue? = nil, vehicle new: Vehicle? = nil, versus: Vehicle? = nil, layout: KartLayout? = nil, deck: DeckRoute? = nil, anticlockwise: Bool = false, circuit picked: Circuit? = nil) {
        guard features.researchAccess || (!anticlockwise && picked?.isReversed != true && picked?.anticlockwise != true) else { return }
        if let picked {
            guard permitsTrack(.model(picked)) else { return }
        } else if let choice = deck.map(EventTrack.deck) ?? layout.map(EventTrack.layout) ?? venue.map(EventTrack.venueChoice) {
            guard permitsTrack(choice) else { return }
        }
        if practice != nil && new == .formula { setMode(false) }
        practice?.reset()
        let destination = picked?.venue ?? deck?.venue ?? layout?.venue ?? venue
        var circuit = picked ?? deck.map(Circuit.init(deckRoute:)) ?? layout.map { Circuit(kartLayout:$0,anticlockwise:anticlockwise) } ?? destination.map(Circuit.init) ?? track
        circuit.conditions = eventConditions
        circuit.electricPower = electricPower
        if circuit.kartLayout != nil {
            let terrain = circuit.venue == .monarto ? monartoTerrain : bendTerrain
            terrain.load()
            circuit.terrain = terrain.grid
        }
        let recommended: Vehicle?
        switch destination {
        case .theBend where self.track.venue != .theBend: recommended = .rt8
        case .monarto where self.track.venue != .monarto: recommended = .two
        case .hindmarsh,.wandsworth,.stratford,.warrington,.bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin,.driftCity: recommended = .electric
        case .edmonton: recommended = .four
        default: recommended = nil
        }
        let vehicle = new ?? recommended ?? self.vehicle
        let reference = versus ?? (vehicle == other ? self.vehicle : other)
        let station = destination == nil ? pose.station : 0
        course = Course(track:circuit,vehicle,versus:reference)
        repeatCorner = nil
        clock = course.lap.time(at:station)
        if versus == nil { resetDrive() }
        if versus != nil { compare = true }
        if let active = drill {
            startDrill(destination == nil ? active.turn : track.corners[0])
        }
        if let run = study {
            let topic: Topic = vehicle == .formula && run.topic == .body ? .brake : run.topic
            startLesson(topic,turn:destination == nil ? run.turn : track.corners[0])
        }
    }
    func resetDrive(gridPosition: Int? = nil) {
        weatherElapsed = 0
        audibleGear = nil
        audibleImpacts = 0
        usb.feedback.suspend()
        drive = Drive(course.lap,setup:retainedLab?.setup ?? FormulaSetup())
        if eventMode == .practice, drill == nil, CommandLine.arguments.contains("--four-contact") {
            drive.useExperimentalContacts()
        }
        if let gridPosition {
            let box = track.gridBox(gridPosition)
            drive.gridLane(box.lane,station:box.station)
        }
        trialRunIn = nil
        trialField = nil
        if eventMode == .trial && driving && drill == nil && vehicle != .formula {
            let approach = TrialRunIn(course.lap)
            drive = approach.startingDrive(course.lap)
            trialRunIn = approach
            trialField = SprintRace.traffic(trialTraffic,lap:course.lap,difficulty:raceDifficulty,release:approach.releaseStation)
        }
        trial = TimeTrial(drive,pace:raceEvent == nil ? trial.pace : .solo,storage:trial.storage,race:raceEvent != nil)
        trace = []
        nextSample = 0
        keys.removeAll()
    }
    func startPractice() {
        guard features.practice else { return }
        guard practice == nil else { return }
        let turn = corner
        setMode(false)
        if vehicle == .formula {
            select(vehicle:track.venue == .hindmarsh ? .electric : other)
        }
        usb.feedback.suspend()
        keys.removeAll()
        practice = LeanPractice()
        practice?.amount = leanAmount
        repeatCorner = nil
        jump(turn)
        playing = true
    }
    func showLeanExample() {
        guard let practice else { return }
        if practice.exampleTime != nil { practice.stopExample(); return }
        freezeApex()
        practice.demonstrate(leftTurn:course.lap.motion(at:pose.station).lateral > 0)
    }
    func freezeApex() {
        guard let practice else { return }
        practice.reset()
        clock = course.lap.time(at:course.apex(corner))
        pause()
    }
    func setMode(_ manual: Bool) {
        showData = false
        cornerDetails = false
        if drill != nil {
            if manual { endDrill(); return }
            drill = nil
        }
        if let practice { leanAmount = practice.amount; self.practice = nil; repeatCorner = nil; pause() }
        if study != nil { study = nil; pause() }
        guard manual != driving else { return }
        if !manual { usb.feedback.suspend(); clock = course.lap.time(at:pose.station) }
        repeatCorner = nil
        driving = manual
        if manual { resetDrive() }
        playing = manual
    }
    func reset() {
        if let drill { startDrill(drill.turn); return }
        if study != nil { scrubLesson(0); return }
        if practice != nil { jump(corner); playing = true; return }
        if driving { resetDrive(); playing = true }
        else { clock = 0; repeatCorner = nil }
    }
    func seek(_ s: Float) {
        guard !driving else { return }
        playing = false
        repeatCorner = nil
        clock = course.lap.time(at:s)
    }
    func entry(_ c: Corner) -> Float {
        let prev = track.corners[track.indexForTurn(c.number-2)]
        let run = wrap(c.start-prev.end,track.length)
        return c.start-min(!track.venue.isIndoor ? 51 : 43,max(0,run-6))
    }
    func jump(_ c: Corner) {
        practice?.reset()
        if repeatCorner != nil { repeatCorner = c }
        clock = course.lap.time(at:entry(c))
    }
    func loop() {
        if repeatCorner != nil { repeatCorner = nil }
        else { repeatCorner = corner; jump(corner); playing = true }
    }
    func changeCamera() {
        if let practice { practice.nextCamera(); return }
        let all = drivingCameras
        chooseCamera(all[((all.firstIndex(of:camera) ?? -1)+1)%all.count])
    }
    var drivingCameras: [Camera] { features.researchAccess ? Camera.allCases : Camera.driving }
    func chooseCamera(_ view: Camera) {
        guard drivingCameras.contains(view) else { return }
        camera = view
        preferredCamera = view
        trial.storage?.set(view.rawValue,forKey:"apex.camera")
    }
    func begin() {
        guard events == nil else { return }
        if source != .usb { usb.scan(menusOnly:true) }
        if (trial.storage?.object(forKey:"apex.soundOn") as? Bool) != false && audio == nil { startAudio() }
        events = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [weak self] event in
            guard let self else { return event }
            if let window = event.window ?? NSApp.keyWindow, window.styleMask.contains(.resizable),
               Self.handleFullScreenShortcut(event, toggle:{ window.toggleFullScreen(nil) }) {
                return nil
            }
            if let introAdvance {
                guard !event.modifierFlags.contains(.command) else { return event }
                if event.type == .keyDown, !event.isARepeat, [36,49,76].contains(event.keyCode) {
                    introAdvance()
                }
                return nil
            }
            if let studioCommand {
                guard event.type == .keyDown else { keys.remove(event.keyCode); return event }
                nav.showPadHints = false
                if event.keyCode == 53 { if !event.isARepeat { studioCommand(.cancel) }; return nil }
                if event.window?.firstResponder is NSTextView || event.modifierFlags.contains(.command) { return event }
                switch event.keyCode {
                case 123: studioCommand(.move(-1,0))
                case 124: studioCommand(.move(1,0))
                case 125: studioCommand(.move(0,1))
                case 126: studioCommand(.move(0,-1))
                case 36: if !event.isARepeat { studioCommand(.accept) }
                case 33,30: studioCommand(.group(event.keyCode == 33 ? -1 : 1))
                case 49: if !event.isARepeat { studioCommand(.rotate) }
                default: return event
                }
                return nil
            }
            if menu.last == .online, !settings, panel == nil, online.phase == .idle,
               online.panel == .join || online.panel == .main, event.type == .keyDown {
                if event.modifierFlags.contains(.command), event.keyCode == 9 {
                    if !event.isARepeat { pasteRoom() }
                    return nil
                }
                if online.panel == .join, !event.modifierFlags.contains(.command) {
                    if event.keyCode == 51 || event.keyCode == 117 { online.erase(); return nil }
                    if let letters = event.charactersIgnoringModifiers?.uppercased(),
                       letters.count == 1, let c = letters.first, c.isLetter || c.isNumber || c == "-" {
                        if !event.isARepeat && c != "-" { online.enter(c) }
                        return nil
                    }
                }
            }
            guard !event.modifierFlags.contains(.command) else { return event }
            let key = event.keyCode
            if event.type == .keyUp { keys.remove(key); return event }
            if settings || panel != nil || !menu.isEmpty {
                if !settings, panel == nil, menu.last == .online, key != 53, event.window?.firstResponder is NSTextView { return event }
                nav.showPadHints = false
                switch key {
                case 53:
                    if !event.isARepeat {
                        if settings { backFromControls() }
                        else if panel != nil { panel = nil }
                        else { menuBack() }
                    }
                case 36,76,49: if !event.isARepeat { activateMenuItem() }
                case 123: moveMenuFocus(SIMD2(-1,0))
                case 124: moveMenuFocus(SIMD2(1,0))
                case 125: moveMenuFocus(SIMD2(0,1))
                case 126: moveMenuFocus(SIMD2(0,-1))
                default: return event
                }
                return nil
            }
            if eventMode != nil, key == 53, !event.isARepeat { pauseMenu(); return nil }
            guard !studying else { return event }
            if eventMode != nil, key == 49, running, !event.isARepeat { pauseMenu(); return nil }
            if eventMode?.isRace == true, key == 15, !event.isARepeat { restartEvent(); return nil }
            if let practice, practice.adjustAmount(key:key) { return nil }
            if event.isARepeat { return keys.contains(key) ? nil : event }
            if key == 53 { back(); return nil }
            if lab != nil { labKey(key); return nil }
            if key == 15 && drill != nil { retryDrive(); return nil }
            if key == 49 && drill?.ended == true { retryDrive(); return nil }
            switch key {
            case 49: if !event.isARepeat { playPause() }
            case 15: reset()
            case 8: if study == nil { changeCamera() }
            case 37: if study == nil && practice == nil { guide.toggle() }
            case 3 where track.grandPrix != nil, 11 where track.grandPrix != nil:
                keys.insert(key)
            case 12,14:
                if track.grandPrix != nil {
                    if playing && drive.formula?.setup.autoShift == false {
                        let speed = drive.pose.speed
                        drive.formula?.shift(key == 12 ? -1 : 1,speed:speed)
                    }
                    return nil
                }
                guard driving, source == .keyboard, vehicle != .formula else { return event }
                posture = .neutral
                keys.insert(key)
            case 18...21 where driving && source == .keyboard && vehicle != .formula:
                leanAmount = (Int(key)-17)*25
            case 0,1,2,13,123,124,125,126:
                if practice != nil { keys.insert(key) }
                else if driving { keys.insert(key) }
                else if key == 123 || key == 124 {
                    let delta: Float = key == 123 ? -1 : 1
                    if let run = study { scrubLesson(lessonPosition+delta/(run.end-run.start)) }
                    else { seek(pose.station+delta) }
                }
                else { return event }
            default: return event
            }
            return nil
        }
    }
    static func handleFullScreenShortcut(_ event: NSEvent, toggle: () -> Void) -> Bool {
        let shortcutModifiers: NSEvent.ModifierFlags = [.command,.control,.option,.shift]
        guard event.type == .keyDown,
              event.modifierFlags.intersection(shortcutModifiers) == [.command,.control],
              event.charactersIgnoringModifiers?.lowercased() == "f" else { return false }
        if !event.isARepeat { toggle() }
        return true
    }
    func pause() {
        secondInput = Controls(); secondLean = 0
        if second != nil { second?.lookingBack = false }
        lookingBack = false
        rearTurn = 0
        bumperLean = 0
        lab?.stop()
        usb.feedback.suspend()
        keys.removeAll()
        practice?.pointer = 0
        if practice?.exampleTime != nil { practice?.stopExample() }
        practice?.adjusting = false
        playing = false
        audio?.update(SoundState())
    }
    func chooseInput(_ selected: Source,persist: Bool = true) {
        if second != nil && selected != .gamepad { return }
        if selected == .usb && source == .usb { return }
        if selected != .gamepad { stopPadRumble() }
        wheel?.relinquishDevice()
        wheel = nil
        usb.close()
        if selected == .usb { usb.scan() }
        else if events != nil { usb.scan(menusOnly:true) }
        nav.endAdjustment()
        rawWheelBrake = 0
        rawWheelSteering = 0
        reading = Controls()
        bumperLean = 0
        lookingBack = false
        rearTurn = 0
        history.record("Input selected · "+selected.rawValue)
        source = selected
        if persist { trial.storage?.set(selected.rawValue,forKey:"apex.input") }
        deviceLabel = ""
        if selected == .wheel {
            guard let found = GCRacingWheel.connectedRacingWheels.first else {
                deviceLabel = "No racing wheel detected by macOS"
                return
            }
            do {
                try found.acquireDevice()
                wheel = found
                deviceLabel = found.vendorName ?? "Connected"
            } catch { deviceLabel = error.localizedDescription }
        }
    }
    func setFullBrakeTravel(_ travel: Float) {
        guard travel.isFinite else { return }
        fullBrakeTravel = clamp(travel,0.1,1)
        trial.storage?.set(fullBrakeTravel,forKey:"apex.fullWheelBrakeTravel")
    }
    var canCaptureKartLock: Bool {
        settings && tuningWheel && (source == .wheel || source == .usb) &&
            abs(rawWheelSteering) >= wheelResponse.minimumFraction && abs(rawWheelSteering) <= 1
    }
    func captureKartLock() {
        guard canCaptureKartLock else { return }
        gain = wheelResponse.gainForLock(fraction:abs(rawWheelSteering))
    }

    func calibratedWheelControls(_ input: Controls) -> Controls {
        let valid = input.steering.isFinite && input.brake.isFinite && input.gas.isFinite
        wheelBeforeCurve = valid ? input : Controls()
        if settings {
            rawWheelBrake = wheelBeforeCurve.brake
            rawWheelSteering = wheelBeforeCurve.steering
        }
        return wheelResponse.apply(wheelBeforeCurve)
    }
    private func controls() -> Controls {
        switch source {
        case .keyboard:
            func down(_ a: UInt16,_ b: UInt16) -> Float { keys.contains(a) || keys.contains(b) ? 1 : 0 }
            return Controls(steering:down(2,124)-down(0,123),gas:down(13,126),brake:down(1,125))
        case .gamepad:
            if settings { deviceLabel = firstPad?.controller?.vendorName ?? "No extended gamepad detected" }
            return Self.controls(firstPad)
        case .usb: return calibratedWheelControls(usb.read(setup:settings))
        case .wheel:
            guard let wheel, wheel.isAcquired else { return calibratedWheelControls(Controls()) }
            let sample = wheel.wheelInput.capture()
            return calibratedWheelControls(Controls(steering:clamp(sample.wheel.absoluteInput?.value ?? 0,-1,1),
                            gas:Self.pedalTravel(sample.acceleratorPedal?.pressedInput.value ?? 0),
                            brake:Self.pedalTravel(sample.brakePedal?.pressedInput.value ?? 0)))
        }
    }
    func tick(_ now: Double, pollPad: Bool = true) {
        let elapsed = max(0,Float(now-last))
        let dt = min(elapsed,0.08)
        last = now
        if pollPad {
            pollControllers(time:now,dt:dt)
        }
        // The title owns the motor voice until the dashboard takes over.
        if introAdvance != nil { return }
        defer {
            if running && menu.isEmpty && !settings && (driving || lab != nil) {
                driveDiagnostics.frame(at:ProcessInfo.processInfo.systemUptime-history.origin,interval:Double(elapsed)) {
                    let d = lab?.run.drive ?? drive, p = d.pose, f = usb.feedback
                    let raw = source == .usb || source == .wheel ? String(format:" (pre-curve S/G/B %+.0f/%.0f/%.0f)",100*wheelBeforeCurve.steering,100*wheelBeforeCurve.gas,100*wheelBeforeCurve.brake) : ""
                    return String(format:"%@ · %+.0f \(SpeedDisplay.current.rawValue) · steer %+.0f gas %.0f brake %.0f%@ · motor %.0f · reverse %@ · kerb %.0f loose %.0f · FFB %+.1f/%+.1f",
                                  EventTrack.model(d.lap.track).consumerTitle,SpeedDisplay.current.factor*dot(d.velocity,p.forward),100*p.input.steering,100*p.input.gas,100*p.input.brake,raw,
                                  100*p.input.driveThrottle(for:d.lap.vehicle),String(d.inReverse),100*d.kerb,100*d.verge,100*f.requested,100*f.lastSent)
                        + DriveDiagnostics.contactLine(d)
                }
            }
            if pollPad {
                let drives = padRumbleDrives
                firstRumble.update(controller:firstPad?.controller,drive:drives.first,strength:rumbleStrength,dt:dt,time:now)
                secondRumble.update(controller:secondPad?.controller,drive:drives.second,strength:rumbleStrength,dt:dt,time:now)
            } else { stopPadRumble() }
        }
        if settings { reading = controls() }
        if eventMode == .online, online.phase != .idle {
            onlineFrame(now,dt:dt,input:online.phase == .racing && menu.isEmpty && !settings ? controls() : Controls())
            if online.phase == .racing { updateAudio(drive,pose:pose,vehicle:vehicle,circuit:track,active:true) }
            return
        }
        if settings { return }
        if menu.last == .finish, raceEvent != nil {
            if meeting != nil && classifiedMeeting != nil {
                if nextRoundQueued { performEventAction(.nextRound) }
                return
            }
            if meeting?.qualifying == true, var race = raceEvent, race.pits != nil, let flagTime {
                var player = drive
                _ = race.settleField(since:flagTime,player:&player)
                raceEvent = race
                return
            }
            weatherElapsed += dt
            let simulationTime = raceTime(for:dt)
            if simulationTime > 0 { stepRace(simulationTime,input:Controls(),digital:false) }
            return
        }
        if !menu.isEmpty { return }
        if let lab {
            let input = controls()
            // Formula substeps at 120 Hz. Catch up after missed display
            // frames without replaying a long sleep on stale pedal inputs.
            let wasActive = lab.active
            lab.advance(min(elapsed,0.25),input:input,keyboard:source == .keyboard,aero:keys.contains(3),boost:keys.contains(11),sensitivity:sensitivity,
                        stick:source == .gamepad ? stickResponse : nil,wheel:source == .wheel || source == .usb)
            if lab.active && lab.run.ownsSteering && source == .usb && usb.inputsValid && NSApp?.isActive == true {
                usb.feedback.update(lab.run.drive,steering:wheelBeforeCurve.steering,dt:dt,range:wheelRange,lock:wheelRange*wheelResponse.lockFraction,poll:usb.lastPoll)
            } else { usb.feedback.suspend() }
            let d = lab.run.drive
            if wasActive && lab.page == .review { playSound(.finish) }
            updateAudio(d,pose:d.pose,vehicle:.formula,circuit:d.lap.track,active:lab.active)
            return
        }
        advance(track.grandPrix != nil ? min(elapsed,0.25) : dt)
        updateAudio(driving ? drive : nil,pose:pose,vehicle:vehicle,circuit:track,active:playing)
    }
    private func advancePractice(_ practice: LeanPractice, _ dt: Float) {
        let stick = source == .gamepad ? controls().steering : 0
        let axis = abs(stick) > 0.10 ? stick : 0
        let shoulders = source == .gamepad && (previousPad.left || previousPad.right)
        let demand = shoulders ? bumperLean : practice.demand(keys:keys,stick:axis)
        // Pause freezes the lap. A new input lets the player experiment
        // at this exact station, then relax back to neutral on release.
        if playing {
            let timing = course.leanTiming
            let window = timing.nextWindow(at:clock,repeating:repeatCorner?.number).window
            let number = timing.windows.firstIndex(where: { $0.apex == window.apex }) ?? 0
            if let r = scene.lean {
                practice.attempt.sample(cue:r.cue,number:number+1,sign:window.sign,demand:demand,dt:dt*practice.rate)
            }
        }
        practice.update(dt,demand:demand,playing:playing)
    }

    func advance(_ dt: Float) {
        if let practice, !settings { advancePractice(practice,dt) }
        guard playing else { return }
        if !driving { weatherElapsed += dt }
        if let run = study {
            let next = wrap(clock+dt*lessonRate,course.lap.duration)
            let left = wrap(course.lap.time(at:run.end)-clock,course.lap.duration)
            if left <= dt*lessonRate {
                clock = course.lap.time(at:run.end)
                playing = false
                rewindLesson = true
            } else { clock = next }
        } else if driving {
            advanceDrive(dt,controls(),digital:source == .keyboard)
        } else {
            clock = wrap(clock + (practice?.rate ?? rate)*dt,course.lap.duration)
            if let c = repeatCorner {
                let start = entry(c), extent = c.end + (practice == nil ? 9 : 3) - start
                if wrap(pose.station-start,track.length) > extent { jump(c) }
            }
        }
    }

    func leanCommand(for car: Drive, manual: Float) -> Float {
        guard car.lap.vehicle != .formula else { return 0 }
        if abs(manual) > 0.001 { return manual }
        return autoLean.command(for:car,course:course)
    }

    var fixedRaceClock: Bool { eventMode != .online && vehicle != .formula }

    private func raceTime(for frameTime: Float) -> Float {
        if fixedRaceClock { return raceEvent?.localGreenTime(frameTime) ?? frameTime }
        return raceEvent?.greenTime(frameTime) ?? frameTime
    }

    func advanceDrive(_ frameTime: Float, _ input: Controls, digital: Bool) {
        guard driving, playing, !settings, (menu.isEmpty || (eventMode == .online && menu == [.pause])), frameTime > 0 else { return }
        // Reverse the same continuous turn even when the button is tapped mid-sweep.
        // Latch one shoulder until fully forward, even across countersteer.
        if lookingBack {
            let starting = rearTurn == 0
            if starting { rearRival = nil; rearSide = drive.checkSide }
            let target = SideTraffic.checkTarget(racingField,from:drive.pose,track:drive.lap.track,retain:rearRival)
            rearRival = target?.number
            let aim = target?.angle ?? 0
            if starting && abs(aim) > 0.25 { rearSide = aim > 0 ? 1 : -1 }
            rearAim = starting ? aim : lerp(rearAim,aim,1-exp(-frameTime*10))
        }
        rearTurn = clamp(rearTurn + (lookingBack ? 1 : -1)*frameTime/0.16)
        let wasOutside = drive.outsideVenue
        weatherElapsed += frameTime
        if eventMode == .race && meeting?.qualifying != true {
            raceEvent?.stage(input,seconds:frameTime)
        }
        let lights = raceEvent?.countdown ?? 0
        var dt = raceTime(for:frameTime)
        if var approach = trialRunIn, drive.awaitingTimingLine || approach.remaining == 0 {
            let previous = approach.lights
            dt = approach.advance(dt,drive:&drive)
            if let previous, previous > 0, previous != approach.lights {
                playSound(approach.remaining == 0 ? .green : .countdown)
            }
            trialRunIn = approach.lights == nil ? nil : approach
        } else { trialRunIn = nil }
        if let remaining = raceEvent?.countdown, ceil(remaining) < ceil(lights) {
            playSound(remaining == 0 ? .green : .countdown)
        }
        guard dt > 0 else { return }
        drive.realisticDamage = formulaDamage && drill == nil
        if drive.formula != nil {
            drive.formula?.push = keys.contains(11)
            drive.formula?.aeroRequest = keys.contains(3)
        }
        let previous = drive.laps
        let timingActive = raceEvent?.playerFinish == nil && !drive.retired
        let manualLean = menu.isEmpty ? liveLean : 0
        drive.posture = vehicle != .formula && (automaticLean || manualLean != 0) ? .neutral : posture
        drive.thumbstickSteering = source == .gamepad && drill?.mode != .pedals
        drive.directPedals = source == .wheel || source == .usb
        drive.directWheel = (source == .wheel || source == .usb) && drill?.mode != .pedals
        drive.leanInput = leanCommand(for:drive,manual:manualLean)
        drive.sensitivity = sensitivity
        drive.stickResponse = stickResponse
        if drill != nil {
            let steps = max(1,Int(ceil(dt*120)))
            let step = dt/Float(steps)
            for _ in 0..<steps {
                guard let control = drill?.controls(input,for:drive,keyboard:digital) else { break }
                drive.advance(step,control,digital:digital && drillMode == .manual)
                drill?.record(drive,dt:step)
                if let completed = drill, completed.ended {
                    book.save(completed)
                    playSound(.finish)
                    pause()
                    return
                }
            }
        } else if raceEvent != nil { stepRace(dt,input:input,digital:digital) }
        else { SprintRace.advanceTrial(&trialField,drive:&drive,input:input,seconds:dt,digital:digital) }
        if !wasOutside && drive.outsideVenue && (eventMode == .trial || eventMode == .race) {
            pauseMenu()
            return
        }
        if raceEvent?.playerFinish == nil && source == .usb && usb.inputsValid && menu.isEmpty && drill?.mode != .pedals && !settings && NSApp?.isActive == true {
            usb.feedback.update(drive,steering:wheelBeforeCurve.steering,dt:dt,range:wheelRange,lock:wheelRange*wheelResponse.lockFraction,poll:usb.lastPoll)
        } else { usb.feedback.suspend() }
        if drill != nil { return }
        let oldSplits = trial.splits.count
        if timingActive { trial.update(drive,finished:previous != drive.laps,field:raceEvent,peer:second?.timing.sessionBests) }
        if let race = raceEvent, race.format.timed, previous != drive.laps, timingActive {
            print("[Race] \(race.format.label) · lap \(drive.laps) · green ticks \(race.greenTicks) · crossing \(race.time-drive.elapsed) · flag \(race.playerFinish != nil)")
        }
        let primaryDone = drive.retired || raceEvent?.playerFinish != nil
        let otherDone = second.map { $0.drive.retired || $0.finish != nil } ?? true
        if eventMode != .online && primaryDone && otherDone {
            pause()
            flagTime = raceEvent?.time
            menu = [.finish]
            return
        }
        if previous != drive.laps {
            if timingActive {
                playSound(trial.lapCue)
                if trial.improvement != nil, source == .gamepad, playing {
                    firstRumble.recordTap(rumbleStrength)
                }
            }
            trace = []; nextSample = 0
        } else if trial.splits.count > oldSplits, let cue = trial.sectorCue { playSound(cue) }
        if drive.elapsed >= nextSample {
            trace.append(pose)
            if trace.count > 3000 { trace.removeFirst(500) }
            nextSample = drive.elapsed+0.04
        }
    }

    var advice: String {
        let p = pose, c = corner
        let p1Rental = !track.isReversed && track.venue == .hindmarsh && vehicle == .electric
        if driving {
            let target = course.lap.pose(at:p.station)
            if drive.contact > 0 { return "You’re brushing the barrier. Ease off and steer gently back onto the track." }
            if drive.kerb > 0.2 { return "You’re riding the kerb. Keep your hands steady while the tyres cross the painted strip." }
            if drive.sliding { return "You’re asking too much of the tyres. Ease the steering and reduce speed before turn-in." }
            if distance(target.point,p.point) > 1.7 { return "Watch the gap to the coloured line. Aim for a smooth arc back toward it." }
            if drive.elapsed == 0 { return source == .keyboard ? "Use W or ↑ to accelerate, S or ↓ to brake and A/D or ←/→ to steer." : "Apply the accelerator to start the clock. Check pedal response in Controls." }
            if guide {
                let pedals = course.lap.pedalGuide.pedals(at:p.station,speed:p.speed)
                switch PedalAction(pedals) {
                case .accelerate: return "You have room to use power here. Follow the green cue as you build speed."
                case .coast: return "Release both pedals here. Coasting is enough to reach the next part of the bend at this speed."
                case .brake: return "At this speed, lifting alone leaves too much speed for the bend. Brake and watch the cue as the speed drops."
                }
            }
        }
        if p1Rental { return "P1 guide · "+Hindmarsh.cue(c)+" Demo inputs are estimates." }
        if p.input.brake > 0.03 {
            if vehicle == .formula { return "Bleed off pressure as grip shifts toward cornering. At lower speed there’s less aero load to help stop the car." }
            return "Do most of the braking with the kart straight. Ease off as you turn so the rear tyres can still hold the line."
        }
        if p.input.gas <= 0.08 && p.speed > 1 {
            return vehicle == .formula ? "Let the car rotate toward the later apex. Open up the exit before asking for full power." :
            "Let the kart roll. A solid rear axle resists turning, so unloading the inside rear helps the kart rotate."
        }
        if abs(track.delta(c.apex,p.station)) < (c.end-c.start)/2+4 {
            return vehicle == .electric ? vehicle.lesson : "Unwind the steering as you feed in power. A wider exit reduces scrub and carries speed onto the next straight."
        }
        return vehicle.lesson
    }
}

extension Circuit {
    func indexForTurn(_ i: Int) -> Int { (i + corners.count) % corners.count }
}
