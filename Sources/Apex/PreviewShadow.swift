import Optics
import simd

/// Depth-only shadow pass for offline screenshots and the software renderer.
/// Uses the same light-space axes and caster selection as the Metal pass.
struct PreviewShadow {
    let axes: TrackShadow
    let size: Int
    var depths: [Float]

    init(_ frame: Frame,casters: [Mesh],size: Int = 1024, range: Float? = nil) {
        self.size = size
        axes = TrackShadow(frame,pixels:size,range:range)
        depths = .init(repeating:1,count:size*size)
        for mesh in casters {
            for i in stride(from:0,to:mesh.vertices.count,by:3) {
                let a = mesh.vertices[i]
                guard a.color.w >= 0, a.color.w != 3, a.color.w != 8, a.color.w != 15, a.normal.w != -2 else { continue }
                rasterize(project(a.position),project(mesh.vertices[i+1].position),project(mesh.vertices[i+2].position),a.normal,mesh.vertices[i+1].normal,mesh.vertices[i+2].normal)
            }
        }
    }

    private func project(_ point: Q) -> P {
        let p = Q(point.x,point.y,point.z,1)
        return P((dot(p,axes.horizontal)+1)*Float(size)/2,
                 (dot(p,axes.vertical)+1)*Float(size)/2,dot(p,axes.depth))
    }

    private mutating func rasterize(_ a: P,_ b: P,_ c: P,_ na: Q,_ nb: Q,_ nc: Q) {
        let low = simd_min(a,simd_min(b,c)), high = simd_max(a,simd_max(b,c))
        let x0 = max(0,Int(ceil(low.x-0.5))), x1 = min(size-1,Int(floor(high.x-0.5)))
        let y0 = max(0,Int(ceil(low.y-0.5))), y1 = min(size-1,Int(floor(high.y-0.5)))
        guard x0<=x1, y0<=y1 else { return }
        let u = b-a, v = c-a, det = u.x*v.y-v.x*u.y
        guard abs(det)>0.001 else { return }
        let bias = min(0.002,0.00022+max(abs(u.z*v.y-v.z*u.y),abs(v.z*u.x-u.z*v.x))/abs(det))
        for y in y0...y1 {
            let dy = Float(y)+0.5-a.y
            for x in x0...x1 {
                let dx = Float(x)+0.5-a.x
                let s = (dx*v.y-dy*v.x)/det, t = (dy*u.x-dx*u.y)/det
                if s>=0 && t>=0 && s+t<=1 {
                    if na.w == -3 {
                        let n = na+(nb-na)*s+(nc-na)*t
                        if !branchMask(P(n.x,n.y,n.z)) { continue }
                    }
                    let i = y*size+x
                    depths[i] = min(depths[i],a.z+s*u.z+t*v.z+bias)
                }
            }
        }
    }

    func coverage(_ world: P, fallback: Float = 0) -> Float {
        let p = project(Q(world,1))
        let x = Int(floor(p.x-0.5)), y = Int(floor(p.y-0.5))
        guard x>=0 && y>=0 && x+1<size && y+1<size && p.z>0 && p.z<1 else { return fallback }
        let dx = p.x-Float(x)-0.5, dy = p.y-Float(y)-0.5, i = y*size+x
        func occluded(_ i: Int) -> Float { depths[i]<p.z-0.00021 ? 1 : 0 }
        let a = occluded(i)*(1-dx)+occluded(i+1)*dx
        let b = occluded(i+size)*(1-dx)+occluded(i+size+1)*dx
        let edge = min(p.x,p.y,Float(size)-p.x,Float(size)-p.y)
        return fallback+(a*(1-dy)+b*dy-fallback)*min(1,edge/(Float(size)*0.08))
    }
}
