import RacingCore
import simd

extension Mesh {
    // Short runs of pale combed aggregate on the outsides of turns at the
    // Barossa circuit. Keep relief below the asphalt and use the existing
    // shared terrain transform. One cross section per road station.
    func rakedBed(_ track: Circuit, _ index: Int, _ side: Float, _ bend: Corner) {
        let start = bend.start, end = bend.end
        let s = track.station(index)
        guard side == -bend.sign, s >= start, s < end else { return }
        let count = 12
        func section(_ i: Int, _ row: Int) -> P {
            let station = track.station(i)
            let road = track.road[track.index(i)]
            let envelope = clamp(min(station-start,end-station)/4)
            let variation = sin(station*0.68+Float(row)*0.12)
            let width = envelope*(2.42+variation*0.13)
            let x = Float(row)/Float(count)
            let inner: Float = track.hasKerb(at:station,side:side) ? track.kerbWidth : 0.18
            let distance = inner + (width+0.32)*x + 0.075*variation
            let crest: Float = row.isMultiple(of:2) ? -0.026 : 0.003
            let z = lerp(-0.085,crest,envelope) - (row == count ? 0.085 : 0)
            return ground(road.across((track.width(at:station)/2+distance)*side),z)
        }
        var a = section(index,0), b = section(index+1,0)
        for j in 1...count {
            let c = section(index,j), d = section(index+1,j)
            let tone = (j < 2 || j == count ? rgb(0xb49b79) : rgb(0xdacbb2))
            quad(a,b,d,c,tone*(j.isMultiple(of:2) ? 0.96 : 1.04),2)
            a = c
            b = d
        }
    }

    // Secondary crowns extend the mapped southern tree belt around the
    // access road. Positions use the same 2738 × 2112 image as the barriers.
    func southernBoundary(_ frame: KartSiteFrame) {
        let start = frame.point(ParkBoundary.road.0), end = frame.point(ParkBoundary.road.1)
        let axis = normalize(end-start)
        place((start+end)*0.5,axis)
        let span = length(end-start)
        box(P(0,0,-0.115),P(10.8,span,0.17),rgb(0xb29870),2)
        box(P(0,0,-0.042),P(7.6,span,0.08),rgb(0x565556),7)
        for i in 0..<Int(span/11) {
            box(P(0,Float(i)*11-span/2,0.001),P(0.1,3,0.004),rgb(0xccc7b3))
        }
        for side: Float in [-1,1] {
            box(P(side*3.62,0,0.001),P(0.10,span,0.004),rgb(0xdad8ca))
        }
        let origins = [V(360,1794),V(655,1762),V(1010,1765),V(1152,1703),V(1480,1727),
                       V(1714,1683),V(1991,1652),V(2110,1664),V(2227,1645),V(2465,1567),
                       V(2630,1328),V(2337,594),V(2082,305),V(1803,203),V(1270,191),V(900,275)]
        for (i,pos) in origins.enumerated() {
            place(frame.point(pos))
            let t = Float(i)*2.4
            let noise = ParkTrees.noise, key = i*41+273
            let bark = rgb(0x978577)*(0.82+noise(key)*0.36)
            let bend = ground(unit(t)), crosswind = ground(unit(t+1.57))
            let scale = 1+0.26*sin(4*t)
            let fork = (bend*(0.22+0.52*noise(key+1))+up*(2.12+1.23*noise(key+2)))*scale
            let knee = fork*0.44+crosswind*(0.23*scale)
            // Flared, irregular bole with continuous cambium from root to crotch.
            let profile: [(P,Float)] = [(-up*0.21,0.46),(up*0.12,0.33),
                (knee*0.50,0.245),(knee,0.216),(knee*0.44+fork*0.56,0.183),(fork,0.21)]
            let rings = profile.map { Ring($0.0,$0.1*scale,$0.1*scale*0.93) }
            shell(rings,across,along,bark,0.07,10,relief:{ j,d in
                let ripple = d.x*(d.x*d.x-3*d.y*d.y)
                return ripple*scale*(j<2 ? 0.073 : 0.014)
            },pattern:{ j,col in
                bark*((j==0 ? 0.57 : 0.9)+noise(key+col)*0.20)
            })
            for j in 0..<4 {
                let k = key+4+j*7
                let angle = t+Float(j)*2.39+noise(k)*0.48
                let reach = ground(unit(angle))
                let side = ground(unit(angle+1.57))
                let start = j==0 ? knee+(fork-knee)*0.58 : fork-up*0.1
                let middle = start + (reach*(0.82+noise(k+1))+up*(1.45+noise(k+2)))*scale
                let top = middle + (reach*0.88+side*0.34+up*(1.99+noise(k+3)))*scale
                let joint = top-up*1.31*scale
                let elbow = (middle+start)*0.5+side*(0.28*scale)
                tube(start,elbow,0.139*scale,bark,7,end:0.11*scale)
                tube(elbow,middle,0.112*scale,bark*1.09,7,end:0.081*scale)
                tube(middle,joint,0.084*scale,bark*1.19,6,end:0.04)
                let tint = [rgb(0x435637),rgb(0x516246),rgb(0x61724a)][(i+j)%3]
                leafyBough(top,P(2.42,2.14,1.95)*scale,tint,seed:350+i*4+j)
                if noise(k+4)>0.54 {
                    let tip = middle+(side*1.28+reach*0.48+up*0.46)*scale
                    tube(elbow,tip,0.063*scale,bark,5,end:0.022)
                    for n in 0..<6 {
                        let offset = ground(unit(Float(n)*2.4)*0.75,0.45-noise(k+n))
                        leafSpray(tip+offset*scale,P(1.11,1.03,0.78)*scale,tint*0.91,k+n)
                    }
                }
            }
        }
        place()
    }

    // Only place distance boards on a long approach, on the outside wall,
    // clear of other routes and pit access. The number is metres to turn-in.
    func brakingBoards(_ track: Circuit, _ pit: CircuitPitLane?) {
        for (i,c) in track.corners.enumerated() {
            let preceding = track.corners[(i+track.corners.count-1)%track.corners.count]
            let approach = wrap(c.start-preceding.end,track.length)
            for distance in [50,25] where approach > Float(distance+6) {
                let s = wrap(c.start-Float(distance),track.length)
                let road = track.section(s), side = -c.sign
                let point = road.across(side*(track.barrierOffset(at:s,side:side)+0.85))
                guard pit?.contains(point) != true, !track.road.contains(where:{
                    distance_squared($0.point,point) < powf(track.width/2+0.8,2)
                }) else { continue }
                place(point,road.forward)
                for x: Float in [-0.36,0.36] {
                    tube(P(x,0,-0.22),P(x,0,1.22),0.032,steel,6,material:12)
                    box(P(x,0,0.06),P(0.23,0.32,0.16),graphite,7)
                }
                box(P(0,-0.048,1.04),P(1.12,0.041,0.67),graphite,13)
                box(P(0,-0.071,1.04),P(1.05,0.012,0.61),rgb(0xe4e1ce),13)
                word(String(distance),P(0,-0.082,1.04),0.44,graphite)
            }
        }
        place()
    }
}

extension Mesh {
    // Compressed wheel rut immediately beyond the raised kerb. Keep the
    // packed band continuous. Vegetation returns in clumps at its outer lip.
    func kerbShoulder(_ track: Circuit, _ i: Int, _ side: Float) {
        let a = track.road[i], b = track.road[track.index(i+1)]
        let base = track.width/2+track.kerbWidth
        let s = track.station(i)
        let room = min(track.barrierOffset(index:i,side:side),track.barrierOffset(index:i+1,side:side))-base
        guard room > 0.65 else { return }
        func width(_ s: Float) -> Float { min(room-0.06,0.68+0.21*sin(s*1.3)+0.12*cos(3*s)) }
        let u = width(s), v = width(s+track.step)
        let start = a.across(base*side), end = b.across(base*side)
        let x = left(a.forward)*side, y = left(b.forward)*side
        var p = ground(start,-0.004), q = ground(end,-0.004)
        for (t,h,tint): (Float,Float,Int) in [(0.13,-0.012,0x8c7252),(0.55,-0.014,0xb89d7b),
            (0.76,0.001,0xc4a782),(1,-0.055,0xa08863),(1.05,-0.18,0x98805d)] {
            let r = ground(start+x*(t*u),h), l = ground(end+y*(t*v),h)
            quad(p,q,l,r,rgb(tint),2)
            p = r
            q = l
        }
        let seed = Float(i)*side
        if sin(seed*0.53)+0.52*cos(seed*2.17) < 0.06 { return }
        let root = ground(start+x*u,-0.065)
        for j in 0..<13 {
            let noise = seed*7.11+Float(j)*4.77
            let forward = a.forward*0.18*sinf(noise)
            let pos = root+ground(forward+x*0.075*cos(noise*3))
            let tip = pos+up*(0.17+0.066*cos(noise))+ground(forward*0.65+x*0.042)
            let spread = ground(unit(noise)*0.012)
            tri(pos-spread,pos+spread,tip,rgb(j%3 == 0 ? 0x9c9055 : 0xb7a16b))
        }
    }
}
