import RacingCore
import simd

/// Rigid components baked from the asset selector in Paddock.scad.
enum PaddockMeshes {
    static let electricDrive = BakedMesh.load("ElectricDrive",directory:"Paddock")
    static let rentalEngine = BakedMesh.load("RentalEngine",directory:"Paddock")
    static let sprintEngine = BakedMesh.load("SprintEngine",directory:"Paddock")
    static let rt8Guard = BakedMesh.load("RT8Guard",directory:"Paddock")
    static let extinguisher = BakedMesh.load("Extinguisher",directory:"Paddock")
    static let scissorLift = BakedMesh.load("ScissorLift",directory:"Paddock")
    static let barrierTyre = BakedMesh.load("BarrierTyre",directory:"Paddock").map(tyreSurface)

    static func drive(for vehicle: Vehicle) -> [Vertex]? {
        switch vehicle {
        case .electric: electricDrive
        case .two: sprintEngine
        case .four, .rt8: rentalEngine
        case .formula: nil
        }
    }

    struct TyreVertex {
        let point: P          // Unit outer radius and half-width, axle along Z
        let packedUV: Float   // Existing worn-rubber material samples these coordinates
        let shade: Float
    }

    private static func tyreSurface(_ body: [Vertex]) -> [TyreVertex] {
        let radius = body.map { length(V($0.position.x,$0.position.y)) }.max()!
        let halfWidth = body.map { abs($0.position.z) }.max()!
        var result: [TyreVertex] = []
        result.reserveCapacity(body.count)
        for base in stride(from:0,to:body.count,by:3) {
            let points = body[base..<base+3].map { v in
                P(v.position.x/radius,v.position.y/radius,v.position.z/halfWidth)
            }
            var uv = points.map { p -> V in
                let r = length(V(p.x,p.y))
                let angle = atan2(p.y,p.x)/(2 * Float.pi)
                // Centre the tread at V=0.31, where the tyre shader cuts the grooves.
                let section = 0.31 + atan2(p.z,(r-0.75)*4)/(2 * Float.pi)
                return V(angle-floor(angle),section-floor(section))
            }
            // Each seam triangle must interpolate across the short side of the wrap.
            for axis in 0..<2 {
                let values = uv.map { $0[axis] }
                if values.max()! - values.min()! > 0.5 {
                    for i in uv.indices where uv[i][axis] > 0.5 { uv[i][axis] -= 1 }
                }
            }
            for (p,t) in zip(points,uv) {
                let r = length(V(p.x,p.y))
                let shade = 0.54 + 0.46*clamp((r-0.52)/0.40) + 0.07*p.z
                let bits = UInt32(Float16(t.x).bitPattern) | UInt32(Float16(t.y).bitPattern)<<16
                result.append(TyreVertex(point:p,packedUV:Float(bitPattern:bits),shade:shade))
            }
        }
        return result
    }
}
