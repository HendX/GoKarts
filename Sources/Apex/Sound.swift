import Foundation
import simd
import os
import RacingCore

struct SoundState {
    var vehicle: Vehicle = .four
    var speed: Float = 0
    var throttle: Float = 0
    var kerb: Float = 0
    var slide: Float = 0, skid: Float = 0
    var level: Float = 0
    var rpm: Float = 0
    var wetness: Float = 0, verge: Float = 0, scraping: Float = 0
    var rainfall: Float = 0
    var ventilation = SIMD2<Float>.zero
    var indoor = false
    var reflections = WallReflections()
    var traffic = TrafficSound()
}

private struct RubberResonance {
    private var low: Float = 0, band: Float = 0

    // State-variable bandpass, driven by friction noise. The coefficients
    // are 2*sin(pi*frequency/48000) over the narrow range used below.
    mutating func sample(_ excitation: Float, coefficient: Float, damping: Float) -> Float {
        low += coefficient*band
        band += coefficient*(excitation-low-damping*band)
        return band
    }
}

// Synthesised at 48 kHz, with continuous phase across control and buffer updates.
struct EngineVoice {
    private var exhaust = SprintExhaust()
    private var phase: Float = 0
    private var tyrePhase: Float = 0
    private var roadPhase: Float = 0
    private var hz: Float = 40
    private var volume: Float = 0
    private var throttle: Float = 0, rolling: Float = 0, sprayGain: Float = 0
    private var noise: UInt32 = 1741
    private var looseLevel: Float = 0, scrapeLevel: Float = 0, gravelNoise: Float = 0
    private var rumble: Float = 0
    private var rubbing = RubberResonance(), skidding = RubberResonance()
    private var roadNoise: Float = 0, treadFlutter: Float = 0, skidLevel: Float = 0
    private var slide: Float = 0
    private var filteredNoise: Float = 0, tyrePitch: Float = 760

    mutating func sample(_ state: SoundState) -> Float {
        if state.level == 0 && volume < 0.000001 { return 0 }
        let speed = state.speed
        throttle += 0.0016*(state.throttle-throttle)
        let power = throttle
        let target: Float
        switch state.vehicle {
        case .rt8, .four, .two:
            let rpm = state.rpm > 0 ? state.rpm : state.vehicle.kartRPM(speed:speed,throttle:power) ?? 0
            target = rpm/(state.vehicle == .two ? 60 : 120)
        case .electric: target = 80+speed*26
        case .formula: target = state.rpm > 0 ? state.rpm*0.05 : 118+speed*7+power*35
        }
        hz += (target-hz)*0.0009
        let scale: Float = 2 * .pi / 48000
        phase += hz*scale
        if phase > 2 * .pi { phase -= 2 * .pi }
        roadPhase += speed/Circuit.rippleSpacing*scale
        if roadPhase > 2 * .pi { roadPhase -= 2 * .pi }

        noise = 1664525 &* noise &+ 1013904223
        let excitation = Float(noise>>8)/8388608-1
        filteredNoise += 0.18*(excitation-filteredNoise)
        roadNoise += 0.033*(filteredNoise-roadNoise)
        treadFlutter += 0.0014*(excitation-treadFlutter)
        let squeakPitch: Float = (state.indoor ? 865 : 740)+min(speed,35)*5-190*slide
        tyrePitch += 0.0006*(squeakPitch-tyrePitch)
        tyrePhase += (tyrePitch+380*treadFlutter)*scale
        if tyrePhase >= 2 * .pi { tyrePhase -= 2 * .pi }
        rolling += 0.002*(clamp(speed/7)-rolling)
        let running = rolling
        let note: Float
        if state.vehicle == .electric {
            note = (sin(phase)+0.22*sin(phase*2))*running*(0.085+power*0.23)
        } else if state.vehicle == .two {
            note = exhaust.sample(phase:phase,hz:hz,load:power,noise:filteredNoise)
        } else {
            let pulse = sin(phase)+0.65*sin(phase*2)+0.39*sin(phase*3)+0.21*sin(phase*6)
            note = pulse*(0.22+power*0.34+running*0.09)*(1+0.13*filteredNoise)
        }
        rumble += (state.kerb*running-rumble)*0.004
        looseLevel += (state.verge*running-looseLevel)*0.0009
        scrapeLevel += (state.scraping*running-scrapeLevel)*0.0014
        gravelNoise += 0.043*(filteredNoise-gravelNoise)
        let contact = running*(1-0.85*looseLevel)
        slide += (state.slide*contact-slide)*0.0008
        skidLevel += (state.skid*contact-skidLevel)*0.001
        volume += (state.level-volume)*0.002
        // Lateral slip excites a short rubber chirp. A sliding axle has a
        // lower, wider friction band that follows its speed relative to the floor.
        let chirp = rubbing.sample(state.indoor ? filteredNoise : excitation,
                                   coefficient:tyrePitch*scale,damping:0.22)
        let skidPitch = 260+min(24,speed*skidLevel)*(state.indoor ? 20 : 15)
        let scuff = skidding.sample(filteredNoise,coefficient:skidPitch*scale,damping:0.40)
        let singing = sin(tyrePhase)*(0.065+0.045*slide+0.28*treadFlutter)
        // The indoor scrub input also measures the work of a loaded, gripping
        // tyre. Let it sing near the limit before adding the rough sliding sound.
        let scrub: Float
        if state.indoor {
            let friction = slide*slide
            scrub = friction*(singing + 0.27*slide*chirp)
        } else {
            scrub = slide*(singing + 0.72*chirp)
        }
        let tyres = (scrub*(1-0.85*skidLevel)+skidLevel*(0.90*scuff+0.16*roadNoise))*(1-0.48*state.wetness)
        let rush = clamp(speed/75)
        sprayGain += 0.001*(state.wetness*running*0.66+state.rainfall*0.24-sprayGain)
        let spray = sprayGain*filteredNoise
        let gravel = looseLevel*(gravelNoise*1.85+filteredNoise*0.14)
        let scrape = scrapeLevel*(filteredNoise*0.42+gravelNoise*0.68)
        let air = rush*rush*(state.indoor ? roadNoise : filteredNoise)
        let paved = air+spray+rumble*(sin(roadPhase)*0.53+sin(2*roadPhase)*0.17+gravelNoise*0.42)
        let surface = (1-0.72*looseLevel)*paved+gravel+scrape+running*roadNoise*(state.indoor ? 0.028 : 0.21)
        return clamp((note+tyres+surface)*volume*0.12,-0.55,0.55)
    }
}

protocol GameAudioOutput: AnyObject {
    func update(_ state: SoundState)
    func setVolume(_ volume: Float)
    func play(_ cue: SoundCue, strength: Float)
    func hit(_ sound: ImpactSound)
}
extension GameAudioOutput {
    func hit(_ sound: ImpactSound) { play(.impact,strength:sound.strength) }
}

#if os(macOS)
final class GameSound: GameAudioOutput {
    let meter: AudioPlaybackMeter
    private let output: AudioOutputRecovery
    var outputChanged: ((_ deviceName: String, _ error: String) -> Void)?
    private struct Mailbox {
        var state = SoundState()
        var mix = RaceMix()
        var volume: Float = 0.8
        var pending: UInt32 = 0
        var impact: ImpactSound?
    }
    private let mailbox: OSAllocatedUnfairLock<Mailbox>
    private final class Render {
        var mixer = EffectsMixer()
        var current = Mailbox()
    }

    init(route: AudioOutputRoute? = nil, history: DiagnosticHistory = DiagnosticHistory()) {
        let meter = AudioPlaybackMeter()
        self.meter = meter
        let mailbox = OSAllocatedUnfairLock(initialState:Mailbox())
        self.mailbox = mailbox
        output = AudioOutputRecovery(route:route ?? MacAudioOutput(meter:meter,history:history) {
            Self.makeStereoRenderer(mailbox)
        },history:history)
    }

    var stereoRenderer: StereoRenderer { Self.makeStereoRenderer(mailbox) }

    private static func makeStereoRenderer(_ mailbox: OSAllocatedUnfairLock<Mailbox>) -> StereoRenderer {
        let render = Render()
        return { [mailbox, render] samples,frames in
            if let next = mailbox.withLockIfAvailable({ box in
                let snapshot = box
                box.pending = 0; box.impact = nil
                return snapshot
            }) {
                render.current = next
                render.mixer.mix = next.mix
                if let hit = next.impact { render.mixer.hit(hit) }
                if next.pending != 0 {
                    for index in 0...SoundCue.finish.rawValue where next.pending & (1 << index) != 0 {
                        if let cue = SoundCue(rawValue:index) {
                            render.mixer.trigger(cue)
                        }
                    }
                }
            }
            var peak = SIMD2<Float>.zero
            for i in 0..<frames {
                let frame = render.mixer.sample(render.current.state,volume:render.current.volume)
                samples[2*i] = frame.x
                samples[2*i+1] = frame.y
                peak = simd_max(peak,abs(frame))
            }
            return peak
        }
    }
    func update(_ state: SoundState) {
        mailbox.withLock { box in
            // Keep the previous waveform during its release at pause or finish.
            if state.level == 0 { box.state.level = 0 }
            else { box.state = state }
        }
    }
    func setMix(_ mix: RaceMix) { mailbox.withLock { $0.mix = mix } }
    func setVolume(_ volume: Float) { mailbox.withLock { $0.volume = clamp(volume) } }
    func hit(_ sound: ImpactSound) {
        mailbox.withLock { box in
            if sound.strength > (box.impact?.strength ?? 0) { box.impact = sound }
        }
    }
    func play(_ cue: SoundCue, strength: Float = 1) {
        if cue == .impact { hit(ImpactSound(strength:strength)); return }
        mailbox.withLock { $0.pending |= 1 << cue.rawValue }
    }

    func start() {
        output.start { [weak self] name,error in self?.outputChanged?(name,error) }
    }

    func testOutput() {
        output.test { [weak self] in self?.play(.green) }
    }

    deinit {
        mailbox.withLock { $0.volume = 0 }
        output.stop()
    }
}

#endif
