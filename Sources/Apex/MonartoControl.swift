import RacingCore
import simd

/// The two track-facing landings, viewing windows and trussed undercroft
/// follow the A-track onboard at 115–116 s. Local +X points to pit lane and
/// +Y towards arriving clockwise traffic. Detail dimensions are estimates.
enum MonartoControl {
    static let anchor = TrackDocument.Paddock.reference.control
    static func locate(_ mesh: Mesh, in site: KartSiteFrame, anchor: V = MonartoControl.anchor) {
        let c = site.point(anchor)
        mesh.place(c,normalize(site.point(anchor+V(1,0))-c))
    }

    static func build(_ mesh: Mesh, in site: KartSiteFrame, anchor: V = MonartoControl.anchor,
                      design: TrackDocument.ControlTower = .reference) {
        locate(mesh,in:site,anchor:anchor)
        defer { mesh.place() }
        let iron = rgb(design.steel), cement = rgb(design.concrete), trim = rgb(design.trim)
        let panel = rgb(design.cladding), soffit = rgb(design.soffit), deck: Float = 2.54
        // Keep the ground supports in the narrow strip between the tyre
        // wall and the tarmac even on the smallest plan fit (D track).
        let box = { (p:P,s:P,c:P) in mesh.box(p,s,c) }
        func bar(_ a: P,_ b: P,_ r: Float = 0.022) {
            mesh.tube(a,b,r,iron,6,material:12)
        }
        for x: Float in [design.supportX.x,design.supportX.y] {
            for y: Float in [-3.85,0,3.85] {
                box(P(x,y,0.04),P(0.39,0.39,0.34),cement)
                box(P(x,y,0.23),P(0.28,0.28,0.045),iron)
                box(P(x,y,1.31),P(0.16,0.16,2.15),iron)
                for s: Float in [-1,1] { bar(P(x,y,1.55),P(x,y+s*0.76,2.36),0.052) }
            }
            box(P(x,0,2.33),P(0.115,10.3,0.22),iron)
        }
        for y: Float in [-3.85,3.85] {
            for d: Float in [-1,1] { bar(P(-0.41+d,y,0.3),P(-0.41-d,y,2.31),0.038) }
        }
        for i in -4...4 { box(P(-0.45,Float(i)*1.26,2.415),P(3.65,0.095,0.13),iron) }
        box(P(-0.45,0,2.48),P(3.75,10.34,0.12),trim)
        for x: Float in [-2.32,1.42] { box(P(x,0,2.43),P(0.09,10.4,0.22),iron) }

        // Separate the kick panels, reveal and cap so that the mullions
        // cast their own shadows and the sill remains visible at driver height.
        box(P(-0.28,0,2.98),P(2.82,6.0,0.88),panel)
        box(P(-0.28,0,3.94),P(2.70,5.92,1.09),rgb(0x354044))
        box(P(-0.28,0,4.64),P(2.82,6,0.34),panel)
        for x: Float in [-1.69,1.13] {
            let face: Float = x<0 ? -1:1
            for i in 0..<6 {
                let y = Float(i)-2.5
                box(P(x-face*0.035,y,3.94),P(0.025,0.958,1.035),i%2==0 ? rgb(0x495659):rgb(0x424e50))
                box(P(x,y-0.49,3.94),P(0.085,0.048,1.08),iron)
                for j in 0..<5 {
                    box(P(x,y+Float(j)*0.2-0.4,2.995),P(0.029,0.026,0.83),soffit)
                }
            }
            for z: Float in [3.39,4.27,4.47] { box(P(x,0,z),P(0.115,6.05,0.047),trim) }
            box(P(x,0,3.365),P(0.17,6.1,0.05),soffit)
        }
        for s: Float in [-1,1] {
            box(P(-0.28,3*s,3.95),P(2.8,0.08,1.08),panel)
            box(P(-1.19,3.05*s,3.60),P(0.86,0.06,2.10),trim)
            box(P(-1.19,3.09*s,4.02),P(0.68,0.04,0.83),rgb(0x39474b))
            for x: Float in [-1.69,1.13] { box(P(x,3*s,3.67),P(0.082,0.105,2.27),trim) }
            // Pitched fascia over both projecting decks.
            let ridge = P(-0.4,0,5.18), eave = P(-0.4+s*2.15,0,4.78), end = P(0,5.44,0)
            mesh.quad(ridge-end,eave-end,eave+end,ridge+end,soffit)
            box(eave-up*0.06,P(0.075,10.92,0.145),trim)
            for f: Float in [-1,1] {
                let d = end*f
                mesh.quad(ridge+d,eave+d,eave+d-up*0.14,ridge+d-up*0.14,trim)
                mesh.quad(ridge+P(0,f*3,0),eave+P(-s*0.72,f*3,0),
                          P(-0.4+s*1.43,f*3,4.75),P(-0.4,f*3,4.75),panel)
            }
        }
        func rail(_ a: P,_ b: P) {
            let n = Int(ceil(distance(a,b)/0.14))
            for i in 0...n {
                let foot = a+(b-a)*(Float(i)/Float(n))
                bar(foot,foot+up*1.04,i%8 == 0 || i == n ? 0.026:0.012)
            }
            for z: Float in [0.11,1.045] { bar(a+up*z,b+up*z,0.026) }
        }
        for s: Float in [-1,1] {
            let out = P(-2.26,5.10*s,deck), back = P(1.35,5.10*s,deck)
            rail(out,P(-2.26,3*s,deck))
            rail(back,P(1.35,3*s,deck))
            rail(out,s<0 ? back : P(-1.09,5.1,deck))
            if s>0 { rail(P(-0.01,5.1,deck),back) }
            for p in [out,back] { bar(p,p+up*2.30,0.043) }
        }
        // One open stair on the approach end. Handrails follow the nosings.
        let start = P(-0.55,5.14,deck), step = P(0,0.26,-deck/14)
        for i in 1...14 {
            box(start+step*Float(i)-P(0,0.13,0.027),P(1.04,0.274,0.054),trim)
        }
        for x: Float in [-0.52,0.52] {
            let p = start+P(x,0,0)
            bar(p,p+step*14,0.075)
            for i: Float in [0,5,10,14] { bar(p+step*i,p+step*i+up,0.026) }
            for z: Float in [0.5,1] { bar(p+up*z,p+step*14+up*z,0.023) }
        }
        bar(P(-0.4,-1,5.11),P(-0.4,-1,6.28),0.021)
    }
}
