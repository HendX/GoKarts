import RacingCore
import simd
import Foundation

extension Circuit {
    var thirdLevel: Bool { hallFixtures?.thirdLevel ?? (deckRoute == .warrington) }
    var coveredApproach: V? {
        if let layout = hallFixtures { return layout.coveredApproach }
        return deckRoute == .warrington ? V(83,15) : nil
    }
}

extension IndoorVenue {
    /// Each treatment occupies a structural bay. Restrict the graphic language
    /// to the drivers' level. No directions or sector counts are implied.
    func wallBrand(_ pitch: Float,number: Int) {
        let m = mesh, w = pitch*0.89
        let high = site.thirdLevel
        let name = style.name
        if number.isMultiple(of:2) || p1 {
            m.box(P(0,-0.205,2.25),P(w,0.105,1.56),ink)
            m.box(P(0,-0.26,1.51),P(w,0.02,0.083),style.paint)
            m.word(name,P(0,-0.27,2.26),min(0.94,w/Float(p1 ? 12 : name.count)),white)
        } else {
            // An inlaid checker ribbon, warped very slightly across the bay.
            for j in 0..<14 {
                let x = Float(j)/14
                for k in 0..<3 where (j+k)%2==0 {
                    func point(_ u: Float,_ row: Int) -> P {
                        P(w*(u-0.5),-0.158,1.57+Float(row)*0.36+0.35*sin(6.28*u+0.46))
                    }
                    m.quad(point(x,k),point(x+1/14,k),point(x+1/14,k+1),point(x,k+1),j<4 ? style.paint : style.steelwork)
                }
            }
        }
        if high { m.box(P(0,-0.17,5.44),P(w,0.116,0.33),style.paint,18) }
    }

    /// Game artwork only. Four textured quads per bay share the material
    /// array and follow the wall transform, with no extra render pass.
    func emuDecal(_ pitch: Float,design: Int) {
        let side = min(1.68,pitch*0.22)
        mesh.emuPrint(center:P(0,-0.155,2.22),horizontal:across,vertical:up,height:side,design:design)
    }

    func upperTier(_ pitch: Float,index: Int,side: Int) {
        let m = mesh, t = site.venue, w = pitch-0.42
        let high = site.thirdLevel
        let z: Float = high ? 8.55 : 4.96
        let accent = style.accent
        let curved = site.scenery?.finish?.hall?.baffles ?? (t == .stratford)
        if (site.hallFixtures?.slopedBaffles ?? (t == .wandsworth)) || curved {
            // Folded coloured baffles. The two halls have different profiles.
            for i in 0..<7 {
                let u = Float(i)/7, x = w*(u-0.476)
                let h: Float = curved ? 1.44+0.68*sin(u*3.14) : 1.25+u*1.13
                let a = P(x,-0.18,z-h/2)
                let tilt: Float = curved ? -0.32 : 0.46
                let b = a+P(tilt,0,h)
                let lip = P(w*0.061,-0.25,0), right = across*w*0.095
                m.quad(a,a+lip,b+lip,b,style.paint,18)
                m.quad(a+lip,a+right,b+right,b,style.steelwork,18)
                m.tube(a+lip,b+lip,0.023,accent,5,material:22)
            }
        } else if (side+index)%4 == 0 {
            m.box(P(0,-0.25,z),P(w,0.23,1.85),ink)
            m.box(P(0,-0.37,z-0.89),P(w,0.035,0.108),style.paint)
            m.word(high ? "LEVEL 03" : "LEVEL 02",P(0,-0.384,z),min(0.85,w/9),white)
        } else {
            m.box(P(0,-0.151,z-0.72),P(w,0.073,0.24),style.paint,18)
            for i in 0..<7 {
                let x = Float(i-3)*0.61
                let a = P(x-0.47,-0.234,z-0.84)
                let height: Float = i<4 ? 1.83 : 1.17
                let d = P(0.86,0,height)
                m.quad(a,a+across*0.40,a+d+across*0.40,a+d,i==3 ? accent : style.paint)
            }
        }
    }

    func featureBay(_ width: Float) {
        // Local artwork behind loading or spectator bays. The profile and
        // colours belong to the venue, independent of route direction.
        let m = mesh, w = width-0.49
        m.box(P(0,-0.212,2.45),P(w,0.16,2.43),style.steelwork,18)
        for j in 0..<26 {
            func profile(_ index: Int) -> P {
                let u = Float(index)/26
                let x = (u-0.5)*w
                let y: Float
                switch site.featureGraphic {
                case .ridge: y = 1.28-abs(0.37-u)*1.46+variation(index)*0.42
                case .waves: y = 0.57+0.42*cos(7*u)+0.39*sin(12*u)
                case .spikes: y = (index%6==0 ? 1.72 : 0.55)+u*0.30
                default: y = 0.72+variation(index)*0.94
                }
                return P(x,-0.302,1.31+y)
            }
            let a = profile(j), b = profile(j+1)
            m.quad(a,b,P(b.x,b.y,1.28),P(a.x,a.y,1.28),style.paint)
            m.quad(a,a+up*0.061,b+up*0.061,b,style.accent,19)
        }
        m.word(style.name,P(0,-0.326,3.22),min(0.53,w/Float(style.name.count)),white)
    }

    // Closed steel mesh at exposed elevated edges and spectator rails.
    func fence(_ start: Float,_ end: Float,y: Float,base: Float,top: Float) {
        let m = mesh
        let first = m.vertices.count
        m.quad(P(start,y,base),P(end,y,base),P(end,y,top),P(start,y,top),rgb(0x575f62),3)
        for (i,x) in [start,end,end,end,start,start].enumerated() { m.vertices[first+i].normal.x = x }
    }

    func bridgeBanner(_ track: Circuit) {
        // A suspended marker at the midpoint of the longest unobstructed
        // straight on the upper level. Keep all supports off the road deck.
        guard track.usesDeck else { return }
        var best: Float = 0, station: Float = 0
        for i in track.corners.indices {
            let end = track.corners[i].end
            let next = track.corners[(i+1)%track.corners.count].start
            let gap = wrap(next-end,track.length), mid = wrap(end+gap*0.5,track.length)
            let p = track.section(mid).point
            let target: Float = track.thirdLevel ? 6.9 : 3
            if gap>best && track.height(at:p,station:mid)>target { station = mid; best = gap }
        }
        guard best>9 else { return }
        let m = mesh, q = track.section(station)
        m.place(q.point,q.forward)
        let z = track.height(at:q.point,station:station)+2.93
        let w = track.width(at:station)+0.8
        for x in [-w*0.4,w*0.4] {
            m.tube(P(x,0,z+0.44),P(x,0,grid.fixtures.z+0.38),0.034,graphite,6,material:17)
        }
        m.box(P(0,0,z),P(w,0.154,0.92),ink)
        m.box(P(0,-0.09,z-0.41),P(w,0.034,0.079),style.paint)
        m.word(style.name,P(0,-0.096,z),min(w/Float(style.name.count),0.56),white)
        m.place()
    }
}

extension Circuit {
    var featureGraphic: TrackDocument.Warehouse.Graphic {
        if let w = scenery?.warehouse { return w.graphic }
        switch worldCircuit {
        case .queenstown: return .ridge
        case .dubai: return .waves
        case .volt: return .spikes
        default: return .skyline
        }
    }
}
