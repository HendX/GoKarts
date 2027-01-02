import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

enum SoundCue: Int, CaseIterable {
    case browse, confirm, back, pause, equip, shift, impact, countdown, green, sector, splitGain, lap, bestLap, finish
}

/// Each category has a voice so a kart hitting a barrier cannot silence a timing cue.
struct EffectVoice {
    private var age: Float = 1, duration: Float = 0, frequency: Float = 0, ratio: Float = 1
    private var gain: Float = 0, noiseMix: Float = 0, phase: Float = 0
    private var lastOutput: Float = 0, release: Float = 0
    private var melody = false, switchClick = false
    private var contact = ImpactVoice()
    private var random: UInt32 = 5739
    private var noise: Float = 0

    mutating func trigger(_ cue: SoundCue, strength: Float = 1) {
        let settings: (Float,Float,Float,Float,Float)
        switch cue {
        case .browse:    settings = (0.034,435,0.55,0.050,0.38)
        case .confirm:   settings = (0.082,486,1.21,0.067,0.13)
        case .back:      settings = (0.090,392,0.59,0.064,0.21)
        case .equip:     settings = (0.18,455,1.52,0.085,0.12)
        case .pause:     settings = (0.14,330,0.80,0.070,0)
        case .shift:     settings = (0.065,123,0.48,0.11,0.45)
        case .impact:    contact.trigger(ImpactSound(strength:strength)); return
        case .countdown: settings = (0.15,510,1,0.12,0)
        case .green:     settings = (0.29,858,1,0.12,0)
        case .sector:    settings = (0.072,620,1.02,0.047,0.06)
        case .splitGain: settings = (0.125,680,1.26,0.068,0.025)
        case .lap:       settings = (0.15,585,1.08,0.07,0.04)
        case .bestLap:   settings = (0.32,600,1.50,0.092,0)
        case .finish:    settings = (0.48,392,1.50,0.11,0)
        }
        (duration,frequency,ratio,gain,noiseMix) = settings
        gain *= clamp(strength)
        switchClick = cue == .browse || cue == .confirm || cue == .back || cue == .equip
        melody = cue == .finish || cue == .bestLap || cue == .equip
        release = lastOutput
        age = 0; phase = 0
    }

    mutating func sample() -> Float {
        if contact.active { return contact.sample() }
        guard age < duration else { lastOutput = 0; return 0 }
        let t = age/duration
        let pitch = melody ? (t < 0.27 ? 1 : ratio) : lerp(1,ratio,t)
        phase += (2*Float.pi/48000)*frequency*pitch
        if phase >= 2*Float.pi { phase -= 2*Float.pi }
        var wave = sin(phase)
        if switchClick {
            wave = 0.77*wave+0.23*sin(phase*3)*(1-t)
        } else if melody {
            wave = 0.84*wave+0.16*sin(phase*2)
        }
        if noiseMix > 0 {
            random = random &* 1664525 &+ 1013904223
            noise += (0.08+0.6*(1-t))*(Float(random>>8)/8388608-1-noise)
            wave = lerp(wave,noise,noiseMix)
        }
        age += 1/48000
        // A new cue can replace one mid-wave. Taper its last sample over
        // the first few milliseconds instead of jumping straight to zero.
        let attack = min(1,age/(switchClick ? 0.0016 : 0.004))
        let envelope = attack*attack*(3-2*attack)
        lastOutput = release*(1-envelope)+wave*gain*envelope*(1-t)*(melody ? 1 : 1-t)
        return lastOutput
    }
}

/// First side-wall returns at the driver's ears. P1 uses the same concave
/// warehouse outline as the renderer, including the opening into the annex.
struct WallReflections {
    var samples = SIMD2<Float>(1343,2549)
    var gain = SIMD2<Float>(repeating:0.19)

    var enclosure: Float?
    var feedback = SIMD4<Float>.zero
    init() {}
    init(p1 pose: Pose) { self.init(pose,walls:Hindmarsh.perimeter) }
    init(_ pose: Pose,walls: [V]) {
        self.init(pose,panels:walls.indices.map { (walls[$0],walls[($0+1)%walls.count]) })
    }
    init(_ pose: Pose,panels: [(V,V)]) {
        self.init()
        gain = .zero
        func cross(_ a: V,_ b: V) -> Float { a.x*b.y-a.y*b.x }
        for channel in 0..<2 {
            let direction = left(pose.forward)*(channel == 0 ? Float(1) : -1)
            var nearest: Float = .infinity
            for (a,b) in panels {
                let edge = b-a, delta = a-pose.point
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

struct RaceMix: Codable, Equatable {
    static let key = "apex.raceMix.v1"
    var kart: Float = 1
    var opponents: Float = 1
    var raceCues: Float = 1
    var menu: Float = 1

    static func load(_ storage: UserDefaults?) -> Self {
        guard let data = storage?.data(forKey:key),
              let mix = try? JSONDecoder().decode(Self.self,from:data),
              [mix.kart,mix.opponents,mix.raceCues,mix.menu].allSatisfy({ (0...1).contains($0) }) else { return Self() }
        return mix
    }
    func save(_ storage: UserDefaults?) {
        if let data = try? JSONEncoder().encode(self) { storage?.set(data,forKey:Self.key) }
    }
}

/// Duct air, without a tonal loop. Smooth the spatial envelope at 48 kHz.
struct AirReturn {
    private var random: UInt32 = 8293
    private var low: Float = 0, high: Float = 0
    private var envelope = SIMD2<Float>.zero
    mutating func sample(_ target: SIMD2<Float>) -> SIMD2<Float> {
        if target == .zero && envelope == .zero { return .zero }
        envelope += (target-envelope)*0.00064
        if target == .zero && max(envelope.x,envelope.y)<0.0001 { envelope = .zero }
        random = random &* 1664525 &+ 1013904223
        let air = Float(Int32(bitPattern:random))/2147483648
        high += (air-high)*0.055
        low += (high-low)*0.012
        return envelope*((high-low)*0.039)
    }
}

struct EffectsMixer {
    private var ducts = AirReturn()
    var mix = RaceMix()
    private var collision = ImpactVoice()
    mutating func hit(_ sound: ImpactSound) { collision.trigger(sound) }
    private var motor = EngineVoice(), traffic = TrafficMixer()
    private var interface = EffectVoice(), mechanical = EffectVoice(), timing = EffectVoice()
    private var room = [Float](repeating:0,count:32768), cursor = 0
    private var leftTap = WallTap(WallReflections().samples.x), rightTap = WallTap(WallReflections().samples.y)
    private var tail = DiffuseReturn()
    private var send: Float = 0
    private var reflectionGain = SIMD2<Float>.zero
    private var reflected = SIMD2<Float>.zero
    private var master: Float = 0
    mutating func trigger(_ cue: SoundCue, strength: Float = 1) {
        switch cue {
        case .impact: hit(ImpactSound(strength:strength))
        case .shift: mechanical.trigger(cue,strength:strength)
        case .browse,.confirm,.back,.pause,.equip: interface.trigger(cue)
        default: timing.trigger(cue)
        }
    }

    mutating func sample(_ state: SoundState, volume: Float) -> SIMD2<Float> {
        let engine = motor.sample(state)
        let rivals = traffic.sample(state.traffic,vehicle:state.vehicle,level:state.level)*mix.opponents
        let knock = collision.sample()
        let spread = knock*collision.pan*0.36
        let physical = (engine+mechanical.sample())*mix.kart+knock
        // A roof changes the propagation path, not the source tyre model.
        let coverage = state.reflections.enclosure ?? (state.indoor ? 1 : 0)
        reflectionGain += (coverage*state.reflections.gain-reflectionGain)*0.001
        let mask = room.count-1
        let echoes = SIMD2(leftTap.sample(room,cursor:cursor,target:state.reflections.samples.x),
                           rightTap.sample(room,cursor:cursor,target:state.reflections.samples.y))
        reflected += (echoes-reflected)*0.24
        room[cursor] = coverage > 0 ? physical+rivals.z+(reflected.x+reflected.y)*0.065 : 0
        cursor = (cursor+1)&mask
        // The side taps resolve placement. Feed the diffuse field from
        // their arrivals, so the late tail cannot pre-empt the first return.
        send += (coverage*0.155-send)*0.001
        let diffuse = tail.sample(coverage > 0 ? (reflected.x+reflected.y)*0.5 : 0,
                                  feedback:coverage > 0 ? state.reflections.feedback : .zero)
        let centre = physical+interface.sample()*mix.menu+timing.sample()*mix.raceCues
        master += 0.003*(volume-master)
        let air = ducts.sample(state.ventilation*(state.level*mix.kart/(1+abs(state.speed)*0.23)))
        return SIMD2(clamp(air.x+centre-spread+send*diffuse.x+reflectionGain.x*reflected.x+rivals.x,-0.93,0.93),
                     clamp(air.y+centre+spread+send*diffuse.y+reflectionGain.y*reflected.y+rivals.y,-0.93,0.93))*master
    }
}

/// Material proxies follow modelled surfaces. Unspecified contacts use
/// the kart's own bumper rather than inferring what it hit.
enum ImpactLevel: String, CaseIterable {
    case off = "Off", reduced = "Soft", normal = "Normal"
    static let key = "apex.impactLevel"
    var gain: Float { self == .normal ? 1 : self == .reduced ? 0.5 : 0 }
}

struct ImpactSound {
    enum Surface { case bumper, tyres, plastic, kart }
    var strength: Float
    var surface: Surface = .bumper
    var pan: Float = 0
    var glance: Float = 0
}
extension ImpactSound {
    init(_ drive: Drive) {
        let track = drive.lap.track
        let v = drive.impactSpeed
        self.init(strength:clamp(v/6 * sqrt(drive.loadedMass/180),0.04,1))
        // Read only at contact on the producer, never on the audio callback.
        let level = UserDefaults.standard.string(forKey:ImpactLevel.key).flatMap(ImpactLevel.init(rawValue:)) ?? .normal
        strength *= level.gain
        pan = clamp(drive.impactPan,-1,1)
        glance = drive.impactTangent / max(0.1,v+drive.impactTangent)
        if drive.impactWasKart { surface = .kart }
        else if track.venue == .hindmarsh && track.worldCircuit == nil {
            let point = track.section(drive.impactStation).point
            surface = Hindmarsh.hasBlock(point,side:track.isReversed ? -drive.impactSide : drive.impactSide) ? .plastic : .tyres
        }
    }
}

/// Short impulses excite damped modes. Coefficients are set once per strike.
/// Two adjacent modes give an uneven decay instead of a tonal pitch sweep.
struct ImpactVoice {
    private struct Mode {
        var a: Float = 0, b: Float = 0, y: Float = 0, old: Float = 0
        init(_ hz: Float, _ seconds: Float) {
            let r = exp(-1/(48000*seconds)), w = 2*Float.pi*hz/48000
            a = 2*r*cos(w); b = r*r
            y = sin(w)
        }
        mutating func step() -> Float {
            let next = a*y-b*old
            old = y; y = next
            return old
        }
    }
    private var low = Mode(90,0.03), cavity = Mode(200,0.02), shell = Mode(430,0.01)
    private var strike: Float = 0
    private var frame = 20000, seed: UInt32 = 7169
    private var panel: Float = 0, flexNoise: Float = 0, bounce: Float = 0
    private var gain: Float = 0, edge: Float = 0, filtered: Float = 0, last: Float = 0, release: Float = 0
    private(set) var pan: Float = 0
    var active: Bool { frame < 14400 }
    private mutating func noise() -> Float {
        seed = seed &* 1664525 &+ 1013904223
        return Float(seed >> 8)/8388608-1
    }
    mutating func trigger(_ hit: ImpactSound) {
        let power = clamp(hit.strength)
        guard power > 0, frame >= 3840 || power > strike*1.4 else { return }
        strike = power
        let pitch = 0.97 + noise()*0.054 + power*0.06
        let body: (Float,Float,Float,Float)
        switch hit.surface {
        case .tyres: body = (72,139,0.032,0.18)
        case .plastic: body = (96,254,0.044,0.72)
        case .kart: body = (122,344,0.026,0.88)
        case .bumper: body = (89,196,0.035,0.45)
        }
        low = Mode(body.0*pitch,body.2)
        cavity = Mode(body.1*pitch,body.2*0.67)
        shell = Mode((539+noise()*74)*pitch,0.009)
        edge = body.3*(0.4+0.6*power)
        bounce = 1500 + 450*noise()
        panel = 0; flexNoise = 0
        release = last
        gain = power*(1-0.28*hit.glance)
        pan = hit.pan
        frame = 0
        filtered = 0
    }
    mutating func sample() -> Float {
        guard active else { last = 0; return 0 }
        let attack = min(1,Float(frame)/95)
        filtered += 0.13*(noise()-filtered)
        let burst = max(0,1-Float(frame)/1100)
        let t = Float(frame)
        let rebound = max(0,1-abs(t-bounce)/630)
        let secondary = max(0,1-abs(t-bounce*1.92)/910)
        panel += 0.028*(filtered-panel)
        flexNoise += 0.009*(panel-flexNoise)
        let shake = (panel-flexNoise)*(1.2*burst+0.94*rebound+0.41*secondary)
        let clatter = (filtered-panel)*(0.45*rebound*rebound+0.24*secondary)
        let thud = 0.155*low.step()+0.077*cavity.step()+shake
        let flex = 0.062*shell.step()+filtered*burst*burst*0.45+clatter
        last = release*(1-attack)+attack*gain*(thud+edge*flex)*min(1,Float(14400-frame)/240)
        frame += 1
        return last
    }
}
