import RacingCore
import simd

extension Mesh {
    func portElliotRoads(_ site: KartSiteFrame,track: Circuit) {
        let local = track.scenery?.neighbourhood
        func pave(_ points: [V], width: Float, tint: P, z: Float, centreMarks: Bool = false) {
            let tangents = zip(points,points.dropFirst()).map { normalize($1-$0) }
            let sides = points.indices.map { i -> V in
                let outgoing = left(tangents[min(i,tangents.count-1)])
                let miter = normalize(left(tangents[max(i-1,0)])+outgoing)
                return miter*(width/2/max(0.4,dot(miter,outgoing)))
            }
            var travelled: Float = 0
            for i in tangents.indices {
                let a = points[i], b = points[i+1], span = distance(a,b)
                let count = max(1,Int(ceil(span/3)))
                for j in 0..<count {
                    let u = Float(j)/Float(count), v = Float(j+1)/Float(count)
                    let aa = a+(b-a)*u, bb = a+(b-a)*v
                    let l = sides[i]+(sides[i+1]-sides[i])*u, r = sides[i]+(sides[i+1]-sides[i])*v
                    quad(ground(aa-l,z),ground(aa+l,z),ground(bb+r,z),ground(bb-r,z),tint,1)
                    if centreMarks && Int((travelled+u*span)/3).isMultiple(of:3) {
                        let stripe = left(tangents[i])*0.055
                        quad(ground(aa-stripe,z+0.01),ground(aa+stripe,z+0.01),
                             ground(bb+stripe,z+0.01),ground(bb-stripe,z+0.01),rgb(0xd1cfc3))
                    }
                }
                travelled += span
            }
        }
        // The OSM commercial parcel bounds the trade yard. Tessellate the
        // ground cover so it follows the same terrain as the service roads.
        let yard = (local?.yard ?? PortElliotSurvey.tradeYard).map { track.surveyPoint($0,in:site) }
        let middle = yard.reduce(V.zero,+)/Float(yard.count)
        let steps = 24, gravel = rgb(0xa6a49a)
        for i in yard.indices {
            let a = yard[i], b = yard[(i+1)%yard.count]
            func p(_ x: Int,_ y: Int) -> P {
                ground(middle+((a-middle)*Float(x)+(b-middle)*Float(y))/Float(steps),-0.07)
            }
            for x in 0..<steps {
                for y in 0..<(steps-x) {
                    tri(p(x,y),p(x+1,y),p(x,y+1),gravel,2)
                    if x+y+1 < steps { tri(p(x+1,y),p(x+1,y+1),p(x,y+1),gravel,2) }
                }
            }
        }
        for road in local?.roads ?? PortElliotSurvey.roads {
            let points = road.points.map { track.surveyPoint($0,in:site) }
            switch road.kind {
            case .main: pave(points,width:8,tint:rgb(0x636564),z:0.034,centreMarks:true)
            case .street: pave(points,width:6,tint:rgb(0x727571),z:0.027,centreMarks:road.id == 23075204)
            case .service: pave(points,width:5,tint:rgb(0x82837d),z:0.018)
            case .aisle: pave(points,width:4.2,tint:rgb(0x858780),z:0.016)
            case .unsealed: pave(points,width:3.1,tint:rgb(0xa99e81),z:0.005)
            }
            if road.id == 23075204 {
                // The historic driveway is in the reviewed trace only. Tie its
                // western end into the actual road, retaining the paddock gate.
                let arm = [V(345,889),V(388,902),V(467,956),V(489,1000),V(497,1046)].map(site.point)
                let joins = zip(points,points.dropFirst()).map { a,b -> V in
                    let d = b-a
                    return a+d*clamp(dot(arm[0]-a,d)/length_squared(d))
                }
                if let join = joins.min(by:{ distance_squared($0,arm[0]) < distance_squared($1,arm[0]) }) {
                    pave([join]+arm,width:3.5,tint:rgb(0x777872),z:0.014)
                }
            }
        }
    }

    func portElliotBuildings(_ site: KartSiteFrame,track: Circuit) {
        let local = track.scenery?.neighbourhood
        for building in local?.buildings ?? PortElliotSurvey.buildings {
            place()
            let outline = building.outline.map { track.surveyPoint($0,in:site) }
            let groundZ = outline.map { track.height(at:$0) }
            let shop = building.id == (local?.shop ?? PortElliotSurvey.shopID)
            let warehouse = shop || building.id == 1433072991
            // Footprints are mapped. Heights and materials are scenic estimates.
            let top = groundZ.max()! + (shop ? 7.1 : warehouse ? 5.4 : 3.3)
            let wall = warehouse ? rgb(0x87969b) : rgb(0xb8b7a7)
            func ceiling(_ i: Int) -> P { ground(outline[i],top-groundZ[i]) }
            var frontage = 0
            if shop {
                // North-facing long wall carrying the lettering in the period photo.
                let plan = building.outline
                frontage = plan.indices.filter { distance(plan[$0],plan[($0+1)%plan.count])>30 }
                    .max { plan[$0].y+plan[($0+1)%plan.count].y < plan[$1].y+plan[($1+1)%plan.count].y } ?? 0
            }
            for i in outline.indices {
                let j = (i+1)%outline.count
                quad(ground(outline[i],-0.20),ground(outline[j],-0.20),ceiling(j),ceiling(i),
                     shop && i == frontage ? rgb(0x426f98) : wall,9)
            }
            for i in stride(from:0,to:building.roof.count,by:3) {
                tri(ceiling(building.roof[i]),ceiling(building.roof[i+1]),ceiling(building.roof[i+2]),rgb(0xb4b9b5),8)
            }
            if shop {
                let a = outline[frontage], b = outline[(frontage+1)%outline.count], mid = (a+b)/2
                let centroid = outline.reduce(V.zero,+)/Float(outline.count)
                let perpendicular = left(normalize(b-a)), inward = dot(centroid-mid,perpendicular)>0 ? perpendicular : -perpendicular
                place(mid-inward*0.04,inward)
                let first = vertices.count
                let band = distance(a,b)
                box(P(0,0,1.6),P(band,0.05,0.48),rgb(0xc76c40))
                word("MITRE 10",P(-10.6,-0.045,4.9),2.1,white)
                word("HOME & TRADE",P(7.8,-0.045,4.9),1.8,rgb(0xee925b))
                // Subtract the later terrain drape so the fascia stays level.
                for i in first..<vertices.count {
                    let p = vertices[i].position
                    vertices[i].position.z += top-7.1-track.height(at:V(p.x,p.y))
                }
            }
        }
        place()
    }
}
