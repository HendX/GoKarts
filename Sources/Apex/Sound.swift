import Foundation
import simd
import os
import RacingCore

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
