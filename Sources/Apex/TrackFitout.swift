import Foundation
import simd
import RacingCore

extension IndoorVenue {
    func trackFurniture(_ track: Circuit) {
        let m = mesh
        m.place()
        railHardware(track)
        m.turnMarkers(track,tint:style.accent)
        let start = track.section(0)
        m.place(start.point,start.forward)
        m.origin.z = track.height(at:start.point,station:0)
        let w = track.width(at:0)/2
        // Do not punch a truss through an occupied deck above the stripe.
        let clear = !track.road.indices.contains { i in
            distance(track.road[i].point,start.point)<2*w+1 &&
                track.height(at:track.road[i].point,station:track.station(i))>m.origin.z+1
        }
        if clear {
            let z: Float = p1 ? 4.27 : 3.72
            let n = Int(ceil(w*2/0.56))
            for y: Float in [-0.15,0.15] {
                for h: Float in [z,z+0.41] {
                    m.tube(P(-w,y,h),P(w,y,h),0.039,steel,8,material:17)
                }
                for i in 0..<n {
                    let a = -w+2*w*Float(i)/Float(n)
                    let b = a+2*w/Float(n)
                    let rise: Float = i%2==0 ? 0 : 0.41
                    m.tube(P(a,y,z+rise),P(b,y,z+0.41-rise),0.028,steel,6,material:17)
                }
            }
            for x in [-w+0.19,w-0.19] {
                m.tube(P(x,0,z+0.41),P(x,0,grid.fixtures.z+0.84-m.origin.z),0.026,graphite,8)
                m.box(P(x,0,z+0.4),P(0.15,0.4,0.09),graphite,18)
                camera(at:P(x,-0.15,z))
            }
            for panel in m.startingSignal(top:z) { addStartPanel(panel) }
            if !p1 {
                m.box(P(0,-0.21,z+0.2),P(w*1.28,0.09,0.54),style.paint,18)
                m.word(style.name,P(0,-0.265,z+0.198),min(0.38,w/Float(style.name.count)),white)
            }
        }
        m.place()
        if p1 {
            // Raised island (existing pit geometry), double-sided numbered
            // chargers, fenced centre and rubber bumpers along the grid wall.
            guard let anchors = site.chargingIsland else { return }
            let island = anchors.island
            m.place(V(island-0.3,-11.8),V(1,0))
            railing(-6.6,6.6,0,0.18)
            for (i,y) in anchors.bays.enumerated() {
                m.place(V(anchors.charger,y),V(-1,0))
                m.box(P(0,-0.247,1.02),P(0.46,0.046,0.34),ink)
                m.word("0"+String(i+1),P(0,-0.272,1.01),0.181,white)
                m.box(P(0,-0.275,0.88),P(0.32,0.02,0.034),cyan,22)
            }
            for x: Float in [island-2.4,island+2.4] {
                m.place(V(x,-11.6))
                m.box(P(0,0,0.191),P(0.084,16.28,0.019),cyan,22)
                for y: Float in [-7.63,7.63] { bollard(P(x < island ? 0.22 : -0.22,y,0.18)) }
            }
            m.place()
            for i in 0..<20 {
                let p = P(3.25+Float(i)*0.675,-3.43,0.32)
                part(.spareTyre,p,range:50,shadow:true) { b in
                    b.barrierTyre(.zero,axle:along,radius:0.327,halfWidth:0.11)
                }
            }
        } else if let pit, track.scenery?.warehouse?.serviceBay ?? (track.worldCircuit != .dubai), track.venue != .fortWayne {
            let electric = track.venue != .auscarts && track.rentalDrive == nil
            let q = pit.path[pit.path.count/2]
            let road = track.section(pit.gridStation(q.point,track:track))
            let out = left(road.forward)*(dot(left(road.forward),q.point-road.point)>0 ? Float(1) : -1)
            let p = q.point+out*(pit.halfWidth+0.86)
            m.place(p,out)
            m.origin.z = track.height(at:q.point,station:0)
            for i in -2...2 {
                let x = Float(i)*2.7
                if !free(p+V(out.y,-out.x)*x,margin:0.62) { continue }
                part(.gate,P(x,0,0),range:55,shadow:true) { b in
                    b.box(P(0,0,0.07),P(0.56,0.47,0.16),steel,17)
                    b.box(P(0,0,0.71),P(0.36,0.24,1.29),graphite,18)
                    b.mould(P(0,0,1.36),P(0.54,0.39,0.71),style.paint,0.25)
                    b.box(P(0,-0.21,1.42),P(0.40,0.048,0.29),ink)
                    b.box(P(0,-0.24,1.49),P(0.25,0.014,0.038),cyan,22)
                    if !electric {
                        b.word("AIR",P(0,-0.241,1.38),0.115,white)
                        b.tube(P(0,0,1.86),P(0,-0.13,1.86),0.136,ink,12)
                        b.tube(P(0,-0.13,1.86),P(0,-0.14,1.86),0.115,white,12)
                        b.tube(P(0,-0.141,1.86),P(0.034,-0.141,1.95),0.009,red,5)
                    }
                    b.pipe([P(-0.16,0,1.1),P(-0.36,0,0.93),P(-0.47,0,0.32),P(-0.37,-0.14,0.24),P(-0.27,-0.18,0.38),P(-0.24,-0.17,1.07)],0.023,rubber)
                }
                m.word(String(i+3),P(x,-0.133,0.88),0.21,white)
            }
        }
        m.place()
        marshal(track)
        if track.venue == .fortWayne { ovalSeating() }
    }

    func ovalSeating() {
        let b = mesh
        for d: Float in [-1,1] {
            b.place(center+V(0,d*(span.y/2-4.6)),V(0,d))
            for row in 0..<5 {
                let z = 0.5+Float(row)*0.39
                b.box(P(0,Float(row)*0.76,z*0.5),P(62,0.76,z),rgb(0x646970),9)
                for i in -45...45 where i%16 != 0 {
                    let p = P(Float(i)*0.66,Float(row)*0.76,z)
                    chair(p)
                }
            }
            railing(-31,31,-0.4,0.5)
            fence(-31,31,y:-0.4,base:0.5,top:1.64)
        }
        b.place()
    }

    func marshal(_ track: Circuit) {
        let b = mesh
        // Protected turnout with a marshal's sight line back along the entry.
        for turn in track.corners.sorted(by:{ $0.radius>$1.radius }) {
            if p1 && turn.number == 1 { continue }
            let q = track.section(turn.apex)
            let n = left(q.forward)*turn.sign
            let p = q.point+n*(track.barrierOffset(at:turn.apex,side:turn.sign)+3.3)
            let edge = span/2-abs(p-center)
            if min(edge.x,edge.y)<3.3 || (p1 && p.y<5) || !free(p,margin:2.4) { continue }
            b.place(p,normalize(n+q.forward*0.65))
            b.box(P(0,0,0.125),P(2.68,2,0.25),rgb(0x727575),9)
            b.box(P(0,0,2.54),P(2.91,2.24,0.14),style.steelwork,18)
            for x: Float in [-1.23,1.23] {
                for y: Float in [-0.86,0.86] {
                    b.box(P(x,y,1.31),P(0.09,0.09,2.53),steel,17)
                }
            }
            b.box(P(0,-0.896,0.74),P(2.58,0.1,1.02),style.paint,18)
            b.box(P(0,-0.72,1.29),P(2.5,0.5,0.085),steel,17)
            b.word("MARSHAL",P(0,-0.956,0.79),0.252,white)
            for i in 0...2 {
                let a = P(-1+Float(i)*0.13,-0.52,1.18)
                b.tube(a,a+up*0.93,0.023,white,6)
                b.box(a+up*0.75,P(0.108,0.12,0.35),[red,lime,rgb(0xffce3b)][i])
            }
            monitor(P(0.6,-0.7,1.34))
            chair(P(0,0.2,0.25))
            railing(-1.23,1.23,0.86,0.25)
            for j in -2...2 {
                for h: Float in [0.115,0.345] {
                    b.barrierTyre(P(Float(j)*0.62,-1.39,h),axle:up,radius:0.30,halfWidth:0.115)
                }
            }
            b.place()
            break
        }
    }

    // Position hardware on the recessed side of the collision face. Follow
    // the local surface height even when two barriers overlap in plan view.
    static func supportsConnector(_ t: Circuit,index: Int,side: Float) -> Bool {
        // The handle reaches 0.414 m along the tangent. Check the actual
        // polygonal face on both sides, including the closed-loop seam.
        let a = t.road[index]
        let p = t.barrierPoint(index:index,side:side)
        let n = left(a.forward)*side
        for direction in [-1,1] {
            var previous: Float = 0
            for j in 1...t.count {
                let d = t.barrierPoint(index:index+direction*j,side:side)-p
                let along = dot(d,a.forward)*Float(direction)
                guard along > previous else { return false }
                let gap = dot(d,n)*min(1,0.415/along)
                guard abs(gap) < 0.014 else { return false }
                if along >= 0.415 { break }
                previous = along
            }
        }
        return true
    }

    func railHardware(_ t: Circuit) {
        let m = mesh
        let deck = t.usesDeck
        let h = t.indoorRailHeight
        let depth: Float = p1 ? 0.45 : deck ? 0.28 : t.flatRailDepth
        let period = p1 || deck ? 3 : Int(round(1.55/t.step))
        for side: Float in [-1,1] {
            for i in stride(from:0,to:t.count,by:period) {
                let a = t.road[i], n = left(a.forward)*side
                let p = t.barrierPoint(index:i,side:side)
                if pit?.opensFace(p,t.barrierPoint(index:i+1,side:side),track:t,station:t.station(i)) == true { continue }
                let block = !p1 || ((t.isReversed ? side>0 : side<0) &&
                    (a.point.x>18 || a.point.x < -35 || a.point.y>37 || (abs(a.point.y)<0.3 && a.point.x<0.5)))
                if block && !Self.supportsConnector(t,index:i,side:side) { continue }
                m.place(block ? p+n*0.015 : p,n)
                if deck { m.origin.z = t.height(at:p,station:t.station(i)) }
                fitting(block:block,h:h,depth:depth)
            }
        }
        if p1, let pit {
            for barrier in PitBarrier.panels(pit) {
                for joint in barrier.joints {
                    m.place(joint.point,joint.forward)
                    fitting(block:true,h:h,depth:depth)
                }
            }
        }
        m.place()
    }

    private func fitting(block: Bool,h: Float,depth: Float) {
        part(block ? .connector : .join,.zero,range:30) { b in
            let z: Float = block ? h : 0.34, d: Float = block ? depth : 0.075
            b.box(P(0,d*0.13,z*0.54),P(0.026,d*0.25,z*0.87),rgb(0x17191c),7)
            b.box(P(0,d*0.51,z-0.005),P(0.035,d*0.75,0.019),graphite,7)
            for x: Float in [-0.086,0.086] {
                let base = P(x,d*0.066,z*0.51)
                b.tube(base,base-along*(0.064*d),0.033,ink,8)
                b.tube(base,base-along*(0.065*d),0.022,steel,6,material:17)
            }
            if block {
                b.box(P(0,d*0.52,z+0.007),P(0.20,0.092,0.018),rgb(0x353437),7)
                for x: Float in [-0.063,0.063] {
                    let a = P(x,d*0.52,z+0.015)
                    b.tube(a,a+up*0.013,0.024,steel,6,material:17)
                }
                // Spun filler neck on the wet side, moulded lifting
                // pocket on the other. All fittings sit behind the belt.
                let neck = P(-0.235,d*0.50,z)
                b.tube(neck,neck+up*0.006,d*0.165,ink,10)
                b.tube(neck+up*0.006,neck+up*0.014,d*0.121,graphite,8)
                b.box(neck+up*0.016,P(0.16*d,0.022,0.009),rgb(0x535254),7)
                let pocket = P(0.29,d*0.49,z+0.004)
                b.box(pocket,P(0.22,d*0.20,0.012),ink,7)
                for side: Float in [-1,1] {
                    let lip = pocket+across*(0.105*side)
                    b.tube(lip,lip-across*(0.034*side)+up*0.028,0.014,graphite,6)
                }
                b.tube(pocket+P(-0.071,0,0.028),pocket+P(0.071,0,0.028),0.014,graphite,6)
                b.box(P(0.29,d*0.019,z*0.76),P(0.125,0.004,0.049),graphite,7)
                b.box(P(0.29,d*0.016,z*0.76),P(0.114,0.004,0.034),rgb(0xe3d3a1),17)
            }
        }
    }
}
