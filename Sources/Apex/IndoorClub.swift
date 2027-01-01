import RacingCore
import simd

extension IndoorVenue {

    // Small groups sharing three instanced poses. Local -Y faces the track.
    func spectators(_ origin: P, group: Int) {
        for i in 0..<3 {
            let pose = (group+i)%3
            let key: Part = [.fanCap,.fanPhone,.fanLean][pose]
            let offset = [Float(-0.93),-0.14,0.97][i]
            part(key,origin+P(offset,0,0),face:normalize(V(variation(i+group)*0.55-0.275,1)),range:56) { m in
                let skin = rgb([0xbd7852,0x81452e,0xe2a47a][pose])
                let shirt = [style.paint,rgb(0xe4d9be),rgb(0x196261)][pose]
                let jeans = rgb(0x252e40)
                let h = [Float(1.04),0.96,1][pose]
                let lean: Float = pose == 2 ? -0.15 : -0.04
                let head = P(0,lean-0.04,1.64*h)
                m.tube(P(0,0,0.87*h),P(0,lean,1.38*h),0.158,shirt,9,end:0.204)
                m.oval(P(0,lean,1.38*h),P(0.216,0.187,0.09),shirt,9,rings:4)
                m.tube(head-up*0.23,head,0.072,skin,7)
                m.oval(head,P(0.102,0.114,0.143),skin,9,rings:6)
                m.oval(head+P(0,0.023,0.069),P(0.112,0.122,0.093),pose == 0 ? style.accent : graphite,9,rings:4)
                if pose == 0 { m.oval(head+P(0,-0.109,0.063),P(0.115,0.108,0.013),style.accent,8,rings:3) }
                if pose == 1 { m.box(head+P(0,-0.42,-0.055),P(0.163,0.017,0.083),ink) }
                for d: Float in [-1,1] {
                    let foot = P(d*0.145,d*0.076,0.07)
                    m.oval(foot-P(0,0.047,0),P(0.083,0.157,0.066),white,7,rings:4)
                    m.tube(foot,P(d*0.087,0,0.92*h),0.068,jeans,7,end:0.103)
                    let shoulder = P(d*0.184,lean,1.365*h)
                    let elbow = P(d*0.24,lean-0.134,1.12*h)
                    let hand = pose == 1 ? head+P(d*0.086,-0.42,-0.062) : P(d*0.119,-0.407,1.155)
                    m.tube(shoulder,elbow,0.081,shirt,7,end:0.063)
                    m.tube(elbow,hand,0.055,skin,7,end:0.037)
                    m.oval(hand,P(0.045,0.06,0.046),skin,7,rings:4)
                }
            }
        }
    }

    // Three structural bays. A full-depth stair bay serves a gallery and
    // control booth above check-in or a maintenance shop. Local +Y is inside.
    func club(width w: Float, workshop: Bool) {
        let b = mesh, half = w/2, fascia = style.paint
        let lining = workshop ? rgb(0x858987) : rgb(0x97948d)
        // Clear opening 3.8 x 1.46 m above the upper flight. A landing
        // connects around the stair head to the viewing rail.
        let stairEnd = half-7.11
        b.box(P(0,3.9,3.02),P(w,3.8,0.24),style.steelwork,18)
        b.box(P(0,0.27,3.02),P(w,0.54,0.24),style.steelwork,18)
        b.box(P((stairEnd-half)/2,1.27,3.02),P(half+stairEnd,1.46,0.24),style.steelwork,18)
        b.box(P(half-1.65,1.27,3.02),P(3.30,1.46,0.24),style.steelwork,18)
        railing(stairEnd,half-3.3,2,3.14)
        b.box(P(0,2.9,-0.092),P(w,5.8,0.19),rgb(0x93948f),4)
        b.box(P(0,2.85,6.01),P(w,6.25,0.19),graphite)
        b.box(P(0,5.72,3),P(w,0.16,6),lining,9)
        b.box(P(0,5.62,1.22),P(w,0.06,0.42),fascia)
        for d: Float in [-1,1] {
            b.box(P(d*(half-0.08),2.8,3),P(0.16,5.6,6.1),style.steelwork,18)
        }
        b.box(P(-w/6,3,1.46),P(0.12,5.7,2.91),lining,9)
        b.box(P(w/6,4.65,4.52),P(0.12,1.9,2.75),style.steelwork,18)
        b.box(P(0,-0.18,2.938),P(w,0.4,0.73),ink)
        b.box(P(0,-0.399,2.596),P(w,0.032,0.062),fascia,22)
        b.box(P(0,-0.399,3.255),P(w,0.032,0.07),fascia,18)
        let labels = workshop ? ["SERVICE","WORKSHOP","PARTS"] : ["BRIEFING","PIT LANE","CONTROL"]
        for j in -1...1 {
            let x = Float(j)*w/3
            b.word(labels[j+1],P(x,-0.393,2.93),0.395,j==0 ? style.accent : white)
            for z: Float in [2.78,5.76] {
                for y: Float in [1.2,3.9] {
                    if j==1 && y<2 && z<3 { continue }
                    b.box(P(x,y,z),P(3.75,0.39,0.12),steel,17)
                    b.box(P(x,y,z-0.065),P(3.60,0.31,0.02),white,15)
                }
            }
        }

        // Mesh and handrail at the open balcony. Glazing has actual reveals,
        // kick panels, transoms and angled specular edges with visible rooms.
        for level in 0...1 {
            let base: Float = level==0 ? 0 : 3.14
            let start: Float = level==0 ? -half : w/6
            let end = level==0 ? half-1.7 : half
            let bays = Int(ceil((end-start)/1.54))
            b.box(P((start+end)/2,-0.055,base+0.37),P(end-start,0.15,0.74),graphite,18)
            b.box(P((start+end)/2,-0.097,base+2.27),P(end-start,0.081,0.067),steel,17)
            b.box(P((start+end)/2,-0.103,base+0.755),P(end-start,0.22,0.072),steel,17)
            for k in 0...bays {
                let x = lerp(start,end,Float(k)/Float(bays))
                b.box(P(x,-0.061,base+1.36),P(0.071,0.14,2.72),graphite,18)
                b.box(P(x+0.025,-0.138,base+1.36),P(0.011,0.015,2.72),steel,17)
            }
        }
        railing(-half,w/6,0,3.14)
        if w > 15 {
            spectators(P(-half+2,0.41,3.14),group:style.seed)
            spectators(P(min(w/6,stairEnd)-1.65,0.41,3.14),group:style.seed+1)
        }
        fence(-half,w/6,y:0.03,base:3.14,top:4.26)
        b.box(P(-w/6,-0.16,5.79),P(w*0.66,0.14,0.24),fascia)
        let stairX = half-0.91
        b.box(P(stairX,0,1.29),P(1.62,0.13,2.58),lining)
        b.serviceDoor(stairX)
        part(.stair,P(half-2.52,1.27,0)) { m in
            let dz: Float = 3.14/18
            for j in 0..<18 {
                let p = P(-Float(j)*0.27,0,Float(j+1)*dz)
                m.box(p,P(0.285,1.18,0.068),steel,17)
                m.box(p+P(0.124,0,0.038),P(0.037,1.18,0.012),rgb(0xf3b644))
                if j%3==0 {
                    for d: Float in [-0.58,0.58] { m.tube(p+along*d,p+along*d+up,0.026,graphite,6) }
                }
            }
            for d: Float in [-0.58,0.58] {
                for z: Float in [-0.13,0.5,1] {
                    m.tube(P(0,d,z+dz),P(-4.59,d,3.14+z),z<0 ? 0.105 : 0.032,graphite,6)
                }
            }
        }
        if workshop {
            for i in -1...1 {
                toolChest(P(Float(i)*2.05,4.8,0))
                storageKart(P(Float(i)*1.82,1.84,0.53))
            }
            for j in 0..<4 {
                let p = P(-half+1.32+Float(j)*1.04,2.1,0)
                part(.drum,p,range:46) { m in
                    for z: Float in [0.129,0.383,0.637,0.891] {
                        m.barrierTyre(up*z,axle:up,radius:0.334,halfWidth:0.123)
                    }
                }
            }
        } else {
            b.box(P(0.12,1.91,0.55),P(4.66,0.74,1.1),style.steelwork,18)
            b.box(P(0.12,1.91,1.126),P(4.79,0.91,0.087),rgb(0xcaa47a))
            b.box(P(0.12,1.52,0.91),P(4.66,0.042,0.123),fascia)
            monitor(P(-1.08,1.94,1.16))
            helmetRack(P(0.1,4.62,0))
            briefingDisplay(-w/3)
            // A pair just handed back at the end of the counter. Keep the
            // middle clear for the terminal and the briefing-room aisle.
            for i in 0..<2 {
                checkoutHelmet(P(1.27+0.51*Float(i),1.94,1.17),angle:i==0 ? 0.29 : -0.52)
            }
            b.box(P(0.12,1.52,0.92),P(4.72,0.048,0.29),graphite,18)
            b.word("HELMET COLLECTION",P(0.12,1.49,0.91),0.156,white)
            b.box(P(0.12,1.49,1.064),P(4.72,0.042,0.023),style.accent,15)
            for i in -1...1 {
                for j in 0..<3 { chair(P(-w/3+Float(i)*0.72,1.38+Float(j)*0.87,0),facing:V(0,-1)) }
            }
        }
        for i in -1...1 {
            let x = -w/6+Float(i)*2.6
            part(.table,P(x,1.26,3.14)) { m in
                m.tube(up*0.74,up*0.81,0.54,rgb(0xc3a378),16)
                m.tube(.zero,up*0.75,0.051,steel,8,material:17)
                m.tube(.zero,up*0.051,0.31,graphite,10)
                m.tube(P(0.14,0.26,0.81),P(0.14,0.26,0.96),0.037,white,8,end:0.052)
            }
            chair(P(x-0.78,1.26,3.14),facing:V(-0.92,0.392))
            chair(P(x+0.78,1.26,3.14),facing:V(0.80,0.60))
        }
        vending(P(-half+1.05,4.9,3.14))
        timing(P(-w/6,5.47,4.61),4.26)
        b.box(P(w/3,2.84,4.01),P(w/3-0.65,0.76,0.1),steel,17)
        for i in -1...1 {
            monitor(P(w/3+Float(i)*1.31,2.84,4.06))
            chair(P(w/3+Float(i)*1.31,3.73,3.14))
        }
    }

    func railing(_ start: Float,_ end: Float,_ y: Float,_ base: Float) {
        let m = mesh, n = max(1,Int(ceil((end-start)/1.45)))
        for i in 0...n {
            let x = lerp(start,end,Float(i)/Float(n))
            m.box(P(x,y,base+0.56),P(0.05,0.05,1.12),graphite,18)
        }
        for j in 1...9 {
            let z = base+Float(j)*0.124
            m.tube(P(start,y,z),P(end,y,z),j==9 ? 0.037 : 0.009,steel,6,material:17)
        }
    }

    func chair(_ p: P, facing: V = V(0,1)) {
        part(.chair,p,face:facing,range:53) { m in
            m.mould(P(0,0,0.47),P(0.49,0.46,0.073),style.paint)
            m.mould(P(0,0.215,0.693),P(0.46,0.094,0.42),style.paint)
            for x: Float in [-0.18,0.18] {
                for y: Float in [-0.16,0.16] { m.tube(P(x,y,0.45),P(x*1.16,y*1.17,0),0.018,steel,6,material:17) }
            }
        }
    }

    func monitor(_ p: P) {
        part(.console,p,range:56) { m in
            m.box(P(0,0,0.028),P(0.37,0.24,0.054),graphite)
            m.box(P(0,0,0.19),P(0.073,0.06,0.38),steel)
            m.box(P(0,0,0.37),P(0.76,0.08,0.47),ink)
            m.box(P(0,-0.044,0.37),P(0.718,0.02,0.421),rgb(0x2b5470),19)
            for j in 0..<5 { m.box(P(-0.09,-0.059,0.223+0.07*Float(j)),P(0.44,0.008,0.022),cyan,19) }
        }
    }

    func helmetRack(_ p: P) {
        let m = mesh
        m.box(p+up*1.1,P(4.82,0.42,2.2),graphite)
        for j in 0..<4 {
            let a = p+P(0,-0.43,0.434+Float(j)*0.432)
            m.box(a,P(4.82,0.54,0.052),steel,17)
            for i in -5...5 where (i+j)%7 != 3 {
                checkoutHelmet(a+P(Float(i)*0.42,0,0.028),angle:Float((i*7+j)%5)*0.063)
            }
        }
        for (i,label) in ["XS","S","M","L","XL"].enumerated() {
            let p = p+P(Float(i-2)*0.94,-0.255,2.23)
            m.box(p,P(0.9,0.11,0.20),style.steelwork,18)
            m.word(label,p-along*0.06,0.13,white)
        }
    }

    private func checkoutHelmet(_ p: P,angle: Float) {
        part(.locker,p,face:V(sin(angle),cos(angle)),range:31) { t in
            // One instanced full-face shell. A forward-projecting chin bar,
            // eye port and lower rubber seal replace the overlapping ovals.
            let profile: [(Float,Float,Float,Float)] = [
                (0,-0.038,0.124,0.146),(0.018,-0.038,0.135,0.16),
                (0.071,-0.027,0.151,0.192),(0.108,-0.014,0.157,0.188),
                (0.129,-0.008,0.161,0.185),(0.201,0,0.162,0.186),
                (0.227,0,0.156,0.176),(0.273,0,0.135,0.155),
                (0.317,0,0.089,0.108),(0.338,0,0.024,0.026)]
            let rings = profile.map { Ring(P(0,$0.1,$0.0),$0.2,$0.3) }
            let glass = rgb(0x122339)
            t.shell(rings,across,along,graphite,0.68,20,pattern:{ j,i in
                if j==0 { return carbon }
                if (4...5).contains(j) && (11...18).contains(i) { return glass }
                if j==2 && (14...15).contains(i) { return graphite }
                if j==3 || (j>=6 && (i==14 || i==15)) { return self.style.paint }
                return white
            })
            for i in t.vertices.indices where t.vertices[i].color == Q(glass,0) { t.vertices[i].color.w = 20 }
            for sign: Float in [-1,1] {
                t.tube(P(sign*0.148,-0.04,0.189),P(sign*0.17,-0.04,0.189),0.024,steel,8,material:17)
            }
        }
    }

    private func briefingDisplay(_ x: Float) {
        let b = mesh
        // Front wall of the briefing bay. The seats face the rear timing
        // display. The front face gives arrivals the local layout.
        let centre = P(x,0.47,1.51)
        b.box(centre,P(4.52,0.16,1.79),style.steelwork,18)
        for sign: Float in [-1,1] {
            b.box(P(x+sign*1.83,0.47,1.46),P(0.07,0.07,2.9),steel,17)
        }
        b.box(centre-along*0.092,P(4.43,0.035,1.69),ink,18)
        b.box(centre+P(0,-0.112,0.689),P(4.42,0.02,0.29),style.paint,18)
        b.word("CIRCUIT BRIEFING",centre+P(0,-0.131,0.67),0.196,white)
        let scale = min(2.08/max(1,site.mapSpan.x),1.16/max(1,site.mapSpan.y))
        func point(_ i: Int) -> P {
            let d = (site.section(Float(i%160)*site.length/160).point-site.mapCenter)*scale
            return centre+P(d.x-1.02,-0.127,d.y-0.114)
        }
        for i in 0..<160 {
            let a = point(i), c = point(i+1)
            let edge = cross(c-a,along)
            guard length_squared(edge)>1e-9 else { continue }
            let n = normalize(edge)*0.021
            let color = i==0 ? style.paint : white
            b.quad(a-n,c-n,c+n,a+n,color,19)
        }
        for (i,pair) in [("CLEAR",0x59bf7a),("SLOW",0xf2be31),("STOP",0xec3430)].enumerated() {
            let p = centre+P(0.55,-0.135,0.258-Float(i)*0.369)
            b.tube(p,p-along*0.024,0.113,rgb(pair.1),12,material:19)
            b.word(pair.0,p+across*0.826,0.167,white)
        }
        timing(P(x,5.5,1.78),3.4)
    }

    func timing(_ p: P,_ w: Float) {
        let m = mesh
        m.box(p,P(w,0.16,w*0.48),ink)
        m.box(p+P(0,-0.095,w*0.174),P(w*0.98,0.04,w*0.108),style.paint,18)
        m.word("SESSION",p+P(0,-0.135,w*0.176),w*0.066,white)
        for j in 0..<4 {
            let a = p+P(0,-0.105,w*(0.057-Float(j)*0.077))
            m.word("0"+String(j+1),a-across*w*0.37,w*0.053,j==0 ? lime : white)
            for k in 0..<3 {
                m.box(a+across*w*(Float(k)*0.247-0.184),P(w*0.202,0.011,0.027),k==2 ? cyan : steel,19)
            }
        }
    }

    func vending(_ p: P) {
        let m = mesh
        m.box(p+up*1.06,P(1.22,0.97,2.12),style.paint,18)
        m.box(p+P(0,-0.5,1.06),P(1.10,0.07,1.56),ink)
        m.word("DRINKS",p+P(0,-0.49,1.977),0.147,white)
        for j in 0...3 {
            for i in -2...2 {
                let a = p+P(Float(i)*0.17,-0.54,0.71+Float(j)*0.289)
                m.tube(a,a+up*0.16,0.051,[red,white,cyan,lime][j],6)
            }
        }
    }

    func toolChest(_ p: P) {
        part(.tool,p,range:55) { m in
            m.box(up*0.51,P(1.96,0.75,1.02),style.paint,18)
            m.box(up*1.06,P(2.00,0.77,0.08),steel,17)
            for i in 0..<5 {
                let a = P(0,-0.39,0.16+Float(i)*0.18)
                m.box(a,P(1.87,0.065,0.159),style.paint*0.88,18)
                m.box(a+P(0,-0.045,0.053),P(1.57,0.064,0.039),steel,17)
            }
            m.box(P(0,0.32,1.64),P(1.96,0.12,1.25),graphite)
            for j in 0..<11 {
                let a = P(Float(j-5)*0.14,0.21,1.57)
                m.tube(a,a+up*(0.22+Float(j)*0.02),0.022,steel,6,material:17)
                m.tube(a,a+up*0.11,0.042,j%2==0 ? red : cyan,6)
            }
        }
    }

    func storageKart(_ p: P) {
        part(.storedKart,p,range:35,shadow:true) { m in
            // Fleet kart on a folding service stand. The stand and axles are
            // rigid here, so build once per venue instead of posing a driver.
            for y: Float in [-0.55,0.55] {
                m.tube(P(-0.49,y,0.18),P(0.49,y,0.18),0.024,steel,8,material:17)
                let end = y.sign == .minus ? Float(-1) : 1
                m.tube(P(-0.465,end*0.72,-0.504),P(0.465,end*0.72,-0.504),0.026,steel,8)
                m.tube(P(-0.395,end*0.42,0.038),P(0.395,end*0.42,0.038),0.027,steel,8)
                m.mould(P(0,end*0.74,0.195),P(1.24,0.225,0.135),carbon)
                m.mould(P(0,end*0.73,0.278),P(1.12,0.18,0.075),style.paint)
            }
            for sign: Float in [-1,1] {
                let x = sign*0.47
                for y: Float in [-0.55,0.55] {
                    let a = P(x,y,0.18)
                    let rings = [(-0.11,0.116),(-0.087,0.149),(0.087,0.149),(0.11,0.116)].map {
                        Ring(a+across*Float($0.0),Float($0.1),Float($0.1))
                    }
                    m.shell(rings,along,up,rubber,0.13,16)
                    m.tube(a+across*sign*0.109,a+across*sign*0.119,0.089,steel,12,material:17)
                    m.tube(a+across*sign*0.117,a+across*sign*0.122,0.071,graphite,12)
                    m.tube(a+across*sign*0.12,a+across*sign*0.136,0.031,alloy,6,material:17)
                }
                for d: Float in [-1,1] {
                    m.tube(P(sign*0.36,d*0.42,0.04),P(sign*0.36,-d*0.72,-0.504),0.024,steel,7)
                }
                let pivot = P(0,-0.15,-0.232)
                m.tube(pivot+across*sign*0.327,pivot+across*sign*0.397,0.042,graphite,8)
                m.pipe([P(x,-0.63,0.2),P(sign*0.3,-0.48,0.1),P(sign*0.3,0.49,0.1),P(x,0.66,0.19)],0.029,style.paint)
                m.mould(P(x,0,0.19),P(0.27,0.758,0.24),graphite)
                m.mould(P(x,0.03,0.316),P(0.225,0.63,0.062),style.paint)
            }
            m.mould(P(0,0,0.115),P(0.78,1.48,0.115),graphite)
            m.shell([Ring(P(0,0.08,0.176),0.225,0.29,0.54),Ring(P(0,0.15,0.29),0.25,0.22,0.59),
                     Ring(P(0,0.27,0.49),0.21,0.062),Ring(P(0,0.36,0.73),0.25,0.064,0.43),
                     Ring(P(0,0.37,0.76),0.215,0.043,0.6)],across,along,ink,0.19,14)
            let boss = P(0,-0.27,0.57)
            m.tube(P(0,-0.55,0.115),boss,0.024,steel,8)
            let vertical = normalize(P(0,-0.78,0.62))
            let rim = (0...16).map { i -> P in
                let a = Float(i)*Float.pi/8
                return boss+(across*cos(a)+vertical*sin(a))*0.151
            }
            m.pipe(rim,0.018,rubber)
            for j in [0,8,12] { m.tube(boss,rim[j],0.015,alloy,6) }
        }
    }
}
