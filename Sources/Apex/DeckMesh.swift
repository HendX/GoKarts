import Optics
import RacingCore
import simd

// Non-drivable floor markings from the purple footprints in PowerPlay.md.
// No entry or exit is implied. Endpoints are in the model's start-line frame.
struct PitApron {
    let a, b: V
    let halfWidth: Float = 2.1

    init?(_ route: DeckRoute?) {
        switch route {
        case .bibraLake: (a,b) = (V(-13,-6.3), V(5,-6.3))
        case .joondalup: (a,b) = (V(-4,-6.3), V(5,-6.3))
        case .malaga: (a,b) = (V(21,-1), V(21,-19))
        case .braybrook: (a,b) = (V(-4,-6.3), V(5,-6.3))
        case .campbellfield: (a,b) = (V(-17,6), V(-14,14))
        case .moorabbin: (a,b) = (V(-9,-6.3), V(7,-6.3))
        default: return nil
        }
    }

    var corners: [V] {
        let side = left(normalize(b-a))*halfWidth
        return [a+side,a-side,b-side,b+side]
    }
}

extension Mesh {
    private func pitApron(_ apron: PitApron) {
        let length = distance(apron.a,apron.b)
        place((apron.a+apron.b)/2,normalize(apron.b-apron.a))
        box(P(0,0,-0.12),P(2*apron.halfWidth,length,0.24),rgb(0x363a3c))
        for side: Float in [-1,1] {
            box(P(side*(apron.halfWidth-0.14),0,0.005),P(0.11,length-0.18,0.01),rgb(0xd1d0c3))
            box(P(0,side*(length/2-0.14),0.005),P(2*apron.halfWidth-0.26,0.11,0.01),rgb(0xd1d0c3))
        }
        place()
    }

    func multilevelTrack(_ track: Circuit, route: DeckRoute?,groove: Lap) {
        indoorSlab(groove)
        let edgePaint = IndoorVenue.Style(track).accent
        if let apron = PitApron(route) { pitApron(apron) }
        // Sample the actual curved ribbon, including the 30 cm fascia.
        // The straight tangent at a crossing misses oblique and parallel runs.
        let overhead = route?.isPowerPlay == true ? track.road.indices.filter {
            track.height(at:track.road[$0].point,station:track.station($0)) > 1.4
        } : []
        let dark = rgb(0x23272e), panel = rgb(0x454951)
        let design = track.scenery?.deck ?? .standard
        let gravity = track.scenery?.deck != nil || route?.venue == .wandsworth || route?.venue == .stratford
        let warm = route?.isPowerPlay == true ? rgb(0xcbea38) : route == .driftCity ? rgb(0xd5eb38) : gravity ? rgb(design.fascia) : rgb(0xe13943)
        let bridges = track.overpasses.map { s in
            (track.section(s),track.width(at:s)/2,track.height(at:track.section(s).point,station:s))
        }
        func cover(_ p: P) -> Float {
            if !overhead.isEmpty {
                if p.z > 1.4 { return 0 }
                let xy = V(p.x,p.y)
                var nearest = Float.infinity
                for i in overhead {
                    nearest = min(nearest,distance_squared(xy,track.road[i].point))
                }
                let edge = (route?.width ?? track.width)/2+0.30
                return clamp((edge+0.8-sqrt(nearest))/1.6)
            }
            var amount: Float = 0
            for (bridge,half,height) in bridges where height-p.z>1.4 {
                let delta = V(p.x,p.y)-bridge.point
                let offset = abs(dot(delta,left(bridge.forward)))-half
                let along = abs(dot(delta,bridge.forward))
                amount = max(amount,clamp((1.4-offset)/2.8)*clamp((half*3-along)/2))
            }
            return amount
        }
        func pathOffset(_ i: Int) -> Float {
            groove.track.isReversed ? -groove.dryGroove[track.index(-i)] : groove.dryGroove[i]
        }
        for i in track.road.indices {
            let j = track.index(i+1), s = track.station(i), t = track.station(j)
            let a = track.road[i], b = track.road[j]
            let w = track.width(at:s)/2, v = track.width(at:t)/2
            let wide = track.scenery?.deck.map { w*2 > $0.wideThreshold }
                ?? (route == .space || (route == .combined && w > 2.5))
            let accent = wide ? rgb(design.wideFascia) : warm
            func end(_ section: Section,_ station: Float,_ offset: Float,_ z: Float) -> P {
                let p = section.across(offset)
                return ground(p,track.height(at:p,station:station)+z)
            }
            func strip(_ left: Float,_ right: Float,_ nextLeft: Float,_ nextRight: Float,_ z: Float,_ shade: P,_ material: Float = 0) {
                quad(end(a,s,left,z),end(a,s,right,z),end(b,t,nextRight,z),end(b,t,nextLeft,z),shade,material)
            }
            strip(-w,w,-v,v,0,rgb(track.scenery?.finish?.road ?? (gravity ? 0x44444c : 0x515156)),1)
            let first = vertices.count-6
            let da = pathOffset(i), db = pathOffset(j)
            let lanes = [-w-da,w-da,v-db,v-db,-v-db,-w-da]
            for k in 0..<6 {
                let vertex = vertices[first+k].position
                let roof = cover(P(vertex.x,vertex.y,vertex.z))
                let next = (2...4).contains(k), idx = next ? j : i
                let half = next ? v : w
                let across: Float = k == 0 || k >= 4 ? -half : half
                let station = Float(i+(next ? 1 : 0))*track.step
                let input = groove.samples[groove.track.isReversed ? track.index(-idx) : idx].input
                vertices[first+k].position.w = Float(bitPattern:UInt32(halfBits(station)) | UInt32(halfBits(half))<<16)
                vertices[first+k].normal = Q(lanes[k],across,input.brake,-1)
                vertices[first+k].color *= Q(repeating:1)-Q(0.24,0.22,0.16,0)*roof
            }
            let elevated = track.height(at:a.point,station:s)>0.22
            if elevated {
                strip(-w-0.3,w+0.3,-v-0.3,v+0.3,-0.24,dark)
                if i.isMultiple(of:design.beamPitch) {
                    let l = end(a,s,-w,-0.27), r = end(a,s,w,-0.27)
                    let depth = ground(a.forward*0.12)
                    quad(l,r,r-up*0.14,l-up*0.14,panel)
                    quad(l,r,r+depth,l+depth,steel)
                    if i.isMultiple(of:design.lampPitch) {
                        let light = end(a,s,0,-0.44), side = ground(left(a.forward))*0.8
                        quad(light-side,light+side,light+side+depth,light-side+depth,rgb(0xe9ecfa))
                    }
                }
            }
            for side: Float in [-1,1] {
                let aa = w*side, bb = v*side
                if groove.pitLane?.opensFace(a.across(aa),b.across(bb),track:groove.track,station:groove.track.isReversed ? -s : s) == true { continue }
                let edge = end(a,s,aa,0), next = end(b,t,bb,0)
                let back = end(a,s,aa+0.28*side,0), nextBack = end(b,t,bb+0.28*side,0)
                quad(edge-up*0.24,next-up*0.24,next,edge,dark,7)
                quad(back-up*0.24,nextBack-up*0.24,nextBack,back,panel,7)
                barrierRail(a.across(aa),b.across(bb),left(a.forward)*side,left(b.forward)*side,
                            height:0.52,depth:0.28,face:route == .driftCity ? dark : (i/6%2 == 0 ? panel : dark),foot:dark,
                            baseA:edge.z,baseB:next.z,lightSide:side)
                let rail = end(a,s,aa-0.012*side,0.34), nextRail = end(b,t,bb-0.012*side,0.34)
                if route == .driftCity {
                    let band = i/4%2 == 0 ? rgb(0x42d1bd) : warm
                    quad(rail-up*0.15,nextRail-up*0.15,nextRail+up*0.10,rail+up*0.10,band)
                    railProfile(side,0.19/0.52,0.44/0.52)
                } else {
                    quad(rail,nextRail,nextRail+up*0.07,rail+up*0.07,accent)
                    railProfile(side,0.34/0.52,0.41/0.52)
                }
                strip(aa-0.24*side,aa-0.12*side,bb-0.24*side,bb-0.12*side,0.009,edgePaint)
                edgeLightProfile(width:0.12)
                if elevated {
                    let wire = vertices.count
                    quad(back+up*0.52,nextBack+up*0.52,nextBack+up*0.91,back+up*0.91,graphite,3)
                    for (k,d) in [s,t,t,t,s,s].enumerated() { vertices[wire+k].normal.x = d }
                    quad(back+up*0.91,nextBack+up*0.91,nextBack+up*0.96,back+up*0.96,steel,12)
                    if i.isMultiple(of:design.fencePitch) {
                        box(back+up*0.72,P(0.07,0.07,0.46),steel,12)
                        box(back+up*0.54,P(0.15,0.14,0.034),steel,13)
                    }
                    if i.isMultiple(of:design.columnPitch), back.z > 0.75 {
                        let xy = V(back.x,back.y)
                        let clear = !track.road.indices.contains { k in
                            abs(track.delta(s,track.station(k))) > 8 &&
                            distance(track.road[k].point,xy)<track.width(at:track.station(k))/2+design.clearance &&
                            track.height(at:track.road[k].point,station:track.station(k)) < back.z
                        }
                        if clear { box(ground(xy,back.z/2-0.2),P(design.columnWidth,design.columnWidth,back.z),steel,13) }
                    }
                }
            }
            if let cover = track.coveredApproach, s > track.length-cover.x && s < track.length-cover.y {
                let l = end(a,s,-w-0.34,0), r = end(a,s,w+0.34,0)
                let nl = end(b,t,-v-0.34,0), nr = end(b,t,v+0.34,0)
                let ceiling = up*2.55
                quad(l,nl,nl+ceiling,l+ceiling,panel)
                quad(r,nr,nr+ceiling,r+ceiling,panel)
                quad(l+ceiling,r+ceiling,nr+ceiling,nl+ceiling,dark)
                if i.isMultiple(of:11) {
                    let lamp = end(a,s,0,2.50)
                    box(lamp,P(0.13,w,0.045),white,15)
                }
            }
        }
        let stripe = track.section(0), tile = track.width(at:0)/14
        place(stripe.point,stripe.forward)
        for col in 0..<14 {
            for row in 0..<2 {
                box(P((Float(col)-6.5)*tile,Float(row)*tile,0.012),P(tile,tile,0.008),(col+row).isMultiple(of:2) ? white : ink,(col+row).isMultiple(of:2) ? 25 : 0)
            }
        }
        place()
    }
}
