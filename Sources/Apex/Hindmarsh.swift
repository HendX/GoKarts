import Optics
import Foundation
import simd
import RacingCore

enum Hindmarsh {
    // Venue technique with visual landmarks from the onboards.
    static let guideURL = URL(string:"https://p1entertainment.com.au/go-karting/")!
    static let onboardURL = URL(string:"https://www.youtube.com/watch?v=iJTRRbRw_NI&t=507s")!
    static func hasBlock(_ point: V,side: Float) -> Bool {
        BarrierResponse.hindmarshBlock(point,side:side)
    }
    static func columnStation(_ track: Circuit) -> Float { track.corners[11].apex }
    static func cue(_ turn: Corner) -> String {
        switch turn.number {
        case 1: return "Approach the fast left from the right and ease off the accelerator."
        case 2: return "Wait to turn left so you can pick up the throttle early for T03."
        case 3: return "Carry the acceleration from the first left through the second."
        case 4: return "Shed speed before steering into the tight right. Use the available width."
        case 5: return "Clip the inside of the quick right, then let the kart run out."
        case 6: return "Use the first apex to aim straight through the chicane."
        case 7: return "Aim late and follow the left-hand tyre island into T08."
        case 8: return "As the roller-door straight opens, unwind the wheel and use the exit width."
        case 9,10: return "Treat both lefts as one long bend. Build power from roughly halfway around."
        case 11,12: return "Carry speed into the sweeping right and line up the second half."
        case 13: return "Start wide and aim for the inside to carry speed onto the main straight."
        default: return ""
        }
    }
    static let chargerX = HindmarshPitLane.islandX + 0.62
    static let annexLeft = HindmarshPitLane.entryX - 6
    static let perimeter: [V] = [V(27,-3.9),V(-17,-3.9),V(-17,-29),V(annexLeft,-29),
                                 V(annexLeft,-3.9),V(-46,-3.9),V(-46,48),V(27,48)]
    static let concrete = rgb(0xa49f96)
    static let mapUp = normalize(V(0.79,-0.61))

    static let pits = HindmarshPitLane.path
    static let pitMap = [HindmarshPitLane.approach] + pits.map(\.point) + [V(pits.last!.point.x,0)]

}

extension Mesh {
    func hindmarshFloor(_ track: Circuit,pit: CircuitPitLane,reversed: Bool) {
        let floor = Hindmarsh.concrete
        quad(P(-47,-3.9,-0.028),P(28,-3.9,-0.028),P(28,50,-0.028),P(-47,50,-0.028),floor*0.87,4)
        quad(P(Hindmarsh.annexLeft,-29,-0.028),P(-17,-29,-0.028),P(-17,-3.9,-0.028),P(Hindmarsh.annexLeft,-3.9,-0.028),floor*0.87,4)
        let entry = HindmarshPitLane.entryX, exit = HindmarshPitLane.exitX
        let island = HindmarshPitLane.islandX
        let pits = Hindmarsh.pits
        for (a,b) in zip(pits,pits.dropFirst()) {
            let l = left(a.forward)*HindmarshPitLane.halfWidth, r = left(b.forward)*HindmarshPitLane.halfWidth
            quad(ground(a.point-l),ground(a.point+l),ground(b.point+r),ground(b.point-r),floor,1)
        }
        for barrier in PitBarrier.panels(pit) {
            for panel in barrier.faces {
                let color = panel.module.isMultiple(of:2) ? rgb(0xb82e30) : rgb(0xd6d3c8)
                let fade = 0.97+0.045*sin(Float(panel.module)*1.97)
                barrierRail(panel.a,panel.b,panel.start,panel.end,height:0.49,depth:0.45,
                            face:color*fade,foot:graphite)
            }
        }
        // Painted directional chevrons lead around the charging island.
        for (x,sign): (Float,Float) in [(entry,-1),(exit,1)] {
            let d: Float = reversed ? -sign : sign
            for y: Float in [-7,-15] {
                for wing: Float in [-1,1] {
                    let tip = V(x,y+d*0.55), tail = V(x+wing*0.66,y-d*0.18)
                    let stripe = V(0,d*0.17)
                    quad(ground(tail,0.009),ground(tip,0.009),ground(tip+stripe,0.009),ground(tail+stripe,0.009),white)
                }
            }
        }
        // Raised pit apron, hazard band and blue strip visible at pit release.
        box(P(island,-11.6,0.09),P(5.1,16.4,0.18),rgb(0x363a3c))
        for x: Float in [island-2.53,island+2.53] {
            box(P(x,-11.6,0.074),P(0.09,16.4,0.035),rgb(0x56c8ce))
            for i in 0..<32 {
                let y = -19.8+Float(i)*0.51
                let tint = i.isMultiple(of:2) ? rgb(0xe1b960) : ink
                quad(P(x-0.065,y,0.182),P(x+0.065,y+0.08,0.182),
                     P(x+0.065,y+0.59,0.182),P(x-0.065,y+0.51,0.182),tint)
            }
        }
        for (x,title) in [(entry,reversed ? "EXIT" : "PIT IN"),(exit,reversed ? "PIT IN" : "EXIT")] {
            // A sign suspended above each mouth leaves the full gate width clear.
            place(V(x,-4.6),V(0,-1))
            for dx: Float in [-0.78,0.78] {
                tube(P(dx,0,2.90),P(dx,0,6.57),0.021,graphite,6)
            }
            box(P(0,0,2.64),P(1.88,0.10,0.52),ink)
            word(title,P(0,-0.056,2.62),0.26,white)
            place(V(x,-4.6),V(0,1))
            if title == "EXIT" { word("MERGE",P(0,-0.056,2.62),0.26,white) }
            place()
        }
        // The onboard crosses a separate painted stripe at each mouth.
        let cell = HindmarshPitLane.halfWidth / 6
        for gate in [entry,exit] {
            for i in 0..<12 {
                for j in 0..<2 {
                    let tint = (i+j).isMultiple(of:2) ? rgb(0xc34137) : white
                    let x = gate + (Float(i)-5.5)*cell
                    box(P(x,-4.45+Float(j)*cell,0.008),P(cell,cell,0.009),tint)
                }
            }
        }
        // Wall-side row behind the belt after the finish, standing on edge.
        for x in stride(from:0.9,through:15,by:0.76) {
            barrierTyre(P(Float(x),-3.69,IndoorTyres.floorZ+0.375),axle:P(0,1,0),radius:0.375,halfWidth:0.12)
        }
    }

    // The track-side face is also the collision plane. The strap contains
    // the flat tyres. Red modular blocks appear along the warehouse walls.
    func hindmarshBarrier(_ a: V,_ b: V,_ n: V,_ m: V,block: Bool,redCap: Bool,side: Float) {
        let base = rgb(0x333435)
        barrierRail(a,b,n,m,height:block ? 0.49 : 0.34,depth:block ? 0.45 : 0.075,
                    face:redCap ? rgb(0xaa3034) : base*1.11,foot:base*0.80,lightSide:side)
    }

    /// All offsets run away from the physical contact plane. The rub rail is
    /// the leading edge, with a recessed toe and a rolled, dirt-catching lip.
    func barrierRail(_ a: V,_ b: V,_ n: V,_ m: V,height: Float,depth: Float,face: P,foot: P,baseA: Float = 0,baseB: Float = 0,lightSide: Float = 0) {
        let sections: [(Float,Float,P)] = [
            (0.22,0,foot*0.64),(0.15,0.12,foot),(0.04,0.15,foot),
            (0,0.19,foot*1.08),(0,0.35,foot),(0.065,0.39,foot*0.76),
            (0.07,0.62,face*0.91),(0.02,0.65,face),(0.02,0.87,face),
            (0.05,0.94,face),(0.13,0.991,face),(0.22,1,face),
            (0.89,1,face*0.92),(1,0.92,foot),(1,0,foot)]
        for (lo,hi) in zip(sections,sections.dropFirst()) {
            quad(ground(a+n*(lo.0*depth),baseA+lo.1*height),ground(b+m*(lo.0*depth),baseB+lo.1*height),
                 ground(b+m*(hi.0*depth),baseB+hi.1*height),ground(a+n*(hi.0*depth),baseA+hi.1*height),lo.2,23)
            if lightSide != 0 { railProfile(lightSide,lo.1,hi.1) }
        }
    }

    // Interpolate local height around the moulded rail, independent of
    // deck elevation. The shader also uses the side to colour floor spill.
    func railProfile(_ side: Float,_ low: Float,_ high: Float) {
        for (i,h) in [low,low,high,high,high,low].enumerated() {
            vertices[vertices.count-6+i].normal = Q(side,h,0,-4)
        }
    }

    /// Hollow carcass, crowned tread, rolled shoulder and stepped inner bead.
    /// The shared static profile keeps whole tyre walls economical to build.
    func barrierTyre(_ center: P, axle: P, radius: Float, halfWidth: Float, paint: P? = nil) {
        let x = abs(axle.z)>0.9 ? across : normalize(cross(up,axle))
        let y = cross(axle,x)
        let wear = sinf(dot(center,P(9.41,3.63,11.47)))
        let rubber = (paint ?? rgb(0x41413f))*(0.93+0.10*wear)
        if let tyre = PaddockMeshes.barrierTyre {
            let base = world(center)
            let axes = simd_float3x3(columns:(right,forward,up))*rotation
            let basis = axes * simd_float3x3(columns:(x*radius,y*radius,axle*halfWidth))
            for v in tyre {
                vertices.append(Vertex(position:Q(base+basis*v.point,v.packedUV),color:Q(rubber*v.shade,14)))
            }
            return
        }
        let profile: [(Float,Float,Float)] = [
            (-0.98,0.53,0.48),(-1,0.85,0.68),(-0.83,0.975,0.81),
            (-0.63,1,0.92),(0.58,1,0.99),(0.83,0.975,1.02),
            (0.98,0.90,1.08),(1.025,0.78,1.14),(1.012,0.73,1.04),
            (1.018,0.69,1.14),(1,0.58,0.90),(0.89,0.53,0.62),(-0.98,0.53,0.48)]
        let circle = (0..<24).map { i -> P in
            let d = unit(Float(i)*(.pi/12))
            return (x*d.x+y*d.y)*radius
        }
        for (j,pair) in zip(profile,profile.dropFirst()).enumerated() {
            let (lo,hi) = pair
            let a = center+axle*(lo.0*halfWidth), b = center+axle*(hi.0*halfWidth)
            for i in circle.indices {
                let r = circle[i], t = circle[(i+1)%circle.count]
                let tint = Q(rubber*lo.2,14)
                func vertex(_ p: P,_ column: Int,_ row: Int) -> Vertex {
                    let u = Float(column)/Float(circle.count)+wear*0.15
                    let uv = UInt32(halfBits(u)) | UInt32(halfBits(Float(row)/12))<<16
                    return Vertex(position:Q(world(p),Float(bitPattern:uv)),color:tint)
                }
                let v0 = vertex(a+r*lo.1,i,j), v1 = vertex(a+t*lo.1,i+1,j)
                let v2 = vertex(b+t*hi.1,i+1,j+1), v3 = vertex(b+r*hi.1,i,j+1)
                vertices.append(contentsOf:[v0,v1,v2,v2,v3,v0])
            }
        }
    }

    func hindmarshSignals(_ track: Circuit, running: Bool) {
        let tint = running ? rgb(0x46ff9f) : rgb(0xffb349)
        func panel(_ point: V,_ forward: V) {
            place(point,forward)
            box(P(0,0,0.86),P(0.09,0.1,1.72),rgb(0x424a48))
            box(P(0,0,1.78),P(0.66,0.17,0.72),ink)
            box(P(0,-0.1,1.78),P(0.53,0.035,0.59),tint)
            box(P(0,-0.122,1.78),P(0.44,0.012,0.50),tint*0.80+white*0.20,22)
        }
        for i in [0,3,7,10,12] {
            let c = track.corners[i], s = track.section(c.apex)
            panel(s.across(c.sign*(track.wallOffset+0.57)),track.section(c.start).forward)
        }
        panel(V(HindmarshPitLane.islandX+2.2,-4.8),V(0,1))
        place()
    }
}
