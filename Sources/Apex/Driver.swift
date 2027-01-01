import RacingCore
import simd

// Seated rig shared by the cockpit camera and the external mesh.
// The pelvis stays in the seat. Head rotation is independent of torso roll.
struct Driver {
    let seatOffset: Float
    let pivot: P
    let spine, helmet: simd_float3x3
    let head, neck: P
    let handwheel: Float
    let cornerSupport, brakeSupport: Float

    init(_ motion: Motion,_ vehicle: Vehicle,_ posture: Posture, seatOffset: Float = 0, steering: Float = 0, attention: DriverAttention? = nil) {
        self.seatOffset = vehicle == .rt8 ? clamp(seatOffset,-0.06,0.06) : 0
        let lean = motion.lean(vehicle,posture)
        let load = motion.pitch(vehicle)
        let pitch = vehicle == .formula ? load : motion.riderPitch(vehicle)
        let shift = self.seatOffset
        cornerSupport = motion.cornerSupport
        brakeSupport = motion.brakeSupport
        // Yield to the first load, then brace. A deliberate rider shift
        // takes precedence. Traffic already has an independent brace.
        let support = posture == .neutral && attention == nil && vehicle != .formula
            ? -0.085*cornerSupport*(1-abs(clamp(motion.torsoShift,-1,1))) : 0
        // The bucket and head absorb part of the short roll impulse.
        let roll = simd_quatf(angle:lean+support+(attention?.brace ?? 0)-(vehicle == .formula ? 0 : motion.roll*0.34),axis:P(0,1,0))
        // Keep the pelvis in the bucket. The rib cage turns towards the
        // pushing shoulder and takes up some of the reach at the seat stops.
        let kart = vehicle != .formula
        handwheel = vehicle.handwheelAngle(input:steering)
        let wheel = kart ? handwheel : 0
        let reach = self.seatOffset*1.32
        let loadPitch = pitch*(kart ? 0.62 : 1) - (kart ? brakeSupport*0.034 : 0)
        let nod = simd_quatf(angle:reach-loadPitch,axis:across)
        // The hands track the rack exactly. Let the chest finish the previous
        // push through a reversal, reducing the delay near maximum reach.
        let settled = kart ? vehicle.handwheelAngle(input:motion.shoulderSteer ?? steering) : 0
        let follow = 0.62*(1-clamp(abs(steering))*0.75)
        let reachTurn = sin(wheel)+(sin(settled)-sin(wheel))*follow
        let gaze = attention?.yaw ?? (kart ? clamp(motion.look+motion.gazeLead,-0.62,0.62) : motion.look)
        let turn = simd_quatf(angle:-reachTurn*0.195 + (attention?.shoulder ?? (kart ? gaze*0.16 : motion.gazeLead*0.21)),axis:up)

        let hips = P(0,-0.157+shift,vehicle == .formula ? 0.395 : 0.275)
        pivot = hips
        // The bucket fixes the pelvis. Both hands share one upper body.
        // Allow thoracic flexion for the further grip before the reaching
        // shoulder runs out of travel. Smoothly join at either lock.
        var chest = simd_float3x3(roll*nod*turn)
        if kart {
            let rim = KartSteeringPose(angle:wheel)
            func span(_ side: Float) -> Float {
                let socket = chest*P(side*0.182,-0.027,0.371)
                return distance(socket,rim.grip(side)-hips)
            }
            let l = span(-1), r = span(1)
            let longest = (l+r+sqrt((l-r)*(l-r)+0.0001))*0.5
            let extra = longest-0.623
            let flex = (extra+sqrt(extra*extra+0.000144))*1.36
            // When both grips are close, rest the thorax against the seat.
            // A reach to the high grip releases the shared support before
            // the outer shoulder needs to come forward.
            let room = clamp((0.565-longest)/0.08)
            let settle = room*room*(3-2*room)*0.079
            let forward = simd_quatf(angle:reach-loadPitch-flex+settle,axis:across)
            chest = simd_float3x3(roll*forward*turn)
        }
        spine = chest
        let frame = HelmetFrame(gaze:gaze, lean:lean, support:kart && attention == nil ? cornerSupport : 0,
                                pitch:pitch, attention:attention)
        helmet = simd_float3x3(columns:(frame.right,frame.forward,frame.up))
        neck = pivot + spine*(kart ? P(0,-0.014,0.451-motion.vibration*0.24) : up*0.415)
        head = neck + helmet*(up*(kart ? 0.151 : 0.191))
    }

    func elbow(_ shoulder: P,_ hand: P,_ side: Float) -> P {
        let delta = hand-shoulder, length = max(0.01,simd_length(delta))
        let axis = delta/length
        let reach = min(length*0.6,(0.277*0.277-0.262*0.262+length*length)/(2*length))
        let centre = shoulder + axis*reach, radius = sqrt(max(0.001,0.277*0.277-reach*reach))
        let outward = P(side*0.8,0,-1)
        return centre + normalize(outward-axis*dot(axis,outward))*radius
    }
}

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
