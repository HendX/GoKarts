import RacingCore
import simd

// Seated rig shared by the cockpit camera and the external mesh.
// The pelvis stays in the seat. Head rotation is independent of torso roll.
struct Driver {
    let seatOffset: Float
    let pivot: P
    let spine, helmet: simd_float3x3
    let head: P

    init(_ motion: Motion,_ vehicle: Vehicle,_ posture: Posture, seatOffset: Float = 0) {
        self.seatOffset = vehicle == .rt8 ? clamp(seatOffset,-0.06,0.06) : 0
        let lean = motion.lean(vehicle,posture), pitch = motion.pitch(vehicle)
        let roll = simd_quatf(angle:lean,axis:P(0,1,0))
        let nod = simd_quatf(angle:-pitch,axis:P(1,0,0))
        spine = simd_float3x3(roll*nod)
        pivot = P(0,-0.157+self.seatOffset,vehicle == .formula ? 0.395 : 0.275)
        let yaw = simd_quatf(angle:motion.look,axis:up)
        let bank = simd_quatf(angle:lean*0.26-motion.look*0.14,axis:P(0,1,0))
        helmet = simd_float3x3(yaw*bank*simd_quatf(angle:-pitch*0.6,axis:P(1,0,0)))
        head = pivot + spine*(up*0.415) + helmet*(up*0.191)
    }

    func elbow(_ shoulder: P,_ hand: P,_ side: Float) -> P {
        let delta = hand-shoulder, length = max(0.01,simd_length(delta))
        let axis = delta/length, outward = P(side*0.8,0,-1)
        let bend = normalize(outward-axis*dot(axis,outward))
        let reach = min(length*0.6,(0.277*0.277-0.262*0.262+length*length)/(2*length))
        return shoulder + axis*reach + bend*sqrt(max(0.001,0.277*0.277-reach*reach))
    }
}
