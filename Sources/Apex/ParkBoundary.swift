import Foundation
import RacingCore
import simd

/// Robinson Park, calibrated to the same aerial as the out-grid and tyre
/// strings. The fence line, species mix and continuation past the crop
/// are art direction. All placements are outside the karting area.
enum ParkBoundary {
    static let road = (V(-230,1940), V(2970,1850))
    // Leave the western gate open and keep the wide apron south of the road.
    static let fence = [V(385,1807),V(1240,1775),V(2320,1710),V(2600,1510),V(2750,1190)]
    struct Stand {
        let position: V
        let seed: Int
        let height: Float
    }

    static func understorey(_ frame: KartSiteFrame) -> [Stand] {
        let runs: [(V,V,Int)] = [
            (V(431,1750),V(820,1729),12), (V(995,1713),V(1260,1705),6),
            (V(1510,1690),V(1704,1664),5), (V(1885,1660),V(2450,1589),14),
            (V(2640,1390),V(2770,1150),7), (V(2700,762),V(2380,431),9),
            (V(2100,307),V(1490,138),13), (V(1240,212),V(970,303),8),
            (V(100,550),V(490,90),10), (V(-70,704),V(-150,1230),13),
            (V(-180,1400),V(-110,1760),9), (V(100,2180),V(740,2190),12),
            (V(2090,2190),V(3060,2040),16)
        ]
        let a = frame.point(road.0), normal = left(normalize(frame.point(road.1)-a))
        var result = [Stand]()
        for (index,run) in runs.enumerated() {
            let start = frame.point(run.0), span = frame.point(run.1)-start
            let across = left(normalize(span))
            for j in 0..<run.2 {
                let key = index*313+j*29+347
                let t = (Float(j)+ParkTrees.noise(key)*0.92)/Float(run.2)
                let p = start+span*t+across*((ParkTrees.noise(key+1)-0.5)*2.2)
                let h = (0.62+2.32*ParkTrees.noise(key+2))*(index < 4 ? 0.75 : 1.25)
                guard abs(dot(p-a,normal)) > 4.25+h else { continue }
                result.append(Stand(position:p,seed:key,height:h))
            }
        }
        return result
    }
}

extension Mesh {
    func parkBoundary(_ frame: KartSiteFrame) {
        let palette = [rgb(0x777c4d),rgb(0x565f40),rgb(0x5c6e59),rgb(0x8a884f)]
        let noise = ParkTrees.noise
        for stand in ParkBoundary.understorey(frame) {
            place(stand.position)
            let seed = stand.seed, h = stand.height
            let tint = palette[seed%palette.count]
            // Fan the outer branches down to the litter line. Make the
            // light-catching tips sparser and warmer than the woody core.
            for branch in 0..<7 {
                let key = seed+branch*3
                let d = ground(unit(Float(seed)+Float(branch)*2.40))
                let r = Float(branch)/7
                let tip = (d*r*0.79+up*(0.72-0.43*r+0.19*noise(key)))*h
                if branch%2 == 0 {
                    tube(-up*0.10,tip,0.021*h,rgb(0x625245),4,end:0.003*h)
                }
                let mass = P(0.49,0.42,0.37)*h
                leafSpray(tip,mass,tint*(1.09-0.34*r),key)
                leafSpray(tip*0.76,mass,tint*0.76,key+13)
                leafSpray(tip+up*(h*0.085),mass*0.57,tint*1.18,key+23)
            }
        }

        let anchors = ParkBoundary.fence.map(frame.point)
        let iron = rgb(0x69665a), wire = rgb(0x888777)
        for (a,b) in zip(anchors,anchors.dropFirst()) {
            let span = distance(a,b), bays = Int(ceil(span/3.6))
            place(a,normalize(b-a))
            for i in 0...bays {
                let y = Float(i)*span/Float(bays)
                let strainer = i == 0 || i == bays
                if i != bays || b == anchors.last {
                    let r: Float = strainer ? 0.092 : 0.036
                    tube(P(0,y,-0.12),P(0,y,strainer ? 1.39 : 1.22),r,iron,6)
                }
                if strainer {
                    tube(P(0,y,1.04),P(0,y+(i == 0 ? 1.5 : -1.5),0),0.048,iron,5)
                }
                if i == bays { continue }
                let end = Float(i+1)*span/Float(bays)
                for z: Float in [0.21,0.47,0.72,0.94,1.13] {
                    quad(P(0,y,z),P(0,end,z),P(0,end,z+0.012),P(0,y,z+0.012),wire,17)
                }
                // The mower misses the post line. Clusters thin out
                // towards the access road rather than covering the runoff.
                for j in 0..<6 {
                    let seed = i*93+j*5+Int(span)*7
                    let base = P(noise(seed)-0.5,lerp(y,end,noise(seed+1)),-0.095)
                    let size = P(0.44,0.30,0.24)*(0.52+noise(seed+2))
                    leafSpray(base+up*size.z,size,rgb(0x958450),seed)
                    leafSpray(base+up*size.z,size*0.76,rgb(0xb29968),seed+43)
                }
            }
        }
        place()
    }
}
