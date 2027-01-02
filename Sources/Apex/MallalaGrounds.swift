import RacingCore
import simd

extension Mesh {
    /// A practice reconstruction in the forward route frame. Keep the
    /// spectators opposite the paddock, and the kart return clear between
    /// the grid and the tower. Building positions are illustrative.
    func mallalaGrounds(_ track: Circuit) {
        let zinc = rgb(0xbdbfb9), cladding = rgb(0xe0dbcf), fascia = rgb(0xb8382c)
        let post = rgb(0x474d4e), glass = rgb(0x45616e)
        // Hints of the parent track beyond the closed tie-ins. Deliberately
        // below the road mesh, with no driveable branch through the barrier.
        let links = track.scenery?.grounds?.tieIns ?? V(42,428)
        for (s,sign): (Float,Float) in [(links.x,1),(links.y,-1)] {
            let q = track.section(s)
            place(q.point,q.forward*sign)
            box(P(0,17,-0.11),P(11.6,34,0.11),rgb(0x6b6b66),13)
            for side: Float in [-1,1] {
                box(P(side*5.56,20,-0.047),P(0.15,26,0.01),cladding)
            }
            for i in -6...6 {
                for layer in 0...2 {
                    let tint = (i+6)/3%2 == 0 ? cladding : post
                    barrierTyre(P(Float(i)*0.69,24,0.109+Float(layer)*0.22),axle:up,
                                radius:0.34,halfWidth:0.11,paint:tint)
                }
            }
            place()
        }

        // Control room with an overhanging, glazed upper level facing
        // the timing straight. The return road is on the paddock side.
        box(P(0,-26,-0.105),P(73,27,0.14),rgb(0x84847f),13)
        place(V(24,-19),V(0,-1))
        box(P(0,0,2.6),P(6.6,6.4,5.2),cladding,9)
        box(P(0,0,5.23),P(9.2,8.3,0.32),post,12)
        box(P(0,0,5.91),P(8.8,7.8,1.1),fascia,12)
        box(P(0,0,7.33),P(8.56,7.58,1.77),glass,8)
        for side: Float in [-1,1] {
            for i in -3...3 {
                box(P(1.42*Float(i),side*3.82,7.35),P(0.09,0.14,1.86),post,12)
                box(P(side*4.32,1.26*Float(i),7.35),P(0.12,0.09,1.86),post,12)
            }
            for h: Float in [1.73,4.1] {
                box(P(side*3.32,0,h),P(0.12,5.9,1.04),glass,8)
                box(P(0,side*3.25,h),P(6.1,0.14,1.04),glass,8)
            }
            for end: Float in [-1,1] {
                box(P(side*4,end*3.6,2.58),P(0.18,0.18,5.2),post,12)
            }
        }
        word("MALLALA",P(0,-3.92,5.94),0.81,white)
        box(P(0,0,8.37),P(10.2,9.12,0.34),cladding,12)
        tube(P(1,1,8.41),P(1,1,12.42),0.073,steel,7,end:0.035)
        place()

        // A continuous line of low hire sheds, with the two end bays
        // opened for scrutineering and the centre kept clear for carts.
        place(V(-6,-28),V(0,-1))
        for i in -4...4 {
            let x = Float(i)*4.9
            box(P(x,4,1.7),P(4.9,0.16,3.4),cladding,9)
            box(P(x-2.4,0,1.67),P(0.1,8,3.34),zinc,12)
            box(P(x,-4,3.05),P(4.9,0.31,0.52),post,12)
            if abs(i) < 4 {
                box(P(x,-3.85,1.4),P(4.75,0.12,2.8),zinc,12)
                for rib in 1..<12 {
                    box(P(x,-3.94,Float(rib)*0.231),P(4.73,0.04,0.027),steel,12)
                }
            } else { serviceTrolley(P(x,-2,0),tint:fascia) }
            word("0"+String(i+5),P(x,-4.17,3.07),0.34,white)
        }
        box(P(22,0,1.67),P(0.12,8,3.34),zinc,12)
        for side: Float in [-1,1] {
            let y = side*4.66
            quad(P(-22.5,y,3.44),P(22.5,y,3.44),P(22.5,0,4.4),P(-22.5,0,4.4),zinc,12)
            box(P(0,y,3.34),P(45,0.13,0.23),fascia,12)
        }
        place()
        for i in -3...2 {
            serviceBay(at:V(Float(i)*4.5,-16),forward:V(0,-1),
                       shade:i%2 == 0 ? fascia : zinc,rack:i%3 == 0)
        }
        place(V(0,13),V(-1,0))
        coveredStand(blocks:8,deck:zinc,riser:post)
        place()
        marshalHut(V(56,95),lookingAt:V(57,68),board:"03")
        marshalHut(V(188,-62),lookingAt:V(167,-56),board:"05")
        marshalHut(V(-69,-117),lookingAt:V(-51,-104),board:"07")

        // Twin banks of tilted reflectors at the turn approaches. Mast
        // centres stay outside the barrier and catch-fence envelope.
        for (p,target) in [(V(36,15),V(46,0)),(V(77,-40),V(74,-14)),
                           (V(40,63),V(59,65)),(V(143,44),V(119,38)),
                           (V(197,-38),V(172,-38)),(V(117,-72),V(114,-56)),
                           (V(34,-96),V(33,-81)),(V(-29,-122),V(-44,-105)),
                           (V(-85,-66),V(-61,-70)),(V(-76,4),V(-57,-10))] {
            place(p,normalize(p-target))
            box(P(0,0,0.27),P(0.92,0.92,0.6),zinc,13)
            tube(P(0,0,0.5),P(0,0,12.6),0.185,zinc,8,end:0.083,material:12)
            for z: Float in [11.72,12.55] {
                box(P(0,0,z),P(3.48,0.15,0.11),post,12)
                for x: Float in [-1.26,-0.42,0.42,1.26] {
                    let b = P(x,0,z)
                    box(b+P(0,-0.21,0),P(0.78,0.38,0.68),post,12)
                    quad(b+P(-0.34,-0.41,-0.32),b+P(0.34,-0.41,-0.32),
                         b+P(0.34,-0.65,0.32),b+P(-0.34,-0.65,0.32),white,12)
                }
            }
        }
        place()
        // Distant service sheds face a common apron behind the hairpin.
        // These are estimated landmarks, not a survey of the property.
        place(V(211,-23),V(1,0))
        box(P(0,-5,-0.12),P(65,14,0.14),rgb(0x8b8476),13)
        for i in -1...1 {
            let x = Float(i)*19
            let h: Float = i == 0 ? 6.3 : 4.2
            box(P(x,9,h*0.5),P(17,18,h),cladding,9)
            tri(P(x-8.5,0,h),P(x+8.5,0,h),P(x,0,h+1.6),zinc)
            for side: Float in [-1,1] {
                let end = x+8.95*side
                quad(P(x,-0.7,h+1.6),P(end,-0.7,h),P(end,18.6,h),P(x,18.6,h+1.6),zinc,12)
                box(P(x+side*3.7,-0.12,h*0.44),P(7.32,0.18,h*0.88),i == 0 ? post : steel,12)
                box(P(x+side*3.7,-0.22,h*0.65),P(7,0.08,0.64),glass,8)
            }
        }
        place()

        // Interrupted groups along field boundaries. Keep the airfield
        // skyline low and leave gaps towards the grain paddocks.
        let groups: [(V,V)] = [(V(-139,-67),V(0,43)),(V(-145,14),V(0,24)),
                               (V(-26,137),V(50,0)),(V(93,139),V(27,0)),
                               (V(240,63),V(0,33)),(V(256,-102),V(0,41)),
                               (V(20,-179),V(69,0)),(V(151,-177),V(31,0))]
        for (row,g) in groups.enumerated() {
            for i in 0..<(12+row%4) {
                let seed = row*29+i, k = Float(seed)
                let p = g.0+g.1*sin(k*4.71+cos(k*1.8))+unit(7.1*k)*(3+8*abs(sin(2.8*k)))
                let h = 3.8+1.5*cos(9.4*k)+1.2*sin(1.43*k)
                let fork = ground(p,h)
                tube(ground(p,-0.24),fork,0.24,rgb(0x796754),6,end:0.12)
                for side: Float in [-1,1] {
                    let tip = fork+P(1.85*side,side*cos(k*7),h*0.91)
                    tube(fork,tip,0.13,rgb(0x786552),5,end:0.052)
                    let tint = i%2 == 0 ? rgb(0x586541) : rgb(0x667150)
                    leafyBough(tip,P(3.4,3,h*0.68),tint,seed:seed)
                }
            }
        }
    }
}
