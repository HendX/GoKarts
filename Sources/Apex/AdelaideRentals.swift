import RacingCore
import simd

/// Local design frame for the dry, mixed course. Derive both thresholds
/// from the actual ribbon. The home opening also carries the service lane.
struct RentalHall {
    let rear, front, low, high, height: Float
    let doors: [ClosedRange<Float>]
    var walls: [V] { [V(rear,low),V(front,low),V(front,high),V(rear,high)] }
    init?(_ track: Circuit) {
        if let h = track.scenery?.grounds?.enclosure {
            (rear,front,low,high) = (h.bounds.x,h.bounds.y,h.bounds.z,h.bounds.w)
            height = h.height
            doors = h.doors.map { $0.x...$0.y }
            return
        }
        guard track.worldCircuit == .kartmania else { return nil }
        let top = track.mapCenter.y + track.mapSpan.y/2
        rear = track.mapCenter.x-track.mapSpan.x/2-8
        front = -9
        low = -15
        high = top+9
        height = 8
        doors = [-11...6,(top-6)...(top+6)]
    }
    /// Blend the reverberant field around the threshold while keeping
    /// the tyre and engine models unchanged on the continuous asphalt.
    func enclosure(_ point: V) -> Float {
        let t = clamp((front-point.x+3)/8)
        return t*t*(3-2*t)
    }
    var solidWalls: [(V,V)] {
        var panels = [(V,V)]()
        let points = walls
        for i in [0,2,3] { panels.append((points[i],points[(i+1)%4])) }
        var y = low
        for d in doors {
            panels.append((V(front,y),V(front,d.lowerBound)))
            y = d.upperBound
        }
        panels.append((V(front,y),V(front,high)))
        return panels
    }
}

extension Mesh {
    /// Keep roofs and upper services separate from the driving ribbon.
    /// Map and high cams lift this assembly off as on full indoor tracks.
    func mixedHall(_ hall: RentalHall, site: Circuit) {
        let z = hall.height, width = hall.front-hall.rear, depth = hall.high-hall.low
        let mid = (hall.front+hall.rear)/2, y0 = hall.low
        let clad = rgb(0x999f9f), sill = rgb(0x414750), trim = rgb(0xf1b327)
        let truss = rgb(0x364453), lamp = rgb(0xeafbff)
        for (a,b) in hall.solidWalls {
            let run = distance(a,b)
            place((a+b)/2,normalize(b-a))
            box(P(0,0,z/2),P(0.18,run,z),clad,9)
            box(P(0,0,0.76),P(0.24,run,1.52),sill,13)
            box(P(0,0,1.55),P(0.25,run,0.21),trim,16)
            let bays = Int(ceil(run/5.6))
            for k in 0...bays {
                let y = run*(Float(k)/Float(bays)-0.5)
                box(P(0,y,z/2),P(0.35,0.16,z),truss,12)
                box(P(0,y,0.25),P(0.52,0.42,0.5),clad,13)
                if k == bays || run < 10 { continue }
                let pitch = run/Float(bays), m = y+pitch/2
                box(P(0,m,5.77),P(0.22,pitch-0.44,1.64),sill,12)
                box(P(0,m,5.77),P(0.24,pitch-0.61,1.45),rgb(0x90b6cd),8)
                for x: Float in [-1,0,1] {
                    box(P(0,m+x*pitch/4,5.77),P(0.28,0.06,1.52),truss,12)
                }
            }
        }
        for (index,d) in hall.doors.enumerated() {
            let w = d.upperBound-d.lowerBound, y = (d.upperBound+d.lowerBound)/2
            place(V(hall.front,y),V(1,0))
            box(P(0,0,6.4),P(w,0.42,3.2),clad,9)
            box(P(0,0,5.79),P(w+0.5,0.63,2.04),sill,12)
            for side: Float in [-1,1] {
                box(P(side*w/2,0,2.42),P(0.41,0.6,4.84),truss,12)
                box(P(side*w/2,0,0.71),P(0.55,0.71,1.42),trim,7)
                for k in 0...2 { box(P(side*w/2,0,0.24+Float(k)*0.4),P(0.56,0.72,0.15),ink,7) }
                box(P(0,side*0.32,4.87),P(w,0.06,0.2),trim,16)
            }
            word(index == 0 ? "KARTMANIA" : "GEPPS CROSS",P(0,-0.33,5.42),1.05,white)
            place(V(hall.front,y),V(-1,0))
            word("KARTMANIA",P(0,-0.33,5.42),1.05,white)
        }
        place()
        let rows = 13, pitch = depth/Float(rows)
        // Paired pitched spans on lattice girders, with an intermediate
        // stanchion only where the infield admits a protected footing.
        for j in 0...rows {
            let y = y0+pitch*Float(j)
            let point = V(mid,y)
            if !site.road.contains(where:{ distance_squared($0.point,point) < 49 }) {
                box(P(mid,y,3.2),P(0.34,0.36,6.4),truss,12)
                box(P(mid,y,0.76),P(0.72,0.78,1.52),trim,7)
            }
            for side: Float in [-1,1] {
                let end = mid+side*width/2
                let ridge = mid+side*width/4
                let start = P(mid,y,z), tip = P(ridge,y,z+1.72), finish = P(end,y,z)
                if j < rows {
                    let along = P(0,pitch,0)
                    for (a,b) in [(start,tip),(tip,finish)] {
                        quad(a,b,b+along,a+along,clad*0.76,9)
                    }
                }
                box(P(ridge,y,z-1.45),P(width/2,0.19,0.17),truss,12)
                for k in 0..<16 {
                    func knot(_ n: Int) -> P {
                        let u = Float(n)/16
                        let h = n.isMultiple(of:2) ? z-1.45 : z+1.72*(1-abs(2*u-1))
                        return P(lerp(mid,end,u),y,h)
                    }
                    tube(knot(k),knot(k+1),0.095,truss,4,material:12)
                }
                for x in [ridge-width/8,ridge+width/8] {
                    box(P(x,y,6.24),P(0.08,0.08,0.52),steel,12)
                    box(P(x,y,5.96),P(3.18,0.54,0.15),sill,12)
                    box(P(x,y,5.86),P(3.06,0.46,0.06),lamp,15)
                }
            }
        }
        for i in 1..<12 {
            let x = hall.rear+width*Float(i)/12
            let h = z+1.72*(1-abs(Float(i%6)-3)/3)
            box(P(x,y0+depth/2,h-0.09),P(0.11,depth,0.18),steel,12)
        }
        place()
    }

    /// Industrial lots beyond the spectator apron. These are contextual
    /// building types, not surveyed shed footprints or road bearings.
    func rentalDistrict(_ site: Circuit) {
        let lo = site.mapCenter-site.mapSpan/2, hi = site.mapCenter+site.mapSpan/2
        let mixed = site.hasEnclosure
        let trim = mixed ? rgb(0xebb527) : rgb(0xc94132)
        let fascia = rgb(0x343d44), zinc = rgb(0xb2b6b4)
        func workshop(_ p: V,_ dir: V,_ bays: Int,_ tint: P,_ sign: String = "", solar: Bool = false) {
            place(p,dir)
            let width = Float(bays)*5.4, half = width/2
            let h: Float = bays > 5 ? 6.9 : 4.8
            box(P(0,8,h/2-0.1),P(width,16,h+0.2),tint,9)
            for side: Float in [-1,1] {
                let a = P(half*side,0,h), b = P(0,0,h+1.1), run = P(0,16,0)
                tri(a,b,P(0,0,h),tint,9)
                tri(a+run,b+run,P(0,0,h)+run,tint,9)
                quad(a,b,b+run,a+run,zinc,12)
                if solar && side < 0 {
                    // Array follows the pitch of the eastern roof plane.
                    func panel(_ t:Float,_ y:Float) -> P { a+(b-a)*t+P(0,y,0.075) }
                    for k in 0..<6 {
                        let u = 0.046+Float(k)*0.146
                        for j in 0..<9 {
                            let v = 0.56+Float(j)*1.66
                            quad(panel(u,v),panel(u+0.14,v),panel(u+0.14,v+1.61),panel(u,v+1.61),
                                 rgb((k+j)%3 == 1 ? 0x384968 : 0x303e54),8)
                        }
                    }
                }
                box(a+P(0,8,-0.05),P(0.26,16.25,0.19),fascia,12)
            }
            for k in 0..<bays {
                let x = Float(k)*5.4+2.7-half
                let office = k == 0 || (!sign.isEmpty && k < 3)
                if office {
                    box(P(x,-0.08,1.94),P(5.32,0.17,2.4),fascia,12)
                    for i in -2...2 {
                        box(P(x+Float(i)*1.04,-0.175,1.94),P(0.965,0.054,2.20),rgb(0x4d6874),8)
                    }
                    box(P(x,-1.05,3.23),P(5.42,2.2,0.12),zinc,12)
                    box(P(x-2.54,-2,1.55),P(0.095,0.095,3.32),steel,12)
                } else {
                    box(P(x,-0.06,1.88),P(4.03,0.24,3.76),fascia,12)
                    for i in 0..<12 {
                        box(P(x,-0.21,0.15+Float(i)*0.30),P(3.74,0.08,0.29),tint*0.78,12)
                    }
                }
            }
            if !sign.isEmpty {
                box(P(0,-0.24,4.18),P(width+0.12,0.57,1.65),fascia,12)
                box(P(0,-0.55,3.44),P(width,0.06,0.16),trim,16)
                word(sign,P(0,-0.539,3.80),1,white)
            }
            place()
        }
        if let hall = RentalHall(site) {
            box(P((hall.front+hall.rear)/2,(hall.low+hall.high)/2,-0.10),
                P(hall.front-hall.rear,hall.high-hall.low,0.12),rgb(0x696969),13)
            workshop(V(22,-15),V(0,-1),5,zinc,"KARTMANIA")
            workshop(V(hi.x+22,hi.y*0.7),V(1,0),7,rgb(0x8b928f))
            marshalHut(V(39,39),lookingAt:V(49,31),board:"04")
        } else if let frame = site.siteFrame {
            // Use the same image anchors as the driving surface. The foreground
            // roof edges, apron and screening trees constrain the composition.
            let north = frame.mapUp, east = -left(north)
            let yard = site.scenery?.yard ?? TrackDocument.RentalYard.reference
            for w in yard.workshops {
                workshop(frame.point(w.point),-north,w.bays,rgb(w.paint),w.sign,solar:w.solar)
            }
            // Distant industrial lots are contextual. Keep the open ground
            // beyond the long straight and the yard west of the hairpin.
            for i in -1...3 {
                let x = Float(i)*47
                workshop(frame.point(V(230,-60))+north*x,-east,6+abs(i)%2,rgb(0x9b9e9e))
                workshop(frame.point(V(820,600))+east*x,north,5+abs(i)%3,rgb(0xb9b5a9))
            }
            rentalYard(frame,yard)
            return
        }
        let roadY = hi.y+26, centre = site.mapCenter.x
        box(P(centre,roadY,-0.115),P(580,12,0.135),rgb(0x645f57),13)
        for k in -21...21 {
            box(P(Float(k)*10,roadY,-0.04),P(3,0.13,0.01),white,16)
        }
        for i in -3...3 {
            workshop(V(centre+Float(i)*52,roadY+14+Float(abs(i)%3)*3),V(0,1),
                     5+abs(i)%3,[zinc,rgb(0x727a7c),rgb(0xb6ab94)][abs(i)%3])
        }
        for i in -6...6 {
            let p = V(centre+Float(i)*22,roadY-8)
            box(ground(p,4.7),P(0.18,0.18,9.6),rgb(0x66564b))
            box(ground(p,8.62),P(0.14,2.3,0.13),steel,12)
            if i < 6 {
                for y: Float in [-0.92,0.92] {
                    var a = ground(p+V(0,y),8.77)
                    for n in 1...5 {
                        let u = Float(n)/5
                        let b = ground(p+V(u*22,y),8.77-2.9*u*(1-u))
                        tube(a,b,0.024,ink,4)
                        a = b
                    }
                }
            }
        }
        for i in 0..<32 {
            let k = Float(i), east = i.isMultiple(of:2)
            let x = east ? hi.x+11+3*sin(k) : lo.x-15+3*cos(k)
            let p = V(x,-18+k*4.6+2*cos(k*3.2))
            let h = 6+2.2*sin(k*2.41)
            let fork = ground(p,h*0.48)
            tube(ground(p,-0.2),fork,0.24,rgb(0x786653),6,end:0.14)
            for side: Float in [-1,1] {
                let a = fork+P(side*1.6,sin(k)*side,h*0.41)
                tube(fork,a,0.14,rgb(0x827761),5,end:0.064)
                leafyBough(a,P(2.6,2.3,h*0.32),east ? rgb(0x61704c) : rgb(0x515f42),seed:i)
            }
        }
        place()
    }
}

extension Mesh {
    /// The recorded left runs under the deck, not through a transverse box.
    /// Model the covered interval along the lower ribbon. All beam positions,
    /// clearances and post spacing are illustrative.
    func driftUnderpass(_ site: Circuit) {
        guard let span = site.underpass, let station = site.overpasses.first else { return }
        let top = site.height(at:site.section(station).point,station:station)-0.30
        let half = site.width/2+0.53
        let a = site.length*span.x, b = site.length*span.y
        let bays = 8
        let dark = rgb(0x242a2a), mint = rgb(0x36c8b1), fascia = rgb(0xbad83c)
        for i in 0...bays {
            let t = lerp(a,b,Float(i)/Float(bays))
            let q = site.section(t)
            place(q.point,q.forward)
            box(P(0,0,top-0.10),P(2*half,0.13,0.18),steel,12)
            if i == 0 { box(P(0,0,top-0.06),P(2*half,0.17,0.34),fascia,13) }
            if i.isMultiple(of:2) {
                let xy = q.across(half-0.07)
                // Keep posts clear of nearby bends even when another segment
                // of the lower path lies inside the support's footprint.
                let clear = site.road.indices.allSatisfy { j in
                    distance(site.road[j].point,xy) > site.width/2+0.25 ||
                    site.height(at:site.road[j].point,station:site.station(j)) > top
                }
                if clear {
                    place(xy,q.forward)
                    box(P(0,0,top/2),P(0.18,0.18,top),dark,12)
                    box(P(0,0,0.76),P(0.34,0.34,1.52),mint,13)
                }
            }
            place()
            if i < bays {
                let r = site.section(lerp(a,b,Float(i+1)/Float(bays)))
                quad(ground(q.across(-half),top),ground(q.across(half),top),
                     ground(r.across(half),top),ground(r.across(-half),top),dark,13)
            }
        }
    }
}

extension Circuit {
    /// Frame the kart with the portal or the bridge, looking in the selected
    /// direction. Meter offsets are measured on the two timing straights.
    var rentalEntrance: (station: Float, eye: P)? {
        if let hall = RentalHall(self) {
            let approach: Float = isReversed ? -1 : 1
            let x = hall.front+approach*4
            // The back straight runs towards -x between bends six and seven.
            let gate = isReversed ? corners[corners.count-6].start : corners[5].end
            let s = gate+(section(gate).point.x-x)*approach
            return (s,P(x+approach*10,mapCenter.y+mapSpan.y/2-4,3.15))
        }
        if let deck = compactDeck {
            // Frame the climbing kart from inside the hall, below the roof.
            let station = deck.approachStation
            let camera = station-6.5
            let point = section(camera).across(-1.35)
            return (station,ground(point,height(at:point,station:camera)+1.85))
        }
        if underpass != nil {
            let station = isReversed ? length*0.14 : length*0.85
            let road = section(station)
            return (station,ground(road.point-road.forward*6.2,1.65))
        }
        return nil
    }
}

extension Mesh {
    /// The view across the low walls should stay open. Only the lot perimeter
    /// has a tall fence. Heights, colours and furnishings are estimates.
    private func rentalYard(_ frame: KartSiteFrame,_ yard: TrackDocument.RentalYard) {
        let north = frame.mapUp, east = -left(north)
        func point(_ x: Float,_ y: Float) -> V { frame.point(V(x,y)) }
        func slab(_ a: V,_ b: V,_ shade: P, height: Float = -0.04) {
            let size = abs(b-a)*distance(point(0,0),point(1,0))
            place(frame.point((a+b)/2),east)
            box(P(0,0,height-0.055),P(size.x,size.y,0.11),shade,9)
        }
        let apron = rgb(0x898a88), faded = rgb(0xc6c3ac)
        slab(V(-122,-12),V(552,324),apron)
        slab(V(20,325),V(98,689),rgb(0xb9b5ac))
        slab(V(90,624),V(191,699),rgb(0x696863),height:-0.028)
        slab(V(91,973),V(551,1024),rgb(0xb49d79))
        // Concrete wheel stops and a small island break up the parking apron.
        place(frame.point(yard.island),east)
        box(P(0,0,0.045),P(7,22,0.19),faded,13)
        box(P(0,0,0.124),P(6.51,21.56,0.083),rgb(0x745f49),2)
        for k in -3...3 {
            if k == 0 { continue }
            let x = Float(k)*8.25
            box(P(x,3.15,-0.022),P(8.21,0.074,0.011),faded,16)
            for j in -1...1 {
                let spot = x+Float(j)*2.75
                box(P(spot,4.22,0.039),P(1.51,0.18,0.15),faded,13)
                box(P(spot+1.33,5.81,-0.022),P(0.068,5.28,0.011),faded,16)
            }
        }
        let fence = yard.fence.map(frame.point)
        place()
        for (a,b) in zip(fence,fence.dropFirst()) {
            let len = distance(a,b), bays = Int(ceil(len/3.4))
            let start = vertices.count
            quad(ground(a,0),ground(b,0),ground(b,yard.fenceHeight),ground(a,yard.fenceHeight),rgb(0x525454),3)
            for (j,u) in [0,len,len,len,0,0].enumerated() { vertices[start+j].normal.x = u }
            tube(ground(a,yard.fenceHeight),ground(b,yard.fenceHeight),0.037,steel,6,material:12)
            for j in 0..<bays {
                let p = a+(b-a)*(Float(j)/Float(bays))
                tube(ground(p,-0.12),ground(p,yard.fenceHeight+0.06),0.053,graphite,6,material:12)
            }
        }
        for (i,pixel) in yard.trees.enumerated() {
            let p = frame.point(pixel), h = 5.4+2.4*ParkTrees.noise(i+17)
            let fork = ground(p,h*0.42)
            tube(ground(p,-0.12),fork,0.22,rgb(0x736252),7,end:0.135)
            for j in 0..<4 {
                let v = unit(Float(j)*1.61+Float(i))
                let tip = fork+ground(v*1.46,h*(0.31+0.28*ParkTrees.noise(i*4+j)))
                tube(fork,tip,0.12,rgb(0x76634e),5,end:0.042)
                leafyBough(tip,P(2.38,2.33,2.47),i%3 == 1 ? rgb(0x656c47) : rgb(0x485c40),seed:i*4+j)
            }
        }
        place()
    }
}
