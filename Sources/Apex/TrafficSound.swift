import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

struct RivalSound {
    var strength: Float = 0, pan: Float = 0, frequency: Float = 0, throttle: Float = 0
    var screened = false

    init() {}
    init(listener: Pose, rival: Pose, vehicle: Vehicle, circuit: Circuit? = nil,
         screen: AcousticScreen? = nil, rpm: Float = 0,
         listenerVelocity: V? = nil, rivalVelocity: V? = nil) {
        let offset = rival.point-listener.point
        guard length_squared(offset) < 36*36 else { return }
        let a = circuit?.height(at:listener.point,station:listener.station) ?? 0
        let b = circuit?.height(at:rival.point,station:rival.station) ?? 0
        // Separate engine and ear heights, even at a crossing with the same XY.
        let ear = ground(listener.point,a+0.85), source = ground(rival.point,b+0.40)
        let metres = distance(ear,source)
        screened = screen?.blocked(from:ear,to:source) ?? false
        let direction = offset/max(0.1,metres)
        pan = clamp(dot(offset,-left(listener.forward))/max(0.1,length(offset)),-1,1)
        throttle = rival.input.driveThrottle(for:vehicle)
        let observer = dot(listenerVelocity ?? listener.forward*listener.speed,direction)
        let emitter = dot(rivalVelocity ?? rival.forward*rival.speed,direction)
        let doppler = clamp((343+observer)/max(1,343+emitter),0.80,1.25)
        let base: Float
        switch vehicle {
        case .electric: base = 80+26*rival.speed
        case .formula: base = rpm > 0 ? rpm*0.05 : 240+min(330,rival.speed*5)
        default:
            let revs = rpm > 0 ? rpm : (circuit?.kartRPM(vehicle,speed:rival.speed,throttle:throttle)
                ?? vehicle.kartRPM(speed:rival.speed,throttle:throttle) ?? 0)
            base = revs/(vehicle == .two ? 60 : 120)
        }
        frequency = base*doppler
        strength = clamp((36-metres)/10)/(1+0.20*metres)
        if vehicle == .electric { strength *= clamp(rival.speed/3) }
    }
}

/// Fixed-size control data in the audio mailbox. Grid numbers 1...7 and
/// local/network numbers 27...34 are mutually exclusive race modes.
/// No ranking by distance, so a pass never steals another kart's phase.
struct TrafficSound {
    private(set) var active: UInt8 = 0
    private(set) var hz = SIMD8<Float>.zero, gain = SIMD8<Float>.zero
    private(set) var leftGain = SIMD8<Float>.zero, rightGain = SIMD8<Float>.zero
    private(set) var load = SIMD8<Float>.zero, cutoff = SIMD8<Float>.zero

    mutating func set(_ sound: RivalSound, number: Int) {
        let i = number >= 27 ? number-27 : number-1
        guard (0..<8).contains(i), sound.strength > 0, sound.frequency > 0 else { return }
        active |= 1 << i
        hz[i] = sound.frequency
        load[i] = sound.throttle
        gain[i] = sound.strength*(sound.screened ? 0.38 : 1)
        // Equal-power pan. Diffraction reduces localisation behind a solid panel.
        let pan = sound.pan*(sound.screened ? 0.52 : 1)
        leftGain[i] = sqrt((1-pan)*0.5)
        rightGain[i] = sqrt((1+pan)*0.5)
        // Single-pole smoothing coefficient at 48 kHz, ~500 Hz when masked.
        cutoff[i] = sound.screened ? 0.064 : 0.85
    }
}

struct TrafficMixer {
    private struct Voice {
        var phase: Float
        var exhaust = SprintExhaust()
        var gain: Float = 0, hz: Float = 0, load: Float = 0
        var cutoff: Float = 1, filtered: Float = 0
        var direction = V.zero

        mutating func sample(_ field: TrafficSound, _ i: Int, _ vehicle: Vehicle,
                             _ level: Float) -> P {
            let target = field.gain[i]*level
            if target > 0 {
                // Start a newly audible source at its current pitch. Hold
                // pitch and bearing through the final fade on disconnect.
                let blend: Float = gain == 0 ? 1 : 0.001
                hz += (field.hz[i]-hz)*blend
                load += (field.load[i]-load)*blend
                direction += (V(field.leftGain[i],field.rightGain[i])-direction)*blend
                cutoff += (field.cutoff[i]-cutoff)*blend
            }
            gain += (target-gain)*0.001
            if target == 0 && gain < 1e-5 {
                gain = 0
                filtered = 0
                return .zero
            }
            phase += hz*(2*Float.pi/48000)
            if phase >= 2*Float.pi { phase -= 2*Float.pi }
            let tone: Float
            switch vehicle {
            case .two:
                tone = exhaust.sample(phase:phase,hz:hz,load:load,noise:0)
            case .electric:
                tone = (sin(phase)+0.22*sin(2*phase))*(0.42+0.58*load)
            default:
                tone = sin(phase)+(0.24+0.24*load)*sin(2*phase)+0.18*load*sin(3*phase)
            }
            filtered += (tone-filtered)*cutoff
            let mono = filtered*gain*0.062
            return P(direction.x*mono,direction.y*mono,mono)
        }
    }

    // Initialise each delay line independently, avoiding copy-on-write
    // allocation on first use in the real-time callback.
    private var voices = (0..<8).map { Voice(phase:Float(($0*5)%8)*Float.pi/4) }
    private var sounding: UInt8 = 0

    mutating func sample(_ field: TrafficSound, vehicle: Vehicle, level: Float) -> P {
        var pending = sounding | field.active
        var output = P.zero
        while pending != 0 {
            let i = pending.trailingZeroBitCount
            let bit = UInt8(1) << i
            pending &= ~bit
            output += voices[i].sample(field,i,vehicle,level)
            if voices[i].gain > 0 { sounding |= bit }
            else { sounding &= ~bit }
        }
        return output
    }
}
