import AVFoundation
import os

/// Keep the existing 48 kHz stereo mixer independent of the hardware sample rate.
final class MobileAudio {
    struct Packet {
        var state = SoundState()
        var cue: SoundCue?
        var hit: ImpactSound?
    }
    private let packet = OSAllocatedUnfairLock(initialState:Packet())
    private let engine = AVAudioEngine()
    private final class Voice {
        var mixer = EffectsMixer()
        var state = SoundState()
    }

    init() {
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
    }
    func start() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient)
            try session.setActive(true)
            try engine.start()
        } catch { NSLog("Kart audio unavailable: %@",error.localizedDescription) }
    }
    func update(_ state: SoundState, cue: SoundCue?, hit: ImpactSound?) {
        packet.withLock { packet in
            if let hit, hit.strength > (packet.hit?.strength ?? 0) { packet.hit = hit }
            packet.state = state
            if let cue { packet.cue = cue }
        }
    }
    func stop() {
        engine.pause()
        packet.withLock { $0 = Packet() }
    }
}
