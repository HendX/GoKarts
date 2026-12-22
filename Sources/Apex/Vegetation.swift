import Foundation
import simd

extension Mesh {
    /// Lateral limbs reach out into the light. Overlapping, irregular crowns
    /// leave gaps around their edges and reveal the darker inner branches.
    func leafyBough(_ root: P,_ size: P,_ tint: P,seed: Int) {
        for spray in 0..<11 {
            let t = Float(spray)
            let angle = Float(seed)*1.72+t*2.39996
            let radius = spray == 0 ? 0 : sqrtf(t/10)*0.70
            let d = P(cos(angle)*radius,sin(angle)*radius,0.45-t*0.075)
            let mid = root+d*size
            let span = size*(0.69-t*0.018)
            let branch = root-up*(size.z*0.68)
            if spray>2 && spray%3==0 {
                tube(branch,mid,0.033*size.z,rgb(0x5e5142),5,end:0.009*size.z)
            }
            let tint = tint*(0.86+0.05*Float((seed+spray)%6))
            let crown = mid+up*(span.z*0.56)
            let low = mid-up*(span.z*0.67)
            var rim = [P](), upper = [P]()
            for i in 0..<12 {
                let a = Float(i)*(.pi/6)+angle
                let wav = sinf(Float(i*7+spray)*1.83+Float(seed))
                let r: Float = i.isMultiple(of:2) ? 0.92+0.16*wav : 0.74+0.14*wav
                rim.append(mid+P(cos(a)*r,sin(a)*r,wav*0.16)*span)
                upper.append(mid+P(cos(a)*r*0.64,sin(a)*r*0.64,0.40+0.13*wav)*span)
            }
            for i in rim.indices {
                let k = (i+1)%rim.count
                let light = 0.93+0.09*cosf(Float(i)*(.pi/6)+angle)
                tri(low,rim[k],rim[i],tint*(0.69*light),10)
                quad(rim[i],rim[k],upper[k],upper[i],tint*light,10)
                tri(upper[i],upper[k],crown,tint*(1.1*light),10)
            }
        }
    }

    func conifer(height h: Float,seed: Int) {
        let bark = rgb(0x605546)
        tube(.zero,up*(h*0.94),h*0.024,bark,8,end:h*0.004)
        for tier in 0..<8 {
            let t = Float(tier)/8
            let z = h*(0.18+t*0.74)
            let reach = h*(0.29-0.26*t)
            for limb in 0..<9 {
                let a = Float(limb)*2 * .pi/9+Float(tier)*2.4+Float(seed)
                let heading = P(cos(a),sin(a),0), side = cross(up,heading)
                let branch = up*(z+h*0.13)
                let end = up*z+heading*reach*(0.92+0.12*sin(a*7))+up*(h*0.035)
                let ridge = (branch+end)*0.5+up*(h*0.04)
                let tint = [rgb(0x395641),rgb(0x4e6649),rgb(0x425c40)][(limb+tier+seed)%3]
                for sign: Float in [-1,1] {
                    let outer = (branch+end)*0.5+sign*side*(reach*0.37)-up*(h*0.047)
                    tri(branch,ridge,outer,tint*0.94,10)
                    tri(ridge,end,outer,tint*1.08,10)
                }
            }
        }
    }
}
