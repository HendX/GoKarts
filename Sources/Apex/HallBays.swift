import RacingCore
import simd
import Foundation

extension IndoorVenue {
    func column(_ x: Float,_ h: Float,light: Float) {
        let m = mesh, paint = style.steelwork
        m.box(P(x,-0.25,0.115),P(0.65,0.54,0.32),rgb(0x969692),9)
        m.box(P(x,-0.26,0.302),P(0.54,0.47,0.054),steel,17)
        for dx: Float in [-0.21,0.21] {
            let bolt = P(x+dx,-0.436,0.33)
            m.tube(bolt,bolt+up*0.045,0.037,steel,6,material:17)
        }
        for y: Float in [-0.13,-0.38] {
            m.box(P(x,y,h/2),P(0.24,0.028,h),paint,18,bayLight:y < -0.3 ? light : nil)
        }
        m.box(P(x,-0.255,h/2),P(0.028,0.24,h),paint,18)
        m.box(P(x,-0.257,h-0.08),P(0.32,0.32,0.16),paint,18)
        m.box(P(x,-0.25,0.93),P(0.34,0.37,1.2),graphite,7)
        for z: Float in [0.52,1.33] {
            m.box(P(x,-0.25,z),P(0.35,0.38,0.065),style.paint,7)
        }
    }

    func clerestory(_ pitch: Float,_ z: Float) {
        let m = mesh, w = pitch*0.82
        m.box(P(0,-0.17,z),P(w,0.105,1.31),style.steelwork,18)
        let pane = (w-0.13)/6
        for j in 0..<6 {
            let x = pane*(Float(j)-2.5)
            for k in 0...1 {
                let tint = k==0 ? rgb(0x85999e) : rgb(0xc4d6d9)
                m.box(P(x,-0.237,z+Float(k)*0.59-0.295),P(pane-0.047,0.039,0.55),tint*(0.90+0.1*variation(j)),19)
            }
        }
        m.box(P(0,-0.25,z-0.655),P(w+0.075,0.205,0.046),steel,17)
    }

    func roller(_ pitch: Float,_ index: Int) {
        let m = mesh, w = min(5.8,pitch-1.4)
        m.box(P(0,-0.23,2.35),P(w+0.24,0.23,4.75),graphite)
        for i in 0..<31 {
            let z = Float(i)*0.145+0.076
            m.box(P(0,-0.36,z),P(w,0.044,0.136),rgb(0x899392)*(0.94+0.06*variation(i)),18)
        }
        for i in -2...2 {
            let p = P(Float(i)*w*0.19,-0.39,3.17)
            m.box(p,P(w*0.167,0.045,0.42),rubber,7)
            m.box(p-along*0.035,P(w*0.145,0.025,0.32),rgb(0xacc2c7),19)
        }
        m.box(P(0,-0.30,4.73),P(w+0.42,0.54,0.46),style.steelwork,18)
        m.word(String(format:"BAY %02d",index),P(0,-0.585,4.71),0.27,white)
        for d: Float in [-1,1] {
            m.box(P(w*d/2,-0.39,2.28),P(0.12,0.13,4.56),steel,17)
            bollard(P(d*w*0.45,-0.72,0))
        }
        m.box(P(0,-0.52,0.012),P(w,0.23,0.022),ink)
        for j in -30...30 {
            m.box(P(Float(j)*w/62,-0.52,0.026),P(0.034,0.216,0.01),steel,17)
        }
    }

    func bollard(_ point: P) {
        part(.bollard,point,shadow:true) { b in
            b.box(P(0,0,0.027),P(0.255,0.255,0.056),graphite,17)
            b.tube(.zero,up*0.98,0.086,rgb(0xeeb036),12,material:18)
            b.tube(up*0.98,up*1.015,0.086,rgb(0xf8bd47),12,end:0.067,material:18)
            for z: Float in [0.22,0.72,0.84] { b.tube(up*z,up*(z+0.067),0.088,ink,12) }
        }
    }

    func emergency() {
        part(.exit,P(0,-0.108,0)) { b in
            b.serviceDoor(0)
            b.box(P(0,-0.19,2.52),P(0.93,0.25,0.35),rubber)
            b.box(P(0,-0.33,2.52),P(0.88,0.055,0.298),rgb(0x009058),22)
            b.word("EXIT",P(0,-0.37,2.51),0.185,white)
            b.tube(P(0,-0.065,2.64),P(0,-0.065,3.25),0.021,steel,6,material:17)
        }
        part(.fire,P(1.16,-0.24,0),range:45) { b in
            b.box(P(0,0,1.1),P(0.37,0.16,1.20),rgb(0xaf2724),18)
            if let fire = PaddockMeshes.extinguisher {
                b.appendRigidBody(fire,at:P(0,-0.155,0.55))
            } else {
                b.tube(P(0,-0.15,0.61),P(0,-0.15,1.22),0.103,red,12)
            }
            b.word("FIRE",P(0,-0.09,1.54),0.09,white)
        }
    }

    func fan(at point: P) {
        part(.fan,point,range:65) { b in
            let c = P(0,-0.15,0)
            b.box(.zero,P(1.75,0.2,1.75),rgb(0x677073),18)
            b.tube(.zero,c,0.795,ink,32)
            for i in 0..<24 {
                let a = Float(i)*Float.pi/12
                let d = P(cos(a),0,sin(a)), e = P(-sin(a),0,cos(a))
                if i%4 == 0 {
                    // Keep the rotating faces between the housing cap and guard.
                    let hub = c-along*0.032
                    b.quad(hub+d*0.12,hub+d*0.69-e*0.08,hub+d*0.60+e*0.27,hub+d*0.12+e*0.15,rgb(0x737e81),17)
                    for j in (b.vertices.count-6)..<b.vertices.count { b.vertices[j].normal.w = -7 }
                }
                b.tube(c-along*0.075,c-along*0.075+d*0.795,0.009,graphite,4)
                for r: Float in [0.36,0.55,0.76] {
                    let u = c-along*0.08+d*r
                    b.tube(u,u+(e*0.25882-d*0.03407)*r,0.012,steel,4)
                }
            }
            b.tube(c,c-along*0.14,0.15,steel,12,material:17)
        }
    }

    func camera(at point: P) {
        part(.camera,point,range:35) { b in
            b.box(.zero,P(0.18,0.32,0.1),steel,17)
            b.tube(P(0,-0.16,0),P(0,-0.16,-0.14),0.038,steel,6)
            let p = P(0,-0.27,-0.19), d = normalize(P(0.45,-1,-0.38))
            b.tube(p-d*0.15,p+d*0.21,0.098,white,10,material:18)
            b.tube(p+d*0.21,p+d*0.23,0.074,ink,10)
        }
    }

    func technicalBay(_ large: Bool) {
        part(.power,P(-0.65,-0.31,0),range:55) { b in
            b.box(P(0,0,1.47),P(1.19,0.34,1.46),rgb(0x687274),18)
            for x: Float in [-0.29,0.29] {
                b.box(P(x,-0.19,1.47),P(0.56,0.06,1.39),rgb(0xa6aead),18)
                b.box(P(x*0.46,-0.24,1.42),P(0.04,0.05,0.17),ink)
                for j in 0..<7 { b.box(P(x,-0.223,0.95+Float(j)*0.031),P(0.35,0.01,0.012),graphite) }
                b.tube(P(x,0,2.20),P(x,0,3.26),0.037,steel,8,material:17)
            }
            b.tri(P(0.16,-0.224,1.61),P(0.4,-0.224,1.61),P(0.28,-0.224,1.82),rgb(0xf8cd38))
        }
        if large {
            part(.airHandler,P(1.26,-0.42,2.36)) { b in
                b.box(.zero,P(1.94,0.58,1.15),rgb(0xadb4b3),18)
                b.box(P(-0.19,-0.31,0),P(1.34,0.05,0.91),graphite)
                for i in -5...5 { b.box(P(-0.19,-0.347,Float(i)*0.074),P(1.32,0.095,0.036),steel,17) }
                for x: Float in [-0.7,0.7] {
                    b.box(P(x,-0.02,-0.62),P(0.084,0.67,0.11),graphite)
                    b.tube(P(x,-0.31,-0.62),P(x,0.26,-1.06),0.041,graphite,5)
                }
                b.tube(P(0.86,0,0.54),P(0.86,0,0.89),0.068,steel,8,material:17)
            }
        }
    }

    // Artwork is cut vinyl on panels, with a perspective fan of race stripes
    // behind the Emu Karts print. No screen-aligned decoration.
    func racingMural(_ w: Float) {
        let b = mesh, h: Float = 4.65
        b.box(P(0,-0.51,3.69),P(w,0.08,h),rgb(0x202330))
        for i in 0..<60 {
            let x: Float = i%2==0 ? w*0.49 : -w*0.49
            let z = 1.44+variation(i)*4.47
            let t = i%6 == 1 ? rgb(0xfce4cc) : style.paint*(0.36+variation(i+79)*0.72)
            let a = P(w*0.12,-0.554,3.84), d = P(x,-0.554,z)-a
            let thick = (0.009+variation(i+17)*0.13)
            b.quad(a+d*0.09,a+d*0.98,a+d*0.98+up*thick,a+d*0.09+up*0.004,t)
        }
        for j in 0..<3 {
            let x = -4.6+Float(j)*0.42
            let a = P(x,-0.58,1.41)
            b.quad(a,a+across*0.36,a+P(2.01,0,4.57),a+P(1.65,0,4.57),j==2 ? red : graphite)
        }
        b.emuPrint(center:P(0,-0.61,4.12),horizontal:across,vertical:up,height:min(w*0.205,2.65),design:site.scenery?.finish?.hall?.mural ?? 5)
        b.word(style.name,P(0,-0.63,2.15),0.64,white)
    }
}
