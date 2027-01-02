import Optics
import RacingCore
import simd

/// Two aligned float4s shared with Scene.metal. The extra components do not
/// alias packed UVs or the normal/road attributes of an existing Vertex.
struct HallPose {
    var origin, axis: Q
    init(_ p: P, _ forward: V) {
        origin = Q(p,1)
        axis = Q(forward.y,-forward.x,forward.x,forward.y)
    }
    static let passthrough = HallPose(origin:.zero,axis:.zero)
    private init(origin: Q,axis: Q) { self.origin = origin; self.axis = axis }
    var point: P { P(origin.x,origin.y,origin.z) }
    var forward: V { V(axis.z,axis.w) }
}

/// One immutable prototype per detail layer. Only the small placement list
/// crosses to the GPU each frame. Coarse silhouettes live on the parent mesh.
final class HallInstances {
    let radius, limit: Float
    private let annexEdge: Float?
    let annex: Bool
    let distant: Bool
    var poses = [HallPose]()

    init(_ mesh: Mesh, limit: Float, annex: Bool, edge: Float? = nil, distant: Bool = false) {
        self.distant = distant
        radius = sqrt(mesh.vertices.reduce(Float(0)) { r,v in
            max(r,length_squared(P(v.position.x,v.position.y,v.position.z)))
        }) + 0.02
        self.limit = limit
        self.annex = annex
        self.annexEdge = edge
    }
    func visible(_ planes: [Q], eye: P?, detailScale: Float = 1) -> [HallPose] {
        if eye == nil && distant { return [] }
        let threshold = limit*detailScale
        let clips = planes.map { Q($0.x,$0.y,$0.z,$0.w+radius*length(P($0.x,$0.y,$0.z))) }
        return poses.filter { pose in
            if let eye {
                let p = pose.point
                if (distance_squared(p,eye)>threshold*threshold) != distant { return false }
                // P1 has an L-shaped plan. Project the entire bounding cube
                // through the opening. Never apply this to a light or mirror.
                if annex && eye.y > -3.9 && p.y+radius < -3.9 &&
                    max(eye.z,p.z+radius)<7.15 && min(eye.z,p.z-radius)>0 {
                    let h = eye.y+3.9
                    let a = h/(eye.y-p.y+radius), b = h/(eye.y-p.y-radius)
                    let l = p.x-radius-eye.x, r = p.x+radius-eye.x
                    if eye.x+max(r*a,r*b) < (annexEdge ?? Hindmarsh.annexLeft) || eye.x+min(l*a,l*b) > -17 { return false }
                }
            }
            return !clips.contains { dot(pose.origin,$0)<0 }
        }
    }
}

extension Mesh {
    func expandedHall(_ eye: P, seconds: Float = 0) -> Mesh {
        guard let batch = instances else { return self }
        let result = Mesh()
        let list = batch.visible([],eye:eye)
        result.vertices.reserveCapacity(list.count*vertices.count)
        let hasRotor = vertices.contains { $0.normal.w == -7 }
        for pose in list {
            result.origin = pose.point
            result.forward = ground(pose.forward)
            if hasRotor {
                var blades = vertices
                for i in blades.indices where blades[i].normal.w == -7 {
                    let p = blades[i].position
                    let xz = fanBlade(V(p.x,p.z),V(pose.origin.x,pose.origin.y),seconds)
                    blades[i].position = Q(xz.x,p.y,xz.y,p.w)
                }
                result.appendRigidBody(blades)
            } else { result.appendRigidBody(vertices) }
        }
        result.hallCaster = hallCaster
        return result
    }
}
