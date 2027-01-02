import AVFoundation
import os

/// Keep the existing 48 kHz stereo mixer independent of the hardware sample rate.
final class MobileAudio {
    struct Packet {
        var state = SoundState()
        var mix = RaceMix()
        var cue: SoundCue?
        var hit: ImpactSound?
    }
    private let packet = OSAllocatedUnfairLock(initialState:Packet())
    // AVAudioSession is process-wide. Serialize even across race restarts.
    // setActive can block on a route change on iOS and tvOS, including older releases.
    private static let control = DispatchQueue(label:"kart.audio.control",qos:.userInitiated)
    private let generation = OSAllocatedUnfairLock(initialState:0)
    private var engine: AVAudioEngine? // accessed only on control
    private final class Voice {
        var mixer = EffectsMixer()
        var state = SoundState()
    }

    private func makeEngine() -> AVAudioEngine {
        let engine = AVAudioEngine()
        let voice = Voice(), data = packet
        let format = AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)!
        let node = AVAudioSourceNode(format:format) { _,_,count,buffers in
            let channels = UnsafeMutableAudioBufferListPointer(buffers)
            guard channels.count == 2, let l = channels[0].mData, let r = channels[1].mData else { return -1 }
            if let next = data.withLockIfAvailable({ value -> Packet in
                defer { value.cue = nil; value.hit = nil }
                return value
            }) {
                voice.state = next.state
                voice.mixer.mix = next.mix
                if let sound = next.hit { voice.mixer.hit(sound) }
                if let cue = next.cue { voice.mixer.trigger(cue) }
            }
            let left = l.assumingMemoryBound(to:Float.self), right = r.assumingMemoryBound(to:Float.self)
            for i in 0..<Int(count) {
                let sample = voice.mixer.sample(voice.state,volume:0.75)
                left[i] = sample.x
                right[i] = sample.y
            }
            return noErr
        }
        engine.attach(node)
        engine.connect(node,to:engine.mainMixerNode,format:format)
        return engine
    }
    func start() {
        let request = generation.withLock { $0 += 1; return $0 }
        Self.control.async { [self] in
            guard generation.withLock({ $0 == request }) else { return }
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.ambient)
                try session.setActive(true)
                // A pause, interruption or exit can arrive during activation.
                guard generation.withLock({ $0 == request }) else { return }
                if engine == nil { engine = makeEngine() }
                guard generation.withLock({ $0 == request }) else { return }
                try engine?.start()
            } catch { NSLog("Kart audio unavailable: %@",error.localizedDescription) }
        }
    }
    func update(_ state: SoundState, cue: SoundCue?, hit: ImpactSound?, mix: RaceMix) {
        packet.withLock { packet in
            if let hit, hit.strength > (packet.hit?.strength ?? 0) { packet.hit = hit }
            packet.state = state
            packet.mix = mix
            if let cue { packet.cue = cue }
        }
    }
    func stop() {
        generation.withLock { $0 += 1 }
        Self.control.async { [self] in engine?.pause() }
        packet.withLock { $0 = Packet() }
    }
}
