import SwiftUI
import MetalKit
import GameController
import RacingCore

@MainActor final class MobileSession: ObservableObject {
    enum Phase { case menu, loading, driving, paused, finished, failed }
    @Published private(set) var phase = Phase.menu
    @Published var message = ""
    @Published var nightLighting = false
    @Published var steering: Float = 0
    @Published var gas: Float = 0
    @Published var brake: Float = 0
    @Published var steadyView = UserDefaults.standard.bool(forKey:"apex.steadyView") {
        didSet { UserDefaults.standard.set(steadyView,forKey:"apex.steadyView") }
    }
    @Published var muted = UserDefaults.standard.bool(forKey:"muted")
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
    var identity = DriverLook()
    private(set) var loadingTrack: EventTrack?
    private var meetingTrack: EventTrack?
    @Published private(set) var checkpoint = UserDefaults.standard.data(forKey:MobileMeetingSave.key)
        .flatMap { try? PropertyListDecoder().decode(MobileMeetingSave.self,from:$0) }
    private func save(_ value: MobileMeetingSave?) {
        checkpoint = value
        UserDefaults.standard.set(value.flatMap { try? PropertyListEncoder().encode($0) },forKey:MobileMeetingSave.key)
    }
    func continueMeeting(_ track: EventTrack) {
        guard phase == .menu, let checkpoint, let restored = checkpoint.restore(for:track) else { return }
        nightLighting = checkpoint.night
        start(track,mode:.race,laps:checkpoint.laps,difficulty:checkpoint.difficulty,event:true,preset:checkpoint.preset,rules:checkpoint.rules ?? .init(),timed:checkpoint.timed ?? false)
        meeting = restored
    }
    private(set) var meeting: RaceMeeting?
    @Published private(set) var result: RaceMeeting?
    var run: SoloRun?
    var renderer: MetalRenderer?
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

    func start(_ track: EventTrack, mode: GameMode, laps: Int, difficulty: RaceDifficulty, event: Bool = false, preset: RaceMeeting.Preset = .cup, rules: RaceMeeting.Rules = .init(), timed: Bool = false) {
        guard phase == .menu, GameFeatures.shipping.allows(mode),
              GameFeatures.shipping.admitsOffline(track), (1...12).contains(laps) else { return }
        self.timed = timed
        self.laps = laps
        self.difficulty = difficulty
        racing = mode == .race
        meetingTrack = racing && event ? track : nil
        meeting = racing && event ? .make(preset,rules:rules) : nil
        loadingTrack = track
        phase = .loading
        let id = UUID()
        request = id
        Self.loader.async {
            let site: CircuitTerrainStore.Site = track.isMonarto ? .monarto : track == .world(.nuriootpa) ? .nuriootpa : .bend
            let terrain = track.hasTerrain ? CircuitTerrainStore.bundledGrid(site) : nil
            let circuit = track.circuit(reverse:false,terrain:terrain)
            let course = Course(track:circuit,.electric,versus:.electric)
            do {
                guard let gpu = MTLCreateSystemDefaultDevice() else { throw CocoaError(.featureUnsupported) }
                let renderer = try MetalRenderer(gpu)
                DispatchQueue.main.async {
                    guard self.request == id else { return }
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
        result = nil
        let round = SoloRun(course:course,racing:racing,laps:meeting.flatMap { $0.qualifying ? $0.qualifyingLaps : nil } ?? laps,difficulty:difficulty,storage:.standard,grid:meeting?.grid,timed:timed && meeting?.qualifying != true)
        round.camera = run?.camera ?? Camera(rawValue:UserDefaults.standard.string(forKey:"apex.camera") ?? "")?.roadView ?? .chase
        round.guide = run?.guide ?? true
        run = round
        phase = .paused
        if active { resume() }
    }
    func fail(_ text: String) {
        pause()
        message = text
        phase = .failed
    }
    func exit() {
        request = UUID()
        pause()
        pressure = false
        loadingTrack = nil
        meetingTrack = nil
        meeting = nil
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
        steering = 0; gas = 0; brake = 0
        last = nil
        audio?.stop()
        UIApplication.shared.isIdleTimerDisabled = false
        if phase == .driving { phase = .paused }
    }
    func resume() {
        guard active, phase == .paused else { return }
        #if os(tvOS)
        guard gamepad != nil else { return }
        #endif
        last = nil
        padMenu = true
        padCamera = true
        renderer?.resetHistory()
        if !muted {
            if audio == nil { audio = MobileAudio() }
            audio?.start()
        }
        UIApplication.shared.isIdleTimerDisabled = true
        phase = .driving
    }
    func camera() {
        guard let run else { return }
        run.camera = run.camera == .chase ? .driver : .chase
        UserDefaults.standard.set(run.camera.rawValue,forKey:"apex.camera")
        renderer?.resetHistory()
        objectWillChange.send()
    }
    func frame(_ view: MTKView) {
        guard phase == .driving, let run, let renderer else { return }
        // Never advance a race behind an unavailable drawable.
        guard let target = view.currentDrawable else { last = nil; return }
        let now = CACurrentMediaTime()
        let elapsed = Float(now-(last ?? now))
        last = now
        guard elapsed <= 0.25 else { last = nil; return }
        let pad = gamepad
        #if os(tvOS)
        guard pad != nil else { pause(); return }
        #endif
        let menu = pad?.buttonMenu.isPressed == true, change = pad?.buttonY.isPressed == true
        defer { padMenu = menu; padCamera = change }
        if menu && !padMenu { pause(); return }
        if change && !padCamera { camera() }
        func pedal(_ value: Float) -> Float { max(0,(value-0.02)/0.98) }
        let keys = GCKeyboard.coalesced?.keyboardInput
        func down(_ code: GCKeyCode) -> Float { keys?.button(forKeyCode:code)?.isPressed == true ? 1 : 0 }
        let arrows = down(.rightArrow)-down(.leftArrow)
        let stick = pad?.leftThumbstick.xAxis.value ?? 0
        run.drive.virtualSteering = steering != 0 || arrows != 0 || pad == nil
        let input = Controls(steering:steering != 0 ? steering : arrows != 0 ? arrows : stick,
                             gas:max(gas,down(.upArrow),pedal(pad?.rightTrigger.value ?? 0)),
                             brake:max(brake,down(.downArrow),pedal(pad?.leftTrigger.value ?? 0)))
        let lights = run.lights, laps = run.drive.laps, hits = run.drive.impactCount
        let wasOutside = run.drive.outsideVenue
        run.advance(elapsed,input:input)
        if !wasOutside && run.drive.outsideVenue { pause(); return }
        if !muted {
            var cue: SoundCue?
            if lights != run.lights, let value = run.lights { cue = value == 0 ? .green : .countdown }
            let hit = hits != run.drive.impactCount ? ImpactSound(run.drive) : nil
            if laps != run.drive.laps { cue = .lap }
            audio?.update(run.sound,cue:cue,hit:hit)
        }
        var scene = run.scene
        scene.nightLighting = nightLighting
        scene.steadyView = steadyView
        scene.wear(identity)
        if !renderer.render(scene,to:target.texture,drawable:target,quality:profile.quality) {
            fail("Unable to draw this circuit. Try another venue.")
            return
        }
        objectWillChange.send()
        if run.field?.playerFinish != nil {
            pause()
            phase = .finished
            if let meeting {
                Task { @MainActor [weak self] in
                    while let self, self.phase == .finished, self.run === run {
                        if self.active, let score = run.resolveMeeting(meeting) {
                            // Persist before the player can suspend on the results screen.
                            if !score.complete, let track = self.meetingTrack {
                                self.save(MobileMeetingSave(score,track:track,difficulty:self.difficulty,laps:self.laps,night:self.nightLighting,timed:self.timed))
                            } else if score.complete, let track = self.meetingTrack, self.checkpoint?.restore(for:track) == meeting {
                                self.save(nil)
                            }
                            self.result = score
                            break
                        }
                        try? await Task.sleep(for:.milliseconds(20))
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
        override func draw(_ rect: CGRect) { session?.frame(self) }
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
        view.limit = session.profile.maxWidth
        if view.preferredFramesPerSecond != session.profile.fps {
            view.preferredFramesPerSecond = session.profile.fps
        }
        let paused = session.phase != .driving
        if view.isPaused != paused { view.isPaused = paused }
    }
}
