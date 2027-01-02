import RacingCore
import simd

/// Metres in the building coordinate system. Geometry, reflections and diffuse
/// lighting all use this layout, including when driving the circuit in reverse.
struct HallLighting {
    var grid = Q(0,0,1,1)     // First centre (x,y), spacing (x,y).
    var fixtures = Q.zero    // Last column/row indices, emitter height, half-length.
    var alongX: Bool { fixtures.w < 0 }
    init(_ track: Circuit) {
        guard track.venue.isIndoor else { return }
        if let layout = track.hallFixtures {
            grid = layout.lightGrid
            fixtures = layout.lights
        } else if track.hasChargingHall {
            grid = Q(-39,-20,8,9)
            fixtures = Q(8,6,6.43,0.99)
        } else if track.usesDeck || track.venue.reconstruction != nil || track.worldCircuit != nil {
            let span = track.mapSpan+V(repeating:15)
            let count = simd_max(V(repeating:2),(span/9).rounded(.up))
            let step = span/count, first = track.mapCenter-(span-step)/2
            grid = Q(first.x,first.y,step.x,step.y)
            let high = track.venue == .fortWayne || track.deckRoute == .warrington
            fixtures = Q(count.x-1,count.y-1,(high ? 12 : 8)-0.87,!track.usesDeck ? 1.5 : -1.38)
        } else {
            grid = Q(-56,-10,8,10)
            fixtures = Q(14,7,8.52,2.8)
        }
    }
    func offset(_ xy: V) -> V {
        let origin = V(grid.x,grid.y), step = V(grid.z,grid.w)
        let nearest = simd_clamp(((xy-origin)/step).rounded(.toNearestOrAwayFromZero),.zero,V(fixtures.x,fixtures.y))
        return xy-origin-step*nearest
    }
    func irradiance(_ p: P) -> Float {
        let d = offset(V(p.x,p.y)), h = max(1.8,fixtures.z-p.z)
        return h*h/(h*h+2.8*length_squared(d))
    }
    func reflection(_ p: P,_ ray: P,blur: Float) -> Float {
        guard ray.z>0.025, p.z<fixtures.z else { return 0 }
        let travel = (fixtures.z-p.z)/ray.z
        let halfSize = alongX ? V(-fixtures.w,0.12) : V(0.12,fixtures.w)
        let d = simd_max(abs(offset(V(p.x,p.y)+V(ray.x,ray.y)*travel))-halfSize,.zero)
        let width = 0.12+blur*travel
        return expf(-length_squared(d)/(width*width))/(1+width*1.5)
    }
}

extension Mesh {
    func ceilingLights(_ layout: HallLighting) {
        let f = layout.fixtures, g = layout.grid
        for i in 0...Int(f.x) {
            for j in 0...Int(f.y) {
                place(V(g.x+Float(i)*g.z,g.y+Float(j)*g.w),layout.alongX ? V(1,0) : V(0,1))
                let z = f.z, span = 2*abs(f.w)
                box(P(0,0,z+0.095),P(0.33,span+0.12,0.15),rgb(0x72797d),12)
                for side: Float in [-1,1] {
                    // A threaded drop rod and spacer carry the batten below the roof steel.
                    tube(P(0,side*span*0.33,z+0.17),P(0,side*span*0.33,z+0.86),0.014,steel,6,material:12)
                    box(P(side*0.074,0,z),P(0.108,span,0.043),rgb(0xeef5ff),15)
                    box(P(0,side*(span/2+0.026),z+0.044),P(0.33,0.052,0.121),graphite)
                }
            }
        }
        place()
    }
}
