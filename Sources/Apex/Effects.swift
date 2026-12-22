import RacingCore
import simd

enum SoundCue: Int, CaseIterable {
    case browse, confirm, back, pause, shift, impact, countdown, green, sector, lap, bestLap, finish
}

/// Each category has a voice so a kart hitting a barrier cannot silence a timing cue.
struct EffectVoice {
    private var age: Float = 1, duration: Float = 0, frequency: Float = 0, ratio: Float = 1
    private var gain: Float = 0, noiseMix: Float = 0, phase: Float = 0
    private var lastOutput: Float = 0, release: Float = 0
    private var melody = false
    private var striking = false, hardness: Float = 0, bodyNoise: Float = 0
    private var random: UInt32 = 5739
    private var noise: Float = 0

    mutating func trigger(_ cue: SoundCue, strength: Float = 1) {
        let settings: (Float,Float,Float,Float,Float)
        switch cue {
        case .browse:    settings = (0.038,570,0.88,0.046,0.02)
        case .confirm:   settings = (0.11,550,1.50,0.075,0)
        case .back:      settings = (0.12,540,0.67,0.070,0)
        case .pause:     settings = (0.14,330,0.80,0.070,0)
        case .shift:     settings = (0.065,123,0.48,0.11,0.45)
        case .impact:    settings = (0.23,100,0.28,0.32,0.67)
        case .countdown: settings = (0.15,510,1,0.12,0)
        case .green:     settings = (0.39,900,1,0.14,0)
        case .sector:    settings = (0.09,735,1.12,0.06,0)
        case .lap:       settings = (0.25,590,1.25,0.09,0)
        case .bestLap:   settings = (0.43,660,1.50,0.11,0)
        case .finish:    settings = (0.56,523,2,0.12,0)
        }
        (duration,frequency,ratio,gain,noiseMix) = settings
        hardness = clamp(strength)
        striking = cue == .impact
        if striking {
            frequency = 82+36*hardness
            duration = 0.12+0.12*hardness
        }
        gain *= hardness
        melody = cue == .finish || cue == .bestLap || cue == .lap || cue == .confirm || cue == .back
        release = lastOutput
        age = 0; phase = 0
    }

    mutating func sample() -> Float {
        guard age < duration else { lastOutput = 0; return 0 }
        let t = age/duration
        let pitch = melody ? (t < 0.34 ? 1 : t < 0.65 ? sqrt(ratio) : ratio) : lerp(1,ratio,t)
        phase += (2*Float.pi/48000)*frequency*pitch
        if phase >= 2*Float.pi { phase -= 2*Float.pi }
        var wave = sin(phase)
        if noiseMix > 0 {
            random = random &* 1664525 &+ 1013904223
            noise += (0.08+0.6*(1-t))*(Float(random>>8)/8388608-1-noise)
            wave = lerp(wave,noise,noiseMix)
        }
        if striking {
            // A brief plastic knock excites a lower bumper resonance. Light
            // rubs carry little of the higher-frequency shell transient.
            bodyNoise += 0.055*(noise-bodyNoise)
            let attackTail = max(0,1-age/0.033)
            let body = sin(phase)+0.25*sin(2*phase)
            let shell = (noise-bodyNoise)*2.2 + 0.30*sin(phase*4.7)
            wave = 0.65*body + bodyNoise*0.60 + hardness*attackTail*attackTail*shell
        }
        age += 1/48000
        // A new cue can replace one mid-wave. Taper its last sample over
        // the first few milliseconds instead of jumping straight to zero.
        let attack = min(1,age/0.004)
        let envelope = attack*attack*(3-2*attack)
        lastOutput = release*(1-envelope)+wave*gain*envelope*(1-t)*(1-t)
        return lastOutput
    }
}

struct RivalSound {
    var strength: Float = 0, pan: Float = 0, frequency: Float = 0, throttle: Float = 0

    init() {}
    init(listener: Pose, rival: Pose, vehicle: Vehicle, circuit: Circuit? = nil) {
        throttle = rival.input.gas
        let offset = rival.point-listener.point
        let metres = length(offset)
        let direction = offset/max(0.1,metres)
        pan = clamp(dot(direction,-left(listener.forward)),-1,1)
        let separating = dot(rival.forward*rival.speed-listener.forward*listener.speed,direction)
        let doppler = clamp(343/(343+separating),0.80,1.25)
        let rpm = circuit?.kartRPM(vehicle,speed:rival.speed,throttle:rival.input.gas) ?? vehicle.kartRPM(speed:rival.speed,throttle:rival.input.gas) ?? 0
        let base: Float
        switch vehicle {
        case .electric: base = 80+26*rival.speed
        case .formula: base = 240+min(330,rival.speed*5)
        default: base = rpm/(vehicle == .two ? 60 : 120)
        }
        frequency = base*doppler
        strength = clamp((36-metres)/10)/(1+0.20*metres)
        if vehicle == .electric { strength *= clamp(rival.speed/3) }
    }
}

/// First side-wall returns at the driver's ears. P1 uses the same concave
/// warehouse outline as the renderer, including the opening into the annex.
struct WallReflections {
    var samples = SIMD2<Float>(1343,2549)
    var gain = SIMD2<Float>(repeating:0.19)

    init() {}
    init(p1 pose: Pose) {
        self.init()
        let walls = Hindmarsh.perimeter
        func cross(_ a: V,_ b: V) -> Float { a.x*b.y-a.y*b.x }
        for channel in 0..<2 {
            let direction = left(pose.forward)*(channel == 0 ? Float(1) : -1)
            var nearest: Float = .infinity
            for i in walls.indices {
                let a = walls[i], edge = walls[(i+1)%walls.count]-a, delta = a-pose.point
                let det = cross(direction,edge)
                guard abs(det)>0.00001 else { continue }
                let d = cross(delta,edge)/det, u = cross(delta,direction)/det
                if d > 0 && u >= 0 && u <= 1 { nearest = min(nearest,d) }
            }
            if nearest.isFinite {
                samples[channel] = clamp(2*nearest/343*48000,16,32766)
                gain[channel] = 0.32/(1+0.046*nearest)
            }
        }
    }
}

/// Follow nearby walls continuously. When a sightline jumps to a different
/// wall, dissolve between echoes instead of sweeping the read head through
/// thousands of samples of engine and tyre audio.
struct WallTap {
    private var delay: Float
    private var destination: Float = 0
    private var remaining = 0
    private static let fade = 960 // 20 ms at the mixer's sample rate
    init(_ delay: Float) { self.delay = delay }

    mutating func sample(_ room: [Float], cursor: Int, target: Float) -> Float {
        func read(_ delay: Float) -> Float {
            let whole = Int(delay), mask = room.count-1
            return lerp(room[(cursor-whole)&mask],room[(cursor-whole-1)&mask],delay-Float(whole))
        }
        if remaining == 0 {
            let delta = target-delay
            if abs(delta) < 128 {
                delay += clamp(delta*0.002,-0.10,0.10)
                return read(delay)
            }
            destination = target
            remaining = Self.fade
        }
        let t = 1-Float(remaining)/Float(Self.fade)
        let value = lerp(read(delay),read(destination),t*t*(3-2*t))
        remaining -= 1
        if remaining == 0 { delay = destination }
        return value
    }
}

struct EffectsMixer {
    private var motor = EngineVoice(), rivalExhaust = SprintExhaust()
    private var interface = EffectVoice(), mechanical = EffectVoice(), timing = EffectVoice()
    private var room = [Float](repeating:0,count:32768), cursor = 0
    private var leftTap = WallTap(WallReflections().samples.x), rightTap = WallTap(WallReflections().samples.y)
    private var reflectionGain = SIMD2<Float>.zero
    private var reflected = SIMD2<Float>.zero
    private var rivalPhase: Float = 0, rivalLevel: Float = 0, rivalHz: Float = 80, pan: Float = 0
    private var master: Float = 0
    mutating func trigger(_ cue: SoundCue, strength: Float = 1) {
        switch cue {
        case .impact,.shift: mechanical.trigger(cue,strength:strength)
        case .browse,.confirm,.back,.pause: interface.trigger(cue)
        default: timing.trigger(cue)
        }
    }

    mutating func sample(_ state: SoundState, volume: Float) -> SIMD2<Float> {
        let engine = motor.sample(state)
        rivalLevel += 0.001*(state.level*state.rival.strength-rivalLevel)
        rivalHz += 0.001*(state.rival.frequency-rivalHz)
        pan += 0.001*(state.rival.pan-pan)
        rivalPhase += rivalHz*(2*Float.pi/48000)
        if rivalPhase >= 2*Float.pi { rivalPhase -= 2*Float.pi }
        var rival: Float = 0
        if rivalLevel > 0.0001 {
            let tone = state.vehicle == .two
                ? rivalExhaust.sample(phase:rivalPhase,hz:rivalHz,load:state.rival.throttle,noise:0)
                : sin(rivalPhase)+0.4*sin(2*rivalPhase)
            rival = rivalLevel*tone*0.075
        }
        let physical = engine+mechanical.sample()
        reflectionGain += ((state.indoor ? state.reflections.gain : .zero)-reflectionGain)*0.001
        let mask = room.count-1
        let echoes = SIMD2(leftTap.sample(room,cursor:cursor,target:state.reflections.samples.x),
                           rightTap.sample(room,cursor:cursor,target:state.reflections.samples.y))
        reflected += (echoes-reflected)*0.24
        room[cursor] = state.indoor ? physical+rival+(reflected.x+reflected.y)*0.065 : 0
        cursor = (cursor+1)&mask
        let centre = physical+interface.sample()+timing.sample()
        master += 0.003*(volume-master)
        return SIMD2(clamp(centre+reflectionGain.x*reflected.x+rival*(1-pan)*0.5,-0.93,0.93),
                     clamp(centre+reflectionGain.y*reflected.y+rival*(1+pan)*0.5,-0.93,0.93))*master
    }
}
