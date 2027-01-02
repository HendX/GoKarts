import RacingCore
import simd
import Foundation

extension Mesh {
    /// Build the scenery in circuit metres so passing objects give the driver
    /// consistent distance and speed references on the long straights.
    func raceScenery(_ track: Circuit) {
        let city = track.grandPrix?.isStreet == true
        let coast = track.grandPrix == .gulf
        let venue = VenueScenery(track)
        let turf = (track.scenery?.grounds?.turf ?? track.scenery?.park?.turf ?? track.scenery?.yard?.turf).map(rgb) ?? venue?.groundColor ?? (track.worldCircuit == .kranji ? rgb(0x59784b) : track.worldCircuit == .algarve ? rgb(0xb79a62) : city ? rgb(0x8b9367) : coast ? rgb(0x98986c) : rgb(0x9b985e))
        let center = track.mapCenter
        let size = track.mapSpan+V(repeating:1500)
        place(center)
        let x = size.x*0.5, y = size.y*0.5
        if track.hasSprintPark, districtGround(track,tint:turf,recess:-0.18) {
            // The district covers the whole site, including the racing surface.
        } else if let grid = track.venueTerrain {
            // Match the native grid spacing near the track and extend its
            // clamped edges to the horizon without covering the road.
            let near = (-grid.side/2...grid.side/2).map { Float($0)*grid.spacing }
            let xs = [-x]+near+[x], ys = [-y]+near+[y]
            for row in 1..<ys.count {
                for col in 1..<xs.count {
                    quad(P(xs[col-1],ys[row-1],-0.13),P(xs[col],ys[row-1],-0.13),
                         P(xs[col],ys[row],-0.13),P(xs[col-1],ys[row],-0.13),turf,2)
                }
            }
        } else if track.terrain != nil {
            // A single flat quad can cut through a downhill section. Match the
            // ground mesh density to the underlying height samples near the road.
            let side: Float = 16
            for iy in 0..<Int(ceil(size.y/side)) {
                for ix in 0..<Int(ceil(size.x/side)) {
                    let p = P(-x+Float(ix)*side,-y+Float(iy)*side,-0.18)
                    quad(p,p+P(side,0,0),p+P(side,side,0),p+P(0,side,0),turf,2)
                }
            }
        } else { quad(P(-x,-y,-0.09),P(x,-y,-0.09),P(x,y,-0.09),P(-x,y,-0.09),turf,2) }
        place()
        if track.hasSprintPark, let frame = track.siteFrame { robinsonPark(frame,track.scenery?.park ?? .reference,chains:track.tyreChains); return }
        if let paddock = track.scenery?.grounds?.paddock,
           let id = track.installedLayoutID, let spare = track.unusedLayout,
           let r = spare.ribbon, let mask = spare.infrastructure,
           let start = paddock.origins[id], let other = paddock.origins[spare.id] {
            let sections = r.forwardSections
            northernGrounds(track,paddock,origin:-start,offset:other-start,spare:sections,
                            width:spare.width,wall:mask.wallOffset,step:r.step,corners:r.bends)
            return
        }
        if let world = track.worldCircuit, world.southern || world.evanston {
            northernGrounds(track,world)
            return
        }
        if track.worldCircuit == .mallala || track.scenery?.grounds?.tieIns != nil { mallalaGrounds(track); return }
        if track.hasRentalYard || track.worldCircuit == .kartmania { rentalDistrict(track); return }
        if let venue {
            internationalSite(track,venue)
            return
        }
        if let turn = track.scenery?.grounds?.windmillTurn ?? (track.venue == .saltpan ? 7 : nil) {
            let bend = track.corners[turn-1]
            let q = track.section(bend.apex)
            place(q.across(-bend.sign*(track.wallOffset+16)),q.forward)
            for x: Float in [-1,1] {
                for y: Float in [-1,1] {
                    let foot = P(1.8*x,1.8*y,0), top = P(0.32*x,0.32*y,10.8)
                    tube(foot,top,0.075,steel,5)
                    tube(foot,P(-x*0.8,-y*0.8,6.3),0.045,steel,5)
                }
            }
            let hub = P(0,-0.37,11.2)
            for blade in 0..<14 {
                let a = Float(blade)*2*Float.pi/14
                func spoke(_ angle:Float,_ radius:Float) -> P { P(sin(angle)*radius,0,cos(angle)*radius) }
                quad(hub+spoke(a,0.48),hub+spoke(a,2.3),hub+spoke(a+0.28,2.27),hub+spoke(a+0.17,0.48),steel)
            }
            tube(hub,hub+P(0,3,0.4),0.07,graphite,5)
            tri(hub+P(0,2,0.27),hub+P(0,3.1,1.1),hub+P(0,3.1,-0.45),rgb(0xa26647))
            place()
            let basin = center+V(0,track.mapSpan.y/2+32)
            oval(ground(basin,-0.09),P(71,15,0.043),rgb(0xdad0ae),20,rings:3)
            oval(ground(basin,-0.06),P(63,11,0.035),rgb(0x91adb0),20,rings:3)
        }
        if coast {
            let shore = center.y-track.mapSpan.y/2-27
            let sea = rgb(0x508493)
            quad(P(-2400,shore,-0.07),P(2400,shore,-0.07),P(2400,shore-1600,-0.07),P(-2400,shore-1600,-0.07),sea)
            for i in 0..<9 {
                let pos = P(Float(i)*98-450,shore-75-Float(i%3)*39,0)
                tube(pos,pos+up*45,1.25,white,8,end:0.69)
                let hub = pos+up*45
                for blade in 0..<3 {
                    let angle = Float(blade)*2.0944+Float(i)*0.69
                    let tip = hub+P(cos(angle)*18,0,sin(angle)*18)
                    tri(hub,tip,hub+P(-sin(angle)*1.8,0,cos(angle)*1.8),white)
                }
            }
        }
        if city {
            // The city lies west of the parklands, beyond the street grid.
            let edge = center+V(0.62,0.78)*max(track.mapSpan.x,track.mapSpan.y)*0.75
            for i in 0..<28 {
                let p = edge+V(0.78,-0.62)*Float(i-14)*31
                let floors = 3+(i*13)%11, height = Float(floors)*3.4
                let shade = [rgb(0x91897e),rgb(0x717f88),rgb(0x8e9799)][i%3]
                let base = ground(p)
                box(base+up*height/2,P(26,19,height),shade)
                for band in 1..<floors {
                    box(base+up*Float(band)*3.4,P(26.2,19.2,0.87),shade*0.74)
                }
                box(base+up*(height+1),P(13,9,2),steel)
            }
        }
        func clear(_ p: V, radius: Float) -> Bool {
            let space = track.wallOffset+radius+2
            return !track.road.contains { distance_squared($0.point,p) < space*space }
        }
        let step: Float = track.grandPrix == nil ? 13 : 21
        for i in 0..<Int(track.length/step) {
            let s = Float(i)*step
            let q = track.section(s), side: Float = i%3 == 0 ? -1 : 1
            let offset = track.wallOffset+10+Float((i*19)%21)
            let p = q.across(side*offset)
            if !clear(p,radius:7) || min(s,track.length-s)<100 { continue }
            place(p,q.forward)
            if city && s > track.corners[3].start && s < track.corners[9].start && i%3 != 0 {
                let h = Float(2+i%4)*3.1, span = Float(9+i%6)
                let toward: Float = side  // local x is right of the road
                box(P(0,0,h/2),P(10,span,h),[rgb(0x9e7764),rgb(0xc6ad92),rgb(0xb4b6ac)][i%3])
                for floor in 0..<Int(h/3) {
                    let z = 1.9+Float(floor)*3
                    box(P(toward*5.06,0,z),P(0.12,span-1.3,1.35),rgb(0x4c606a))
                    for mullion in [-1,0,1] {
                        box(P(toward*5.15,Float(mullion)*span/4,z),P(0.16,0.15,1.48),steel)
                    }
                }
                box(P(0,0,h),P(10.6,span+0.6,0.34),rgb(0xded7cc))
                continue
            }
            if (track.scenery?.grounds?.palms ?? (track.worldCircuit == .kranji)) && i.isMultiple(of:4) {
                tube(.zero,up*11,0.16,steel,8,end:0.09)
                box(P(0,0,11),P(2.5,0.5,0.45),graphite)
                for k in [-1,0,1] { box(P(Float(k)*0.76,-0.26,10.98),P(0.67,0.09,0.3),white) }
            }
            let height = Float(7+(i*7)%8)
            shadow(P(1.8,-1.1,-0.072),V(4.9,3.5),turf*0.74)
            let fork = P(0.32,0,height*0.43)
            tube(.zero,fork,0.34,rgb(0x867a64),7,end:0.19)
            for j in 0..<4 {
                let a = Float(j)*1.61+Float(i), spread = height*(j == 0 ? 0.06 : 0.23)
                let crown = P(cos(a)*spread,sin(a)*spread,height*(j == 0 ? 0.92 : 0.68))
                tube(fork,crown,0.18,rgb(0x978a71),5,end:0.07)
                leafyBough(crown,P(height*0.26,height*0.30,height*0.22),[rgb(0x4f6751),rgb(0x637958),rgb(0x748466)][(i+j)%3],seed:i*3+j)
            }
        }
        place(.zero,track.worldCircuit == nil && track.scenery?.grounds == nil ? V(1,0) : track.road[0].forward*track.corners[0].sign)
        let side = track.wallOffset+7
        let bays = track.grandPrix == nil ? 3 : 9
        for i in 0..<bays {
            let y = Float(i-bays/2)*9
            box(P(side,y,2.35),P(7.5,8.95,4.7),rgb(0xc5c2b7),9)
            box(P(side-3.8,y,1.45),P(0.12,7.5,2.9),ink)
            box(P(side-3.82,y,3.87),P(0.14,8.35,0.96),rgb(0x48616c))
            box(P(side-0.45,y,4.84),P(9.2,9,0.24),white)
            for pane in -2...2 {
                box(P(side-3.92,y+Float(pane)*1.6,3.87),P(0.15,0.1,1.01),alloy,12)
            }
            let accent = coast ? rgb(0x266b8e) : rgb(0xa84835)
            box(P(side-3.94,y,3.13),P(0.19,8.94,0.23),accent)
            box(P(side-3.94,y+3.93,1.52),P(0.19,0.43,3.02),accent,13)
            if i.isMultiple(of:2) {
                let front = side-3.98, outer = side-5.78
                // Pitched service awning, folded fascia, brackets and a drip gutter.
                quad(P(front,y-3.8,3.64),P(front,y+3.8,3.64),P(outer,y+3.8,3.22),
                     P(outer,y-3.8,3.22),rgb(0x839198),8)
                box(P(outer,y,3.17),P(0.08,7.68,0.14),accent,13)
                for end: Float in [-3.58,3.58] {
                    tube(P(front,y+end,2.51),P(outer+0.08,y+end,3.20),0.032,steel,8,material:12)
                }
                serviceTrolley(P(side-4.56,y-1.84,0),tint:accent)
            }
            for shutter in 1...9 {
                box(P(side-3.89,y,Float(shutter)*0.28),P(0.08,7.4,0.034),graphite,12)
            }
            if track.grandPrix != nil {
                for row in 0..<5 {
                    let x = -side-Float(row)*1.1
                    box(P(x,y,0.4+Float(row)*0.34),P(1.1,8.95,0.68+Float(row)*0.68),rgb(0x969da1))
                    for seat in 0..<11 {
                        let shade = [rgb(0x385667),rgb(0xa45443),rgb(0xd3cbb9)][(seat+row+i)%3]
                        box(P(x-0.12,y+Float(seat)*0.77-3.9,1.05+Float(row)*0.68),P(0.29,0.54,0.45),shade)
                    }
                }
                box(P(-side-4.5,y,4.5),P(0.18,0.18,9),steel)
                box(P(-side-2,y,8.96),P(9.2,9,0.24),rgb(0xd2d6cb))
            }
        }
        if track.grandPrix != nil {
            let straight = city ? track.corners[10].start-235 : track.corners[0].start-140
            let q = track.section(straight)
            place(q.point,q.forward)
            let half = track.wallOffset+0.7
            for side: Float in [-1,1] {
                box(P(side*half,0,3.8),P(0.22,1.85,7.6),graphite)
            }
            let paint = city ? rgb(0x623a32) : rgb(0x21576a)
            box(P(0,0,6.99),P(half*2+0.5,1.95,1.75),paint)
            word(city ? "BRABHAM STRAIGHT" : "GULF COAST",P(0,-0.99,6.94),1.02,white)
            box(P(0,-0.985,6.28),P(half*2+0.5,0.04,0.1),rgb(0xe5c387))
        }
        place()
    }

    /// Wheeled tool chest on the paved garage apron, in the current bay frame.
    func serviceTrolley(_ p: P,tint: P) {
        for x: Float in [-0.22,0.22] {
            for y: Float in [-0.40,0.40] {
                let hub = p+P(x,y,0.089)
                tube(hub-across*0.031,hub+across*0.031,0.085,rubber,12)
                box(hub+up*0.082,P(0.09,0.10,0.12),steel,12)
            }
        }
        box(p+up*0.60,P(0.59,1.02,0.82),tint,13)
        box(p+up*1.029,P(0.64,1.07,0.056),graphite)
        for h: Float in [0.42,0.60,0.75,0.87,0.96] {
            box(p+P(-0.305,0,h),P(0.035,0.91,0.027),steel,12)
        }
        for x: Float in [-0.20,0.20] {
            tube(p+P(x,0.51,0.88),p+P(x,0.61,0.88),0.022,steel,8,material:12)
        }
        tube(p+P(-0.21,0.61,0.88),p+P(0.21,0.61,0.88),0.024,graphite,10)
    }

    /// Pressed steel beam behind the front-straight barriers. The ribs and
    /// lapped seams catch the sun from opposite directions around a bend.
    func paddockRail(_ a: V,_ b: V,outward: V,fastened: Bool) {
        let section = [V(0,0.59),V(-0.035,0.61),V(-0.082,0.68),V(-0.018,0.75),
                       V(-0.082,0.82),V(-0.035,0.89),V(0,0.91)]
        for (lo,hi) in zip(section,section.dropFirst()) {
            let c = a+lo.x*outward, d = a+hi.x*outward
            quad(ground(c,lo.y),ground(b+lo.x*outward,lo.y),ground(b+hi.x*outward,hi.y),
                 ground(d,hi.y),rgb(0x939d9e)*(hi.x<lo.x ? 0.83 : 1.03),12)
        }
        if fastened {
            for h: Float in [0.69,0.81] {
                let base = ground(a-0.08*outward,h)
                tube(base,base-ground(outward)*0.017,0.027,steel,6,material:12)
            }
        }
    }

    func catchFence(_ a: V, _ b: V, station: Float, length: Float) {
        let first = vertices.count
        quad(ground(a,1.12),ground(b,1.12),ground(b,3.55),ground(a,3.55),rgb(0x79858b),3)
        let u = [station,station+length,station+length,station+length,station,station]
        for i in 0..<6 { vertices[first+i].normal.x = u[i] }
    }
}
