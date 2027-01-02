import RacingCore
import simd

extension Mesh {
    // Highlight only the selected route when the roof-off circuit camera is
    // showing the entire complex. The arrows point in the timed direction.
    func kartMapEdges(_ track: Circuit) {
        let tint: P
        switch track.kartLayout {
        case .bendSprint: tint = rgb(0x8bca6d)
        case .bendChallenge: tint = rgb(0xffbd58)
        default: tint = rgb(0xff7363)
        }
        for i in track.road.indices {
            let a = track.road[i], b = track.road[track.index(i+1)]
            for side: Float in [-1,1] {
                let edge = side*track.width/2, inside = edge-side*0.8
                quad(ground(a.across(edge),0.018),ground(b.across(edge),0.018),
                     ground(b.across(inside),0.018),ground(a.across(inside),0.018),tint)
            }
        }
        for fraction: Float in [0.015,0.34,0.67] {
            let a = track.section(track.length*fraction)
            place(a.point,a.forward)
            for side: Float in [-1,1] {
                quad(P(0,2.7,0.03),P(1.7*side,-0.5,0.03),P(1.7*side,-1.9,0.03),P(0,1.3,0.03),white)
            }
        }
        place()
    }

    func kartSite(_ track: Circuit) {
        guard let site = track.siteFrame, track.usesSitePlan else { return }
        let bend = track.venue == .theBend
        let soil = bend ? rgb(0xb69b75) : rgb(0x9f8564)
        let earth: Float = -0.1
        // Short tiles keep the foreground and distant paddocks lit at their
        // own depth in the offscreen renderer as well as in Metal.
        let siteCenter = track.mapCenter
        if !districtGround(track,tint:soil,recess:earth) {
            for iy in -25..<25 {
                for ix in -25..<25 {
                    let x = siteCenter.x+Float(ix)*34, y = siteCenter.y+Float(iy)*34
                    let dry = 0.98+0.026*cosf(x*0.024+y*0.018)+0.019*sinf(y*0.046)
                    let cells = track.terrain != nil && abs(x-siteCenter.x) < track.mapSpan.x/2+45 && abs(y-siteCenter.y) < track.mapSpan.y/2+45 ? 8 : 1
                    let step = 34/Float(cells)
                    for j in 0..<cells {
                        for k in 0..<cells {
                            let a = P(x+Float(j)*step,y+Float(k)*step,earth)
                            quad(a,a+P(step,0,0),a+P(step,step,0),a+P(0,step,0),soil*dry,2)
                        }
                    }
                }
            }
        }
        func paved(_ points: [V], halfWidth: Float, color: P) {
            let path = points.map(site.point)
            for i in 1..<path.count {
                let a = path[i-1], b = path[i]
                guard distance_squared(a,b)>0.00001 else { continue }
                let n = left(normalize(b-a))*halfWidth
                let steps = track.terrain == nil ? 1 : max(1,Int(ceil(distance(a,b)/3)))
                for j in 0..<steps {
                    let start = a+(b-a)*Float(j)/Float(steps), end = a+(b-a)*Float(j+1)/Float(steps)
                    quad(ground(start-n,-0.047),ground(start+n,-0.047),ground(end+n,-0.047),ground(end-n,-0.047),color,1)
                }
            }
        }
        for road in track.venueRoads { paved(road,halfWidth:track.width*0.49,color:rgb(0x777574)) }
        if bend, let layout = track.kartLayout { paved(layout.pitRoad,halfWidth:layout.pitHalfWidth,color:rgb(0x626164)) }

        func pad(_ x: Float,_ y: Float,_ w: Float,_ h: Float) {
            // Follow the surveyed terrain between the sheds and the lane.
            // A single quadrilateral bridges the slope and buries the pit road.
            let across = max(1,Int(ceil(distance(site.point(V(x+w,y)),site.point(V(x,y)))/4)))
            let along = max(1,Int(ceil(distance(site.point(V(x,y+h)),site.point(V(x,y)))/4)))
            func point(_ col: Int,_ row: Int) -> P {
                ground(site.point(V(x+w*Float(col)/Float(across),y+h*Float(row)/Float(along))),-0.062)
            }
            for col in 0..<across {
                for row in 0..<along {
                    quad(point(col,row),point(col+1,row),point(col+1,row+1),point(col,row+1),rgb(0x78746e),1)
                }
            }
        }
        func shed(_ p: V, length: Float,width: Float,height: Float,open: Bool) {
            place(site.point(p),normalize(site.point(p+V(1,0))-site.point(p)))
            let roof = bend ? rgb(0x697985) : rgb(0xc4bcab)
            for side: Float in [-1,1] {
                let e = width*0.5*side
                box(P(e,length*0.48,height*0.49),P(0.14,0.17,height),steel,13)
                box(P(e,-length*0.48,height*0.49),P(0.14,0.17,height),steel,13)
                let ridge = height+width*0.10
                quad(P(0,-length/2-0.25,ridge),P(e,-length/2-0.25,height),
                     P(e,length/2+0.25,height),P(0,length/2+0.25,ridge),roof*(side>0 ? 0.9 : 1.07),8)
            }
            if !open {
                box(P(0,0,height/2),P(width-0.15,length-0.15,height),rgb(0xbcb6a7),9)
                for bay in 0..<Int(length/4) {
                    let y = -length/2+2+Float(bay)*4
                    box(P(-width/2,y,height*0.64),P(0.09,2.76,height*0.31),rgb(0x52626b))
                }
            }
            place()
        }
        let tower = track.scenery?.tower ?? .reference
        let yard = track.scenery?.paddock ?? .reference
        if bend {
            pad(245,580,224,104)
            shed(V(324,687),length:85,width:6,height:3.6,open:true)
            shed(V(432,594),length:20,width:8,height:4.6,open:false)
            shed(V(272,617),length:16,width:10,height:3.6,open:false)
        } else {
            for area in yard.pads { pad(area.x,area.y,area.z,area.w) }
            MonartoControl.build(self,in:site,anchor:yard.control,design:tower)
            for unit in yard.sheds {
                shed(unit.point,length:unit.length,width:unit.width,height:unit.height,open:unit.open)
            }
        }
        let serviceRow = bend ? [V(299,612),V(311,612),V(359,612),V(402,612)] :
                                yard.service
        for (i,p) in serviceRow.enumerated() {
            let axis = normalize(site.point(p+V(0,1))-site.point(p))
            let shade = [rgb(0xebebe4),rgb(0x345378),rgb(0xb23724),rgb(0xe1e2d5)][i%4]
            serviceBay(at:site.point(p),forward:axis,shade:shade,rack:i%2==0)
        }
        // Give the driver a visible route choice where alternate sections
        // join. Keep the whole cone row outside the active paved width.
        let cutoffs = track.routeClosures?.map { (V($0.x,$0.y),V($0.z,$0.w)) } ?? track.kartLayout?.coneRows ?? []
        for (p,toward) in cutoffs {
            let pos = site.point(p), forward = normalize(site.point(toward)-pos)
            let gap = track.road.map { distance_squared($0.point,pos) }.min() ?? 0
            if gap < powf(track.width+0.6,2) { continue }
            place(pos,forward)
            for x: Float in [-1.9,0,1.9] {
                box(P(x,0,-0.004),P(0.44,0.44,0.055),rubber)
                tube(P(x,0,0.02),P(x,0,0.43),0.165,rgb(0xe76734),10,end:0.056)
                tube(P(x,0,0.29),P(x,0,0.39),0.098,white,10,end:0.071)
            }
        }
        place()

        // Broken shelter belts around the paddocks, set back from the kerbs.
        for i in 0..<(bend ? 70 : tower.shelterCount) {
            let a = Float(i)*0.092+0.035*sinf(Float(i)*1.34)
            let origin = bend ? V(482,444) : tower.shelterCenter
            let spread = bend ? V(406,299) : tower.shelterSpread
            let pos = site.point(origin+unit(a)*spread*(1+0.034*sinf(Float(i))))
            let base = ground(pos), h = Float(4+(i*7)%8)
            let fork = base+up*h*0.49
            tube(base,fork,0.23,rgb(0x726556),6,end:0.13)
            for j in 0..<3 {
                let d = unit(Float(i+j)*2.14)
                let top = fork+ground(d*(h*0.21))+up*h*(j == 0 ? 0.45 : 0.24)
                tube(fork,top,0.13,rgb(0x8a7965),6,end:0.055)
                leafyBough(top,P(h*0.33,h*0.32,h*0.24),[rgb(0x68755b),rgb(0x52664f),rgb(0x758265)][(i+j)%3],seed:i*3+j)
            }
        }
    }

    func kartSiteEdge(_ track: Circuit,_ i: Int,_ side: Float) {
        let j = track.index(i+1), a = track.road[i], b = track.road[j]
        if track.hasKerb(at:track.station(i),side:side) {
            let tint: P
            if track.hasClubPaddock {
                // Long painted bays in the onboard, scuffed towards the apex.
                let cell = track.monartoPaintCell(i,side:side)
                let paint = cell/6%2 == 0 ? rgb(0xe3dfd4) : rgb(0x368abb)
                tint = paint*(0.955+0.045*cos(Float(cell)*0.73))
            } else {
                tint = i/2%2==0 ? white : rgb(0xa94035)
            }
            ripple(track,i,side,tint)
            kerbShoulder(track,i,side)
        }
        let u = side*track.barrierOffset(index:i,side:side), v = side*track.barrierOffset(index:j,side:side)
        let p = track.barrierPoint(index:i,side:side), q = track.barrierPoint(index:j,side:side)
        let r = b.across(v+side*0.42), s = a.across(u+side*0.42)
        // The blue and white stacks along the pit straight are visible in
        // either direction. Use physical station to alternate the painted bays.
        let straight = abs(a.point.y) < 1 && side == (track.anticlockwise ? -1 : 1)
        let painted = track.hasClubPaddock && straight
        let belt = painted ? (Int(a.point.x/3.2).isMultiple(of:2) ? rgb(0xe4e1d6) : rgb(0x478caf)) :
            (track.venue == .theBend ? rgb(0x384657) : rgb(0x383b38))
        if painted {
            let out = left(a.forward)*side, end = left(b.forward)*side
            let start = p+out*0.57, finish = q+end*0.57
            if i%5 == 0 { tube(ground(start),ground(start,1.69),0.037,steel,8,material:12) }
            for h: Float in [0.90,1.65] {
                quad(ground(start,h),ground(finish,h),ground(finish,h+0.045),ground(start,h+0.045),steel,12)
            }
            let first = vertices.count
            quad(ground(start,0.85),ground(finish,0.85),ground(finish,1.65),ground(start,1.65),steel,3)
            for j in 0..<6 { vertices[first+j].normal.x = track.station(i+((1...3).contains(j) ? 1:0)) }
            for z: Float in [0.31,0.49,0.67] {
                quad(ground(p,z),ground(q,z),ground(q,z+0.165),ground(p,z+0.165),belt)
                quad(ground(p,z+0.165),ground(q,z+0.165),ground(s,z+0.165),ground(r,z+0.165),belt*1.06)
            }
        }
        barrierRail(p,q,left(a.forward)*side,left(b.forward)*side,height:0.31,depth:0.42,face:belt,foot:belt*0.82)
        if i%3 == 0 {
            let tip = p+(q-p)*0.085
            quad(ground(p,0.031),ground(tip,0.031),ground(tip,0.27),ground(p,0.27),graphite)
        }
    }
}

extension KartLayout {
    var coneRows: [(V,V)] {
        switch self {
        case .bendGP: return [(V(177,442),V(170,417)),(V(470,517),V(460,540)),(V(548,509),V(530,500)),(V(602,333),V(631,365))]
        case .bendSprint: return [(V(177,442),V(170,417)),(V(503,490),V(520,475)),(V(478,557),V(506,557))]
        case .bendChallenge: return [(V(571,537),V(561,553)),(V(504,493),V(487,495)),(V(594,314),V(615,348))]
        case .monartoA: return [(V(254,304),V(246,283)),(V(346,290),V(377,318))]
        case .monartoB: return [(V(237,334),V(201,337)),(V(346,290),V(377,318)),(V(314,229),V(322,190))]
        case .monartoC: return [(V(254,304),V(246,283)),(V(376,253),V(398,233)),(V(465,323),V(493,301))]
        case .monartoD: return [(V(237,334),V(201,337)),(V(376,253),V(398,233)),(V(465,323),V(493,301))]
        }
    }
}
