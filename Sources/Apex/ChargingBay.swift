import RacingCore
import simd

extension IndoorVenue {
    func chargingIsland(_ anchors: TrackDocument.Charging) {
        let m = mesh
        m.place()
        // A low cable trough joins each plinth on the protected apron.
        m.box(P(anchors.charger,-11.65,0.23),P(0.27,15.9,0.10),graphite,12)
        for y in anchors.bays {
            part(.charger,P(anchors.charger,y,0.18),face:V(-1,0),range:56,shadow:true) { c in
                c.mould(P(0,0,0.12),P(0.9,0.66,0.24),graphite,0.15)
                c.mould(P(0,0,0.88),P(0.76,0.47,1.46),rgb(0x494c4e),0.2)
                c.mould(P(0,0,1.61),P(0.81,0.52,0.08),steel,0.13)
                for side: Float in [-1,1] {
                    c.box(P(side*0.318,0,0.94),P(0.09,0.486,1.25),style.paint,18)
                    c.box(P(0,side*0.24,1.27),P(0.485,0.04,0.35),ink)
                    c.box(P(-0.06,side*0.264,1.27),P(0.26,0.013,0.17),rgb(0x244650),17)
                    for x: Float in [-0.15,-0.095,-0.04,0.015] {
                        c.box(P(x,side*0.273,1.265),P(0.037,0.009,0.08),rgb(0x71dec1),22)
                    }
                    c.tube(P(0.154,side*0.26,1.26),P(0.154,side*0.28,1.26),0.061,rgb(0xeabb34),12)
                    c.tube(P(0.154,side*0.28,1.26),P(0.154,side*0.33,1.26),0.038,rgb(0xc52821),12)
                    for z in 0..<9 {
                        c.box(P(0,side*0.24,0.34+Float(z)*0.035),P(0.42,0.029,0.016),ink)
                    }
                    let dock = P(0.41*side,0,1.04)
                    c.tube(dock-across*side*0.09,dock+across*side*0.075,0.078,ink,10)
                    var curve = [dock,P(0.57*side,0,0.95)]
                    for j in 0...10 {
                        let angle = Float(j)*Float.pi/10
                        curve.append(P(side*(0.55+0.205*cos(angle)),0.30,0.52-0.205*sin(angle)))
                    }
                    curve.append(P(0.33*side,0.23,0.89))
                    c.pipe(curve,0.021,rubber)
                    c.tube(dock,P(0.56*side,0,0.94),0.044,steel,8)
                }
            }
            storageKart(P(anchors.storage,y,0.71))
        }
    }

    func returnGrille() {
        let m = mesh
        m.box(P(0,-0.126,1.63),P(1.5,0.038,0.65),graphite,12)
        m.box(P(0,-0.15,1.63),P(1.41,0.014,0.56),ink)
        for i in 0..<9 {
            let z = 1.41+Float(i)*0.056
            m.quad(P(-0.69,-0.19,z),P(0.69,-0.19,z),P(0.69,-0.16,z+0.032),P(-0.69,-0.16,z+0.032),steel*0.64,12)
        }
        m.box(P(0,-0.19,1.63),P(0.022,0.018,0.56),graphite,12)
    }
}

extension Mesh {
    // Measure tape in metres, independent of how the circuit was sampled.
    func releaseTape(_ a: V,_ b: V,_ n: V,_ m: V) {
        let span = distance(a,b)
        guard span > 0.001 else { return }
        func at(_ u: Float,_ height: Float,_ offset: Float) -> P {
            let d = u/span
            return ground(a+(b-a)*d+(n+(m-n)*d)*offset,height)
        }
        quad(at(0,0.046,0.003),at(span,0.046,0.003),at(span,0.06,0.003),at(0,0.06,0.003),rgb(0x31cde2),22)
        quad(at(0,0.214,0),at(span,0.214,0),at(span,0.297,0),at(0,0.297,0),ink,23)
        let count = max(1,Int((span/0.4).rounded()))
        let pitch = span/Float(count)
        for i in 0..<count {
            let t = Float(i)*pitch
            quad(at(t,0.216,-0.001),at(t+pitch*0.52,0.216,-0.001),
                 at(t+pitch*0.76,0.296,-0.001),at(t+pitch*0.24,0.296,-0.001),rgb(0xe5ba3a),23)
        }
    }
}
