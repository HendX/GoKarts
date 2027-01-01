import Optics
import Foundation
import simd
import RacingCore

// Each cross-section is a rounded rectangle or ellipse. Its centre, radii
// and rounding can change along the sweep to form compound curves.
struct Ring {
    let center: P
    let u,v,exponent: Float
    init(_ center: P,_ u: Float,_ v: Float,_ exponent: Float = 1) {
        self.center = center
        self.u = u
        self.v = v
        self.exponent = exponent
    }
}

enum GarmentMaterial: Float { case cloth = 5, leather = 6 }

let across = P(1,0,0), along = P(0,1,0)
let graphite = rgb(0x212731), alloy = rgb(0xb5c2cc), carbon = rgb(0x11141a)

// Precompute the common sections once. The signed power below still cuts
// exact zeros on axes, important for adjacent panel and sleeve seams.
private enum SectionSamples {
    static let circles: [[V]] = (0...64).map { n in
        (0..<n).map { unit(2*Float.pi*Float($0)/Float(n)) }
    }
}

extension Mesh {
    func shell(_ rings: [Ring],_ x: P,_ y: P,_ base: P,_ shine: Float = 0.4,
               _ count: Int = 24, garment: GarmentMaterial? = nil, tread: Bool = false, squash: Float = 0, followPath: Bool = false,
               twist: [Float]? = nil, creases: [Int:Float] = [:], relief: ((Int,V)->Float)? = nil,
               skin: ((Int,V)->P)? = nil, pattern: ((Int,Int)->P)? = nil) {
        var grid = [P](), normals = [P]()
        grid.reserveCapacity(rings.count*count)
        normals.reserveCapacity(rings.count*count)
        let axes = simd_float3x3(columns:(right,forward,up))*rotation
        func component(_ a: Float,_ power: Float) -> Float {
            if abs(a)<0.00001 { return 0 }
            return power == 1 ? a : copysignf(powf(abs(a),power),a)
        }
        let circle = count <= 64 ? SectionSamples.circles[count] : (0..<count).map { unit(2*Float.pi*Float($0)/Float(count)) }
        var arcs = [Float]()
        var sectionLength: Float = 0
        for j in rings.indices {
            let ring = rings[j]
            var u = x, v = y
            if garment != nil || tread {
                if j > 0 { sectionLength += distance(ring.center,rings[j-1].center) }
                arcs.append(sectionLength)
            }
            let segment = rings[min(j+1,rings.count-1)].center-rings[max(0,j-1)].center
            let tangent = (followPath || !creases.isEmpty) && length_squared(segment) > 1e-10 ? normalize(segment) : along
            if followPath {
                // Cut sleeve and trouser sections perpendicular to the bent limb.
                // Keep the longitudinal seam on the outer face as the joint turns.
                let reference = abs(dot(tangent,x)) > 0.96 ? y : x
                u = normalize(reference-tangent*dot(reference,tangent))
                v = normalize(cross(u,tangent))
                if let twist {
                    let a = twist[j]
                    (u,v) = (u*cos(a)+v*sin(a),v*cos(a)-u*sin(a))
                }
            }
            let fold = creases[j] ?? 0
            for d in circle {
                let a = ring.u*component(d.x,ring.exponent)
                let b = ring.v*component(d.y,ring.exponent)
                // A bias-cut fold climbs across the sleeve instead of circling it like a hoop.
                let offset = fold*(d.x*0.8+d.x*d.y*0.6)
                var point = ring.center+u*a+v*b+tangent*offset
                if let relief { point += (u*d.x+v*d.y)*relief(j,d) }
                if let skin { point += skin(j,d) }
                if tread && squash > 0 {
                    // Flatten the loaded contact patch and displace the lower
                    // sidewall outwards. Compute normals after deformation.
                    let side = Float(j)/Float(rings.count-1)*2-1
                    let deflection = clamp((-d.y-0.58)/0.42)
                    let axle = normalize(rings.last!.center-rings[0].center)
                    point += axle*(squash*0.48*side*deflection)
                    point.z = max(0,point.z-squash*deflection)
                }
                grid.append(point)
            }
        }
        for j in rings.indices {
            for i in 0..<count {
                let around = grid[j*count+(i+1)%count]-grid[j*count+(i+count-1)%count]
                let long = grid[min(rings.count-1,j+1)*count+i]-grid[max(0,j-1)*count+i]
                let n = cross(around,long)
                let sign: Float = dot(n,grid[j*count+i]-rings[j].center) < 0 ? -1 : 1
                normals.append(axes*(length_squared(n)>1e-16 ? normalize(n)*sign : up))
            }
        }
        var points = grid.map { Q(world($0),1) }
        var seamUV = [Float]()
        if garment != nil || tread {
            // The GPU projects xyz. Its fourth component can carry a pair of half
            // precision garment coordinates without widening every scenery vertex.
            func coordinates(_ u: Float,_ v: Float) -> Float {
                Float(bitPattern:UInt32(halfBits(u)) | UInt32(halfBits(v))<<16)
            }
            let circumference = 2*Float.pi*(rings[rings.count/2].u+rings[rings.count/2].v)/2
            for j in rings.indices {
                for i in 0..<count {
                    points[j*count+i].w = coordinates(Float(i)/Float(count)*circumference,arcs[j])
                }
                seamUV.append(coordinates(circumference,arcs[j]))
            }
        }
        func vert(_ n: Int,_ c: P) -> Vertex {
            Vertex(position:points[n],color:Q(c,garment?.rawValue ?? (tread ? 11 : 0)),normal:Q(normals[n],shine))
        }
        func emit(into output: inout [Vertex]) {
            for j in 0..<(rings.count-1) {
                for i in 0..<count {
                    let k = j*count+i, l = j*count+(i+1)%count
                    let color = pattern?(j,i) ?? base
                    let a = vert(k,color), d = vert(k+count,color)
                    var b = vert(l,color), c = vert(l+count,color)
                    if (garment != nil || tread) && i == count-1 {
                        b.position.w = seamUV[j]
                        c.position.w = seamUV[j+1]
                    }
                    output.append(a); output.append(b); output.append(c)
                    output.append(c); output.append(d); output.append(a)
                }
            }
        }
        emit(into:&vertices)
        for j in [0,rings.count-1] {
            for i in 0..<count {
                tri(rings[j].center,grid[j*count+i],grid[j*count+(i+1)%count],base*0.82)
            }
        }
    }

    func mould(_ c: P,_ size: P,_ color: P,_ radius: Float = 0.42,_ shine: Float = 0.42) {
        let z = size.z*0.5, x = size.x*0.5, y = size.y*0.5
        let bevel = min(x,y,z)*0.32
        let a = c-up*z, b = c+up*z
        shell([Ring(a,x-bevel,y-bevel,radius),Ring(a+up*bevel*0.45,x-bevel*0.17,y-bevel*0.17,radius),
               Ring(a+up*bevel,x,y,radius),Ring(b-up*bevel,x,y,radius),
               Ring(b-up*bevel*0.45,x-bevel*0.17,y-bevel*0.17,radius),Ring(b,x-bevel,y-bevel,radius)],
              across,along,color,shine,16)
    }

    func pipe(_ path: [P],_ radius: Float,_ color: P) {
        for i in 1..<path.count {
            tube(path[i-1],path[i],radius,color,10)
            if i<path.count-1 { oval(path[i],P(repeating:radius),color,8,rings:5) }
        }
    }

    func slick(_ hub: P,_ axle: P,_ tangent: P,_ half: Float,_ radius: Float,_ paint: P,_ travel: Float,
               highlight: TyreHighlight? = nil, hireRim: Bool = false, squash: Float = 0, speed: Float = 0) {
        let profile: [(Float,Float)] = [(-1,0.51),(-1.025,0.75),(-0.985,0.9),(-0.89,0.969),
            (-0.74,0.993),(0,1),(0.74,0.993),(0.89,0.969),(0.985,0.90),(1.025,0.75),
            (1.01,0.675),(0.99,0.64),(0.99,0.54),(0.93,0.52)]
        let rings = profile.map { t,r in Ring(hub+axle*half*t,r*radius,r*radius) }
        shell(rings,tangent,up,carbon,0.135,40,tread:true,squash:squash,pattern: { j,_ in
            let rubber = (4...5).contains(j) ? rgb(0x272932) : rgb(0x16191d)
            if let highlight {
                let light = highlight.pigment
                let strength = highlight.strength
                if j == 3 || j == 6 || j == 10 { return light*(0.62+0.72*strength) }
                if j == 4 || j == 5 { return rubber+light*(strength*0.56) }
                return rubber+light*(strength*0.19)
            }
            if j == 10 && !hireRim { return paint*0.85 }
            return rubber
        })
        let face = hub+axle*half
        if hireRim {
            // The period photos show a shallow dished silver wheel around a dark axle nut.
            let back = Ring(face-axle*0.017,radius*0.53,radius*0.53)
            let lip = Ring(face+axle*0.004,radius*0.54,radius*0.54)
            let dish = Ring(face-axle*0.005,radius*0.38,radius*0.38)
            let boss = Ring(face+axle*0.001,radius*0.17,radius*0.17)
            shell([back,lip,dish,boss],tangent,up,alloy,0.64,20)
            tube(face,face+axle*0.011,radius*0.12,graphite,6)
            return
        }
        // Rolled rim bead, inset wheel well and a small valve indexed to
        // actual wheel travel. Leave the historical hire wheel untouched.
        if radius < 0.20 {
            let lip = [(Float(-0.010),Float(0.535)),(0.002,0.545),(0.005,0.53),(0.005,0.496),(-0.006,0.475)]
            shell(lip.map { Ring(face+axle*$0.0,radius*$0.1,radius*$0.1) },tangent,up,alloy,0.68,32)
            let angle = travel/radius+Float.pi/6
            let valve = face+(tangent*sin(angle)+up*cos(angle))*radius*0.42
            tube(valve,valve+axle*0.013,0.004,rubber,6)
        }
        tube(face-axle*0.012,face,radius*0.52,alloy,32,material:12)
        let hubFirst = vertices.count
        tube(face,face+axle*0.003,radius*0.47,carbon,28)
        let blur = clamp(abs(speed)/(radius*105))
        if blur > 0.01 {
            let phase = travel/radius
            let u = normalize(world(hub+tangent)-world(hub))
            let v = normalize(world(hub+up)-world(hub))
            let center = world(face)
            for index in hubFirst..<vertices.count {
                let p = vertices[index].position
                let d = (P(p.x,p.y,p.z)-center)/radius
                let t = V(dot(d,v),dot(d,u))
                let q = V(dot(t,unit(phase)),dot(t,unit(phase+Float.pi/2)))
                vertices[index].position.w = Float(bitPattern:UInt32(halfBits(q.x)) | UInt32(halfBits(q.y))<<16)
                vertices[index].normal = Q(blur,0,0,0)
                vertices[index].color.w = 21
            }
        }
        for spoke in 0..<6 {
            let phi = travel/radius + Float(spoke)*Float.pi/3
            let arm = (tangent*sin(phi)+up*cos(phi))*radius
            let root = face+axle*0.009
            let spokeColor = steel+(graphite-steel)*(0.60*blur)
            tube(root+arm*0.13,root+arm*0.46,radius*0.04,spokeColor,6,material:17)
            if spoke.isMultiple(of:2) {
                let nut = root+arm*0.24
                tube(nut,nut+axle*0.012,0.0068,alloy,6,material:12)
            }
        }
        tube(face,face+axle*0.022,radius*0.18,steel,12,material:12)
        tube(face+axle*0.022,face+axle*0.026,radius*0.11,graphite,6)
    }

    /// Sweep the vinyl boundaries as part of the skin. The creases and
    /// graphics share vertices, including where the pod tapers into its nose.
    func paintedPanel(_ rings: [Ring],_ u: P,_ v: P,_ paint: P,mirror: Bool = false,wrap: KartVinyl = .classic) {
        let axes = simd_float3x3(columns:(right,forward,up))*rotation
        var rows = [[Vertex]]()
        var bandColors = [P]()
        for (j,ring) in rings.enumerated() {
            let t = Float(j)/Float(rings.count-1)
            let sweep = 0.27 + 0.76*t*t*(3-2*t)
            var cuts: [(Float,P)] = [(0,paint),(sweep,white),(sweep+0.08,graphite),
                                     (sweep+0.115,white),(sweep+0.30,paint)]
            if mirror {
                cuts += [(.pi-sweep-0.30,white),(.pi-sweep-0.115,graphite),
                         (.pi-sweep-0.08,white),(.pi-sweep,paint)]
            } else {
                cuts += [(1.71,graphite),(2.17,paint)]
            }
            cuts += [(.pi,carbon),(2 * .pi-0.22,graphite),(2 * .pi,paint)]
            var row = [Vertex]()
            func component(_ f: Float) -> Float { abs(f)<0.00001 ? 0 : copysignf(powf(abs(f),ring.exponent),f) }
            func point(_ r: Ring,_ d: V) -> P {
                r.center+u*(r.u*component(d.x))+v*(r.v*component(d.y))
            }
            for k in 0..<cuts.count-1 {
                // Fixed samples per band preserve connectivity along the loft.
                let count = cuts[k+1].0 > .pi+0.1 && cuts[k].0 <= .pi ? 14 : 5
                for i in 0..<count {
                    let a = lerp(cuts[k].0,cuts[k+1].0,Float(i)/Float(count))
                    let d = unit(a), surface = point(ring,d)
                    let tangent = point(ring,unit(a+0.01))-point(ring,unit(a-0.01))
                    let long = point(rings[min(j+1,rings.count-1)],d)-point(rings[max(0,j-1)],d)
                    let raw = cross(tangent,long)
                    let n = normalize(raw)*(dot(raw,surface-ring.center)<0 ? Float(-1) : 1)
                    row.append(Vertex(position:Q(world(surface),1),color:.zero,normal:Q(axes*n,wrap.finish?.shine ?? 0.76)))
                    if j == 0 { bandColors.append(cuts[k].1) }
                }
            }
            rows.append(row)
        }
        let wrapStart = vertices.count
        for j in 1..<rows.count {
            for i in bandColors.indices {
                let k = (i+1)%bandColors.count
                let tint = Q(bandColors[i],0)
                for var vert in [rows[j-1][i],rows[j-1][k],rows[j][k],rows[j][k],rows[j][i],rows[j-1][i]] {
                    vert.color = tint
                    vertices.append(vert)
                }
            }
        }
        printVinyl(from:wrapStart,wrap:wrap,paint:paint,excluding:[carbon])
        for j in [0,rows.count-1] {
            let center = Vertex(position:Q(world(rings[j].center),1),color:Q(graphite,0))
            for i in bandColors.indices {
                var a = rows[j][i], b = rows[j][(i+1)%bandColors.count]
                a.color = center.color
                b.color = center.color
                vertices.append(contentsOf:[center,a,b])
            }
        }
    }

    func panelFastener(_ base: P,normal: P) {
        let tip = base+normal*0.0035
        tube(base,tip,0.0095,graphite,12)
        tube(tip,tip+normal*0.002,0.007,alloy,12)
        tube(tip+normal*0.002,tip+normal*0.0023,0.0028,carbon,6)
    }

    func sidePod(_ side: Float,_ paint: P,wrap: KartVinyl = .classic,vehicle: Vehicle = .electric) {
        // Competition pods taper inboard at the rear, exposing the axle and wheels.
        if vehicle == .two {
            let profile: [(Float,Float,Float,Float,Float)] = [
                (-0.32,0.49,0.15,0.072,0.044),(-0.26,0.52,0.16,0.125,0.078),
                (-0.12,0.54,0.17,0.16,0.099),(0.09,0.54,0.18,0.161,0.11),
                (0.19,0.53,0.173,0.15,0.10),(0.29,0.49,0.14,0.10,0.057),
                (0.315,0.47,0.13,0.072,0.035)]
            let pod = profile.map { Ring(P(side*$0.1,$0.0,$0.2),$0.3,$0.4,0.63) }
            paintedPanel(pod,across*side,up,paint,wrap:wrap)
            for y: Float in [-0.12,0.09] { panelFastener(P(side*0.70,y,0.18),normal:across*side) }
            pipe([P(side*0.32,-0.25,0.1),P(side*0.50,-0.22,0.1),P(side*0.54,0.23,0.1),P(side*0.32,0.26,0.1)],0.015,steel)
            return
        }
        let sections: [(Float,Float,Float,Float,Float)] =
            [(-0.351,0.543,0.164,0.109,0.063),(-0.33,0.545,0.17,0.141,0.089),
             (-0.245,0.55,0.179,0.16,0.111),(-0.15,0.55,0.18,0.16,0.114),
             (0.13,0.535,0.176,0.164,0.109),(0.267,0.525,0.168,0.152,0.093),
             (0.322,0.51,0.152,0.127,0.071),(0.34,0.506,0.15,0.093,0.052)]
        let rings = sections.map { Ring(P(side*$0.1,$0.0,$0.2),$0.3,$0.4,0.48) }
        paintedPanel(rings,across*side,up,paint,wrap:wrap)
        for y: Float in [-0.20,0.075] {
            panelFastener(P(side*(y<0 ? 0.708 : 0.700),y,0.193),normal:across*side)
        }
        if vehicle == .four || vehicle == .rt8 {
            // Replaceable wraparound rub rail with captive end fixings.
            let z: Float = vehicle == .rt8 ? 0.128 : 0.15
            let rail = [P(side*0.61,-0.35,z),P(side*0.682,-0.27,z),P(side*0.705,-0.15,z),
                        P(side*0.695,0.13,z),P(side*0.66,0.26,z),P(side*0.60,0.32,z)]
            shell(rail.map { Ring($0,0.017,0.035,0.54) },across*side,up,rubber,0.23,16)
            for pt in rail[2...3] { panelFastener(pt+across*side*0.017,normal:across*side) }
            return
        }
        // Slotted, recessed rub plate on the outer flank.
        let inset = P(side*0.706,-0.108,0.173)
        mould(inset,P(0.014,0.158,0.040),carbon,0.65,0.18)
        for i in 0..<3 {
            let y = -0.165+Float(i)*0.038
            tube(P(side*0.715,y,0.163),P(side*0.715,y+0.017,0.182),0.003,graphite,6)
        }
    }

    func bumpers(_ paint: P,_ braking: Bool,number: Int,wrap: KartVinyl = .classic) {
        // Wrap the bumper around the rear tyres, with separate inserts,
        // brackets, reflectors and an inset central number board.
        for s: Float in [-1,1] {
            pipe([P(0.305*s,-0.52,0.13),P(0.305*s,-0.77,0.13),P(0.42*s,-0.8,0.18)],0.022,steel)
            let path: [(Float,Float,Float,Float,Float)] = [
                (0,-0.819,0.146,0.056,0.071),(0.18,-0.817,0.146,0.06,0.072),
                (0.24,-0.818,0.136,0.06,0.058),(0.363,-0.82,0.142,0.062,0.067),
                (0.5,-0.81,0.158,0.062,0.083),(0.58,-0.786,0.17,0.059,0.092),
                (0.656,-0.749,0.174,0.053,0.088),(0.697,-0.701,0.17,0.04,0.067),
                (0.704,-0.67,0.17,0.02,0.04)]
            let rear = path.map { Ring(P($0.0*s,$0.1,$0.2),$0.3,$0.4,0.52) }
            let rearStart = vertices.count
            shell(rear,along,up,graphite,0.28,24,pattern: { j,i in
                if (11...13).contains(i) && j>0 && j<7 { return paint }
                return i>15 ? carbon : graphite
            })
            printVinyl(from:rearStart,wrap:wrap,paint:paint,excluding:[carbon,graphite,graphite*0.82])
            mould(P(0.522*s,-0.87,0.191),P(0.129,0.025,0.045),carbon)
            for j in -3...3 {
                let x = (0.518+Float(j)*0.015)*s
                tube(P(x,-0.88,0.192),P(x,-0.885,0.192),0.008,braking ? rgb(0xff4631) : rgb(0x8b1c21),8,material:braking ? 24 : 0)
            }
            let nose = [Ring(P(0,0.829,0.172),0.146,0.116,0.68),
                        Ring(P(s*0.238,0.822,0.173),0.147,0.114,0.68),
                        Ring(P(s*0.468,0.796,0.165),0.135,0.096,0.65),
                        Ring(P(s*0.595,0.767,0.163),0.112,0.09,0.7),
                        Ring(P(s*0.659,0.736,0.161),0.065,0.066,0.75),
                        Ring(P(s*0.671,0.727,0.159),0.03,0.04)]
            paintedPanel(nose,along,up,paint,wrap:wrap)

        }
        mould(P(0,-0.877,0.211),P(0.315,0.057,0.232),carbon,0.4)
        mould(P(0,-0.906,0.213),P(0.284,0.023,0.198),wrap.board?.base ?? rgb(0xffdf46),0.32)
        word(String(number),P(0,-0.919,0.203),0.138,wrap.board?.digits ?? carbon)
        for x: Float in [-0.12,0.12] {
            tube(P(x,-0.917,0.285),P(x,-0.923,0.285),0.009,steel,8)
        }
    }
}

extension Mesh {
    func powerUnit(_ vehicle: Vehicle) {
        if vehicle == .electric {
            // Sealed battery enclosure and controller cooling jacket. The
            // separately retained lid and cast ribs read at chase distance.
            mould(P(0,-0.547,0.265),P(0.83,0.284,0.222),rgb(0x303940),0.47,0.34)
            mould(P(0,-0.547,0.374),P(0.835,0.287,0.036),carbon,0.45,0.24)
            mould(P(0,-0.547,0.388),P(0.813,0.269,0.032),graphite,0.47,0.43)
            for i in -5...5 {
                let x = Float(i)*0.036
                let span = 0.095-abs(x)*0.11
                shell([Ring(P(x,-0.54-span,0.403),0.003,0.004),
                       Ring(P(x,-0.54-span+0.012,0.408),0.005,0.009,0.51),
                       Ring(P(x,-0.54+span,0.408),0.005,0.009,0.51)],across,up,steel,0.49,8)
            }
            for s: Float in [-1,1] {
                for y: Float in [-0.647,-0.452] { panelFastener(P(s*0.346,y,0.404),normal:up) }
                let cable = [P(0.31*s,-0.435,0.315),P(0.337*s,-0.413,0.348),
                             P(0.354*s,-0.371,0.358),P(0.368*s,-0.329,0.339),P(0.37*s,-0.17,0.26)]
                pipe(cable,0.010,rgb(0xd97a32))
                tube(cable[0],cable[0]+along*0.023,0.021,carbon,12,end:0.016)
            }
            let rear = P(0,-0.696,0.33)
            mould(rear,P(0.48,0.026,0.031),carbon,0.55)
            for i in -7...7 {
                let x = Float(i)*0.028
                box(rear+P(x,-0.015,0),P(0.022,0.006,0.012),rgb(0x69bfc2))
            }
            return
        }
        let two = vehicle == .two
        let engine = P(0.356,-0.365,0.305)
        mould(engine-up*0.043,P(0.21,0.31,0.165),alloy)
        // Finned cylinder block, cast cover, plug and ignition lead.
        let axis = normalize(P(0.08,-0.26,1))
        for i in 0..<8 {
            let start = engine+axis*(Float(i)*0.014)
            tube(start,start+axis*0.013,0.075,graphite,16)
            tube(start,start+axis*0.006,0.096,alloy,20)
        }
        let cap = engine+axis*0.11
        tube(cap,cap+axis*0.043,0.093,two ? cyan : red,24,end:0.078)
        tube(cap+axis*0.043,cap+axis*0.073,0.023,carbon)
        for i in 0..<4 {
            let angle = Float(i)*1.5708
            let p = cap+P(0.06*cos(angle),0.06*sin(angle),0.039)
            tube(p,p+up*0.012,0.009,steel,6)
        }
        pipe([cap+axis*0.07,cap+P(0,-0.041,0.101),cap+P(-0.064,-0.037,0.102),
              cap+P(-0.089,0.017,0.063),engine+P(-0.094,0.077,-0.01)],0.009,carbon)
        mould(P(0.361,-0.105,0.306),P(0.222,0.184,0.161),graphite,0.72)
        let exhaust = P(0,-0.603,0.327)
        pipe([engine,engine+P(-0.026,-0.18,0.023),exhaust+across*0.237],0.033,rgb(0xa07a59))
        let sizes: [(Float,Float)] = [(-0.43,0.033),(-0.37,0.036),(-0.33,0.062),
                                      (-0.304,0.065),(0.09,0.065),(0.14,0.062),(0.26,0.032)]
        shell(sizes.map { Ring(exhaust+across*$0.0,$0.1,$0.1) },along,up,rgb(0x5a606b),0.93)
        for x: Float in [-0.269,0.052] {
            tube(exhaust+across*x,exhaust+across*(x+0.021),0.068,alloy,24)
            tube(P(x,-0.604,0.26),P(x,-0.54,0.152),0.012,steel)
        }
        let outlet = P(-0.432,-0.697,0.337)
        tube(exhaust-across*0.393,outlet,0.038,steel,18)
        tube(outlet,outlet-along*0.009,0.03,carbon,18)
        rearBrakeDisc()
    }

    func rearBrakeDisc() {
        ventilatedBrake()
    }

    func helmet(_ paint: P, scale: Float,primary: P = rgb(0xf4f6fc), tint: VisorTint = .smoke, graphic: HelmetGraphic = .classic, style: HelmetShell = .club) {
        let profile: [(Float,Float,Float,Float)] = [
            (-0.168,0.113,0.149,0.046),(-0.157,0.136,0.182,0.039),
            (-0.147,0.141,0.193,0.032),(-0.132,0.147,0.199,0.027),
            (-0.106,0.161,0.207,0.017),(-0.077,0.17,0.208,0.006),
            (-0.059,0.176,0.206,0.002),(-0.041,0.179,0.207,0),
            (-0.021,0.18,0.21,0),(0.023,0.179,0.211,0),
            (0.042,0.177,0.208,0),(0.062,0.172,0.199,0),
            (0.08,0.165,0.19,0),(0.099,0.156,0.181,0),
            (0.119,0.143,0.161,0),(0.14,0.123,0.139,0),
            (0.157,0.10,0.11,0),(0.171,0.071,0.082,0),
            (0.18,0.041,0.048,0),(0.183,0.011,0.011,0)]
        // Keep the neck opening and visor pivots registered to the same rig.
        let rings = profile.map { section -> Ring in
            var (z,x,y,centre) = section
            let crown = clamp((z-0.062)/0.12)
            let chin = clamp((-z-0.06)/0.065)
            switch style {
            case .club: break
            case .aero:
                let tail = max(0,1-abs(z-0.099)/0.052)*0.032
                centre -= tail
                y += tail
                z -= crown*0.012
            case .touring:
                x *= 1+crown*0.11
                z += crown*0.013
                centre -= chin*0.012
            case .sprint:
                x *= 1-chin*0.09
                centre += chin*0.016
                y += chin*0.013
                z -= crown*crown*0.017
            }
            return Ring(P(0,centre,z)*scale,x*scale,y*scale)
        }
        let visor = tint.lens
        let shellStart = vertices.count
        shell(rings,across,along,white,0.8,64,pattern: { j,i in
            let distance = min(abs(Float(i)-47.5),abs(Float(i)-15.5))
            if j<2 { return carbon }
            if (6...10).contains(j) && (1...30).contains(i) { return rgb(0x090d10) }
            if (1...30).contains(i) && (j == 5 || j == 11) { return carbon }
            if style == .aero && j == 13 && i >= 32 { return carbon }
            if style == .sprint && (3...4).contains(j) && (13...18).contains(i) && i%2 == 0 { return graphite }
            switch graphic {
            case .falcon:
                return j >= 14 && distance < 4 ? paint : primary
            case .halo:
                if j >= 15 || j == 3 { return white }
                if j == 11 || j == 14 { return carbon }
                return j >= 12 || j < 5 ? paint : primary
            case .comet:
                if distance < 4 && j >= 12 { return white }
                return distance < 6 ? paint : primary
            case .rally:
                if distance < 2 { return paint }
                if distance < 3 || j == 4 { return white }
                if distance < 5 || j < 4 { return carbon }
                return primary
            case .solid: return primary
            case .check: return (3...12).contains(j) && (i/4+j/2)%2 == 0 ? paint : primary
            case .twin: return (2...5).contains(distance) || j == 3 ? paint : primary
            case .classic: break
            }
            if distance<2 { return carbon }
            if distance<3 || j==4 || j==10 { return paint }
            if j==5 || j==9 { return graphite }
            if (6...8).contains(j) { return paint }
            if j<4 { return graphite }
            return primary
        })
        if let sweep = graphic.sweep(primary:primary,paint:paint) {
            // Each shell quad is two triangles. Clip the sweeps in ring space,
            // retaining surface normals and keeping clear of the visor gasket.
            let ink = sweep.inks, cuts = sweep.cuts
            let source = Array(vertices[shellStart...])
            vertices.removeSubrange(shellStart...)
            let corners = [(0,0),(1,0),(1,1),(1,1),(0,1),(0,0)]
            for n in stride(from:0,to:source.count,by:3) {
                let j = n/384, i = (n/6)%64
                if j < 2 || j >= sweep.limit || ((1...30).contains(i) && j >= 5 && j <= 11)
                    || (style == .sprint && j <= 4 && (13...18).contains(i)) {
                    vertices.append(contentsOf:source[n...n+2])
                    continue
                }
                var poly = [VinylPoint]()
                for k in n...n+2 {
                    let (x,y) = corners[k%6]
                    let side = Float(min(abs(i+x-48),abs(i+x-16)))
                    let u = sweep.coordinate(Float(j+y),side)
                    poly.append(VinylPoint(v:source[k],uv:V(u,0)))
                }
                for b in ink.indices {
                    let (face,rest) = b < cuts.count ? partition(poly,0,cuts[b]) : (poly,[])
                    if face.count >= 3 {
                        for tri in 2..<face.count {
                            for index in [0,tri-1,tri] {
                                var vertex = face[index].v
                                vertex.color = Q(ink[b],0)
                                vertices.append(vertex)
                            }
                        }
                    }
                    poly = rest
                    if poly.isEmpty { break }
                }
            }
        }
        // Build the inlet lips and extraction slots on the actual shell.
        // A fixed rear vent position disappears into the long Aero tail.
        func surface(_ j: Int, _ index: Int, _ rise: Float) -> P {
            let r = rings[j], d = unit(Float(index)*Float.pi/32)
            return r.center + P(d.x*(r.u+rise*scale),d.y*(r.v+rise*scale),0)
        }
        // Moulded shield over the rubber opening. The top edge drops at
        // the pivots, while the lower edge rises to clear the cheek pieces.
        // Follow each shell loft instead of intersecting a generic sphere.
        let axes = simd_float3x3(columns:(right,forward,up))*rotation
        let brow = style == .touring ? Float(0.006) : 0.002
        let bow: Float = style == .sprint ? 0.012 : 0.008
        func shield(_ i: Int) -> [Vertex] {
            let theta = Float(i)*Float.pi/32
            let arc = unit(theta), nearPin = pow(abs(arc.x),6)
            let depth = 0.004 + bow*arc.y*arc.y
            var column = [Vertex]()
            for j in 6...11 {
                let t = Float(j-6)/5
                let rise = depth + 0.003*sin(t*Float.pi)
                let cheek = 0.029*nearPin*(1-2*t)
                let lower = style == .aero ? -0.006*arc.y*arc.y*(1-t) : 0
                let point = surface(j,i,rise) + up*((cheek+lower-brow*t)*scale)
                let normal = normalize(P(arc.x,arc.y*0.87,(t-0.5)*0.45))
                column.append(Vertex(position:Q(world(point),1),color:Q(visor,20),normal:Q(axes*normal,0.96)))
            }
            return column
        }
        var edge = shield(1)
        for i in 1...30 {
            let next = shield(i+1)
            for j in 0..<5 {
                let a = edge[j], b = next[j], c = next[j+1], d = edge[j+1]
                vertices.append(contentsOf:[a,b,c,c,d,a])
            }
            // The rolled lip closes the physical gap around the opening.
            for j in [0,5] {
                let rim = j == 0 ? carbon : graphite
                let a = edge[j], b = next[j]
                let c = surface(j+6,i+1,0.0005), d = surface(j+6,i,0.0005)
                let v = Vertex(position:Q(world(c),1),color:Q(rim,0))
                let w = Vertex(position:Q(world(d),1),color:Q(rim,0))
                let x = Vertex(position:a.position,color:Q(rim,0))
                let y = Vertex(position:b.position,color:Q(rim,0))
                vertices.append(contentsOf:[x,y,v,v,w,x])
            }
            if i == 1 || i == 30 {
                let end = i == 1 ? edge : next
                let index = i == 1 ? 1 : 31
                for j in 0..<5 {
                    let a = Vertex(position:end[j].position,color:Q(carbon,0))
                    let b = Vertex(position:end[j+1].position,color:Q(carbon,0))
                    let c = Vertex(position:Q(world(surface(j+7,index,0)),1),color:Q(carbon,0))
                    let d = Vertex(position:Q(world(surface(j+6,index,0)),1),color:Q(carbon,0))
                    vertices.append(contentsOf:[a,b,c,c,d,a])
                }
            }
            edge = next
        }
        // Captive tear-off pins sit outside the field of view.
        for i in [5,27] {
            let ray = unit(Float(i)*Float.pi/32)
            let base = surface(9,i,0.006+bow*ray.y*ray.y)
            let axis = P(ray.x,ray.y,0)*scale
            tube(base,base+axis*0.005,0.009*scale,carbon,12)
            tube(base+axis*0.005,base+axis*0.007,0.005*scale,alloy,12)
        }
        func vent(_ j: Int,_ start: Int,_ count: Int) {
            for i in start..<(start+count) {
                let a = surface(j,i,0.001), b = surface(j,i+1,0.001)
                let c = surface(j+1,i+1,0.001), d = surface(j+1,i,0.001)
                let l = surface(j+1,i,0.007), r = surface(j+1,i+1,0.007)
                quad(a,b,c,d,rgb(0x090c10))
                quad(d,c,r,l,graphite)
                quad(l,r,c+up*0.005*scale,d+up*0.005*scale,carbon)
                if i == start { tri(a,d,l,graphite) }
                if i == start+count-1 { tri(b,r,c,graphite) }
            }
        }
        for side: Float in [-1,1] {
            let pin = P(side*0.178,0,0.012)*scale
            let axis = across*side*scale
            tube(pin,pin+axis*0.008,0.029*scale,carbon,18)
            tube(pin+axis*0.008,pin+axis*0.010,0.016*scale,alloy,12)
            tube(pin+axis*0.010,pin+axis*0.011,0.008*scale,graphite,6)
            let n = side > 0 ? 1 : -1
            vent(3,16+n*2-1,2)
            vent(12,48+n*4-2,4)
            if style == .sprint || style == .aero { vent(13,16+n*4-1,2) }
        }
    }

    func seat() {
        let sections: [(Float,Float,Float,Float)] = [
            (0.168,-0.057,0.158,0.235),(0.21,-0.075,0.205,0.261),
            (0.295,-0.127,0.237,0.23),(0.39,-0.167,0.235,0.19),
            (0.478,-0.224,0.21,0.13),(0.497,-0.243,0.196,0.104)]
        let rings = sections.map { Ring(P(0,$0.1,$0.0),$0.2,$0.3,0.72) }
        shell(rings,across,along,carbon,0.31,32,garment:.cloth,pattern: { j,i in
            j==4 ? graphite : (i==19 || i==28 ? rgb(0x363c48) : carbon)
        })
        for s: Float in [-1,1] {
            tube(P(0.29*s,-0.46,0.144),P(0.18*s,-0.315,0.43),0.012,alloy)
            let stud = P(0.172*s,-0.314,0.43)
            tube(stud,stud-along*0.016,0.017,steel,8)
        }
    }
}

extension Mesh {
    func rt8Bodywork() {
        let blue = rgb(0x257fae), scarlet = rgb(0xc23e32)
        for s: Float in [-1,1] {
            let pod = [Ring(P(s*0.50,-0.64,0.25),0.12,0.08),
                       Ring(P(s*0.53,-0.50,0.26),0.15,0.13,0.62),
                       Ring(P(s*0.54,-0.23,0.25),0.15,0.108,0.62),
                       Ring(P(s*0.52,0.22,0.215),0.151,0.095,0.62),
                       Ring(P(s*0.48,0.53,0.211),0.14,0.084,0.62),
                       Ring(P(s*0.41,0.77,0.208),0.112,0.067)]
            paintedPanel(pod,across*s,up,blue)
            pipe([P(s*0.61,-0.79,0.115),P(s*0.70,-0.69,0.12),P(s*0.716,-0.48,0.12),
                  P(s*0.712,0.43,0.12),P(s*0.687,0.68,0.12),P(s*0.57,0.83,0.12),
                  P(s*0.35,0.91,0.12),P(0,0.934,0.12)],0.046,carbon)
            tube(P(s*0.15,-0.44,0.165),P(s*0.15,0.08,0.165),0.019,alloy,8)
        }
        if let guardMesh = PaddockMeshes.rt8Guard {
            appendRigidBody(guardMesh)
        } else {
            for s: Float in [-1,1] {
                tube(P(s*0.29,-0.72,0.24),P(s*0.24,-0.51,1.01),0.022,graphite,10)
            }
            pipe([P(-0.30,-0.37,0.24),P(-0.262,-0.48,0.94),P(-0.217,-0.51,1.075),
                  P(-0.14,-0.515,1.112),P(0.14,-0.515,1.112),P(0.217,-0.51,1.075),
                  P(0.262,-0.48,0.94),P(0.30,-0.37,0.24)],0.027,graphite)
        }
        let fairing = [Ring(P(0,0.43,0.39),0.14,0.068,0.63),Ring(P(0,0.53,0.37),0.16,0.065,0.65),
                       Ring(P(0,0.79,0.26),0.14,0.062,0.62),Ring(P(0,0.87,0.207),0.123,0.046)]
        shell(fairing,across,up,white,0.6,pattern: { j,i in
            if i > 12 { return graphite }
            if i < 4 || i > 8 { return j == 0 ? scarlet : blue }
            return white
        })
    }

    // Four webbing straps meet at the buckle on the seated driver's lap.
    func rt8Harness() {
        let buckle = P(0,0.19,0.09)
        for s: Float in [-1,1] {
            let shoulder = P(s*0.115,0.035,0.385)
            let chest = P(s*0.111,0.144,0.29), anchor = P(s*0.192,0.018,0.055)
            let band = P(0.019,0,0)
            quad(shoulder-band,shoulder+band,chest+band,chest-band,carbon)
            quad(chest-band,chest+band,buckle+band,buckle-band,graphite)
            let strap = up*0.019
            quad(anchor-strap,anchor+strap,buckle+strap,buckle-strap,carbon)
            box(chest+up*0.007,P(0.045,0.018,0.032),alloy)
        }
        mould(buckle,P(0.065,0.035,0.054),rgb(0xaf392d))
    }
}

// Cut the same vector art through every paintable panel in kart space.
// Clipping the existing triangles keeps colour edges sharp at any zoom and
// avoids a texture fetch. The shell cache retains the tessellated result.
extension KartVinyl {
    struct Artwork {
        let axis: P
        let pitch: Float
        let ends: [Float]
        let inks: [P]
        let checks: Bool
        // Mirror across the chassis centreline before clipping the colour bands.
        var fold: Float = 0
        var diamond = false
        // Lateral breaks in metres. Each slope change is cut into the
        // panel before projecting so a dart keeps its point across seams.
        var darts: [(Float,Float)] = []
        func coordinate(_ uv: V) -> Float {
            let side = abs(uv.y)
            var u = (diamond ? abs(uv.x) : uv.x) + side*fold
            for (edge,slope) in darts { u += max(0,side-edge)*slope }
            return u
        }
        func ink(_ index: Int, _ row: Int) -> P {
            if checks && index < 2 { return inks[(index + (row & 1)) % 2] }
            return inks[index]
        }
        func sample(_ p: P) -> P {
            let u = coordinate(V(dot(axis,p)/pitch,p.x))
            let index = ends.firstIndex { u-floor(u) < $0 } ?? ends.count
            return ink(index,Int(floor(p.y/0.11)))
        }
    }
    func artwork(_ base: P) -> Artwork {
        let dark = contrast, light = accent
        func bars(_ axis: P,_ pitch: Float,_ ends: [Float],_ inks: [P]) -> Artwork {
            Artwork(axis:axis,pitch:pitch,ends:ends,inks:inks,checks:false)
        }
        switch style {
        case .talon:
            // Three swept feathers climbing out over the front guards.
            return Artwork(axis:P(0,1,0.42),pitch:0.91,ends:[0.17,0.21,0.42,0.455,0.53,0.57,0.61,0.63],
                inks:[dark,light,base,dark,base,light,base,light,dark],checks:false,fold:1.55,
                darts:[(0.29,-2.7),(0.38,3.25)])
        case .prism:
            return Artwork(axis:P(0,1,0.12),pitch:0.69,ends:[0.26,0.32,0.53,0.71,0.74],
                inks:[base,light,dark,dark*0.54+base*0.46,light,base],checks:false,fold:1.85,diamond:true,
                darts:[(0.23,-3.7),(0.43,3.7)])
        case .flash:
            return Artwork(axis:P(0,-1,1.5),pitch:1.14,ends:[0.14,0.19,0.25,0.47,0.56,0.59],
                inks:[base,dark,base,dark,light,dark,base],checks:false,fold:1.64,
                darts:[(0.33,-5.2),(0.395,5.65)])
        case .crest:
            // A centre spine opens into twin coach lines around each pod.
            return Artwork(axis:P(0,1,-1),pitch:1.65,ends:[0.095,0.12,0.185,0.215,0.34,0.38,0.41,0.43],
                inks:[base,light,rgb(0xffad32),light,dark,light,base,light,base],checks:false,fold:-0.34,diamond:true,
                darts:[(0.31,1.22)])
        case .classic: return bars(P(1,0,0.53),0.51,[0.46,0.51,0.69,0.74],[base,light,dark,light,base])
        case .stealth: return bars(P(1,-0.67,1),0.67,[0.5,0.52,0.59,0.81],[dark,light,dark,base,dark])
        case .chequer: return Artwork(axis:P(1,0.22,0.85),pitch:0.23,ends:[0.47,0.94],inks:[base,dark,light],checks:true)
        case .sunset: return bars(P(1,0.65,0.68),0.78,[0.20,0.27,0.36,0.39,0.45,0.47,0.50],
                                 [dark,light,rgb(0xffbe42),dark,light,dark,light,base])
        case .apex: return bars(P(1,1.32,0.62),0.74,[0.13,0.16,0.34,0.38,0.87],[light,dark,base,light,dark,base])
        case .coast: return bars(P(-0.43,1,1.7),0.88,[0.43,0.49,0.52,0.55,0.73],[base,light,base,light,dark,base])
        case .pulse: return bars(P(1,-1.8,0.8),0.57,[0.11,0.14,0.20,0.24,0.28,0.38],[dark,base,dark,base,dark,light,base])
        case .sprint: return bars(P(1,0.18,-1.1),0.65,[0.31,0.43,0.49,0.61,0.65],[base,dark,light,dark,light,base])
        }
    }
}

private func partition(_ poly: [VinylPoint],_ axis: Int,_ cut: Float) -> ([VinylPoint],[VinylPoint]) {
    var low = [VinylPoint](), high = [VinylPoint]()
    guard var a = poly.last else { return (low,high) }
    for b in poly {
        if (a.uv[axis] < cut) != (b.uv[axis] < cut) {
            let p = a.split(to:b,axis:axis,at:cut)
            low.append(p); high.append(p)
        }
        if b.uv[axis] < cut { low.append(b) } else { high.append(b) }
        a = b
    }
    return (low,high)
}

private struct VinylPoint {
    var v: Vertex
    var uv: V
    func split(to b: Self,axis: Int,at cut: Float) -> Self {
        let t = (cut-uv[axis])/(b.uv[axis]-uv[axis])
        var point = self
        point.v.position += (b.v.position-v.position)*t
        point.v.normal += (b.v.normal-v.normal)*t
        point.uv += (b.uv-uv)*t
        point.uv[axis] = cut
        return point
    }
}

extension Mesh {
    func printVinyl(from start: Int, wrap: KartVinyl, paint: P, excluding: [P]) {
        guard wrap.custom, vertices.count > start else { return }
        let art = wrap.artwork(paint)
        let source = Array(vertices[start...])
        vertices.removeSubrange(start...)
        func point(_ v: Vertex) -> VinylPoint {
            let d = P(v.position.x,v.position.y,v.position.z)-origin
            let local = rotation.transpose*(P(dot(d,right),dot(d,forward),d.z)-translation)
            return VinylPoint(v:v,uv:V(dot(local,art.axis)/art.pitch,art.fold == 0 ? local.y/0.11 : local.x))
        }
        func emit(_ polygon: [VinylPoint],_ ink: P) {
            guard polygon.count >= 3 else { return }
            for i in 2..<polygon.count {
                for k in [0,i-1,i] {
                    var v = polygon[k].v
                    v.color = Q(ink,0)
                    v.normal.w = wrap.finish?.shine ?? 0.42
                    vertices.append(v)
                }
            }
        }
        func band(_ poly: [VinylPoint],_ row: Int) {
            guard poly.count >= 3 else { return }
            var rest = poly
            let u = poly.map { $0.uv.x }
            let lo = u.min()!, hi = u.max()!
            for repeatIndex in Int(floor(lo))...Int(floor(hi)) {
                for i in art.inks.indices {
                    let cut = Float(repeatIndex)+(i < art.ends.count ? art.ends[i] : 1)
                    if cut <= lo { continue }
                    if cut >= hi { emit(rest,art.ink(i,row)); return }
                    let pair = partition(rest,0,cut)
                    emit(pair.0,art.ink(i,row)); rest = pair.1
                }
            }
        }
        for i in stride(from:0,to:source.count,by:3) {
            let c = source[i].color
            let triangle = source[i...i+2]
            if excluding.contains(P(c.x,c.y,c.z)) { vertices.append(contentsOf:triangle); continue }
            var poly = triangle.map(point)
            if art.fold != 0 {
                // Splitting first keeps sharp tips even on long, sparse panels.
                let sides = partition(poly,1,0)
                for side in [sides.0,sides.1] where side.count >= 3 {
                    let pieces = art.diamond ? partition(side,0,0) : (side,[])
                    for piece in [pieces.0,pieces.1] where piece.count >= 3 {
                        var outer = piece.map { VinylPoint(v:$0.v,uv:V($0.uv.x,abs($0.uv.y))) }
                        func stripe(_ face: [VinylPoint]) {
                            guard face.count >= 3 else { return }
                            band(face.map { VinylPoint(v:$0.v,uv:V(art.coordinate($0.uv),0)) },0)
                        }
                        for (edge,_) in art.darts {
                            let pair = partition(outer,1,edge)
                            stripe(pair.0)
                            outer = pair.1
                        }
                        stripe(outer)
                    }
                }
                continue
            }
            if !art.checks { band(poly,0); continue }
            let y = poly.map { $0.uv.y }
            let first = Int(floor(y.min()!)), last = Int(floor(y.max()!))
            for row in first..<last {
                let pair = partition(poly,1,Float(row+1))
                band(pair.0,row); poly = pair.1
            }
            band(poly,last)
        }
    }
}

// Unwrapped rear hemisphere, measured from the spine to each visor pivot.
// The selector samples the same contours as the clipped shell triangles.
extension HelmetGraphic {
    struct Sweep {
        let limit: Int
        let cuts: [Float]
        let inks: [P]
        let coordinate: (Float,Float) -> Float
    }
    func sweep(primary: P,paint: P) -> Sweep? {
        let black = rgb(0x101720), ivory = rgb(0xf6f5eb)
        switch self {
        case .falcon:
            return Sweep(limit:13,cuts:[2.9,3.32,5.65,6.18,7.15,7.45],
                         inks:[black,ivory,paint,black,paint,ivory,primary]) { ring,side in
                ring - 0.48*side + max(0,side-11)*0.68
            }
        case .comet:
            return Sweep(limit:13,cuts:[4.6,5.1,6.1,6.5,8.55,9.5,10],
                         inks:[primary,ivory,paint,primary,paint,ivory,black,primary]) { ring,side in
                ring + 0.32*side - 0.9*sin(side*0.32)
            }
        case .halo:
            return Sweep(limit:15,cuts:[3.15,3.65,4.75,5.1,10.9,11.55,13.9,14.35],
                         inks:[black,ivory,paint,black,primary,ivory,paint,black,ivory]) { ring,side in
                ring + max(0,1-side/14)*max(0,1-abs(ring-10)/5)*3.4
            }
        case .rally:
            return Sweep(limit:14,cuts:[1.85,2.6,4.25,5.0,5.55],
                         inks:[paint,ivory,black,primary,paint,primary]) { ring,side in
                side - max(0,9-ring)*0.83
            }
        default: return nil
        }
    }
}
