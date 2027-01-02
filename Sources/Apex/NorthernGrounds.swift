import RacingCore
import simd

extension Mesh {
    /// Local design frames, not georeferenced buildings. Bolivar shares a
    /// timing line and the same physical approach on both layouts. At X Karts
    /// the two sessions occupy separate loops beside one hire facility.
    func northernGrounds(_ track: Circuit, _ world: WorldCircuit) {
        let club = world.southern
        let other: WorldCircuit = club ? (world == .bolivar ? .bolivarClassic : .bolivar)
            : (world == .xkarts ? .xkartsJunior : .xkarts)
        let origin = world == .xkartsJunior ? V(-126,0) : V.zero
        let offset = other == .xkartsJunior ? V(126,0) : origin
        let spare = Circuit(world:other)
        northernGrounds(track,.reference(shared:club,origins:[:]),origin:origin,offset:offset,
                        spare:spare.road,width:spare.width,wall:spare.wallOffset,step:spare.step,corners:spare.corners)
    }

    func northernGrounds(_ track: Circuit,_ layout: TrackDocument.TwinPaddock,origin: V,offset: V,
                         spare: [Section],width: Float,wall: Float,step: Float,corners: [Corner]) {
        let club = layout.shared
        inactiveRibbon(spare,width:width,wallOffset:wall,step:step,corners:corners,offset:offset,active:track,shared:club)

        let trim = rgb(layout.trim)
        let front: Float = club ? -19 : -15
        let sign = layout.sign
        let cab = origin+V(club ? 0 : 58,front)
        place(cab,V(0,-1))
        let zinc = rgb(0xb7b8ae), sill = rgb(0x4d5150)
        // Continuous ribbon glazing set behind louvred sun shades. Posts
        // support a deep monoslope awning along the spectator walkway.
        let bays = layout.bays
        let half = Float(bays)*2
        box(P(0,4,1.84),P(2*half,8,4.12),zinc,9)
        box(P(0,4,0.05),P(2*half+0.64,8.32,0.28),sill,13)
        box(P(0,-1.21,0.05),P(2*half+0.6,2.52,0.22),rgb(0x999892),13)
        for i in 0..<bays {
            let x = 2-half+Float(i)*4
            let door = i == 1
            box(P(x,-0.06,1.75),P(3.91,0.14,2.9),sill,12)
            for j in -1...1 {
                let low: Float = door ? 0.22 : 0.96
                box(P(x+1.285*Float(j),-0.15,(low+3.12)/2),
                    P(1.21,0.05,3.12-low),rgb(0x425f6e),8)
            }
            if !door { box(P(x,-0.2,0.91),P(3.97,0.45,0.095),zinc,12) }
            for j in 0...3 {
                box(P(x,-0.29,3.06-0.119*Float(j)),P(3.92,0.4,0.047),zinc,12)
            }
        }
        for i in 0...bays {
            let x = -half+Float(i)*4
            box(P(x,-2.12,1.63),P(0.14,0.14,3.44),sill,12)
            tube(P(x,-2.12,2.58),P(x,-1.3,3.39),0.064,sill,5,material:12)
            box(P(x,-1.07,3.31),P(0.13,2.7,0.19),sill,12)
        }
        let roof = half+0.38
        quad(P(-roof,-2.54,3.44),P(roof,-2.54,3.44),P(roof,8.4,4.52),P(-roof,8.4,4.52),zinc,12)
        box(P(0,-2.46,3.85),P(2*roof,0.26,1.27),trim,12)
        word(sign,P(0,-2.601,3.79),0.76,white)
        place()

        if club {
            for side: Float in [-1,1] {
                // Rows rise away from the straight. Leave the covered grids
                // and tarmac service strip clear of the simulated pit lane.
                place(V(42*side,-13),V(1,0))
                coveredStand(blocks:5,deck:zinc,riser:sill)
                place()
                for i in 0...3 {
                    serviceBay(at:V(side*(20+Float(i)*4.2),-25),forward:V(0,-1),shade:i%2==0 ? trim : white,rack:i%2==0)
                }
            }
            box(P(0,-20,-0.15),P(115,16,0.24),rgb(0x787676),13)
            marshalHut(V(55,17),lookingAt:V(60,1),board:"01")
            marshalHut(V(52,121),lookingAt:V(47,110),board:"04")
        } else {
            for x: Float in [0,126] {
                let site = origin+V(x,0)
                let shade = x == 0 ? trim : rgb(0x146d78)
                box(ground(site+V(0,-14),-0.16),P(43,10,0.23),rgb(0x827d72),13)
                for i in -2...2 {
                    serviceBay(at:site+V(Float(i)*4.21,-13),forward:V(0,-1),
                               shade:i%2 == 0 ? shade : zinc,rack:i%2 == 0)
                }
                place(site+V(0,-11),V(0,-1))
                box(P(0,0,2.47),P(9.2,0.12,1.03),shade,12)
                word(x == 0 ? "ADULT" : "JUNIOR",P(0,-0.072,2.45),0.65,white)
                place()
            }
            // Low earth mounds and cut faces around the perimeter. The
            // skyline breaks over the back bends, clear of both loops.
            for i in 0...19 {
                let x = Float(i)*12-62
                let y: Float = x > 76 ? 53 : 74
                let p = origin+V(x,y+1.4*sin(x))
                oval(ground(p,-0.46),P(14,6,2.52+0.7*cos(x)),rgb(0x9a815b),14,rings:5)
                oval(ground(p+V(1,1.1),-0.35),P(13.4,5.4,2.51+0.7*cos(x)),rgb(0x828048),14,rings:5)
            }
        }
        let boundary: V = club ? V(173,202) : V(85,93)
        let width: Float = club ? 335 : 270
        // Break the perimeter into windbreaks with gaps for gate access.
        for i in 0..<132 where i%19 > 2 && i%31 > 3 {
            let k = Float(i), u = k/131
            let x = width*u-boundary.x
            let p: V
            if i%3 == 0 {
                p = origin+V(x+4*sin(k*1.9),boundary.y+7*cos(k*2.1)+6*sin(x*0.19))
            } else {
                p = origin+V((i%3 == 1 ? -boundary.x : width-boundary.x)+7*sin(k)+6*cos(k*0.18),
                             u*(boundary.y+40)-37+3.7*sin(2.6*k))
            }
            let h = 5+4*abs(cos(5*k))
            let fork = ground(p,h*0.48)
            tube(ground(p,-0.2),fork,0.25,rgb(0x776554),6,end:0.12)
            for s: Float in [-1,1] {
                let tip = fork+P(1.7*s,s*cos(k*7),0.4*h)
                tube(fork,tip,0.13,rgb(0x786552),5,end:0.052)
                leafyBough(tip,P(2.6,2.31,h*0.28),i%3 == 1 ? rgb(0x596947) : rgb(0x667254),seed:i)
            }
        }
        place()
    }

    /// Inactive asphalt is scenery behind the active physics barriers. Use
    /// the actual alternate spline so changes cannot leave a phantom road.
    private func inactiveRibbon(_ spare: [Section], width: Float, wallOffset: Float, step: Float, corners: [Corner], offset: V, active: Circuit, shared: Bool) {
        place(offset)
        defer { place() }
        let half = width/2
        for i in spare.indices {
            let a = spare[i], b = spare[(i+1)%spare.count]
            var guardrail = true
            if shared {
                // Both ends of the spur join the same straight between the
                // chicane and the first hairpin, never the grid or infield.
                if i == 0 || Float(i)*step < corners[4].end ||
                    Float(i)*step > corners[corners.count-4].start { continue }
                let distance2 = active.road.reduce(Float.infinity) { min($0,distance_squared(a.point,$1.point)) }
                if distance2 < 0.04 { continue }
                guardrail = distance2 > pow(active.wallOffset+wallOffset+1.2,2)
            }
            quad(ground(a.across(-half),-0.04),ground(a.across(half),-0.04),
                 ground(b.across(half),-0.04),ground(b.across(-half),-0.04),rgb(0x646461),13)
            if guardrail {
                for side: Float in [-1,1] {
                    let wall = side*wallOffset
                    let u = a.across(wall), v = b.across(wall)
                    let paint = (i/5)%2 == 0 ? rgb(0x343535) : rgb(0xc9c5ad)
                    quad(ground(u,-0.10),ground(v,-0.10),ground(v,0.51),ground(u,0.51),paint,23)
                    let p = u+left(a.forward)*(side*0.36), q = v+left(b.forward)*(side*0.36)
                    quad(ground(u,0.51),ground(v,0.51),ground(q,0.51),ground(p,0.51),paint,23)
                }
            }
        }
    }
}
