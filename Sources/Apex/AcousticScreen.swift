import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Direct sound paths use the same two triangles as Mesh.quad. Cache
/// high parts of the floor at course build time, outside the audio thread.
struct AcousticScreen {
    private struct Panel {
        let a, b, c, d, lo, hi: P

        init(_ a: P, _ b: P, _ c: P, _ d: P) {
            self.a = a
            self.b = b
            self.c = c
            self.d = d
            lo = simd_min(simd_min(a,b),simd_min(c,d))
            hi = simd_max(simd_max(a,b),simd_max(c,d))
        }

        func crosses(_ origin: P, _ ray: P) -> Bool {
            // A grazing ray can reach either face. Include shared edges
            // but exclude the source and listener themselves.
            func hit(_ p: P, _ q: P) -> Bool {
                let e = p-a, f = q-a
                let h = cross(ray,f), det = dot(e,h)
                guard abs(det) > 1e-6 else { return false }
                let s = origin-a, u = dot(s,h)/det
                guard u >= -1e-5 && u <= 1.00001 else { return false }
                let r = cross(s,e), v = dot(ray,r)/det
                guard v >= -1e-5 && u+v <= 1.00001 else { return false }
                let t = dot(f,r)/det
                return t > 0.0001 && t < 0.9999
            }
            return hit(b,c) || hit(c,d)
        }
    }

    private let panels: [Panel]
    init(site: Circuit, walls: [V], height: Float) {
        self.init(site:site,panels:walls.indices.map { (walls[$0],walls[($0+1)%walls.count]) },height:height)
    }
    init(site: Circuit, panels edges: [(V,V)], height: Float) {
        var screens = [Panel]()
        for (a,b) in edges {
            screens.append(Panel(ground(a),ground(b),ground(b,height),ground(a,height)))
        }
        if site.deckRoute != nil {
            func edge(_ i: Int) -> (P,P) {
                let road = site.road[i], s = site.station(i)
                let w = site.width(at:s)/2
                let a = road.across(-w), b = road.across(w)
                return (ground(a,site.height(at:a,station:s)),ground(b,site.height(at:b,station:s)))
            }
            var previous = edge(0)
            for i in site.road.indices {
                let next = edge(site.index(i+1))
                let panel = Panel(previous.0,previous.1,next.1,next.0)
                if panel.hi.z > 0.10 { screens.append(panel) }
                previous = next
            }
        }
        panels = screens
    }

    func blocked(from origin: P, to source: P) -> Bool {
        let lo = simd_min(origin,source), hi = simd_max(origin,source)
        for panel in panels {
            if any(lo .> panel.hi) || any(hi .< panel.lo) { continue }
            if panel.crosses(origin,source-origin) { return true }
        }
        return false
    }
}
