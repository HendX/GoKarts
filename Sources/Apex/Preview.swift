import Optics
import Foundation
import CoreGraphics
import RacingCore
import simd

// Offscreen inspection in CI and a reduced-detail fallback for machines without Metal.
// Use the same camera and triangle stream, with near-plane clipping in camera space.
extension Scene {
    func preview(_ width: Int, _ height: Int, from cameraFrame: Frame? = nil) -> CGImage {
        let w = Float(width), h = Float(height), f = cameraFrame ?? frame(w/h)
        let lighting = f.lighting
        let fog = P(lighting.horizon.x,lighting.horizon.y,lighting.horizon.z)
        var colors = [UInt32](repeating:0,count:width*height)
        var depth = [Float](repeating:0,count:width*height)
        var attributes = [ReviewPixel](repeating:ReviewPixel(),count:width*height)
        func view(_ p: Q) -> P {
            let d = Q(p.x-f.eye.x,p.y-f.eye.y,p.z-f.eye.z,0)
            return P(dot(d,f.right),dot(d,f.above),dot(d,f.ahead))
        }
        func project(_ p: P) -> P {
            let scale = h*0.5*f.eye.w/p.z
            return P(w*0.5+p.x*scale,h*0.5-p.y*scale,1/p.z)
        }
        let eye = P(f.eye.x,f.eye.y,f.eye.z)

        struct Sample {
            var point: P
            var color, normal: Q
            var uv: V
            func clip(to b: Sample) -> Sample {
                let t = (0.035-point.z)/(b.point.z-point.z)
                return Sample(point:point+(b.point-point)*t,color:color+(b.color-color)*t,
                              normal:normal+(b.normal-normal)*t,uv:uv+(b.uv-uv)*t)
            }
        }
        func draw(_ first: Sample,_ second: Sample,_ third: Sample,_ face: Q) {
            let coverage = first.color.w < 0 ? -first.color.w : 1
            let a = project(first.point), b = project(second.point), c = project(third.point)
            let low = simd_min(a,simd_min(b,c)), high = simd_max(a,simd_max(b,c))
            if low.x >= w || low.y >= h || high.x < 0 || high.y < 0 { return }
            let u = b-a, v = c-a, det = u.x*v.y - v.x*u.y
            if abs(det) < 0.001 { return }
            for y in max(0,Int(low.y))...min(height-1,Int(high.y)) {
                let dy = Float(y)+0.5-a.y
                for x in max(0,Int(low.x))...min(width-1,Int(high.x)) {
                    let dx = Float(x)+0.5-a.x
                    let s = (dx*v.y-dy*v.x)/det, t = (dy*u.x-dx*u.y)/det
                    if s < 0 || t < 0 || s+t > 1 { continue }
                    let z = a.z+u.z*s+v.z*t, index = y*width+x
                    if coverage < 1 {
                        let mask: Float = (x&1 == 0) ? (y&1 == 0 ? 0.125 : 0.875) : (y&1 == 0 ? 0.625 : 0.375)
                        if mask > coverage { continue }
                    }
                    if z >= depth[index] {
                        let q = s*b.z/z, r = t*c.z/z
                        let uv = first.uv*(1-q-r)+second.uv*q+third.uv*r
                        let normal = first.normal*(1-q-r)+second.normal*q+third.normal*r
                        if first.color.w == 3 {
                            let pixel = 2/(h*f.eye.w*z)
                            let zEye = f.ahead.z+2*(Float(x)+0.5-0.5*w)*f.right.z/(h*f.eye.w)
                            let zRay = zEye-2*(Float(y)+0.5-0.5*h)*f.above.z/(h*f.eye.w)
                            let u = normal.x*5.2, v = (eye.z+zRay/z)*5.2
                            let wire = min(abs(u+v-round(u+v)),abs(u-v-round(u-v)))
                            if pixel > 0.13 || wire>2.65*pixel { continue }
                        }
                        if first.normal.w == -3 && !branchMask(P(normal.x,normal.y,normal.z)) { continue }
                        depth[index] = z
                        var color = first.color*(1-q-r)+second.color*q+third.color*r
                        color.w = first.color.w
                        var attr = normal
                        attr.w = first.normal.w
                        attributes[index] = ReviewPixel(paint:color,attribute:attr,surface:Q(uv.x,uv.y,1,0),face:face)
                    }
                }
            }
        }
        let near: Float = 0.035
        let pedals = pedalColours
        let kart = vehicle(), meshes = staticMeshes.map { source -> Mesh in
            let mesh = source.expandedHall(eye,seconds:lighting.tint.w)
            guard f.above.w == 0, mesh.vertices.contains(where:{ $0.normal.w == -3 }) else { return mesh }
            let bent = Mesh()
            bent.vertices = mesh.vertices
            for i in bent.vertices.indices where bent.vertices[i].normal.w == -3 {
                let v = bent.vertices[i], p = v.position
                let moved = movingLeaf(P(p.x,p.y,p.z),v.normal.z,f.eye,lighting.tint.w)
                bent.vertices[i].position = Q(moved,p.w)
            }
            bent.hallCaster = castsShadow(source,kart:kart)
            return bent
        }+[kart]
        let casters = meshes.filter { castsShadow($0,kart:kart) }
        let farMap = f.ahead.w == 0 ? PreviewShadow(f,casters:casters) : nil
        let nearMap = f.ahead.w == 0 ? PreviewShadow(f,casters:casters,range:10) : nil
        func sample(_ vertex: Vertex, _ position: P) -> Sample {
            var color = vertex.color
            if vertex.normal.w == -2 && pedals[0] > 0 {
                let at = (UInt32(vertex.normal.x+vertex.normal.y)+pedals[0]-pedals[1])%pedals[0]
                let c = at < pedals[2] ? pedals[Int(at)+3] : 0x9da8ad
                color = Q(P(Float(c>>16),Float((c>>8)&255),Float(c&255))/255,color.w)
            }
            let bits = vertex.position.w.bitPattern
            let uv = V(unpackHalf(UInt16(truncatingIfNeeded:bits)),
                       unpackHalf(UInt16(bits>>16)))
            return Sample(point:position,color:color,normal:vertex.normal,uv:uv)
        }
        for mesh in meshes {
            for i in stride(from:0,to:mesh.vertices.count,by:3) {
                let t = mesh.vertices[i]
                if (t.color.w == 3 && f.above.w == 0) || (t.color.w == 4 && f.ahead.w == 1) { continue }
                let u = mesh.vertices[i+1], v = mesh.vertices[i+2]
                let p = view(t.position), q = view(u.position), r = view(v.position)
                if max(p.z,q.z,r.z)<near { continue }
                let ab = u.position-t.position, ac = v.position-t.position
                let n = cross(P(ab.x,ab.y,ab.z),P(ac.x,ac.y,ac.z))
                if length_squared(n)<1e-18 { continue }
                let face = Q(normalize(n),mesh === kart ? 1 : 0)
                var a = sample(t,p), b = sample(u,q), c = sample(v,r)
                if a.point.z < near { swap(&a,&b) }
                if a.point.z < near { swap(&a,&c) }
                if b.point.z < near { swap(&b,&c) }
                if b.point.z < near {
                    draw(a,a.clip(to:b),a.clip(to:c),face)
                } else if c.point.z < near {
                    draw(a,b,b.clip(to:c),face)
                    draw(a,b.clip(to:c),a.clip(to:c),face)
                } else { draw(a,b,c,face) }
            }
        }
        let xStep = P(f.right.x,f.right.y,f.right.z)*(2/(h*f.eye.w))
        let yStep = P(f.above.x,f.above.y,f.above.z)*(2/(h*f.eye.w))
        let viewAxis = P(f.ahead.x,f.ahead.y,f.ahead.z)
        if let nearMap, let farMap {
            for row in 0..<height {
                let ray = viewAxis+yStep*(h*0.5-Float(row)-0.5)
                for col in 0..<width {
                    let i = row*width+col
                    if depth[i] == 0 { continue }
                    let world = eye+(ray+xStep*(Float(col)+0.5-w*0.5))/depth[i]
                    attributes[i].surface.z = 1-nearMap.coverage(world,fallback:farMap.coverage(world))
                }
            }
        }
        if let atlas = SurfaceAtlas.shared {
            withUnsafeBytes(of:f) { bytes in
                resolvePreview(&colors,depth,attributes,bytes.bindMemory(to:Q.self).baseAddress!,
                               atlas.levels.flatMap { $0 },SkyProbe.pixels,Int32(width),Int32(height))
            }
        }
        let dropColor = fog+(P(0.91,0.95,1)-fog)*0.55
        for head in RainField.drops(f) {
            let a = project(view(Q(head.x,head.y,head.z,1)))
            let b = project(view(Q(head.x+0.0234,head.y-0.009,head.z+0.18,1)))
            let steps = max(1,Int(ceil(max(abs(b.x-a.x),abs(b.y-a.y)))))
            for k in 0...steps {
                let t = Float(k)/Float(steps), point = a+(b-a)*t
                let x = Int(floor(point.x)), y = Int(floor(point.y))
                guard x >= 0, x < width, y >= 0, y < height else { continue }
                let i = y*width+x
                guard point.z >= depth[i] else { continue }
                let c = colors[i]
                let base = P(Float(c&255),Float((c>>8)&255),Float((c>>16)&255))/255
                let rgb8 = simd_clamp(base+(dropColor-base)*head.w*(1-0.7*t),P.zero,P(repeating:1))*255
                colors[i] = UInt32(rgb8.x) | UInt32(rgb8.y)<<8 | UInt32(rgb8.z)<<16 | 0xff000000
            }
        }
        let data = colors.withUnsafeBytes { Data($0) }
        return CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
    }
}
