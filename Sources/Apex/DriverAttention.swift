import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

// Fixed-step, vehicle-local attention. Positive yaw looks towards track left.
// Perception is supplied by the lane planner, never by the render camera.
struct DriverAttention {
    private(set) var yaw: Float = 0
    private(set) var velocity: Float = 0
    private(set) var kick: Float = 0
    private(set) var bank: Float = 0
    private var pitchImpulse: Float = 0
    private var rollImpulse: Float = 0
    private(set) var shoulder: Float = 0
    private(set) var dive: Float = 0
    private(set) var brace: Float = 0
    private(set) var neckRoll: Float = 0
    private var braceRate: Float = 0
    private var diveRate: Float = 0
    private(set) var active = false
    private var neighbour: Int?
    private var hold: Float = 0
    private var cooldown: Float = 0
    private var glance: Float = 0
    private var impacts = 0

    mutating func advance(_ dt: Float, road: Float, speed: Float, braking: Float,
                          overlap: Int?, lateral: Float, aggression: Float,
                          contacts: Int, impulse: Float, pan: Float,
                          lateralG: Float = 0, brakingG: Float? = nil) {
        active = true
        cooldown = max(0,cooldown-dt)
        hold = max(0,hold-dt)
        let hit = contacts > impacts
        impacts = contacts
        // Two decaying modes give the helmet a finite rise time. At 120 Hz
        // a hard strike peaks after about six steps, then the neck settles.
        if hit {
            let strength = clamp(impulse*0.014,0,0.095)
            pitchImpulse = strength
            rollImpulse = strength*clamp(pan,-1,1)
        }
        let fast = exp(-dt*36), slow = exp(-dt*12)
        kick = min(0.105,kick*slow + 2.598*pitchImpulse*(slow-fast))
        bank = clamp(bank*slow + 2.598*rollImpulse*(slow-fast),-0.105,0.105)
        pitchImpulse *= fast
        rollImpulse *= fast
        // Remember a check only once it actually starts. A kart that draws
        // alongside under braking can still be checked on corner exit.
        if overlap != neighbour { neighbour = nil }
        if abs(road) > 0.30 || speed < 3 || braking > 0.48 || hit {
            hold = 0
        } else if let overlap, overlap != neighbour, cooldown == 0, abs(lateral) > 0.65 {
            glance = lateral > 0 ? 0.46 : -0.46
            hold = 0.22-0.05*aggression
            cooldown = 2.35-0.45*aggression
            neighbour = overlap
        }
        // Chest follows the corner, not a brief glance at a neighbour. Neck
        // compression builds under braking and eases out as the pedals release.
        let moving = clamp((speed-0.6)/3)
        shoulder += (clamp(road*0.07,-0.055,0.055)*moving-shoulder)*(1-exp(-dt*6))
        // First the bucket takes the lateral load, then the driver braces
        // into the turn. The neck follows more slowly to stabilise the gaze.
        let targetRoll = -clamp(lateralG,-1,1)*moving*(0.096+0.023*clamp(aggression))
        braceRate += ((targetRoll-brace)*169-21*braceRate)*dt
        brace += braceRate*dt
        neckRoll += (brace*0.45-neckRoll)*(1-exp(-dt*9))
        // Pedal travel alone overstates a brake application on a sliding kart.
        let compression = clamp(brakingG ?? braking)*moving*0.067
        diveRate += ((compression-dive)*196-22*diveRate)*dt
        dive += diveRate*dt
        let target = clamp(road*0.72,-0.52,0.52)*clamp((speed-0.6)/3) + glance*clamp(hold/0.085)
        let response = 12+aggression*3
        let acceleration = (clamp(target,-0.58,0.58)-yaw)*response*response-2*response*velocity
        velocity = clamp(velocity+clamp(acceleration,-38,38)*dt,-2.7,2.7)
        yaw = clamp(yaw+velocity*dt,-0.6,0.6)
    }
}

/// Column vectors for the head relative to the neck. The order is local
/// pitch, then bank, then yaw. Both renderers consume this same rigid frame.
struct HelmetFrame {
    let right, forward, up: SIMD3<Float>

    init(gaze: Float, lean: Float, support: Float, pitch: Float, attention: DriverAttention?) {
        let bank = lean*0.26 - support*0.048 + (attention?.neckRoll ?? 0) - gaze*0.14 + (attention?.bank ?? 0)
        let nod = -pitch*0.6 - (attention?.dive ?? 0) - (attention?.kick ?? 0)
        let cy = cos(gaze), sy = sin(gaze), cb = cos(bank), sb = sin(bank)
        let cp = cos(nod), sp = sin(nod)
        let across = SIMD3<Float>(cy,sy,0), ahead = SIMD3<Float>(-sy,cy,0)
        let vertical = SIMD3<Float>(0,0,1)
        let tilted = across*sb + vertical*cb
        right = across*cb - vertical*sb
        forward = ahead*cp + tilted*sp
        up = tilted*cp - ahead*sp
    }
}
