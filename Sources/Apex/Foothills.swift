import RacingCore
import simd

extension Mesh {
    // The survey stops at the site. Beyond it, model two overlapping drainages.
    // Share station vertices across fields and terminate each belt on the slope,
    // so a moving camera sees parallax rather than a vertical painted curtain.
    func foothills(radius: Float, coastal: Bool) {
        let count = 288
        let noise = ParkTrees.noise
        for band in 0...1 {
            let near = band == 0
            let phase: Float = (coastal ? 1.35 : 0) + (near ? 0 : 0.83)
            let base = radius + (near ? 204 : 392)
            let earth = coastal ? rgb(0xb8b18d) : rgb(0xc2a477)
            let crop = coastal ? rgb(0x697a53) : rgb(0x858452)
            let scrub = near ? rgb(0x415338) : rgb(0x505f56)
            func section(_ index: Int) -> [P] {
                let i = index%count, a = Float(i)*2*Float.pi/Float(count)
                let h = (near ? Float(0.034) : 0.066) + 0.018*sin(5*a+phase) + 0.012*cos(13*a-phase)
                let fold = sin(17*a+phase) + 0.48*cos(29*a) + 0.21*sin(63*a)
                let r = base + 27*cos(7*a+phase)+10*fold
                let peak = r*max(0.012,h+0.004*fold+0.002*noise(i))
                let axis = unit(a)
                let shoulder = peak*(0.62+0.10*fold)
                return [ground(axis*(r-90),-2),
                        ground(axis*(r-68),peak*0.19),
                        ground(axis*(r-46),shoulder*0.69),
                        ground(axis*(r-22),shoulder),
                        ground(axis*r,peak),
                        ground(axis*(r+25),-5)]
            }
            var a = section(0)
            for i in 0..<count {
                let b = section(i+1)
                let angle = Float(i)*2*Float.pi/Float(count)
                for j in 0..<5 {
                    let field = (i+j*7)/(6+j*2)+band*107+j*59
                    let shade = 0.91+0.09*sin(angle*17+phase)+0.035*cos(angle*29)
                    let mix = noise(field)
                    let tint = near ? earth+(crop-earth)*mix : rgb(0x74837a)*(0.85+0.27*mix)
                    quad(a[j],b[j],b[j+1],a[j+1],tint*shade,19)
                    guard j == 2 || j == 4 else { continue }
                    // Modulate the length of each stand independently of
                    // parcel edges. Both ends taper right down to the ground.
                    func weight(_ k: Int) -> Float {
                        let theta = Float(k%count)*2*Float.pi/Float(count)
                        let cover = sin(11*theta+phase+Float(j))+0.64*cos(21*theta-phase)
                        return clamp(cover+(near ? 0.09 : -0.34))
                    }
                    let u = weight(i), v = weight(i+1)
                    guard max(u,v)>0 else { continue }
                    func crown(_ k: Int) -> P {
                        let id = (i*4+k)%(count*4)+j*117
                        let t = Float(k)*0.25
                        let h = (near ? Float(2.1) : 1.4)+noise(id)*2.4+noise(id/19)*0.51
                        return a[j]+(b[j]-a[j])*t+up*h*lerp(u,v,t)
                    }
                    let lo = a[j]-up*0.14, hi = b[j]-up*0.14
                    let centre = (lo+hi)*0.5
                    let canopy = scrub*(0.83+0.31*noise(i))
                    quad(lo,centre,crown(2),crown(0),canopy,19)
                    quad(centre,hi,crown(4),crown(2),canopy,19)
                    tri(crown(0),crown(2),crown(1)+up*0.36*u,canopy,19)
                    tri(crown(2),crown(4),crown(3)+up*0.36*v,canopy,19)
                }
                a = b
            }
        }
    }
}
