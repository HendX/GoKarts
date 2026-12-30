import RacingCore
import simd

// Seated rig shared by the cockpit camera and the external mesh.
// The pelvis stays in the seat. Head rotation is independent of torso roll.
struct Driver {
    let seatOffset: Float
    let pivot: P
    let spine, helmet: simd_float3x3
    let head: P
    let handwheel: Float

    init(_ motion: Motion,_ vehicle: Vehicle,_ posture: Posture, seatOffset: Float = 0, steering: Float = 0) {
        self.seatOffset = vehicle == .rt8 ? clamp(seatOffset,-0.06,0.06) : 0
        let lean = motion.lean(vehicle,posture), pitch = motion.pitch(vehicle)
        let shift = self.seatOffset
        // The bucket and head absorb part of the short roll impulse.
        let roll = simd_quatf(angle:lean-(vehicle == .formula ? 0 : motion.roll*0.34),axis:P(0,1,0))
        // Keep the pelvis in the bucket. The rib cage turns towards the
        // pushing shoulder and takes up some of the reach at the seat stops.
        let kart = vehicle != .formula
        handwheel = vehicle.handwheelAngle(input:steering)
        let wheel = kart ? handwheel : 0
        let reach = self.seatOffset*1.32
        let loadPitch = pitch*(kart ? 0.62 : 1)
        let nod = simd_quatf(angle:reach-loadPitch,axis:across)
        let turn = simd_quatf(angle:-sin(wheel)*0.195,axis:up)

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
        let yaw = simd_quatf(angle:motion.look,axis:up)
        let bank = simd_quatf(angle:lean*0.26-motion.look*0.14,axis:P(0,1,0))
        helmet = simd_float3x3(yaw*bank*simd_quatf(angle:-pitch*0.6,axis:P(1,0,0)))
        head = pivot + spine*(kart ? P(0,-0.014,0.451-motion.vibration*0.24) : up*0.415) + helmet*(up*(kart ? 0.151 : 0.191))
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
