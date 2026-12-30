import Foundation
import RacingCore
import simd

extension Mesh {
    /// Fixed housing in the venue mesh, switchable luminous faces in
    /// independent buffers. Placement is in the local timing structure.
    func startingSignal(top z: Float) -> [Mesh] {
        var panels = [Mesh]()
        box(P(0,0,z-0.32),P(2.98,0.33,0.64),graphite,18)
        box(P(0,-0.17,z-0.32),P(2.87,0.07,0.542),ink)
        // Keep all three lens assemblies on the truss. Only the
        // luminous faces switch, using the same count as the HUD.
        for i in 0..<SprintRace.lampCount {
            let x = (Float(i)-Float(SprintRace.lampCount-1)/2)*0.78
            let p = P(x,-0.22,z-0.32)
            tube(p,p-along*0.11,0.258,graphite,24)
            tube(p-along*0.11,p-along*0.123,0.208,rgb(0x451e20),24)
            for j in 0..<12 {
                func lip(_ k: Int) -> P {
                    let a = Float(k)*Float.pi/12
                    return p+(across*cos(a)+up*sin(a))*0.253
                }
                let a = lip(j), b = lip(j+1)
                quad(a,b,b-along*0.246,a-along*0.246,graphite,12)
            }
            let lit = Mesh()
            lit.origin = origin
            lit.forward = forward
            if let previous = panels.last { lit.vertices = previous.vertices }
            lit.tube(p-along*0.124,p-along*0.129,0.207,rgb(0xdf1411),24,material:22)
            for j in 0..<12 {
                let a = Float(j)*Float.pi/6
                let q = p-along*0.13+(across*cos(a)+up*sin(a))*0.152
                lit.tube(q,q-along*0.003,0.019,rgb(0xff6635),6,material:22)
            }
            panels.append(lit)
        }
        return panels
    }
}

struct GridBoard {
    let point, forward: V

    /// Temporary race equipment on the infield side of the straight.
    /// Aim it at the grid, beyond the barrier and clear of other routes
    /// and pit access. Keep the historic Port Elliot scenery unchanged.
    init?(_ lap: Lap) {
        let t = lap.track
        guard t.kartLayout != nil || t.worldCircuit == .nuriootpa || t.worldCircuit == .pooraka else { return nil }
        let line = t.section(0), pit = lap.pitLane
        let mapped = t.worldCircuit == .nuriootpa
        let walls = mapped ? t.siteFrame.map { frame in
            RobinsonPark.tyreWalls.map { $0.map(frame.point) }
        } ?? [] : []
        func wallDistance(_ road: Section, station: Float, side: Float) -> Float? {
            if !mapped { return t.barrierOffset(at:station,side:side) }
            // Intersect a lateral ray with the same traced polylines used
            // for collisions. Nominal runoff here ends before the tyres.
            var nearest: Float = .infinity
            for chain in walls {
                for (a,b) in zip(chain,chain.dropFirst()) {
                    let along = dot(b-a,road.forward)
                    if abs(along)<0.0001 { continue }
                    let u = dot(road.point-a,road.forward)/along
                    if u<0 || u>1 { continue }
                    let d = side*dot(a+u*(b-a)-road.point,left(road.forward))
                    if d > 0 { nearest = min(nearest,d) }
                }
            }
            return nearest < 16 ? nearest : nil
        }
        func pitClearance(_ point: V) -> Float {
            pit?.branches.flatMap { $0 }.map { distance($0.point,point) }.min() ?? .infinity
        }
        let candidates: [Float] = t.worldCircuit == .pooraka ? [8,7,6] : [15,18,21,24]
        for s in candidates {
            let road = t.section(s)
            guard dot(road.forward,line.forward) > 0.97 else { continue }
            let first: Float = pitClearance(road.across(8)) > pitClearance(road.across(-8)) ? 1 : -1
            for side in [first,-first] {
                guard let d = wallDistance(road,station:s,side:side) else { continue }
                let candidate = road.across(side*(d+1.85))
                if let pit, pitClearance(candidate)<pit.halfWidth+2 { continue }
                guard !t.road.indices.contains(where:{ i in
                    distance(t.road[i].point,candidate)<t.width(at:t.station(i))/2+2
                }) else { continue }
                point = candidate
                forward = normalize(point-t.section(-5).point)
                return
            }
        }
        return nil
    }

    func build(in body: Mesh, track: Circuit) -> [Mesh] {
        body.place(point,forward)
        defer { body.place() }
        let top: Float = 3.25
        let panels = body.startingSignal(top:top)
        for panel in panels { panel.followGround(track) }
        // Galvanised uprights, concrete ballast, bolted base plates and
        // kick braces on the rear face. Control gear sits below the beam.
        for side: Float in [-1,1] {
            let x = side*0.98
            body.box(P(x,0.28,0.115),P(0.54,1.30,0.27),rgb(0x99978e),9)
            body.box(P(x,0,0.26),P(0.31,0.34,0.033),graphite,17)
            for u: Float in [-0.1,0.1] {
                for v: Float in [-0.11,0.11] {
                    let p = P(x+u,v,0.275)
                    body.tube(p,p+up*0.035,0.024,steel,6,material:17)
                }
            }
            body.box(P(x,0,1.45),P(0.104,0.104,2.37),steel,17)
            body.tube(P(x,0.83,0.22),P(x,0,1.74),0.036,steel,8,material:17)
            body.box(P(x,0,top-0.66),P(0.22,0.25,0.07),ink,17)
            for h: Float in [1.48,1.68] {
                body.box(P(x,0,h),P(0.106,0.106,0.105),rgb(0xf8bc32),18)
            }
        }
        body.box(P(0,0,2.27),P(2.07,0.084,0.084),steel,17)
        body.box(P(0.72,0.045,1.06),P(0.43,0.24,0.56),graphite,18)
        body.box(P(0.72,-0.078,1.06),P(0.394,0.02,0.52),steel,17)
        body.tube(P(0.77,0.06,1.3),P(0.77,0.06,2.63),0.022,ink,7)
        return panels
    }
}
