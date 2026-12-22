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
        let top = P(lighting.zenith.x,lighting.zenith.y,lighting.zenith.z)
        let daylightTint = P(lighting.tint.x,lighting.tint.y,lighting.tint.z)
        let sun = P(lighting.sun.x,lighting.sun.y,lighting.sun.z)
        func pack(_ c: P) -> UInt32 {
            let x = simd_clamp(c,P.zero,P(repeating:1))*255
            return UInt32(x.x) | UInt32(x.y)<<8 | UInt32(x.z)<<16 | 0xff000000
        }
        var colors = [UInt32](), depth = [Float](repeating:0,count:width*height)
        colors.reserveCapacity(width*height)
        for y in 0..<height {
            let t = clamp(((1-2*Float(y)/h)/f.eye.w + f.ahead.z+0.06)*2)
            let c = f.above.w > 0 ? ink : fog+(top-fog)*t*t*(3-2*t)
            colors.append(contentsOf: repeatElement(pack(c),count:width))
        }
        func view(_ p: Q) -> P {
            let d = Q(p.x-f.eye.x,p.y-f.eye.y,p.z-f.eye.z,0)
            return P(dot(d,f.right),dot(d,f.above),dot(d,f.ahead))
        }
        func project(_ p: P) -> P {
            let scale = h*0.5*f.eye.w/p.z
            return P(w*0.5+p.x*scale,h*0.5-p.y*scale,1/p.z)
        }
        let eye = P(f.eye.x,f.eye.y,f.eye.z)
        func light(_ vertex: Vertex) -> P {
            let n = P(vertex.normal.x,vertex.normal.y,vertex.normal.z)
            let world = P(vertex.position.x,vertex.position.y,vertex.position.z)
            let rgb = P(vertex.color.x,vertex.color.y,vertex.color.z)
            let v = normalize(eye-world), r = 2*dot(n,v)*n-v
            if vertex.color.w == 5 || vertex.color.w == 6 {
                let lamp = f.above.w > 0 ? normalize(P(-0.38,-0.29,0.88)) : sun
                let diffuse = 0.52+0.34*clamp(dot(n,lamp))+0.14*n.z
                let sheen = vertex.color.w == 5 ? 0.065*powf(1-clamp(dot(v,n)),3) : 0.105*powf(clamp(dot(n,normalize(v+lamp))),13)
                return (rgb*diffuse+P(0.79,0.85,0.90)*sheen)*daylightTint
            }
            if f.above.w > 0 {
                let edge = powf(1-clamp(dot(v,n)),3)
                let spec = f.hall.reflection(world,r,blur:0.022)
                let env = clamp((r.z+0.11)/0.54)*(0.04+0.26*edge)+spec*(0.53+0.38*edge)
                return rgb*(0.62+0.20*n.z+0.18*f.hall.irradiance(world))+P(0.88,0.94,1)*vertex.normal.w*env
            }
            let shade = 0.67+0.16*n.z+0.27*clamp(dot(n,sun))
            let edge = powf(1-clamp(dot(v,n)),3)
            let gleam = powf(clamp(dot(r,sun)),58)
            let stripe = expf(-196*(r.z-0.36)*(r.z-0.36))
            let env = (0.03+edge*0.31)*clamp((r.z+0.11)/0.54)+gleam*0.61*lighting.sun.w+stripe*0.13
            return daylightTint*(rgb*shade+P(0.88,0.94,1)*vertex.normal.w*env)*(0.74+0.26*clamp((world.z-0.05)/0.24))
        }
        let wetSurface = f.surface.w > 0
        var wetRoad = [Bool](repeating:false,count:wetSurface ? width*height : 0)
        let atlas = SurfaceAtlas.shared
        var materials = [UInt8](repeating:255,count:width*height)
        var localUV = [SIMD2<Float16>](repeating:.zero,count:width*height)
        var coordinates: (V,V,V)?
        var material: UInt8 = 255
        var roadMaterial = false
        var coverage: Float = 1
        func draw(_ a: P,_ b: P,_ c: P,_ tint: UInt32, _ gradient: (P,P,P)? = nil) {
            let a = project(a), b = project(b), c = project(c)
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
                        depth[index] = z
                        materials[index] = material
                        if let (p,q,r) = coordinates {
                            let uv = (p*(a.z*(1-s-t))+q*(b.z*s)+r*(c.z*t))/z
                            localUV[index] = SIMD2<Float16>(uv)
                        }
                        if wetSurface { wetRoad[index] = roadMaterial }
                        if let (a,b,c) = gradient { colors[index] = pack(a + b*s + c*t) }
                        else { colors[index] = tint }
                    }
                }
            }
        }
        let near: Float = 0.035
        func clip(_ a: P, _ b: P) -> P { a + (b-a)*((near-a.z)/(b.z-a.z)) }
        let pedals = pedalColours
        let kart = vehicle(), meshes = staticMeshes+[kart]
        let shadows = f.ahead.w == 0 ? PreviewShadow(f,casters:meshes.filter { castsShadow($0,kart:kart) }) : nil
        for mesh in meshes {
            for i in stride(from:0,to:mesh.vertices.count,by:3) {
                let v = mesh.vertices[i]
                if v.color.w == 4 && f.ahead.w == 1 { continue } // Shed floor lifts away in plan view.
                if v.color.w == 3 { continue } // Fine fence wires are drawn by Metal.
                var a = view(v.position), b = view(mesh.vertices[i+1].position), c = view(mesh.vertices[i+2].position)
                if max(a.z,b.z,c.z) < near { continue }
                material = 255
                coordinates = nil
                if [Float(7),9,12,13,14,16].contains(v.color.w) {
                    let p = v.position, q = mesh.vertices[i+1].position-p, r = mesh.vertices[i+2].position-p
                    let n = cross(P(q.x,q.y,q.z),P(r.x,r.y,r.z))
                    let projection: UInt8 = n.z*n.z>0.31*length_squared(n) ? 0 : abs(n.x)>abs(n.y) ? 8 : 16
                    switch v.color.w {
                    case 12,14:
                        func uv(_ j: Int) -> V {
                            let bits = mesh.vertices[i+j].position.w.bitPattern
                            return V(Float(Float16(bitPattern:UInt16(truncatingIfNeeded:bits))),
                                     Float(Float16(bitPattern:UInt16(bits>>16))))
                        }
                        // Clipped primitives use the planar mapping below.
                        if min(a.z,b.z,c.z)>=near { coordinates = (uv(0),uv(1),uv(2)) }
                        material = projection+(v.color.w==12 ? 6 : 2)+(coordinates != nil ? 32 : 0)
                    case 13: material = projection+7
                    case 16: material = projection+64
                    default: material = projection+(v.color.w==7 ? 2 : 3)
                    }
                } else if v.color.w == 1 || v.color.w == 4 { material = f.above.w == 2 ? 0 : 1 }
                else if v.color.w == 2 { material = v.color.x>v.color.y*1.045 ? 5 : 4 }
                roadMaterial = v.normal.w == -1
                coverage = v.color.w < 0 ? -v.color.w : 1
                if v.normal.w>0 && min(a.z,b.z,c.z)>=near {
                    let first = light(v)
                    draw(a,b,c,0,(first,light(mesh.vertices[i+1])-first,light(mesh.vertices[i+2])-first))
                    continue
                }
                var rgb = P(v.color.x,v.color.y,v.color.z)
                if v.color.w == 7 || v.color.w == 14 {
                    let p = mesh.vertices[i].position, q = mesh.vertices[i+1].position, r = mesh.vertices[i+2].position
                    func xyz(_ v: Q) -> P { P(v.x,v.y,v.z) }
                    let raw = cross(xyz(q-p),xyz(r-p))
                    if length_squared(raw)>1e-12 {
                        let toward = eye-xyz(p)
                        let n = normalize(raw)*(dot(raw,toward)<0 ? Float(-1) : 1)
                        let lamp = f.above.w > 0 ? normalize(P(-0.42,-0.25,0.87)) : sun
                        rgb *= 0.73+0.18*n.z+0.19*clamp(dot(n,lamp))
                        rgb += P(repeating:0.045*powf(clamp(dot(n,normalize(normalize(toward)+lamp))),19))
                    }
                }
                if v.color.w == 15 { rgb = P(0.93,0.96,1) }
                if v.normal.w == -1 { rgb *= 1-0.34*f.surface.w }
                if v.normal.w == -2 && pedals[0] > 0 {
                    func paint(_ vertex: Vertex) -> P {
                        let at = (UInt32(vertex.normal.x+vertex.normal.y)+pedals[0]-pedals[1])%pedals[0]
                        let c = at < pedals[2] ? pedals[Int(at)+3] : 0x9da8ad
                        return P(Float((c>>16)&255),Float((c>>8)&255),Float(c&255))/255
                    }
                    rgb = paint(v)
                    if min(a.z,b.z,c.z) >= near {
                        draw(a,b,c,0,(rgb,paint(mesh.vertices[i+1])-rgb,paint(mesh.vertices[i+2])-rgb))
                        continue
                    }
                }
                if f.above.w == 0 && v.normal.w != -2 { rgb *= daylightTint }
                let haze = f.above.w + f.ahead.w == 0 ? 0.69*(1-exp(-max(0,(a.z+b.z+c.z)/3-24)*(0.0047+0.009*lighting.zenith.w))) : 0
                let tint = pack(rgb+(fog-rgb)*haze)
                if a.z < near { swap(&a,&b) }
                if a.z < near { swap(&a,&c) }
                if b.z < near { swap(&b,&c) }
                if b.z < near {
                    draw(a,clip(a,b),clip(a,c),tint)
                } else if c.z < near {
                    draw(a,b,clip(b,c),tint)
                    draw(a,clip(b,c),clip(a,c),tint)
                } else { draw(a,b,c,tint) }
            }
        }
        // Reconstruct the world-space ground position from the z buffer.
        let dir = V(f.contact.z,f.contact.w)
        let xStep = P(f.right.x,f.right.y,f.right.z)*(2/(h*f.eye.w))
        let yStep = P(f.above.x,f.above.y,f.above.z)*(2/(h*f.eye.w))
        let viewAxis = P(f.ahead.x,f.ahead.y,f.ahead.z)
        func smooth(_ x: Float) -> Float { let t = clamp(x); return t*t*(3-2*t) }
        var random: UInt32 = 819
        for row in 0..<height {
            let ray = viewAxis+yStep*(h*0.5-Float(row)-0.5)
            for col in 0..<width {
                let i = row*width+col
                let reflectSky = wetSurface && wetRoad[i]
                if depth[i] <= 0 || (depth[i] < 0.025 && !reflectSky && f.above.w == 0) { continue }
                let world = eye + (ray+xStep*(Float(col)+0.5-w*0.5))/depth[i]
                if materials[i] != 255, let atlas {
                    let slice = Int(materials[i]&7), projection = (materials[i]>>3)&3
                    var uv = projection == 1 ? V(world.y,world.z) : projection == 2 ? V(world.x,world.z) : V(world.x,world.y)
                    let local = materials[i]&32 != 0
                    if local { uv = V(localUV[i])*(slice == 6 ? V(4,8) : V(5,2)) }
                    let scale: Float = local || slice == 7 ? 1 : slice == 2 ? 2 : slice == 3 ? 0.60 : slice == 0 ? 0.93 : 1.4
                    let footprint = 2*scale*Float(SurfaceAtlas.side)/(h*f.eye.w*depth[i])
                    let grain = atlas.sample(uv*scale,slice:slice,lod:Int(max(0,log2(max(1,footprint)))))
                    let tint = colors[i]
                    let base = P(Float(tint&255),Float((tint>>8)&255),Float((tint>>16)&255))/255
                    let lamp = f.above.w>0 ? P(-0.38,-0.29,0.88) : sun
                    let relief = (grain.y-0.5)*lamp.x+(grain.z-0.5)*(projection>0 ? lamp.z : lamp.y)
                    let contrast: Float = slice == 3 ? 0.23 : slice == 4 || slice == 5 || slice == 1 ? 0.50 : 0.32
                    let albedo: Float = 1+(grain.x-0.5)*contrast
                    let bump: Float = relief*(0.19+grain.w*0.24)
                    var color = base*(albedo+bump)
                    if slice == 7 {
                        let patch = atlas.sample(uv*V(0.57,0.38),slice:7,lod:2)
                        let low = 1-smooth(world.z/0.85)
                        let oxide = smooth((0.66*patch.x+0.34*grain.x+0.13*low-0.53)/0.12)
                        let rust = P(0.20,0.105,0.062)+P(0.38,0.181,0.064)*grain.x
                        color += (rust-color)*oxide
                    } else if slice == 6 {
                        let n: P = projection == 0 ? up : projection == 1 ? P(1,0,0) : P(0,1,0)
                        let v = normalize(eye-world), r = 2*dot(n,v)*n-v
                        let shine = f.above.w>0 ? f.hall.reflection(world,r,blur:0.036) : powf(clamp(dot(r,sun)),42)
                        color += P(0.86,0.92,1)*(0.8*shine+0.12*powf(1-abs(dot(v,n)),3))
                    } else if slice == 2 && local {
                        let t = uv/V(5,2), phase = t.x*49+abs(t.y-0.31)*11
                        let groove = 1-smooth((abs(phase-floor(phase)-0.5)-0.04)/0.17)
                        let band = smooth((t.y-0.07)/0.11)*(1-smooth((t.y-0.43)/0.14))
                        color *= 1-0.36*groove*band*clamp(8*depth[i])
                    }
                    if materials[i]&64 != 0 {
                        let chip = smooth((grain.x-0.57)/0.17)
                        color += (P(0.40,0.395,0.37)-color)*chip*0.70
                    } else if f.above.w>0 && f.ahead.w==0 {
                        let pool = f.hall.irradiance(world)
                        if slice == 3 {
                            color *= (0.76+0.26*pool)*(1-exp(-max(0,world.z)*1.6)*(0.095+grain.x*0.22))
                        } else if slice <= 1 {
                            let v = normalize(eye-world), ray = P(-v.x,-v.y,v.z)
                            color = color*(0.73+0.38*pool)+P(0.88,0.94,1)*f.hall.reflection(world,ray,blur:0.065)*0.18
                        }
                    }
                    colors[i] = pack(color)
                }
                if let shadows {
                    let coverage = shadows.coverage(world)
                    if coverage>0 {
                        let tint = colors[i]
                        let base = P(Float(tint&255),Float((tint>>8)&255),Float((tint>>16)&255))/255
                        let strength = f.above.w>0 ? 0.26 : 0.12+0.32*lighting.sun.w
                        colors[i] = pack(base*(1-coverage*strength*P(1,0.90,0.76)))
                    }
                }
                let delta = V(world.x-f.contact.x,world.y-f.contact.y)
                if reflectSky {
                    let incident = normalize(world-eye)
                    let reflected = P(incident.x,incident.y,-incident.z)
                    let waterLight = fog+(top-fog)*clamp(reflected.z)
                    let grazing = 1-clamp(reflected.z)
                    let gleam = powf(clamp(dot(reflected,sun)),42)*lighting.sun.w
                    let film = 0.05+0.37*powf(grazing,4)+0.39*gleam
                    let color = colors[i]
                    let base = P(Float(color&255),Float((color>>8)&255),Float((color>>16)&255))/255
                    colors[i] = pack(base+waterLight*film*f.surface.w*daylightTint)
                }
                if depth[i] < 0.025 || world.z-f.surface.z-dot(delta,V(f.surface.x,f.surface.y))>0.034 { continue }
                let local = V(abs(dot(delta,left(dir))),abs(dot(delta,dir)))
                let body = local/V(f.wheels.z,f.wheels.w)
                let floorAO = 1-smooth((length(body*body)-0.61)/0.58)
                let tyre = (local-V(f.wheels.x,f.wheels.y))/V(0.22,0.28)
                let patch = 1-smooth((length(tyre)-0.2)/0.8)
                let color = colors[i]
                let original = P(Float(color&255),Float((color>>8)&255),Float((color>>16)&255))/255
                random = random &* 1664525 &+ 1013904223
                let grain = (Float(random>>24)/255-0.5)*0.025*clamp(14*depth[i])
                var illuminated = original+grain
                if f.above.w == 2, world.z <= 0.004, world.z >= -0.035 {
                    let slab = V(5.4,4.8)
                    let grid = (V(world.x,world.y)+V(1.2,2.4))/slab
                    let edge = abs(grid-grid.rounded(.toNearestOrAwayFromZero))*slab
                    let footprint = max(0.004,2/(h*f.eye.w*depth[i]))
                    let joint = clamp((0.012+footprint*0.5-min(edge.x,edge.y))/footprint)*min(1,0.024/footprint)
                    illuminated *= 0.979-0.46*joint
                }
                colors[i] = pack(illuminated*(1-0.68*floorAO)*(1-0.6*patch))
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
                colors[i] = pack(base+(dropColor-base)*head.w*(1-0.7*t))
            }
        }
        let data = colors.withUnsafeBytes { Data($0) }
        return CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,
                       space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
    }
}
