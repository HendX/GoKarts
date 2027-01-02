import SwiftUI
import Combine
import os
import MetalKit
import GameController
import RacingCore

@MainActor final class MobileSession: ObservableObject {
    enum Phase { case menu, loading, driving, paused, finished, failed }
    @Published private(set) var phase = Phase.menu
    @Published var message = ""
    @Published var nightLighting = false
    func restoreTrialLights() {
        nightLighting = UserDefaults.standard.bool(forKey:"mobile.trialNight")
    }
    func toggleLights(trial: Bool) {
        nightLighting.toggle()
        if trial { UserDefaults.standard.set(nightLighting,forKey:"mobile.trialNight") }
    }
    // Input is sampled directly at the start of a frame. Only the HUD needs
    // periodic view updates, never the app root or the Metal view.
    var steering: Float = 0
    var touchSteeringHeld = false
    var gas: Float = 0
    var brake: Float = 0
    final class HUDClock: ObservableObject {
        let objectWillChange = ObservableObjectPublisher()
        private var next: CFTimeInterval = 0
        func tick(_ now: CFTimeInterval, force: Bool) {
            guard force || now >= next else { return }
            next = now + 0.030
            objectWillChange.send()
        }
    }
    let hud = HUDClock()
    @Published var steadyView = UserDefaults.standard.bool(forKey:"apex.steadyView") {
        didSet { UserDefaults.standard.set(steadyView,forKey:"apex.steadyView") }
    }
    @Published var settingsOpen = false
    @Published var intermissionSelection: EventMenuAction?
    @Published var muted = UserDefaults.standard.bool(forKey:"muted") {
        didSet { UserDefaults.standard.set(muted,forKey:"muted") }
    }
    @Published var mix = RaceMix.load(.standard) {
        didSet { mix.save(.standard) }
    }
    @Published var gamepadResponse = StickResponse(rawValue:UserDefaults.standard.string(forKey:"mobile.stick") ?? "") ?? .low {
        didSet { UserDefaults.standard.set(gamepadResponse.rawValue,forKey:"mobile.stick") }
    }
    @Published var autoLean = AutoLean.saved(.standard) {
        didSet { UserDefaults.standard.set(autoLean.rawValue,forKey:AutoLean.key) }
    }
    @Published var guide = UserDefaults.standard.object(forKey:"mobile.guide") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(guide,forKey:"mobile.guide")
            run?.guide = guide
        }
    }
    var preferredCamera: Camera {
        run?.camera ?? Camera(rawValue:UserDefaults.standard.string(forKey:"apex.camera") ?? "")?.roadView ?? .chase
    }
    @Published var graphics = MobileGraphics(rawValue:UserDefaults.standard.string(forKey:"mobile.graphics") ?? "") ?? .standard {
        didSet { UserDefaults.standard.set(graphics.rawValue,forKey:"mobile.graphics") }
    }
    @Published var response = TouchSteering(rawValue:UserDefaults.standard.string(forKey:"mobile.steering") ?? "") ?? .standard {
        didSet { UserDefaults.standard.set(response.rawValue,forKey:"mobile.steering") }
    }
    @Published var mirrored = UserDefaults.standard.bool(forKey:"mobile.mirror") {
        didSet { UserDefaults.standard.set(mirrored,forKey:"mobile.mirror") }
    }
    @Published private var pressure = false
    @Published private var hot = ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
    var profile: MobileGraphics { graphics.effective(constrained:hot || pressure) }
    func thermalChanged() {
        hot = ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
    }
    func memoryWarning() {
        pressure = true
        renderer?.releaseTargets()
    }
    // The Siri Remote may become current while an extended gamepad is connected.
    var gamepad: GCExtendedGamepad? {
        GCController.current?.extendedGamepad ?? GCController.controllers().compactMap(\.extendedGamepad).first
    }
    #if os(tvOS)
    @Published var preferRemote = UserDefaults.standard.bool(forKey:"tv.preferRemote") {
        didSet { UserDefaults.standard.set(preferRemote,forKey:"tv.preferRemote") }
    }
    @Published var tiltEnabled = UserDefaults.standard.object(forKey:"tv.tilt") as? Bool ?? true {
        didSet { UserDefaults.standard.set(tiltEnabled,forKey:"tv.tilt") }
    }
    private var remoteInput = RemoteDriveInput()
    private var remoteSteering = RemoteSteering()
    private var activatedMotion: GCMotion?
    private func releaseController() {
        activatedMotion?.sensorsActive = false
        activatedMotion = nil
        raceController = nil
    }
    private(set) var raceController: GCController?
    var availableController: GCController? {
        let devices = GCController.controllers()
        let pad = devices.first { $0 === GCController.current && $0.extendedGamepad != nil }
            ?? devices.first { $0.extendedGamepad != nil }
        let remotes = devices.filter { $0.extendedGamepad == nil && $0.microGamepad != nil }
        let remote = remotes.first { $0 === GCController.current } ?? remotes.first
        return preferRemote ? remote ?? pad : pad ?? remote
    }
    var canDrive: Bool { availableController != nil }
    var usingRemote: Bool { (raceController ?? availableController)?.extendedGamepad == nil && canDrive }
    var hasTiltRemote: Bool {
        GCController.controllers().contains { $0.extendedGamepad == nil && $0.microGamepad != nil && $0.motion != nil }
    }
    var usingTilt: Bool { usingRemote && tiltEnabled && (raceController ?? availableController)?.motion != nil }
    private func remoteControls(_ remote: GCMicroGamepad, run: SoloRun, dt: Float) -> Controls {
        let ring = remote.dpads[GCInputDirectionalCardinalDpad]
        let click = ring?.xAxis.value ?? 0
        var gravity: SIMD3<Float>?
        if tiltEnabled, let motion = raceController?.motion {
            let g = motion.hasGravityAndUserAcceleration ? motion.gravity : motion.acceleration
            gravity = SIMD3(Float(g.x),Float(g.y),Float(g.z))
        }
        let axis = remoteSteering.axis(gravity:gravity,touch:remote.dpad.xAxis.value,click:click,dt:dt)
        // buttonA also fires for outer-ring clicks on newer remotes.
        let center = remote.buttons[GCInputDirectionalCenterButton]?.isPressed
            ?? (remote.buttonA.isPressed && click == 0)
        return remoteInput.sample(axis:axis,coast:center,brake:remote.buttonX.isPressed,
                                  lights:run.lights,stopped:run.drive.pose.speed <= 0.01,dt:dt)
    }
    #endif
    var identity = DriverLook()
    private(set) var loadingTrack: EventTrack?
    @Published private(set) var loadingCircuit: Circuit?
    private var meetingTrack: EventTrack?
    @Published private(set) var checkpoint = MobileMeetingSave.load(from:.standard)
    var classifying: Bool { phase == .finished && meeting != nil && result == nil }
    func continueMeeting(_ track: EventTrack) {
        guard phase == .menu, let checkpoint, let restored = checkpoint.restore(for:track,features:.mobile) else { return }
        nightLighting = checkpoint.night
        start(track,mode:.race,laps:checkpoint.laps,difficulty:checkpoint.difficulty,event:true,preset:checkpoint.preset,rules:checkpoint.rules ?? .init(),timed:checkpoint.timed ?? false)
        meeting = restored
    }
    private(set) var meeting: RaceMeeting?
    @Published private(set) var quickResult: RaceOrder?
    @Published private(set) var provisionalGrid: ProvisionalGrid?
    @Published private(set) var result: RaceMeeting?
    var run: SoloRun?
    var renderer: MetalRenderer?
    #if DEBUG
    private struct Stage {
        var total = 0.0, peak = 0.0
        mutating func add(_ seconds: Double) {
            total += seconds
            peak = max(peak,seconds)
        }
        func report(_ count: Int) -> String {
            String(format:"%.2f/%.2f",total*1000/Double(max(1,count)),peak*1000)
        }
    }
    private struct Trace {
        var start = CACurrentMediaTime()
        var frames = 0, misses = 0, stalls = 0, busy = 0
        var worstFrame = 0.0
        var drawable = Stage(), handoff = Stage(), simulation = Stage(), scene = Stage(), encode = Stage()
    }
    private var trace = Trace()
    private struct Presentation {
        var first = 0.0, last = 0.0, longest = 0.0
        var intervals = 0, late = 0
        var latency = Stage()
        var worstWait = 0.0, worstHandoff = 0.0, worstSampleGap = 0.0
        mutating func record(_ time: Double, sampled: Double, targetFPS: Int, wait: Double, handoff: Double, sampleGap: Double) {
            guard time > last else { return }
            if last == 0 { first = time }
            else {
                if time-last > 1.5/Double(targetFPS) { late += 1 }
                latency.add(time-sampled)
                if time-last > longest {
                    longest = time-last
                    worstWait = wait
                    worstHandoff = handoff
                    worstSampleGap = sampleGap
                }
                intervals += 1
            }
            last = time
        }
        mutating func report() -> String {
            guard intervals > 0 else { return " · presentation unavailable" }
            let fps = Double(intervals)/(last-first)
            first = last
            let display = String(format:" · %.1f presented fps · longest gap %.1f ms",fps,longest*1000)
            let detail = " · gaps>1.5 frames \(late) · sample to display avg/max ms \(latency.report(intervals))"
            let hitch = late == 0 ? "" : String(format:" · worst gap (ms) · frame interval %.2f drawable %.2f handoff %.2f",
                worstSampleGap*1000,worstWait*1000,worstHandoff*1000)
            intervals = 0
            longest = 0
            late = 0
            latency = Stage()
            return display + detail + hitch
        }
    }
    private var presentation = OSAllocatedUnfairLock(initialState:Presentation())
    #if os(iOS)
    private struct TouchSample: Sendable {
        let control: String
        let delivery, received: Double
    }
    private var touches: [TouchSample] = []
    func traceTouch(_ control: String, timestamp: TimeInterval) {
        let delivery = ProcessInfo.processInfo.systemUptime-timestamp
        touches.append(TouchSample(control:control,delivery:delivery,received:CACurrentMediaTime()))
    }
    #endif
    private func reportTrace(_ now: Double, settings: MobileGraphics) {
        let duration = now-trace.start
        guard duration >= 5 else { return }
        let n = trace.frames
        let summary = String(format:"[Drive] %.1f/%d submitted fps · longest %.1f ms",Double(n)/duration,settings.fps,trace.worstFrame*1000)
        #if os(iOS)
        let wait = " · avg/max ms drawable \(trace.drawable.report(n)) handoff \(trace.handoff.report(n)) busy \(trace.busy)"
        #else
        let wait = " · avg/max ms drawable \(trace.drawable.report(n))"
        #endif
        let cpu = wait + " sim \(trace.simulation.report(n)) scene \(trace.scene.report(n)) encode \(trace.encode.report(n))"
        let state = " · missed \(trace.misses) stalls>250ms \(trace.stalls) · \(settings.rawValue) thermal \(ProcessInfo.processInfo.thermalState.rawValue)"
        let display = presentation.withLock { $0.report() }
        print(summary + display + cpu + state + " · " + RenderTelemetry.shared.report)
        trace = Trace(start:now)
    }
    #endif
    #if os(tvOS)
    static let television = true
    #else
    static let television = false
    #endif
    private var resolution = OSAllocatedUnfairLock(initialState:MobileSceneScale(.standard,television:MobileSession.television))
    private var last: CFTimeInterval?
    private var padMenu = false
    private var padCamera = false
    private var audio: MobileAudio?
    private var timed = false
    private var laps = 3
    private var racing = false
    private var difficulty = RaceDifficulty.club
    private var active = true
    private var request = UUID()
    // Avoid building multiple full venues simultaneously after a cancelled selection.
    private static let loader = DispatchQueue(label:"Apex.venue",qos:.userInitiated)

    func start(_ track: EventTrack, mode: GameMode, laps: Int, difficulty: RaceDifficulty, event: Bool = false, preset: RaceMeeting.Preset = .initial, rules: RaceMeeting.Rules = .init(), timed: Bool = false, eventGrid: QuickGrid = .four) {
        guard phase == .menu, GameFeatures.mobile.allows(mode),
              GameFeatures.mobile.admitsOffline(track), RaceFormat.lengths.contains(laps) else { return }
        self.timed = timed
        self.laps = laps
        self.difficulty = difficulty
        racing = mode == .race
        meetingTrack = racing && event ? track : nil
        meeting = racing && event ? .make(preset,rules:rules,opponents:eventGrid.opponents) : nil
        loadingTrack = track
        loadingCircuit = nil
        phase = .loading
        let id = UUID()
        request = id
        Self.loader.async {
            let site: CircuitTerrainStore.Site = track.isMonarto ? .monarto : track == .world(.nuriootpa) ? .nuriootpa : .bend
            let terrain = track.hasTerrain ? CircuitTerrainStore.bundledGrid(site) : nil
            let circuit = track.circuit(reverse:false,terrain:terrain)
            // Use this exact circuit for both the loading graphic and race.
            DispatchQueue.main.async {
                guard self.request == id, self.phase == .loading else { return }
                self.loadingCircuit = circuit
            }
            let course = Course(track:circuit,.electric,versus:.electric)
            do {
                guard let gpu = MTLCreateSystemDefaultDevice() else { throw CocoaError(.featureUnsupported) }
                let renderer = try MetalRenderer(gpu)
                DispatchQueue.main.async {
                    guard self.request == id else { return }
                    self.loadingCircuit = nil
                    self.renderer = renderer
                    self.reset(course)
                }
            } catch {
                DispatchQueue.main.async {
                    guard self.request == id else { return }
                    self.fail(error.localizedDescription)
                }
            }
        }
    }
    func nextRace() {
        guard phase == .finished, let result, !result.complete, let run else { return }
        meeting = result
        reset(run.course)
    }
    func reset(_ course: Course) {
        guard !classifying else { return }
        if phase == .finished { audio?.stop(); audio = nil }
        quickResult = nil
        result = nil
        intermissionSelection = nil
        let format = RaceFormat.local(timed:timed,amount:laps).session(meeting)
        let round = SoloRun(course:course,racing:racing,laps:format.amount,difficulty:difficulty,storage:.standard,grid:meeting?.grid,timed:format.timed,
                            quickGrid:UserDefaults.standard.string(forKey:"mobile.grid").flatMap(QuickGrid.init) ?? .four,
                            traffic:UserDefaults.standard.string(forKey:"mobile.traffic").flatMap(TrialTraffic.init) ?? .solo,
                            qualifying:meeting?.qualifying == true)
        round.camera = preferredCamera
        round.guide = guide
        run = round
        phase = .paused
        if active { resume() }
    }
    func fail(_ text: String) {
        pause()
        loadingCircuit = nil
        message = text
        phase = .failed
    }
    // One-shot return route survives teardown of the race view, never a relaunch.
    var reopenQuickSetup = false
    func exit(toSetup: Bool = false) {
        guard !classifying else { return }
        reopenQuickSetup = toSetup
        request = UUID()
        pause()
        pressure = false
        loadingCircuit = nil
        loadingTrack = nil
        meetingTrack = nil
        meeting = nil
        quickResult = nil
        result = nil
        run = nil
        renderer = nil
        audio = nil
        phase = .menu
    }
    func focus(_ foreground: Bool) {
        active = foreground
        thermalChanged()
        if !active {
            pause()
            renderer?.releaseTargets()
        }
    }
    func resetAudio() { pause(); audio = nil }
    func pause() {
        #if os(tvOS)
        releaseController()
        #endif
        touchSteeringHeld = false; steering = 0; gas = 0; brake = 0
        last = nil
        audio?.stop()
        #if DEBUG && os(iOS)
        touches.removeAll()
        #endif
        UIApplication.shared.isIdleTimerDisabled = false
        if phase == .driving { intermissionSelection = nil; phase = .paused }
    }
    func resume() {
        guard active, phase == .paused else { return }
        #if os(tvOS)
        guard let device = availableController else { return }
        raceController = device
        remoteInput = RemoteDriveInput()
        remoteSteering = RemoteSteering()
        if device.extendedGamepad == nil, let remote = device.microGamepad {
            remote.allowsRotation = false
            remote.reportsAbsoluteDpadValues = false
            if tiltEnabled, let motion = device.motion, motion.sensorsRequireManualActivation, !motion.sensorsActive {
                motion.sensorsActive = true
                activatedMotion = motion
            }
        }
        #endif
        last = nil
        #if os(iOS)
        frameGeneration &+= 1
        #endif
        padMenu = true
        padCamera = true
        renderer?.resetHistory()
        if !muted {
            if audio == nil { audio = MobileAudio() }
            audio?.start()
        }
        #if DEBUG
        #if os(tvOS)
        let input = usingTilt ? "Remote tilt" : usingRemote ? "Remote touch" : "gamepad"
        let course = run.map { EventTrack.publicLabel($0.course.lap.track.name) } ?? "unknown"
        print("[Drive] tvOS · \(course) · \(input) · \(run?.mapCars.count ?? 0) rivals · night \(nightLighting)")
        #endif
        trace = Trace()
        presentation = OSAllocatedUnfairLock(initialState:Presentation())
        print("[Drive] Metal \(renderer?.deviceName ?? "unknown") · \(profile.rawValue) · target \(profile.fps) fps")
        #endif
        UIApplication.shared.isIdleTimerDisabled = true
        phase = .driving
    }
    func camera() {
        let next: Camera = preferredCamera == .chase ? .driver : .chase
        run?.camera = next
        UserDefaults.standard.set(next.rawValue,forKey:"apex.camera")
        renderer?.resetHistory()
        objectWillChange.send()
    }
    private func standardControls(_ pad: GCExtendedGamepad?,run: SoloRun) -> Controls {
        func pedal(_ value: Float) -> Float { max(0,(value-0.02)/0.98) }
        let keys = GCKeyboard.coalesced?.keyboardInput
        func down(_ code: GCKeyCode) -> Float { keys?.button(forKeyCode:code)?.isPressed == true ? 1 : 0 }
        let arrows = down(.rightArrow)-down(.leftArrow)
        let stick = pad?.leftThumbstick.xAxis.value ?? 0
        run.drive.stickResponse = touchSteeringHeld ? response.response : arrows != 0 || pad == nil ? .low : gamepadResponse
        run.drive.directPedals = gas > 0 || brake > 0 || (pad == nil && keys == nil)
        run.drive.virtualSteering = touchSteeringHeld || arrows != 0 || pad == nil
        return Controls(steering:touchSteeringHeld ? steering : arrows != 0 ? arrows : stick,
                             gas:max(gas,down(.upArrow),pedal(pad?.rightTrigger.value ?? 0)),
                             brake:max(brake,down(.downArrow),pedal(pad?.leftTrigger.value ?? 0)))
    }
    #if os(iOS)
    fileprivate var frameGeneration = 0
    fileprivate func skippedTick() {
        #if DEBUG
        trace.busy += 1
        #endif
    }
    #endif
    func frame(_ drawable: CAMetalDrawable?, wait: Double = 0, ready: Double = 0) {
        guard phase == .driving, let run, let renderer else { return }
        // Never advance a race behind an unavailable drawable.
        #if DEBUG
        defer { reportTrace(CACurrentMediaTime(),settings:profile) }
        #endif
        guard let target = drawable else {
            #if DEBUG
            trace.misses += 1
            #endif
            last = nil
            return
        }
        let now = CACurrentMediaTime()
        #if DEBUG
        if let last {
            trace.worstFrame = max(trace.worstFrame,now-last)
            if now-last > 0.25 { trace.stalls += 1 }
        }
        #endif
        let elapsed = Float(now-(last ?? now))
        last = now
        guard elapsed <= 0.25 else { return }
        #if os(tvOS)
        guard let device = raceController, GCController.controllers().contains(where:{ $0 === device }) else {
            pause()
            return
        }
        let pad = device.extendedGamepad
        #else
        let pad = gamepad
        #endif
        let menu = pad?.buttonMenu.isPressed == true, change = pad?.buttonY.isPressed == true
        defer { padMenu = menu; padCamera = change }
        if menu && !padMenu { pause(); return }
        if change && !padCamera { camera() }
        let input: Controls
        #if os(tvOS)
        if pad == nil, let remote = device.microGamepad {
            input = remoteControls(remote,run:run,dt:elapsed)
            run.drive.stickResponse = .circuit
            run.drive.directPedals = true
            run.drive.virtualSteering = true
        } else {
            input = standardControls(pad,run:run)
        }
        #else
        input = standardControls(pad,run:run)
        #endif
        let lights = run.lights, laps = run.drive.laps, hits = run.drive.impactCount
        let sectors = run.timing.splits.count
        let wasOutside = run.drive.outsideVenue
        #if DEBUG
        #if targetEnvironment(simulator)
        // Simulator drawables have no hardware presentation timestamp.
        #if os(iOS)
        touches.removeAll()
        #endif
        #else
        let sample = CACurrentMediaTime()
        let targetFPS = profile.fps
        #if os(iOS)
        let pending = touches
        touches.removeAll()
        let axes = (gas:input.gas,brake:input.brake,steering:input.steering)
        #endif
        let handoff = ready > 0 ? now-ready : 0
        target.addPresentedHandler { [presentation] drawable in
            let presented = drawable.presentedTime
            presentation.withLock {
                $0.record(presented,sampled:sample,targetFPS:targetFPS,wait:wait,handoff:handoff,sampleGap:Double(elapsed))
            }
            #if os(iOS)
            for touch in pending {
                let wait = sample-touch.received
                let value = touch.control == "GAS" ? axes.gas : touch.control == "BRAKE" ? axes.brake : axes.steering
                let stages = String(format:" · delivery %.1f ms · sample wait %.1f ms · input %.2f",touch.delivery*1000,wait*1000,value)
                let display = presented > 0 ? String(format:" · sample to display %.1f ms · total %.1f ms",
                    (presented-sample)*1000,(touch.delivery+wait+presented-sample)*1000) : " · display unavailable"
                let state = lights == nil ? " · racing" : " · start lights"
                let neutral = value == 0 ? " · neutral at sample" : ""
                print("[Drive] " + touch.control + stages + display + state + neutral)
            }
            #endif
        }
        #endif
        let simulationStart = CACurrentMediaTime()
        #endif
        run.drive.leanInput = autoLean.command(for:run.drive,course:run.course)
        run.advance(elapsed,input:input)
        #if DEBUG
        let simulationEnd = CACurrentMediaTime()
        #endif
        if !wasOutside && run.drive.outsideVenue { pause(); return }
        if !muted && run.field?.playerFinish == nil {
            var cue: SoundCue?
            if lights != run.lights, let value = run.lights { cue = value == 0 ? .green : .countdown }
            let hit = hits != run.drive.impactCount ? ImpactSound(run.drive) : nil
            if laps != run.drive.laps { cue = run.timing.lapCue }
            else if sectors < run.timing.splits.count { cue = run.timing.sectorCue }
            audio?.update(run.sound,cue:cue,hit:hit,mix:mix)
        }
        var scene = run.scene
        scene.nightLighting = nightLighting
        scene.steadyView = steadyView
        scene.wear(identity)
        let settings = profile
        #if DEBUG
        let encodeStart = CACurrentMediaTime()
        #endif
        if resolution.withLock({ $0.profile != settings }) {
            resolution = OSAllocatedUnfairLock(initialState:MobileSceneScale(settings,television:Self.television))
        }
        let scale = resolution.withLock { $0.value }
        let drawn = renderer.render(scene,to:target.texture,drawable:target,quality:settings.quality,
                                    sceneScale:scale,gpuTime:{ [resolution] seconds in
            resolution.withLock { $0.record(seconds:seconds,renderedScale:scale) }
        })
        if !drawn {
            fail("Unable to draw this circuit. Try another venue.")
            return
        }
        #if DEBUG
        trace.frames += 1
        trace.drawable.add(wait)
        #if os(iOS)
        trace.handoff.add(now-ready)
        #endif
        trace.simulation.add(simulationEnd-simulationStart)
        trace.scene.add(encodeStart-simulationEnd)
        trace.encode.add(CACurrentMediaTime()-encodeStart)
        #endif
        hud.tick(now,force:lights != run.lights)
        if run.field?.playerFinish != nil {
            // Silence the drivetrain but let the short flag sound resolve.
            // A restart replaces this output, so it cannot stop a new race.
            touchSteeringHeld = false; steering = 0; gas = 0; brake = 0; last = nil
            UIApplication.shared.isIdleTimerDisabled = false
            intermissionSelection = nil
            #if os(tvOS)
            releaseController()
            #endif
            provisionalGrid = run.field?.provisionalGrid(meeting,best:run.drive.best)
            phase = .finished
            if !muted, let output = audio {
                output.update(SoundState(),cue:.finish,hit:nil,mix:mix)
                Task { @MainActor [weak self, weak output] in
                    try? await Task.sleep(for:.milliseconds(650))
                    guard let self, self.phase == .finished, self.audio === output else { return }
                    output?.stop()
                }
            } else { audio?.stop() }
            if meeting == nil, let field = run.field {
                quickResult = RaceOrder(race:field,drive:run.drive)
                Task { @MainActor [weak self] in
                    while let self, self.run === run, self.phase == .finished {
                        if self.active {
                            let done = run.advanceFinishers()
                            if let field = run.field { self.quickResult = RaceOrder(race:field,drive:run.drive) }
                            if done { return }
                        }
                        try? await Task.sleep(for:.milliseconds(16))
                    }
                }
            }
            if let meeting {
                Task { @MainActor [weak self] in
                    let limit = run.field?.settlementBatches ?? 1
                    var batches = 0
                    while let self, self.classifying, self.run === run {
                        if self.active {
                            if let score = run.resolveMeeting(meeting), let track = self.meetingTrack {
                                do {
                                    self.checkpoint = try MobileMeetingSave.classify(score,after:meeting,track:track,
                                        difficulty:self.difficulty,laps:self.laps,night:self.nightLighting,
                                        timed:self.timed,storage:.standard,features:.mobile)
                                    self.result = score
                                } catch {
                                    self.fail("Unable to save this result. Your previous checkpoint is unchanged.")
                                }
                                return
                            }
                            batches += 1
                            let grid = run.field?.provisionalGrid(meeting,best:run.drive.best)
                            if self.provisionalGrid != grid { self.provisionalGrid = grid }
                            if batches >= limit {
                                self.fail("Unable to classify the field. Your previous checkpoint is unchanged.")
                                return
                            }
                        }
                        try? await Task.sleep(for:.milliseconds(8))
                    }
                }
            }
        }
    }
}

struct DriveView: UIViewRepresentable {
    let session: MobileSession
    final class Display: MTKView {
        weak var session: MobileSession?
        var limit: CGFloat = 1600 {
            didSet { if limit != oldValue { setNeedsLayout() } }
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            let scale = min(traitCollection.displayScale,limit/max(1,bounds.width))
            let size = CGSize(width:floor(bounds.width*scale),height:floor(bounds.height*scale))
            if drawableSize != size { drawableSize = size }
        }
        #if os(iOS)
        // Use MTKView for display pacing only. Never call currentDrawable
        // on this path. Waiting for a free surface can block UIKit for a frame.
        private let acquisition = DispatchQueue(label:"Drive.drawable",qos:.userInteractive)
        private var waiting = false
        override func draw(_ rect: CGRect) {
            guard let session, session.phase == .driving, let surface = layer as? CAMetalLayer,
                  window != nil, drawableSize.width > 0, drawableSize.height > 0 else { return }
            guard !waiting else { session.skippedTick(); return }
            waiting = true
            let generation = session.frameGeneration
            acquisition.async { [weak self] in
                let start = CACurrentMediaTime()
                let drawable = surface.nextDrawable()
                let ready = CACurrentMediaTime()
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.waiting = false
                    guard let session = self.session, self.window != nil, !self.isPaused,
                          generation == session.frameGeneration else { return }
                    if let drawable, (drawable.texture.width != Int(self.drawableSize.width) ||
                                      drawable.texture.height != Int(self.drawableSize.height)) { return }
                    session.frame(drawable,wait:ready-start,ready:ready)
                }
            }
        }
        #else
        override func draw(_ rect: CGRect) {
            guard let session, session.phase == .driving else { return }
            #if DEBUG
            let start = CACurrentMediaTime()
            let drawable = currentDrawable
            session.frame(drawable,wait:CACurrentMediaTime()-start)
            #else
            session.frame(currentDrawable)
            #endif
        }
        #endif
    }
    func makeUIView(context: Context) -> Display {
        let view = Display(frame:.zero,device:MTLCreateSystemDefaultDevice())
        view.session = session
        view.autoResizeDrawable = false
        view.isUserInteractionEnabled = false
        view.framebufferOnly = true
        return view
    }
    func updateUIView(_ view: Display, context: Context) {
        view.limit = session.profile.outputWidth(television:MobileSession.television)
        if view.preferredFramesPerSecond != session.profile.fps {
            view.preferredFramesPerSecond = session.profile.fps
        }
        let paused = session.phase != .driving
        if view.isPaused != paused { view.isPaused = paused }
    }
}
