import Foundation
import simd

extension Mesh {
    // Crossed, tilted branch sprays. The canopy is perforated in all
    // passes, so the shadow includes the same gaps as the silhouette.
    func leafSpray(_ center: P,_ size: P,_ tint: P,_ seed: Int) {
        let angle = Float(seed)*2.39996
        let u = P(cos(angle),sin(angle),0.19*sin(3*angle))*size
        let v = P(-sin(angle)*0.58,cos(angle)*0.58,0.93)*size
        let points = [center-u-v,center+u-v,center+u+v,center-u+v]
        let jitter = Float(seed%187)
        let first = vertices.count
        quad(points[0],points[1],points[2],points[3],tint,10)
        for j in 0..<6 {
            vertices[first+j].normal = Q((j==0 || j>=4) ? -1:1,(2...4).contains(j) ? 1:-1,jitter,-3)
        }
    }

    func leafyBough(_ root: P,_ size: P,_ tint: P,seed: Int) {
        for spray in 0..<22 {
            let t = Float(spray)
            let angle = Float(seed)*1.72+t*2.39996
            let radius = sqrtf(t/21)*0.83
            let d = P(cos(angle)*radius,sin(angle)*radius,0.56-t*0.045+0.15*cos(angle*7))
            let mid = root+d*size
            let span = size*(0.75-t*0.014)
            if spray%4==0 {
                let fork = root-up*(size.z*0.68)
                tube(fork,mid,0.023*size.z,rgb(0x675949),5,end:0.005*size.z)
            }
            let light = 1.18-t*0.019+0.10*sinf(17*angle)
            leafSpray(mid,span,tint*light,seed*53+spray)
            leafSpray(mid,span,tint*light*0.9,seed*53+spray+53)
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
