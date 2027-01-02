import RacingCore
import simd

/// In-pixel anchors use the supplied 2738 × 2112 aerial. The short stands
/// outside the crop are artistic continuations, not survey data.
enum ParkTrees {
    struct Stem {
        let point: V
        let height: Float
        let seed: Int
    }
    static func noise(_ n: Int) -> Float {
        let a = sinf(Float(n)*123.17+1.2)*675.8
        return a-floor(a)
    }
    static func stands(_ frame: KartSiteFrame,trees: [V] = RobinsonPark.trees) -> [Stem] {
        // Preserve the southern access road and the open apron opposite
        // the grid. Stop at the service entrance on the west side.
        let runs: [(V,V,Int)] = [
            (V(-380,250),V(732,85),10), (V(902,85),V(1760,75),7),
            (V(1580,-290),V(2650,45),12), (V(2100,105),V(2760,724),9),
            (V(2860,430),V(2860,1700),10), (V(2490,1590),V(2800,1090),5),
            (V(-360,910),V(-205,1780),8), (V(270,1725),V(1010,1740),6),
            (V(1370,1740),V(2490,1660),10), (V(-1260,2390),V(620,2360),9),
            (V(2420,2420),V(3990,2190),11), (V(3760,500),V(3370,1470),9)
        ]
        let a = frame.point(ParkBoundary.road.0), b = frame.point(ParkBoundary.road.1)
        let normal = left(normalize(b-a))
        var keepOut = trees.map(frame.point)
        var result = [Stem]()
        for (i,run) in runs.enumerated() {
            let from = frame.point(run.0), delta = frame.point(run.1)-from
            let across = left(normalize(delta))
            for j in 0..<run.2 {
                let seed = i*271+j*13
                let t = (Float(j)+noise(seed)*0.84)/Float(run.2)
                let point = from+delta*t+across*((noise(seed+1)-0.5)*9)
                guard abs(dot(point-a,normal)) > 6.2,
                      !keepOut.contains(where:{ distance_squared($0,point)<9 }) else { continue }
                keepOut.append(point)
                result.append(Stem(point:point,height:5+9*noise(seed+2),seed:seed))
            }
        }
        return result
    }
}

extension Mesh {
    func parkTrees(_ frame: KartSiteFrame,trees: [V]) {
        let palette = [rgb(0x445846),rgb(0x596d4d),rgb(0x6b7852),rgb(0x596a5a)]
        let bark = [rgb(0x796555),rgb(0x887b68),rgb(0x726e61),rgb(0x918778)]
        let noise = ParkTrees.noise
        // The four infield trees are braking references. Keep their mapped
        // positions but let scaffold limbs fork at different heights.
        for (i,p) in trees.enumerated() {
            let seed = 401+i*57
            place(frame.point(p))
            let h = 8+noise(seed)*5, tint = palette[i%4], stem = bark[i%4]
            let lean = ground(unit(Float(seed))*h*0.055)
            let fork = lean+up*h*(0.22+0.19*noise(seed+1))
            let knee = lean*0.21+up*h*0.13
            tube(-up*0.22,knee,h*0.034,stem*0.81,9,end:h*0.023)
            tube(knee,fork,h*0.024,stem,9,end:h*0.017)
            for branch in 0..<(3+i%3) {
                let k = seed+branch*7
                let heading = ground(unit(Float(i)+2.4*Float(branch)+0.57*noise(k)))
                let reach = h*(0.13+0.21*noise(k+1))
                let elbow = fork+heading*reach*0.56+up*h*(0.11+0.14*noise(k+2))
                let top = lean+heading*reach+up*h*(0.69+0.28*noise(k+3))
                let size = P(0.23,0.27,0.19)*h*(0.81+0.36*noise(k+4))
                let joint = top-up*(size.z*0.68)
                tube(fork,elbow,h*0.015,stem,7,end:h*0.009)
                tube(elbow,joint,h*0.009,stem*1.13,6,end:0.038)
                leafyBough(top,size,tint*(0.82+0.35*noise(k+5)),seed:k)
            }
        }
        // Smaller silhouettes share the perforated leaf material. Sparse
        // understorey fills a few gaps along each stand, below the forks.
        for tree in ParkTrees.stands(frame,trees:trees) {
            place(tree.point)
            let h = tree.height, k = tree.seed
            let axis = ground(unit(Float(k)*1.61)), tint = palette[k%4]
            let fork = up*h*(0.18+0.17*noise(k+3))+axis*(0.07*h)
            let shoulder = ground(unit(Float(k)*1.61+1.57))
            let knee = fork*0.37+shoulder*h*0.021
            let base = bark[k%4]
            // Broken, tapered scaffolds on the near side of the access road.
            // Keep the small distant trees inexpensive.
            let close = distance(tree.point,frame.point(V(1360,1050))) < 120
            if close {
                tube(-up*0.19,knee*0.26,h*0.036,base*0.77,7,end:h*0.022)
                tube(knee*0.26,knee,h*0.022,base*0.89,7,end:h*0.018)
                tube(knee,fork,h*0.018,base*1.04,7,end:h*0.014)
            } else {
                tube(-up*0.25,fork,h*0.026,base,6,end:h*0.014)
            }
            for side: Float in [-1,1] {
                let centre = up*h*(side > 0 ? 0.8 : 0.61)+axis*h*side*0.19
                if close {
                    let joint = fork+(centre-fork)*(0.34+0.12*side)+shoulder*h*side*0.049
                    let tip = joint+axis*h*side*0.13+up*h*0.082
                    tube(fork,joint,h*0.013,base,6,end:h*0.009)
                    tube(joint,centre,h*0.009,base*1.08,6,end:0.039)
                    tube(joint,tip,h*0.006,base,5,end:0.024)
                    for m in 0..<5 {
                        let p = tip+ground(unit(Float(m)*2.4)*0.064*h,0.11*Float(m))
                        leafSpray(p,P(0.093,0.103,0.082)*h,tint*0.82,k+m)
                    }
                } else { tube(fork,centre,h*0.014,base,5,end:0.035) }
                for j in 0..<8 {
                    let t = Float(j)
                    let offset = ground(unit(t*2.4+Float(k))*(t*0.02*h),h*(0.11-t*0.039))
                    let size = h*(0.13+noise(k+j)*0.12)
                    leafSpray(centre+offset,P(size,size,size*0.86),tint*(1.1-t*0.038),k*17+j)
                }
            }
            if noise(k+4)<0.64 {
                let shrub = axis*1.14+up*h*0.064
                for j in 0..<7 {
                    let offset = ground(unit(Float(j)*2.4),0.09*Float(j))
                    leafSpray(shrub+offset,P(1.28,1.18,0.94),palette[(k+2)%4]*0.82,k*7+j)
                }
            }
        }
        place()
    }
}
