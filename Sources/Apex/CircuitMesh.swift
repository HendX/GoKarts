import Optics
import Foundation
import simd
import RacingCore

private struct Random {
    var state: UInt64 = 327
    mutating func value(_ a: Float,_ b: Float) -> Float {
        state = state &* 6364136223846793005 &+ 1
        return lerp(a,b,Float(state >> 40)/16777216)
    }
}

extension Circuit {
    // Two facing shells must fit in the 0.29 m gap between the closest
    // Bayswater returns. Depth extends away from the collision plane.
    var flatRailDepth: Float {
        if let warehouse = scenery?.warehouse { return warehouse.depth }
        return switch worldCircuit {
        case .bayswater: 0.14
        case .ozEkarts: 0.19
        default: 0.48
        }
    }

    // Projected rail height beside the fleet, see Validation/Canberra/Scale.md.
    var indoorRailHeight: Float {
        if hasChargingHall { return 0.49 }
        if usesDeck { return 0.52 }
        return worldCircuit == .powerKart ? 0.40 : 0.61
    }
}

extension Mesh {
    // Mark only the last paint quad. Keep its original material for daytime
    // shading and carry a signed transverse coordinate for the night diffuser.
    func edgeLightProfile(width: Float) {
        for (i,x) in [Float(-1),1,1,1,-1,-1].enumerated() {
            vertices[vertices.count-6+i].normal = Q(x,width,0,-5)
        }
    }

    func buildTrack(_ track: Circuit,groove: Lap) {
        defer {
            startingBoxes(track)
            if !track.hasChargingHall, let pit = groove.pitLane { serviceLane(pit,track:track) }
        }
        let site = track.isReversed ? track.reversed() : track
        if track.usesDeck { multilevelTrack(site,route:track.deckRoute,groove:groove); return }
        let indoor = track.venue.isIndoor, p1 = track.hasChargingHall, w = track.width(at:0)/2
        let gp = track.grandPrix != nil, city = track.grandPrix?.isStreet == true
        if site.hasCoastalSurvey, let frame = site.siteFrame, let pit = groove.pitLane {
            portElliotSite(frame,pit:pit,track:site)
        } else if track.usesSitePlan {
            kartSite(track)
        } else if track.scenery?.grounds?.mountains == true {
            park(site)
        } else if gp || track.venue == .saltpan || track.splitAccess != nil ||
                    track.scenery?.grounds != nil || (track.worldCircuit != nil && !indoor) {
            raceScenery(site)
        } else if p1, let pit = groove.pitLane {
            hindmarshFloor(site,pit:pit,reversed:track.isReversed)
        } else if indoor {
            indoorSlab(groove)
        } else {
            park(site)
        }
        let rural = track.hasCoastalSurvey || track.hasSprintPark || track.usesSitePlan
        if rural { ruralBackdrop(track) }
        if track.usesSitePlan { brakingBoards(track,groove.pitLane) }
        let venue = VenueScenery(track)
        let canberra = track.worldCircuit == .powerKart
        let asphalt = track.scenery?.finish.map { rgb($0.road) } ?? (canberra ? rgb(0xa09c93) : track.hasCoastalSurvey ? rgb(0x696967) : p1 ? Hindmarsh.concrete : track.venue == .fortWayne ? rgb(0x85817e) : track.venue == .auscarts ? rgb(0x48474a) : indoor ? rgb(0x444658) : rgb(0x595c64))
        let house = indoor ? IndoorVenue.Style(track) : nil
        for i in track.road.indices {
            let a = track.road[i], b = track.road[(i+1)%track.count]
            let w = track.width(at:track.station(i))/2, nextWidth = track.width(at:track.station(i+1))/2
            func strip(_ u: Float,_ v: Float,_ z: Float,_ color: P,_ material: Float = 0) {
                func nextOffset(_ offset: Float) -> Float {
                    guard w != nextWidth, abs(offset) < track.wallOffset-0.01 else { return offset }
                    return offset+(offset < 0 ? -1 : 1)*(nextWidth-w)
                }
                quad(ground(a.across(u),z),ground(a.across(v),z),ground(b.across(nextOffset(v)),z),ground(b.across(nextOffset(u)),z),color,material)
            }
            let link = track.onMallalaLink(at:track.station(i)+track.step*0.5)
            let paving = track.worldCircuit == .mallala || track.scenery?.grounds?.tieIns != nil ? rgb(link ? 0x505257 : 0x686866) : asphalt
            let holden = track.worldCircuit == .ozEkarts
            if holden {
                quad(ground(track.barrierPoint(index:i,side:-1)),ground(track.barrierPoint(index:i,side:1)),
                     ground(track.barrierPoint(index:i+1,side:1)),ground(track.barrierPoint(index:i+1,side:-1)),paving,1)
            } else { strip(-w,w,0,paving,1) }
            let shiftA = groove.dryGroove[i]
            let shiftB = groove.dryGroove[(i+1)%track.count]
            let lanes = [-w-shiftA,w-shiftA,nextWidth-shiftB,nextWidth-shiftB,-nextWidth-shiftB,-w-shiftA]
            let index = vertices.count-6
            let bend = b.forward-track.road[track.index(i-1)].forward
            let curvature = dot(bend,left(a.forward))/(2*track.step)
            for j in 0..<6 {
                let next = (2...4).contains(j)
                let half = next ? nextWidth : w
                let side: Float = j == 0 || j >= 4 ? -1 : 1
                let across = side*(holden ? track.barrierOffset(index:i+(next ? 1 : 0),side:side) : half)
                let s = Float(i+(next ? 1 : 0))*track.step
                vertices[index+j].position.w = Float(bitPattern:UInt32(halfBits(s)) | UInt32(halfBits(half))<<16)
                vertices[index+j].normal = Q(holden ? across-(next ? shiftB : shiftA) : lanes[j],across,indoor ? groove.samples[track.index(i+(next ? 1 : 0))].input.brake : curvature,-1)
            }
            for side: Float in [-1,1] {
                let edge = side*w
                if groove.pitLane?.opensFace(track.barrierPoint(index:i,side:side),track.barrierPoint(index:i+1,side:side),track:track,station:track.station(i)) == true { continue }
                if rural { verge(track,i,side) }
                if p1 && groove.pitLane?.opensFace(a.across(edge),b.across(edge),track:track,station:track.station(i)) == true { continue }
                // Paint the running edge before any venue-specific barrier exits.
                // Holden Hill's two wall faces vary independently of road width.
                let paintWidth: Float = track.hasSprintPark ? 0.09 : 0.12
                if holden {
                    let u = side*track.barrierOffset(index:i,side:side)
                    let v = side*track.barrierOffset(index:i+1,side:side)
                    quad(ground(a.across(u),0.008),ground(a.across(u-side*paintWidth),0.008),
                         ground(b.across(v-side*paintWidth),0.008),ground(b.across(v),0.008),house?.accent ?? white,16)
                } else {
                    strip(edge,edge-side*paintWidth,0.008,house?.accent ?? white,16)
                }
                if indoor { edgeLightProfile(width:paintWidth) }
                if p1 {
                    let block = track.usesBlock(a.point,side:side)
                    hindmarshBarrier(a.across(edge),b.across(edge),left(a.forward)*side,left(b.forward)*side,
                                     block:block,redCap:block && (i/3).isMultiple(of:2),side:side)
                    if a.across(edge).y > 0, abs(a.point.y)<0.05, abs(b.point.y)<0.05 {
                        releaseTape(a.across(edge),b.across(edge),left(a.forward)*side,left(b.forward)*side)
                    }
                    // Recessed tube sections on the straights catch little light in the day session.
                    if (track.isReversed ? side < 0 : side > 0), i%12 != 0,
                       abs(a.point.y)<0.02 || (site.station(site.index(track.isReversed ? -i : i))>site.corners[7].end && site.station(site.index(track.isReversed ? -i : i))<site.corners[8].start) {
                        let rail = edge-side*0.006
                        quad(ground(a.across(rail),0.093),ground(b.across(rail),0.093),
                             ground(b.across(rail),0.112),ground(a.across(rail),0.112),rgb(0x738989))
                    }
                    continue
                }
                if track.hasSprintPark {
                    if track.hasKerb(at:track.station(i),side:side) {
                        let color = (i/2).isMultiple(of:2) ? rgb(0x788b9a) : rgb(0xd9d7c9)
                        ripple(track,i,side,color)
                    }
                    let turn = track.corner(at:track.station(i))
                    rakedBed(track,i,side,turn)
                    continue
                }
                if track.hasCoastalSurvey {
                    if track.hasKerb(at:track.station(i),side:side) {
                        let paint = (i/2).isMultiple(of:2) ? rgb(0x68899e) : rgb(0xd7d8ca)
                        ripple(track,i,side,paint)
                    }
                    if track.hasBarrier(index:i,side:side) { portElliotBoundary(track,i,side) }
                    continue
                }
                if track.hasRentalYard {
                    // Render and collision use the same wall face and pit cuts.
                    // The tyre crowns rise above the thin belting.
                    let offset = side*track.wallOffset
                    strip(edge,offset,0,asphalt*0.81,1)
                    barrierRail(a.across(offset),b.across(offset),left(a.forward)*side,left(b.forward)*side,
                                height:0.235,depth:0.065,face:rubber,foot:graphite)
                    continue
                }
                if track.usesSitePlan {
                    kartSiteEdge(track,i,side)
                    continue
                }
                let onBend = track.hasKerb(at:track.station(i),side:side)
                let kerbColor = (i/2)%2 == 0 ? venue?.kerbB ?? white : venue?.kerbA ?? (indoor ? rgb(0x5353f4) : red)
                if onBend && !indoor { ripple(track,i,side,kerbColor) }
                else if !holden { strip(edge,edge+side*track.kerbWidth,0.003,(gp || venue != nil) && !onBend ? (venue?.shoulder ?? asphalt) : kerbColor) }
                let wall = side*track.wallOffset
                if !holden { strip(edge+side*track.kerbWidth,wall,0,indoor ? rubber : city ? rgb(0x777976) : venue?.shoulder ?? rgb(0x89a454),indoor || city ? 1 : 2) }
                let q = track.worldCircuit == .ozEkarts ? track.barrierPoint(index:i,side:side) : a.across(wall)
                let r = track.worldCircuit == .ozEkarts ? track.barrierPoint(index:i+1,side:side) : b.across(wall)
                let back = wall+side*0.48
                if gp {
                    let concrete = (i/2)%2 == 0 ? rgb(0xb8b6a9) : rgb(0xc4c1b4)
                    quad(ground(q),ground(r),ground(r,1.12),ground(q,1.12),concrete,9)
                    quad(ground(q,1.12),ground(r,1.12),ground(b.across(back),1.12),ground(a.across(back),1.12),white)
                    catchFence(a.across(back),b.across(back),station:track.station(i),length:track.step)
                    if i%3 == 0 { tube(ground(a.across(back),0.92),ground(a.across(back),3.6),0.055,steel,8,material:12) }
                    continue
                }
                let color: P
                if canberra {
                    // Longer runs of coupled rails. Exact panel changes unknown.
                    let run = Int(track.station(i)/4.8) + (side < 0 ? 1 : 0)
                    color = run%9 == 4 ? graphite : run%2 == 0 ? rgb(0xd83224) : rgb(0xecebe6)
                } else if holden { color = graphite }
                else if let house {
                    let module = i/max(1,Int(round(1.55/track.step)))
                    let dark = track.scenery?.warehouse?.darkRail == true || track.venue == .auscarts || track.worldCircuit == .canary || track.worldCircuit == .ozEkarts
                    let main = dark ? graphite : house.paint
                    color = (module%4==0 ? white : main)*(0.93+0.018*Float(module%5))
                } else {
                    color = (i/5)%2 == 0 ? venue?.barrierA ?? red : venue?.barrierB ?? white
                }
                barrierRail(q,r,left(a.forward)*side,left(b.forward)*side,height:track.indoorRailHeight,depth:track.flatRailDepth,
                            face:color,foot:canberra ? graphite : color*0.67,lightSide:indoor ? side : 0)
                if track.worldCircuit == .ozEkarts {
                    // Recessed diffusers on the upper rail.
                    let stops = [0xfc4453,0xff9437,0xffda4a,0x39ee8a,0x2dcdec,0x5393ff,0x9a58fc,0xf353d8]
                    let n = track.isReversed ? track.index(-i-1) : i
                    let u = 16*Float(n)/Float(track.count)
                    let k = Int(u), t = u-Float(k)
                    let light = rgb(stops[k%8])*(1-t)+rgb(stops[(k+1)%8])*t
                    quad(ground(q,0.438),ground(r,0.438),ground(r,0.492),ground(q,0.492),light,22)
                }
                if !indoor && i%3 == 0 {
                    let t: Float = min(0.10,0.025/max(0.01,distance(q,r)))
                    let k = q+(r-q)*t
                    let offset = left(a.forward)*(side*0.007)
                    quad(ground(q+offset,0.41),ground(k+offset,0.41),
                         ground(k+offset,0.53),ground(q+offset,0.53),graphite,7)
                }
                if !indoor {
                    let post = a.across(back), end = b.across(back)
                    if abs(a.point.y)<0.3 && abs(a.forward.y)<0.06 {
                        paddockRail(post,end,outward:left(a.forward)*side,fastened:i%3 == 0)
                    }
                    for z: Float in [1.0,1.8] {
                        quad(ground(post,z),ground(end,z),ground(end,z+0.035),ground(post,z+0.035),steel,12)
                    }
                    if i%8 == 0 {
                        tube(ground(post),ground(post,1.95),0.047,steel,8,material:12)
                        tube(ground(post,0.04),ground(post,0.17),0.072,rgb(0x666966),6,material:13)
                        for h: Float in [1.0,1.8] {
                            tube(ground(post,h-0.015),ground(post,h+0.057),0.055,graphite,8)
                        }
                    }
                }
            }
        }
        if track.hasSprintPark {
            // Split-strip locations are estimates at the simulator's sector gates.
            for gate in 1...2 {
                let s = track.length*Float(gate)/3, section = track.section(s)
                place(section.point,section.forward)
                box(P(0,0,0.01),P(track.width(at:s),0.065,0.01),rgb(0x584f48))
            }
        }
        // Timing stripe, start lights and distance boards
        place(track.road[0].point,track.road[0].forward)
        // Canberra far row has nine dark centres, with a complementary near row.
        let tiles = p1 ? 14 : canberra ? 17 : 24
        let rows = p1 || canberra ? 2 : 3
        let dx = 2*w/Float(tiles)
        for i in 0..<tiles {
            for j in 0..<rows {
                box(P(-w+(Float(i)+0.5)*dx,(Float(j)-(rows == 2 ? 0.5 : 0))*dx,0.009),
                    P(dx,dx,0.008),(i+j).isMultiple(of:2) ? white : ink,indoor && (i+j).isMultiple(of:2) ? 25 : 0)
            }
        }
        if p1 {
            // Yellow warehouse line leading towards the shutter on the back straight.
            for i in site.road.indices {
                let s = site.station(i)
                if s < site.corners[7].end || s > site.corners[8].start { continue }
                let a = site.road[i], b = site.road[site.index(i+1)]
                place()
                quad(ground(a.across(0.77),0.006),ground(a.across(0.86),0.006),
                     ground(b.across(0.86),0.006),ground(b.across(0.77),0.006),rgb(0xcbaa4e))
            }
            place()
            return
        }
        if track.venue == .auscarts {
            melbournePitBridge(site)
            place()
            return
        }
        if indoor || track.siteFrame != nil { place(); return }
        for side: Float in [-1,1] {
            box(P(side*(track.wallOffset+0.19),0,2.3),P(0.35,0.5,4.6),ink)
            box(P(side*(track.wallOffset+0.19),-0.26,2.3),P(0.085,0.04,4.6),lime)
        }
        box(P(0,0,4.34),P(track.wallOffset*2+1.1,0.56,1.32),ink)
        let override = track.installedLayoutID.flatMap { track.scenery?.grounds?.layoutBanners?[$0] }
        let gantry = override ?? track.scenery?.grounds?.banner ?? track.worldCircuit?.sign ?? (city ? "ADELAIDE" : gp ? "GULF COAST" : track.venue == .saltpan ? "SALTPAN" : "EMU KARTS")
        word(gantry,P(0,-0.29,4.3),0.87,white)
        for side: Float in [-1,1] {
            for i in 0...2 {
                let x = side*(w-0.5)-Float(i)*0.39
                quad(P(x,-0.3,3.68),P(x+0.24,-0.3,3.68),P(x+0.84,-0.3,5),P(x+0.6,-0.3,5),lime)
            }
        }
        for c in track.corners {
            for d: Float in (gp ? [50,100,150,200] : [10,20,30,50]) {
                let pt = track.section(c.start-d)
                let prev = track.corners[(c.number+track.corners.count-2)%track.corners.count]
                if d > wrap(c.start-prev.end, track.length) - 2 { continue }
                place(pt.across(-c.sign*(w+(indoor ? 0.97 : 2.72))),pt.forward)
                box(P(0,0,0.72),P(0.065,0.08,1.4),steel)
                let height: Float = gp ? 3.85 : 1.29
                if gp { box(P(0,0,2),P(0.10,0.12,4),steel) }
                box(P(0,0,height),P(gp ? 3.4 : 1.13,0.12,gp ? 1.42 : 0.72),white)
                word(String(Int(d)),P(0,-0.068,height-0.04),gp ? 0.98 : 0.51,ink)
            }
            for t: Float in [-0.27,0,0.27] {
                let pt = track.section(c.apex + t*(c.end-c.start))
                place(pt.across(-c.sign * (w+(indoor ? 1.14 : 2.96))),normalize(pt.forward - left(pt.forward)*c.sign))
                box(P(0,0,1.03),P(0.84,0.08,0.84),ink)
                for sign: Float in [-1,1] {
                    let a = P(-0.32*c.sign,-0.05,1.03), b = P(0.02*c.sign,-0.05,1.03+sign*0.35)
                    let dx = P(0.28*c.sign,0,0)
                    quad(a,b,b+dx,a+dx,lime)
                }
            }
        }
        place()
    }

    // Give the six ribbon vertices a segment ID. Positions and chevrons
    // stay in their original, immutable track buffer.
    func tagPedalSegment(_ index: Int) {
        for (n,vertex) in ((vertices.count-6)..<vertices.count).enumerated() {
            vertices[vertex].normal = Q(Float(index),(2...4).contains(n) ? 1 : 0,0,-2)
        }
    }

    func buildLine(_ lap: Lap, comparison: Bool) {
        let p = lap.samples, z: Float = comparison ? 0.019 : 0.025
        for i in p.indices {
            if comparison && i%3 == 2 { continue }
            let a = p[i], b = p[(i+1)%p.count]
            let start = vertices.count
            let x = ground(a.point,z), y = ground(b.point,z)
            let l = ground(left(a.forward)), r = ground(left(b.forward))
            let w: Float = comparison ? 0.09 : 0.205
            let tint = pedalTint(a.input.gas-a.input.brake)
            quad(x-l*w,x+l*w,y+r*w,y-r*w,comparison ? cyan : tint)
            if !comparison { tagPedalSegment(i) }
            if !comparison && i%5 == 0 {
                let tip = x+ground(a.forward,0)*0.44+up*0.005, tail = x+up*0.005
                let d = ground(a.forward)*0.18
                for side: Float in [-1,1] {
                    let corner = tail + l*side*0.2
                    quad(tip,corner,corner+d,tip+d,ink)
                }
            }
            if lap.track.usesDeck {
                for k in start..<vertices.count {
                    let p = vertices[k].position
                    let end = k-start >= 2 && k-start <= 4
                    vertices[k].position.z += lap.track.height(at:V(p.x,p.y),station:lap.track.station(end ? i+1 : i))
                }
            }
        }
    }

    private func park(_ track: Circuit) {
        quad(P(-480,-480,-0.04),P(480,-480,-0.04),P(480,480,-0.04),P(-480,480,-0.04),rgb(track.scenery?.grounds?.turf ?? 0x799950),2)
        var rng = Random()
        for i in 0..<54 {
            let dir = unit(Float(i)*0.11636), h = rng.value(38,104)
            let center = ground(dir*rng.value(300,375)+V(0,48))
            let top = center+up*h, base = rng.value(84,151)
            for j in 0..<8 {
                let a = center+ground(unit(Float(j)*0.7854)*base)
                let b = center+ground(unit(Float(j+1)*0.7854)*base)
                tri(a,b,top,rgb(0x6081a0)*rng.value(0.79,1.15))
                if h > 72 { tri(top,top+(a-top)*rng.value(0.12,0.36)+up,top+(b-top)*0.21+up,rgb(0xe9f5fa)) }
            }
        }
        for _ in 0..<700 {
            let p = V(rng.value(-184,184),rng.value(-88,194))
            if p.y < -5 && p.y > -26 && abs(p.x) < 75 { continue }
            if p.x > 99 && p.x < 120 && p.y > -1 && p.y < 57 { continue }
            if track.road.contains(where: { distance_squared($0.point,p)<104 }) { continue }
            let h = rng.value(4.2,15), trunk = ground(p)
            shadow(trunk+P(1,0,-0.032),V(h*0.3,h*0.18),rgb(0x577f48))
            tube(trunk,trunk+up*h*0.4,h*0.028,rgb(0x735044),5)
            let leaf = rgb(0x325e48)*rng.value(0.74,1.22)
            let count = abs(p.x)<130 && p.y > -26 && p.y<135 ? 5 : 3
            for j in 0..<count {
                let a = Float(j)/Float(count)
                let root = trunk+up*h*(0.15+a*0.69)
                let peak = root+up*h*(0.43-a*0.18)
                let step = 2*Float.pi/14
                let angle = rng.value(-0.25,0.25)
                var edge = [P]()
                for k in 0..<14 {
                    let width = (k%2==0 ? Float(0.23) : 0.173)*h*(1-0.71*a)
                    let dz = h*rng.value(-0.034,0.05)
                    edge.append(root+ground(unit(angle+Float(k)*step)*width,dz))
                }
                for k in 0..<14 {
                    let l = edge[k], r = edge[(k+1)%14]
                    let light = 0.83+0.24*a+0.22*cos(Float(k)*step+angle+0.73)
                    tri(l,r,peak,leaf*light*rng.value(0.85,1.12))
                    tri(l,r,root,leaf*0.60)
                }
            }
        }
        // Pit building and boxes
        for i in -5...5 {
            let x = Float(i)*6
            box(P(x,-15,2.5),P(6,9,5),rgb(0xe0e4e3))
            box(P(x,-10.42,1.4),P(5.45,0.2,2.8),ink)
            box(P(x,-10.4,3.96),P(5.75,0.26,1.46),rgb(0x365377))
            box(P(x,-10.3,3),P(6,1,0.23),red)
            box(P(x,-15,5.18),P(6,11,0.42),ink)
            let pole = P(x,-9,0)
            tube(pole,pole+up*7,0.06,steel)
            box(pole+P(0.43,0,5.9),P(0.87,0.08,2.2),i%2 == 0 ? lime : ink)
        }
        for i in 0..<9 {
            let base = P(107,Float(i)*5+7,0)
            grandstandDetail(base,block:i)
            for j in 0...5 {
                box(base+P(Float(j),0,0.5+Float(j)*0.47),P(1,5,1),j%2 == 0 ? red : white)
            }
            box(base+P(6,0,3.5),P(0.16,0.16,7),steel)
            box(base+P(3,0,7),P(8,5,0.25),white)
        }
    }

    private func melbournePitBridge(_ track: Circuit) {
        // The illustrated footbridge crosses the exit of the home bend
        // into the pit island. Use the same physical site in reverse.
        let road = track.section(track.corners[11].apex-1.5)
        place(road.point,road.forward)
        let half = track.wallOffset+0.9, deck: Float = 3.0
        let metal = rgb(0xb3b7b4)
        box(P(0,0,deck),P(2*half,1.30,0.16),graphite,13)
        for y: Float in [-0.64,0.64] {
            for h: Float in [0.54,1.05] {
                tube(P(-half,y,deck+h),P(half,y,deck+h),0.031,metal,8,material:12)
            }
            for i in 0...6 {
                let x = lerp(-half,half,Float(i)/6)
                tube(P(x,y,deck),P(x,y,deck+1.05),0.031,metal,8,material:12)
            }
            for side: Float in [-1,1] {
                let x = side*half
                box(P(x,y,deck/2),P(0.13,0.13,deck),steel,13)
                tube(P(x,y,deck+1.05),P(x+side*3.6,y,1.05),0.038,metal,8,material:12)
                tube(P(x,y,deck-0.07),P(x+side*3.6,y,-0.07),0.067,steel,8,material:13)
            }
        }
        for i in 0..<16 {
            let run = (Float(i)+0.5)/16
            for side: Float in [-1,1] {
                box(P(side*(half+3.6*run),0,deck*(1-run)),P(0.25,1.27,0.07),metal,13)
            }
        }
    }

    func indoorSlab(_ lap: Lap) {
        let plan = IndoorVenue(lap,mesh:self)
        if lap.track.venue == .auscarts || lap.track.worldCircuit == .ozEkarts {
            // The cambered hairpin drops into the slab. Subdivide it before
            // followGround so the floor remains under the track and fittings.
            let corner = plan.center-plan.span/2
            let nx = Int(ceil(plan.span.x)), ny = Int(ceil(plan.span.y))
            let step = plan.span/V(Float(nx),Float(ny))
            for x in 0..<nx {
                for y in 0..<ny {
                    let a = ground(corner+V(Float(x),Float(y))*step,-0.052)
                    quad(a,a+across*step.x,a+ground(step),a+along*step.y,rgb(0x898984),4)
                }
            }
        } else {
            // Leave a gap below the lowest banked edge as well as the
            // centreline. Otherwise the flat slab cuts into the inside lane.
            var z: Float = -0.035
            if lap.track.usesDeck {
                let t = lap.track
                z = -0.24
                for i in t.road.indices {
                    let s = t.station(i)
                    for side: Float in [-1,1] {
                        let p = t.road[i].across(side*t.width(at:s)/2)
                        z = min(z,t.height(at:p,station:s)-0.05)
                    }
                }
            }
            box(ground(plan.center,z-0.10),P(plan.span.x,plan.span.y,0.20),lap.track.worldCircuit == .powerKart ? rgb(0x098363) : rgb(0x898984),4)
        }
    }
}

extension Mesh {
    func startingBoxes(_ track: Circuit) {
        let places = track.deckRoute == .driftCity ? 8 : track.grandPrix == nil ? 10 : 18
        for position in 0..<places {
            let slot = track.gridBox(position)
            place(slot.section.point,slot.section.forward)
            let from = vertices.count
            let z: Float = 0.012
            let half = slot.width/2, nose = slot.length/2, stroke: Float = 0.09
            if track.worldCircuit == .ozEkarts {
                box(P(0,nose,z),P(slot.width,0.14,0.006),white)
                for side: Float in [-1,1] {
                    box(P(side*(half-0.06),nose-0.16,z),P(0.12,0.20,0.006),white)
                }
                continue
            }
            box(P(0,nose,z),P(slot.width,stroke,0.006),white)
            for side: Float in [-1,1] {
                box(P(side*(half-stroke/2),0,z),P(stroke,slot.length,0.006),white)
            }
            rotation = simd_float3x3(simd_quatf(angle:-.pi/2,axis:P(1,0,0)))
            word(String(position+1),P(0,-z-0.004,0),0.34,white)
            rotation = matrix_identity_float3x3
            if track.usesDeck {
                for i in from..<vertices.count {
                    let v = vertices[i].position
                    vertices[i].position.z += track.height(at:V(v.x,v.y),station:slot.station)
                }
            }
        }
        place()
    }
}

extension Mesh {
    func serviceLane(_ pit: CircuitPitLane, track: Circuit) {
        func base(_ p: V) -> Float {
            guard track.usesDeck else { return 0 }
            return track.height(at:p,station:pit.gridStation(p,track:track))
        }
        func pavementHeight(_ p: V) -> Float {
            let station = pit.gridStation(p,track:track)
            let road = track.section(station)
            let outside = abs(dot(p-road.point,left(road.forward)))-track.width(at:station)/2
            return base(p)+lerp(-0.032,0.023,clamp(outside))
        }
        let width = pit.halfWidth
        for branch in pit.branches {
            for (index,pair) in zip(branch,branch.dropFirst()).enumerated() {
                let (a,b) = pair
                let heightA = pavementHeight(a.point), heightB = pavementHeight(b.point)
                func paint(_ l: Float,_ r: Float,_ lift: Float,_ color: P,_ material: Float) {
                    quad(ground(a.across(l),heightA+lift),ground(a.across(r),heightA+lift),
                         ground(b.across(r),heightB+lift),ground(b.across(l),heightB+lift),color,material)
                }
                if track.hasCoastalSurvey {
                    paint(-width,width,0,rgb(0x696967),1)
                    // On the physical northbound pit route the island is to the right.
                    if pit.contains(a.point) && pit.contains(b.point) {
                        let tint = (index/2).isMultiple(of:2) ? rgb(0x68899e) : rgb(0xd7d8ca)
                        paint(-width,-width+0.29,0.018,tint,16)
                    }
                    continue
                }
                paint(-width,width,0,rgb(0x4c5055),1)
                if !pit.departure.isEmpty || track.hasClubPaddock {
                    guard pit.contains(a.point), pit.contains(b.point) else { continue }
                    for edge: Float in [-1,1] { paint(edge*width,edge*(width-0.085),0.008,rgb(0xe3e2d8),16) }
                    continue
                }
                for edge: Float in [-1,1] { paint(edge*width,edge*(width-0.11),0.008,rgb(0xf0c74d),0) }
            }
        }
        // Put boards beyond the edge of the service pavement, facing arriving karts.
        let mapped = track.hasClubPaddock || !pit.departure.isEmpty
        let indices = pit.path.indices.filter { pit.contains(pit.path[$0].point) }
        let gates = mapped ? [indices.first ?? 0,indices.last ?? pit.path.count-1] :
            [pit.path.count/6, pit.path.count-1-pit.path.count/6]
        for (n,index) in gates.enumerated() {
            let gate = n == 1 ? (pit.departure.last(where:{ pit.contains($0.point) }) ?? pit.path[index]) : pit.path[index]
            let s = pit.gridStation(gate.point,track:track)
            let road = track.section(s), normal = left(road.forward)
            let side: Float = dot(gate.point-road.point,normal) > 0 ? 1 : -1
            let p = gate.point+normal*(side*(width+0.65))
            let facing = mapped ? gate.forward : road.forward
            place(p,facing)
            let h = base(gate.point)
            box(P(0,0,h+0.72),P(0.07,0.07,1.4),steel)
            box(P(0,0,h+1.40),P(1.74,0.10,0.44),ink)
            let inbound = (n == 0) != (track.isReversed && pit.departure.isEmpty)
            word(inbound ? (mapped ? "IN GRID" : "PIT IN") : (mapped ? "MERGE" : "EXIT"),P(0,-0.056,h+1.39),0.22,white)
            place()
        }
        if !pit.departure.isEmpty {
            // The return and launch marshalling areas have separate ends.
            let bay = pit.path.last!
            place(bay.point,bay.forward)
            box(P(0,-1,0.043),P(3.45,0.18,0.012),white)
            box(P(0,1.45,0.36),P(3.85,0.24,0.70),graphite)
            word("STOP",P(0,1.31,0.39),0.27,white)
            place()
            var run: Float = 0
            for (a,b) in zip(pit.departure,pit.departure.dropFirst()) {
                let d = distance(a.point,b.point)
                if run < 10 {
                    for edge: Float in [-1.65,0,1.65] {
                        quad(ground(a.across(edge-0.04),0.041),ground(b.across(edge-0.04),0.041),
                             ground(b.across(edge+0.04),0.041),ground(a.across(edge+0.04),0.041),white,16)
                    }
                    if Int((run+d)/2.2) != Int(run/2.2) {
                        place(b.point,b.forward)
                        box(up*0.043,P(3.3,0.085,0.012),white)
                        place()
                    }
                }
                run += d
            }
        }
        if track.hasClubPaddock {
            let route = track.isReversed ? Array(pit.path.reversed()) : pit.path
            var previous: PitSpeedZone?
            for (a,b) in zip(route,route.dropFirst()) {
                guard pit.contains(b.point) else { continue }
                let zone = pit.speedZone(at:b.point)
                guard zone != previous else { continue }
                previous = zone
                let road = track.section(pit.gridStation(b.point,track:track))
                let direction = normalize(b.point-a.point), normal = left(direction)
                let side: Float = dot(b.point-road.point,normal) < 0 ? -1 : 1
                place(b.point+normal*(side*(width+0.65)),direction)
                let h = base(b.point)
                box(P(0,0,h+0.7),P(0.07,0.07,1.4),steel)
                box(P(0,0,h+1.42),P(0.64,0.07,0.54),white)
                word(String(zone.limitKmh),P(0,-0.04,h+1.42),0.32,ink)
                place()
            }
        }
        for rail in pit.rails {
            for (a,b) in zip(rail,rail.dropFirst()) {
                let normal = left(normalize(b-a))
                if track.hasCoastalSurvey {
                    let lip = normal*0.065
                    quad(ground(a,0.023),ground(b,0.023),ground(b,0.074),ground(a,0.074),rgb(0xbab9ac))
                    quad(ground(a+lip,0.074),ground(b+lip,0.074),ground(b-lip,0.074),ground(a-lip,0.074),rgb(0xd4d2c5))
                } else {
                    barrierRail(a,b,normal,normal,height:0.32,depth:0.16,face:graphite,foot:rubber,baseA:base(a),baseB:base(b))
                }
            }
        }
    }
}
