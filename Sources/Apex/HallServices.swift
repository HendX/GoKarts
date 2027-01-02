import RacingCore
import simd
import Foundation

extension IndoorVenue {
    func services() {
        let m = mesh, steelwork = style.steelwork
        let count = Int(ceil(span.x/(p1 ? 7.6 : 9)))
        let pitch = span.x/Float(count), start = center.x-span.x/2
        let ridge = p1 ? Float(14) : center.y
        let bottom: Float = p1 ? 6.55 : height-0.61
        let lo = center.y-span.y/2, hi = center.y+span.y/2
        func sheet(_ y: Float) -> Float {
            p1 ? 9.42-abs(y-ridge)*0.059 : height+1.35*(1-abs(y-ridge)*2/span.y)
        }

        // Sawtooth webs meet at common nodes on the lower chord. Roof sheets
        // bridge the purlins. Only every other bay gets translucent roof strips.
        for bay in 0...count {
            let x = start+Float(bay)*pitch
            let a: Float = p1 && (x < (site.scenery?.charging?.annexLeft ?? Hindmarsh.annexLeft) || x > -17) ? -3.9 : lo
            m.box(P(x,(a+hi)/2,bottom),P(0.165,hi-a,0.162),steelwork,18)
            for end in [a,hi] {
                let n = max(1,Int(ceil(abs(end-ridge)/4.25)))
                for j in 0..<n {
                    let y = lerp(end,ridge,Float(j)/Float(n)), dy = (ridge-end)/Float(n)
                    let mid = y+dy/2
                    let node = P(x,mid,sheet(mid)-0.20)
                    m.tube(P(x,y,bottom),node,0.048,steelwork,5,material:18)
                    m.tube(node,P(x,y+dy,bottom),0.048,steelwork,5,material:18)
                    if bay<count {
                        m.box(P(x+pitch/2,y,bottom+0.03),P(pitch,0.075,0.09),steelwork,18)
                        if bay%5==0 && j==0 {
                            m.tube(P(x,y,bottom),P(x+pitch,y+dy,bottom),0.027,steel,5)
                            m.tube(P(x+pitch,y,bottom),P(x,y+dy,bottom),0.027,steel,5)
                        }
                    }
                }
                m.tube(P(x,end,sheet(end)-0.20),P(x,ridge,sheet(ridge)-0.20),0.11,steelwork,6,material:18)
            }
            if bay>0 && bay<count && span.y>43 && bay%2==1 {
                // Transfer the long rafters to protected infield columns.
                // Reject the whole base where any lane, ramp or pit is near.
                for j in 1..<Int(ceil((hi-a)/28)) {
                    let y = lerp(a,hi,Float(j)/ceil((hi-a)/28))
                    let p = V(x,y)
                    if free(p,margin:2.4) && (!p1 || y>5) {
                        m.place(p)
                        m.box(P(0,0,0.095),P(0.85,0.85,0.25),rgb(0x989788),9)
                        for d: Float in [-0.14,0.14] { m.box(P(d,0,bottom/2),P(0.034,0.31,bottom),steelwork,18) }
                        m.box(P(0,0,bottom/2),P(0.28,0.035,bottom),steelwork,18)
                        m.tube(.zero,up*1.64,0.328,graphite,12,material:7)
                        for z: Float in [0.32,1.27] { m.tube(up*z,up*(z+0.14),0.333,style.paint,12,material:7) }
                        for d: Float in [-1,1] { m.tube(up*(bottom-1.35),P(0,d*1.55,bottom),0.09,steelwork,5) }
                        m.place()
                    }
                }
            }
            if bay == count { break }
            for end in [lo,hi] {
                let u = P(x,end,sheet(end)), v = P(x,ridge,sheet(ridge))
                let strip: Float = bay%2==0 ? 1.23 : 0
                let width = across*(pitch-strip)
                m.quad(u,v,v+width,u+width,p1 ? rgb(0x8d908e) : rgb(0x6e787d),8)
                if strip>0 {
                    m.quad(u+width,v+width,v+across*pitch,u+across*pitch,rgb(0xd4e4ed),19)
                }
            }
        }
        let rows = Int(ceil(span.y/1.86))
        for j in 0...rows {
            let y = lo+Float(j)*span.y/Float(rows)
            m.box(P(center.x,y,sheet(y)-0.087),P(span.x,0.062,0.15),steelwork,18)
        }

        // Supply mains run parallel to the trusses and tap into high-level
        // weather louvres. Split at bay lines for supports and diffusers.
        let ductZ = bottom-0.62
        for i in 0..<count {
            let x = start+(Float(i)+0.23)*pitch
            let y0: Float = p1 ? -3.9 : lo
            let run = hi-y0
            if i%3==0 {
                let n = Int(run/3)
                let tail = run-3*Float(n)
                for j in 0..<n {
                    part(.duct,P(x,y0+1.5+Float(j)*3,ductZ),range:155) { b in
                        b.tube(P(0,-1.5,0),P(0,1.5,0),0.334,rgb(0x9ca8ac),16,material:17)
                        for y: Float in [-1.45,0,1.45] {
                            b.tube(P(0,y-0.022,0),P(0,y+0.022,0),0.349,steel,16,material:17)
                        }
                        for dx: Float in [-0.36,0.36] {
                            b.tube(P(dx,0,-0.36),P(dx,0,0.65),0.016,steel,6)
                        }
                        b.box(P(0,0,-0.36),P(0.82,0.07,0.047),graphite,18)
                        b.box(P(0,0.82,-0.315),P(0.39,0.61,0.095),graphite)
                        for k in -3...3 {
                            b.box(P(0,0.82+Float(k)*0.069,-0.374),P(0.358,0.029,0.03),steel,17)
                        }
                    }
                    let y = y0+1.5+Float(j)*3
                    m.box(P(x-pitch*0.115+0.19,y,bottom),P(pitch*0.23+0.38,0.07,0.081),steelwork,18)
                }
                if tail>0.001 { m.tube(P(x,hi-tail,ductZ),P(x,hi,ductZ),0.334,steel,12,material:17) }
                m.box(P(x,hi-0.42,ductZ),P(1.06,0.65,0.94),style.steelwork,18)
            }
            // Cable ladder, fire main and pendent heads.
            let cx = x+pitch*0.45
            for d: Float in [-0.14,0.14] {
                m.box(P(cx+d,(hi+y0)/2,bottom-0.155),P(0.038,run,0.101),steel,17)
            }
            m.tube(P(cx+0.40,y0,bottom-0.13),P(cx+0.40,hi,bottom-0.13),0.044,rgb(0x9a3c35),7,material:18)
            for j in 0..<Int(run/3.5) {
                let y = y0+Float(j)*3.5+1.4
                part(.sprinkler,P(cx,y,bottom),range:46) { b in
                    b.box(P(0,0,-0.098),P(0.34,0.056,0.24),steel,17)
                    for k in -2...2 { b.box(P(0,Float(k)*0.65,-0.168),P(0.29,0.041,0.037),steel,17) }
                    b.tube(P(0.4,0,-0.13),P(0.4,0,-0.37),0.022,rgb(0xc94f3b),6)
                    b.tube(P(0.4,0,-0.37),P(0.4,0,-0.396),0.062,steel,8,material:17)
                }
            }
        }
        let g = grid.grid, f = grid.fixtures
        for i in 0...Int(f.x) {
            let x = g.x+Float(i)*g.z
            m.box(P(x,g.y+g.w*f.y/2,f.z+0.84),P(0.062,g.w*(f.y+0.74),0.085),steel,17)
            if grid.alongX {
                for j in 0...Int(f.y) { m.box(P(x,g.y+g.w*Float(j),f.z+0.84),P(2,0.074,0.085),steel,17) }
            }
        }
    }

    func free(_ p: V,margin: Float) -> Bool {
        if let pit {
            let radius = pit.halfWidth+margin
            if pit.path.contains(where:{ distance_squared(p,$0.point)<radius*radius }) { return false }
        }
        for i in site.road.indices {
            let r = max(site.wallOffset,site.width(at:site.station(i))/2)+margin
            if distance_squared(p,site.road[i].point)<r*r { return false }
        }
        return true
    }
}
