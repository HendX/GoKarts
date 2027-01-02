import Foundation
#if !BAKED_SCENE
import RacingCore
#endif

/// One exhaust-port opening per crank revolution. The two returning pressure
/// waves are delayed in seconds, so the pipe colours different harmonics as RPM rises.
struct SprintExhaust {
    private static let mask = 511
    private static let pulses: [SIMD2<Float>] = (0...512).map { index in
        let phase = Float(index)*2*Float.pi/512
        let port = 0.5+0.5*cos(phase)
        let intake = 0.5+0.5*cos(phase-1.7)
        let broad = powf(port,3)-0.3125
        let sharp = powf(port,13)-0.155
        return SIMD2(broad,sharp-0.20*(powf(intake,4)-0.2734))
    }
    private var pipe = [Float](repeating:0,count:256)
    private var cursor = 0
    private var previousPhase: Float = 0, firing: Float = 1, intakeNoise: Float = 0
    private var random: UInt32 = 1093

    init() { _ = Self.pulses }

    mutating func sample(phase: Float, hz: Float, load: Float, noise: Float) -> Float {
        if phase < previousPhase {
            random = random &* 1664525 &+ 1013904223
            let draw = Float(random>>8)/16777216
            // A closed throttle gives an uneven burble. Firing steadies under load.
            firing = 1-(1-load)*(draw < 0.23 ? 0.61 : 0.13*draw)
        }
        previousPhase = phase
        let index = phase*(512/(2*Float.pi)), whole = Int(index)
        let a = Self.pulses[whole & Self.mask], b = Self.pulses[(whole & Self.mask)+1]
        let wave = a+(b-a)*(index-Float(whole))
        let onPipe = clamp((hz-90)/74)
        let pulse = lerp(wave.x,wave.y,0.26+0.44*load+0.28*onPipe)*firing
        let returning = 0.62*pipe[(cursor-148)&255]-0.48*pipe[(cursor-81)&255]
        pipe[cursor] = pulse
        cursor = (cursor+1)&255
        intakeNoise += 0.12*(noise-intakeNoise)
        return (pulse*1.30+returning*(0.45+0.55*onPipe))*(0.25+0.72*load)
             + (noise-intakeNoise)*(0.06+load*0.22)*(0.5+max(0,wave.x))
    }
}
