import RacingCore
import simd

extension Mesh {
    func portElliotSite(_ site: KartSiteFrame,pit: CircuitPitLane,track: Circuit) {
        let frontage = track.scenery?.frontage ?? .reference
        let local = track.scenery?.neighbourhood
        let grass = rgb(0x869161), timber = rgb(0x786e57)
        let iron = rgb(0xc9c8b9), ochre = rgb(0xd4a53e)
        let north = site.mapUp, east = -left(north)
        // Keep ground samples aligned with the regional elevation grid. The
        // finer surface facets also keep the lawn below the narrow kart ribbon.
        if !districtGround(track,tint:grass,recess:-0.16) {
            for row in -48..<48 {
                for col in -48..<48 {
                    func p(_ x: Int,_ y: Int) -> P { ground(site.portElliotPoint(V(Float(x)*8,Float(y)*8)),-0.16) }
                    let tint: Float = 0.98+0.02*sinf(Float(col)*0.2)+0.015*cosf(Float(row)*0.29)
                    quad(p(col,row),p(col+1,row),p(col+1,row+1),p(col,row+1),grass*tint,2)
                }
            }
        }
        portElliotRoads(site,track:track)
        portElliotBuildings(site,track:track)

        // Way 1432164936 follows the surviving roof. The additional southern
        // bays and their signage reconstruct the period frontage from photos.
        let roof = (local?.shed ?? PortElliotSurvey.shed).map { track.surveyPoint($0,in:site) }
        let northEnd = (roof[0]+roof[3])/2, oldEnd = (roof[1]+roof[2])/2
        let axis = normalize(northEnd-oldEnd), southEnd = oldEnd-axis*frontage.extensionLength
        let shed = (northEnd+southEnd)/2
        let eastWall = -left(axis), length = distance(northEnd,southEnd)
        let half = distance(roof[0],roof[3])/2, eaves = frontage.eaves, ridge = frontage.ridge
        place(shed,axis)
        let firstWallVertex = vertices.count
        box(P(0,0,eaves/2),P(2*half,length,eaves),iron,9)
        for sign: Float in [-1,1] {
            let edge = sign*(half+0.17), end = length/2+0.18
            quad(P(edge,-end,eaves),P(0,-end,ridge),P(0,end,ridge),P(edge,end,eaves),iron*1.04,8)
            tri(P(-half,sign*length/2,eaves),P(half,sign*length/2,eaves),P(0,sign*length/2,ridge),iron)
        }
        for i in 0...Int(length/0.32) {
            let y = Float(i)*0.32-length/2
            for sign: Float in [-1,1] {
                box(P(sign*(half+0.008),y,eaves/2),P(0.025,0.027,eaves),iron*0.87)
            }
        }
        for y in frontage.windows {
            box(P(half+0.03,y,1.55),P(0.10,2.46,0.92),rgb(0x516064))
            box(P(half+0.10,y,1.55),P(0.035,0.07,0.93),iron)
        }
        box(P(half+0.05,frontage.door,1.12),P(0.14,1.28,2.24),rgb(0x545952))
        place(shed-eastWall*(half+0.05),eastWall)
        word(frontage.sign,P(0,0,1.52),1.68,rgb(0x984c43))
        // The road falls across the site. Keep the eaves and painted lettering
        // level while the feet of the walls meet the draped ground.
        let floor = track.height(at:shed)
        for i in firstWallVertex..<vertices.count where vertices[i].position.z > 0.03 {
            let p = vertices[i].position
            vertices[i].position.z += floor-track.height(at:V(p.x,p.y))
        }

        // Mesh pedestrian gate, timber handrail and the helmet rack visible
        // beside the lane. Keep them on the building side of the pit kerb.
        place(shed,axis)
        let fenceX = half+0.42
        for y in stride(from:-10.0 as Float,through:10,by:2) {
            box(P(fenceX,y,0.51),P(0.10,0.11,1.02),timber)
            if y != 2 && y < 10 {
                tube(P(fenceX,y,0.91),P(fenceX,y+2,0.91),0.065,timber,8)
            }
        }
        for y in stride(from:2.0 as Float,through:4,by:0.19) {
            box(P(fenceX,y,0.51),P(0.022,0.025,0.92),steel)
        }
        for z in stride(from:0.08 as Float,through:1.01,by:0.16) {
            box(P(fenceX,3,z),P(0.022,2,0.022),steel)
        }
        box(P(half+0.21,0,1.06),P(0.41,2.5,0.06),timber)
        for (i,color) in [0xd9d7cb,0x406c51,0xd3ad49,0x8e5146,0xdee2d5].enumerated() {
            let p = P(half+0.22,Float(i)*0.44-0.9,1.22)
            oval(p,P(0.16,0.17,0.2),rgb(color),8,rings:4)
            box(p+across*0.135,P(0.04,0.22,0.075),graphite)
        }

        for kart in local?.parked ?? PortElliot.stagedKarts(in:pit,site:site) {
            place(kart.point,kart.forward)
            origin.z = 0.023
            parkedPortElliotKart()
        }

        for point in local?.poles ?? PortElliot.lightPoles {
            place(site.point(point),north)
            tube(.zero,up*frontage.poleHeight,0.12,iron,8,end:0.078)
            tube(up*0.32,up*1.59,0.132,ochre,8)
            for z: Float in [0.32,1.58] { tube(up*z,up*(z+0.075),0.135,graphite,8) }
            barrierTyre(up*0.16,axle:up,radius:local?.guardRadius ?? PortElliot.poleGuardRadius,halfWidth:0.16,paint:iron)
            box(P(0.19,0,frontage.poleHeight-0.03),P(0.68,0.35,0.20),steel)
        }
        // The open frame in the east-facing period photograph.
        place(site.point(frontage.frame),north)
        for x: Float in [-1.6,1.6] {
            for y: Float in [-2,2] {
                tube(P(x,y,0),P(x,y,2.05),0.037,steel,6)
                tube(P(x,y,2.05),P(0,y,2.83),0.05,steel,6)
            }
            tube(P(x,-2,2.05),P(x,2,2.05),0.045,steel,6)
        }
        tube(P(0,-2,2.83),P(0,2,2.83),0.05,steel,6)

        if !mappedHorizon || (local == nil && District.town == nil) {
            // Distant housing on the eastern skyline comes from the period photos.
            // Keep this backdrop beyond the eastern edge of the supplied map.
            for i in 0..<22 {
                let pos = V(260+Float(i%4)*17,155-Float(i)*15)
                place(site.portElliotPoint(pos),normalize(north+east*(0.3*sinf(Float(i)))))
                let eaves: Float = 2.65, roof = [rgb(0x8a6356),steel,iron][i%3]
                box(up*1.25,P(8,6,2.8),[iron,rgb(0xc6ac97),rgb(0xb9b8ae)][i%3])
                for sign: Float in [-1,1] {
                    quad(P(sign*4.25,-3.2,eaves),P(0,-2,eaves+1.25),P(0,2,eaves+1.25),P(sign*4.25,3.2,eaves),roof)
                    tri(P(-4.25,sign*3.2,eaves),P(0,sign*2,eaves+1.25),P(4.25,sign*3.2,eaves),roof)
                }
            }
        }
        for i in 0..<54 {
            let pos: V
            if i < 18 {
                let n = Float(i)*13-85
                // Verge west of Brickyard Road, clear of the paddock driveway.
                pos = site.portElliotPoint(V(-23-0.185*n+1.8*sinf(Float(i)*1.9),n))
            } else {
                pos = site.point(V(1460+Float(i%5)*180,Float(i-18)*75-250))
            }
            place(pos,north)
            let h = Float(4+(i*7)%5)
            tube(.zero,up*(h*0.67),0.19,rgb(0x706a58),6,end:0.10)
            leafyBough(up*(h*0.68),P(h*0.40,h*0.47,h*0.30),rgb(0x53674d),seed:i)
        }
        place()
    }

    // Rigid parts shared by the hire fleet on the apron and the driven four-stroke.
    func portElliotRentalBody() {
        if !HireKartAsset.useOriginalForReview, let body = HireKartAsset.vertices {
            appendRigidBody(body)
            powerUnit(.four)
            return
        }
        let yellow = rgb(0xc99d3b)
        mould(P(0,0,0.105),P(0.81,1.44,0.086),rubber)
        for s: Float in [-1,1] {
            pipe([P(s*0.39,0.74,0.15),P(s*0.42,0.41,0.13),P(s*0.42,-0.48,0.13),
                  P(s*0.35,-0.78,0.20)],0.031,yellow)
            mould(P(s*0.54,0,0.23),P(0.21,1.03,0.24),graphite)
            pipe([P(s*0.33,-0.28,0.20),P(s*0.34,-0.50,0.65),P(s*0.29,-0.56,0.76),
                  P(0,-0.56,0.76)],0.023,alloy)
        }
        for h: Float in [0.16,0.35] {
            pipe([P(-0.54,-0.73,h),P(-0.49,-0.86,h),P(0.49,-0.86,h),P(0.54,-0.73,h)],0.024,alloy)
        }
        for x: Float in [-0.45,-0.16,0.16,0.45] {
            tube(P(x,-0.86,0.16),P(x,-0.86,0.35),0.017,alloy)
        }
        mould(P(0,0.81,0.18),P(1.25,0.21,0.18),yellow)
        let cover = [Ring(P(0,0.29,0.46),0.088,0.026),Ring(P(0,0.36,0.437),0.13,0.04),
                     Ring(P(0,0.65,0.23),0.085,0.038),Ring(P(0,0.71,0.17),0.061,0.024)]
        shell(cover,across,up,rgb(0xc35542),0.36,16)
        powerUnit(.four)
    }

    private func parkedPortElliotKart() {
        portElliotRentalBody()
        seat()
        for side: Float in [-1,1] {
            for y: Float in [-0.54,0.55] {
                let hub = P(side*0.52,y,0.16)
                tube(hub-across*0.105,hub+across*0.105,0.16,rubber,12)
                tube(hub+across*side*0.106,hub+across*side*0.111,0.072,alloy,10)
            }
        }
        for i in 0..<12 {
            func rim(_ j: Int) -> P {
                let d = unit(Float(j)*2 * .pi/12)
                return P(d.x*0.165,0.14-d.y*0.06,0.52+d.y*0.14)
            }
            tube(rim(i),rim(i+1),0.019,graphite,5)
        }
    }

    func portElliotBoundary(_ track: Circuit,_ i: Int,_ side: Float) {
        let j = track.index(i+1), a = track.barrierPoint(index:i,side:side), b = track.barrierPoint(index:j,side:side)
        let c = track.corner(at:track.station(i))
        if side == -c.sign && (c.start...c.end).contains(track.station(i)) {
            let normal = left(track.road[i].forward)*side
            let count = max(1,Int((distance(a,b)/0.64).rounded()))
            for k in 0..<count {
                let p = ground(a+(b-a)*((Float(k)+0.5)/Float(count))+normal*0.32)
                for z: Float in [0.105,0.315] {
                    barrierTyre(p+up*z,axle:up,radius:0.32,halfWidth:0.105,paint:rgb(0xe0dfd5))
                }
            }
        } else {
            let wire = rgb(0x888b7b)
            for z: Float in [0.37,0.74] {
                quad(ground(a,z),ground(b,z),ground(b,z+0.018),ground(a,z+0.018),wire)
            }
            if i.isMultiple(of:5) { tube(ground(a),ground(a,0.93),0.053,rgb(0x777363),6) }
        }
    }
}
