import RacingCore
import simd

extension Mesh {
    func multilevelTrack(_ track: Circuit, route: DeckRoute,groove: Lap) {
        indoorHall(track,roof:false)
        deckHall(track,route)
        let dark = rgb(0x23272e), panel = rgb(0x454951)
        let gravity = route.venue == .wandsworth || route.venue == .stratford
        let warm = gravity ? rgb(0xff782b) : rgb(0xe13943)
        let span = track.mapSpan+V(repeating:16)
        box(ground(track.mapCenter,-0.32),P(span.x,span.y,0.16),rgb(0x45464d))
        let bridges = track.overpasses.map { s in
            (track.section(s),track.width(at:s)/2,track.height(at:track.section(s).point,station:s))
        }
        func cover(_ p: P) -> Float {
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
            let accent = route == .space || (route == .combined && w > 2.5) ? rgb(0x34c9ff) : warm
            func end(_ section: Section,_ station: Float,_ offset: Float,_ z: Float) -> P {
                let p = section.across(offset)
                return ground(p,track.height(at:p,station:station)+z)
            }
            func strip(_ left: Float,_ right: Float,_ nextLeft: Float,_ nextRight: Float,_ z: Float,_ shade: P,_ material: Float = 0) {
                quad(end(a,s,left,z),end(a,s,right,z),end(b,t,nextRight,z),end(b,t,nextLeft,z),shade,material)
            }
            strip(-w,w,-v,v,0,gravity ? rgb(0x44444c) : rgb(0x515156),1)
            let first = vertices.count-6
            let da = pathOffset(i), db = pathOffset(j)
            let lanes = [-w-da,w-da,v-db,v-db,-v-db,-w-da]
            for k in 0..<6 {
                let vertex = vertices[first+k].position
                let roof = cover(P(vertex.x,vertex.y,vertex.z))
                vertices[first+k].normal = Q(lanes[k],0,roof,-1)
                vertices[first+k].color *= Q(repeating:1)-Q(0.24,0.22,0.16,0)*roof
            }
            let elevated = track.height(at:a.point,station:s)>0.22
            if elevated {
                strip(-w-0.3,w+0.3,-v-0.3,v+0.3,-0.24,dark)
                if i.isMultiple(of:8) {
                    let l = end(a,s,-w,-0.27), r = end(a,s,w,-0.27)
                    let depth = ground(a.forward*0.12)
                    quad(l,r,r-up*0.14,l-up*0.14,panel)
                    quad(l,r,r+depth,l+depth,steel)
                    if i.isMultiple(of:24) {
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
                            height:0.52,depth:0.28,face:i/6%2 == 0 ? panel : dark,foot:dark,
                            baseA:edge.z,baseB:next.z)
                let rail = end(a,s,aa-0.012*side,0.34), nextRail = end(b,t,bb-0.012*side,0.34)
                quad(rail,nextRail,nextRail+up*0.07,rail+up*0.07,accent)
                strip(aa-0.19*side,aa-0.12*side,bb-0.19*side,bb-0.12*side,0.009,white)
                if elevated {
                    quad(back+up*0.91,nextBack+up*0.91,nextBack+up*0.96,back+up*0.96,steel,12)
                    if i.isMultiple(of:5) {
                        box(back+up*0.72,P(0.07,0.07,0.46),steel,12)
                        box(back+up*0.54,P(0.15,0.14,0.034),steel,13)
                    }
                    if i.isMultiple(of:18), back.z > 0.75 {
                        let xy = V(back.x,back.y)
                        let clear = !track.road.indices.contains { k in
                            abs(track.delta(s,track.station(k))) > 8 &&
                            distance(track.road[k].point,xy)<track.width(at:track.station(k))/2+0.9 &&
                            track.height(at:track.road[k].point,station:track.station(k)) < back.z
                        }
                        if clear { box(ground(xy,back.z/2-0.2),P(0.19,0.19,back.z),steel,13) }
                    }
                }
            }
            if route == .warrington && s > track.length-83 && s < track.length-15 {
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
                box(P((Float(col)-6.5)*tile,Float(row)*tile,0.012),P(tile,tile,0.008),(col+row).isMultiple(of:2) ? white : ink)
            }
        }
        place()
    }
}

extension Mesh {
    func deckHall(_ track: Circuit,_ route: DeckRoute) {
        let c = track.mapCenter, span = track.mapSpan+V(repeating:15)
        let height: Float = route == .warrington ? 12 : 8
        let gravity = route.venue == .wandsworth || route.venue == .stratford
        let frame = rgb(0x41434d), wall = gravity ? rgb(0x292838) : rgb(0x41434a)
        let accent = gravity ? rgb(0x9269d9) : rgb(0xdb4945)
        let title: String
        switch route {
        case .wandsworth: title = "WANDSWORTH"
        case .edmonton: title = "EDMONTON"
        case .warrington: title = "WARRINGTON"
        default: title = "STRATFORD"
        }
        for dir in [V(0,1),V(0,-1),V(1,0),V(-1,0)] {
            let length = dir.x == 0 ? span.x : span.y, depth = dir.x == 0 ? span.y : span.x
            place(c+dir*(depth/2-0.20),dir)
            let bays = max(3,Int(ceil(length/7.5))), width = length/Float(bays)
            for i in 0..<bays {
                let x = (Float(i)+0.5)*width-length/2
                box(P(x,0,height/2-0.2),P(width-0.07,0.18,height+0.2),wall,9)
                box(P(x-width/2,-0.13,height/2),P(0.17,0.29,height),frame,13)
                box(P(x,-0.14,1.30),P(width-0.20,0.06,0.28),accent*0.70)
                box(P(x,-0.16,height-1.13),P(width-0.21,0.07,0.07),accent)
                if i%7 == 3 { serviceDoor(x) }
                if i%4 == 1 {
                    let z = height*0.56
                    box(P(x,-0.17,z),P(width*0.90,0.12,1.5),ink)
                    word(title,P(x,-0.25,z),min(0.68,width/10),white)
                } else if i%4 == 2 {
                    for stripe in -2...2 {
                        let a = P(x+Float(stripe)*0.72,-0.14,height*0.50)
                        quad(a,a+P(0.29,0,0),a+P(1.35,0,1.65),a+P(1.06,0,1.65),accent*0.64)
                    }
                }
            }
        }
        place()
    }
}
