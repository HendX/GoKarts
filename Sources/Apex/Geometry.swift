import Optics
import RacingCore
import Foundation
import simd

typealias P = SIMD3<Float>
typealias Q = SIMD4<Float>
let up = P(0,0,1)
func rgb(_ hex: Int) -> P { P(Float(hex >> 16), Float(hex >> 8 & 255), Float(hex & 255))/255 }
func ground(_ p: V, _ z: Float = 0) -> P { P(p.x,p.y,z) }
let ink = rgb(0x141926), rubber = rgb(0x242735), steel = rgb(0x929fb3)
let white = rgb(0xf8fcff), lime = rgb(0xc1ff38), red = rgb(0xf34840), cyan = rgb(0x51dfff)

// Use the same pressure scale for the reference line and the live overlay.
let coastTint = rgb(0xdfffe3)
func pedalTint(_ demand: Float) -> P {
    if demand < 0 {
        let blush = rgb(0xffd7d2)
        let pressure = clamp(-demand)
        let base = coastTint+(blush-coastTint)*clamp(pressure/0.075)
        return base+(rgb(0xff3028)-base)*pressure
    }
    return coastTint+(rgb(0x56f048)-coastTint)*clamp(demand)
}

/// Bounds of both road edges in the circuit camera's own coordinate system.
/// Built once per course so changing the drawable size only changes the fit.
struct CircuitFraming {
    let forward, sky, center, halfSpan: P
    let zoom: Float

    init(_ track: Circuit,pit: CircuitPitLane? = nil) {
        if track.venue == .hindmarsh {
            forward = normalize(ground(Hindmarsh.mapUp)*119-up*74)
            sky = up
            zoom = 3.8
        } else {
            forward = -up
            sky = ground(track.siteFrame?.mapUp ?? V(0,1))
            zoom = 1
        }
        let right = normalize(cross(forward,sky)), above = cross(right,forward)
        var low = P(repeating:.infinity), high = P(repeating:-.infinity)
        for (i,section) in track.road.enumerated() {
            for side: Float in [-1,1] {
                let edge = section.across(side*(track.width(at:track.station(i))/2+track.kerbWidth+1.2))
                let p = ground(edge,track.height(at:edge,station:track.station(i)))
                let local = P(dot(p,right),dot(p,above),dot(p,forward))
                low = simd_min(low,local)
                high = simd_max(high,local)
            }
        }
        let lane = pit?.branches.flatMap { $0 } ?? (track.venue == .hindmarsh ? Hindmarsh.pits : [])
        for section in lane {
            let station = track.deckRoute == nil ? 0 : pit?.gridStation(section.point,track:track) ?? 0
            for side: Float in [-1,1] {
                let edge = section.across(side*((pit?.halfWidth ?? HindmarshPitLane.halfWidth)+0.5))
                let p = ground(edge,track.height(at:edge,station:station))
                let local = P(dot(p,right),dot(p,above),dot(p,forward))
                low = simd_min(low,local); high = simd_max(high,local)
            }
        }
        let mid = (low+high)/2
        center = right*mid.x+above*mid.y+forward*mid.z
        halfSpan = (high-low)/2
    }

    func eye(aspect: Float) -> P {
        let extent = max(halfSpan.y,halfSpan.x/max(0.01,aspect))
        return center-forward*(halfSpan.z+zoom*extent*1.065+1)
    }
}

enum DriverLens: Int, CaseIterable {
    case original = 0, narrow = 45, medium = 55, open = 65, wide = 75, panoramic = 85
    var label: String { self == .original ? "Original" : "\(rawValue)° vertical" }
    func zoom(_ original: Float) -> Float {
        self == .original ? original : 1/tan(Float(rawValue)*Float.pi/360)
    }
}

struct Frame {
    var eye, right, above, ahead, contact, wheels, surface: Q
    var hall: HallLighting
    var lighting: OutdoorLighting
    var railLeft = Q.zero, railRight = Q.zero
    // Four chassis footprints. Centre/heading, then floor height and RGB.
    var glow: (Q,Q,Q,Q,Q,Q,Q,Q) = (.zero,.zero,.zero,.zero,.zero,.zero,.zero,.zero)
    // Four nearby braking karts. Tail centre and lens half-spacing, then axis, height and state.
    var brakes: (Q,Q,Q,Q,Q,Q,Q,Q) = (.zero,.zero,.zero,.zero,.zero,.zero,.zero,.zero)
    // Shared with ViewState. Exposure, emission, glare, diffuse spill.
    var optics = Q(repeating:1)
    var bounce = Q(1,0,0,0) // specular gain, active count
    var emitters: (Q,Q,Q,Q,Q,Q,Q,Q) = (.zero,.zero,.zero,.zero,.zero,.zero,.zero,.zero)

    mutating func selectEmitters(_ sources: [VenueEmitter]) {
        let camera = P(eye.x,eye.y,eye.z)
        var costs = Q(repeating:18*18)
        withUnsafeMutableBytes(of:&emitters) { bytes in
            let slots = bytes.bindMemory(to:Q.self)
            for source in sources {
                if source.center.w >= 32 && above.w <= 4 { continue }
                let d = P(source.center.x,source.center.y,source.center.z)-camera
                let behind = max(0,-dot(d,P(ahead.x,ahead.y,ahead.z)))
                let cost = length_squared(d)+3*behind*behind
                guard cost < costs.w else { continue }
                var i = 3
                while i > 0 && cost < costs[i-1] {
                    costs[i] = costs[i-1]
                    slots[2*i] = slots[2*i-2]
                    slots[2*i+1] = slots[2*i-1]
                    i -= 1
                }
                costs[i] = cost
                slots[2*i] = source.center
                slots[2*i+1] = source.axis
                bounce.y = min(4,bounce.y+1)
            }
            for i in 0..<Int(bounce.y) {
                slots[2*i+1].w = min(1,(324-costs[i])/128)
            }
        }
    }
    init(_ camera: Camera, _ pose: Pose, _ vehicle: Vehicle, _ track: Circuit, _ aspect: Float, _ motion: Motion, _ rider: Driver, framing: @autoclosure () -> CircuitFraming, conditions: TrackConditions? = nil, weatherTime: Float = 0, lens: DriverLens = .original) {
        let skyConditions = track.venue.isIndoor ? TrackConditions() : conditions ?? track.conditions
        hall = HallLighting(track)
        lighting = OutdoorLighting(skyConditions,seconds:weatherTime)
        let p = ground(pose.point), f = ground(pose.forward), car = vehicle == .formula
        var pos: P, target: P, sky = up
        var zoom: Float = 1.88
        let rightward = cross(f,up)
        func yaw(_ angle: Float) -> P { f*cos(angle)-rightward*sin(angle) }
        let trailing = yaw(motion.lag)
        let bend = yaw(motion.look*0.44)
        switch camera {
        case .chase:
            let heading = ground(motion.chaseDirection ?? pose.forward)
            pos = p-heading*(car ? 6.4 : 3.3)+up*(car ? 2.85 : 1.68)
            target = p+heading*(car ? 5.2 : 4.2)+up*0.15
            zoom = 1.82
        case .balance:
            if vehicle == .electric && track.venue == .hindmarsh {
                // See the helmet and shoulders past the rental's rear number plate.
                pos = p - f*1.78 + rightward*1.20 + up*1.72
            } else {
                pos = p - f*(car ? 4.6 : 2.24) + up*(car ? 2.3 : 1.08)
            }
            target = p + up*(car ? 0.58 : 0.45)
            zoom = 2.06
        case .driver:
            // A seat-mounted view follows the chassis. Deliberate kart lean
            // translates the viewpoint slightly while the horizon stays level.
            let lean = car ? 0 : clamp(motion.torsoShift,-1,1)*0.035
            pos = p+rightward*lean+f*(rider.pivot.y+(car ? 0.045 : -0.092))+up*(rider.pivot.z+(car ? 0.631 : 0.647))
            // Keep the flat-road horizon at the same screen height when
            // changing the vertical field. The projection uses cot(FOV / 2).
            let original: Float = car ? 1.49 : 1.21
            zoom = lens.zoom(original)
            target = pos+f*8-up*((car ? 0.74 : 3.05)*(original/zoom))
        case .high:
            pos = p - trailing*6 + up*15
            target = p + bend*4
            zoom = 1.35
        case .map:
            let bounds = framing()
            target = bounds.center
            pos = bounds.eye(aspect:aspect)
            sky = bounds.sky
            zoom = bounds.zoom
        }
        if camera != .map && track.hasElevation {
            pos.z += track.height(at:V(pos.x,pos.y),station:pose.station)
            target.z += track.height(at:V(target.x,target.y),station:pose.station)
        }
        let slope = track.gradient(at:pose.point,station:pose.station)
        surface = Q(slope.x,slope.y,track.height(at:pose.point,station:pose.station),skyConditions.weather.water)
        contact = Q(p.x,p.y,f.x,f.y)
        wheels = car ? Q(0.82,1.58,1.03,2.34) : Q(0.57,0.53,0.72,0.96)
        let dir = normalize(target-pos), r = normalize(cross(dir,sky))
        eye = Q(pos,zoom)
        right = Q(r,aspect)
        above = Q(cross(r,dir),track.venue == .hindmarsh ? 2 : track.venue.isIndoor ? 1 : 0)
        ahead = Q(dir,camera == .map ? 1 : 0)
    }
}
enum Camera: String, CaseIterable {
    case chase = "Chase", balance = "Body cam", driver = "Driver", high = "Overhead", map = "Circuit"
    var framesHUD: Bool { self == .map || self == .high }
}

struct VenueEmitter {
    let center, axis: Q
    init(_ position: P, _ kind: Float, _ forward: P, _ halfWidth: Float) {
        center = Q(position,kind)
        axis = Q(forward.x,forward.y,halfWidth,1)
    }
}

final class Mesh {
    // The exporter records the final rigid region separately from the
    // steering samples, keeping vertex layout identical for every backend.
    var helmetRange: Range<Int>?
    // Asset exporters can bake selectable digits inside the actual display
    // transform. Live meshes draw only the current reading.
    var platePrinter: PlatePrinter?
    var instrumentDigits: ((Mesh, P) -> Void)?
    var emitters = [VenueEmitter]()
    var instances: HallInstances?
    var mappedHorizon = false
    var hallCaster = false
    var vertices = [Vertex]()
    var origin = P.zero
    var forward = P(0,1,0)
    var right: P { P(forward.y,-forward.x,0) }
    func place(_ pt: V = .zero, _ dir: V = V(0,1)) {
        origin = ground(pt)
        forward = ground(dir)
    }
    func resetTransform() {
        helmetRange = nil
        place()
        rotation = matrix_identity_float3x3
        translation = .zero
    }
    var rotation = matrix_identity_float3x3
    var translation = P.zero
    func world(_ pt: P) -> P {
        let local = rotation*pt+translation
        return origin + local.x*right + local.y*forward + local.z*up
    }
    func appendRigidBody(_ body: [Vertex], at offset: P = .zero) {
        let axes = simd_float3x3(columns:(right,forward,up))*rotation
        let base = world(offset)
        vertices.reserveCapacity(vertices.count+body.count)
        for var v in body {
            let p = v.position, n = v.normal
            v.position = Q(base+axes*P(p.x,p.y,p.z),p.w)
            if n.w>0 { v.normal = Q(axes*P(n.x,n.y,n.z),n.w) }
            vertices.append(v)
        }
    }
    func tri(_ a: P,_ b: P,_ c: P,_ color: P, _ material: Float = 0) {
        let tint = Q(color,material)
        if material == 12 {
            let n = abs(cross(b-a,c-a))
            for p in [a,b,c] {
                let uv = n.z >= max(n.x,n.y) ? V(p.x,p.y) : n.x>n.y ? V(p.y,p.z) : V(p.x,p.z)
                let bits = UInt32(halfBits(uv.x)) | (UInt32(halfBits(uv.y))<<16)
                vertices.append(Vertex(position:Q(world(p),Float(bitPattern:bits)),color:tint))
            }
            return
        }
        vertices.append(Vertex(position: Q(world(a),1),color:tint))
        vertices.append(Vertex(position: Q(world(b),1),color:tint))
        vertices.append(Vertex(position: Q(world(c),1),color:tint))
    }
    func quad(_ a: P,_ b: P,_ c: P,_ d: P,_ color: P,_ material: Float = 0) {
        tri(a,b,c,color,material)
        tri(c,d,a,color,material)
    }
    func box(_ center: P, _ size: P, _ color: P,_ material: Float = 0, bayLight: Float? = nil) {
        let x = P(size.x/2,0,0), y = P(0,size.y/2,0), z = up*size.z/2
        let a = center-x-y, b = center+x-y, c = center+x+y, d = center-x+y
        quad(a+z,b+z,c+z,d+z,color*1.07,material)
        quad(a-z,b-z,c-z,d-z,color*0.56,material)
        quad(a-z,a+z,b+z,b-z,color*0.9,material)
        if let bayLight {
            // Local metres on the inward face only. Preserve the original
            // surface and silhouette when the architectural lights are off.
            for (i,u) in [-x.x,-x.x,x.x,x.x,x.x,-x.x].enumerated() {
                vertices[vertices.count-6+i].normal = Q(u,x.x,bayLight,-6)
            }
        }
        quad(b-z,b+z,c+z,c-z,color*0.77,material)
        quad(c-z,c+z,d+z,d-z,color*0.67,material)
        quad(d-z,d+z,a+z,a-z,color*0.93,material)
    }
    // Include the final sample at 2π. Reusing sample 0 changes the seam
    // by a few ulps and can change a projected trim-sheet face.
    private static let tubeSamples: [[V]] = (0...64).map { n in
        n == 0 ? [] : (0...n).map { unit(2 * .pi * Float($0)/Float(n)) }
    }
    func tube(_ a: P,_ b: P,_ radius: Float,_ color: P,_ sides: Int = 10, end: Float? = nil, material: Float = 0) {
        guard sides > 0 else { return }
        let axis = normalize(b-a), x = normalize(cross(axis,abs(axis.z)>0.95 ? P(0,1,0) : up))
        let y = cross(axis,x)
        let samples = sides <= 64 ? Mesh.tubeSamples[sides] : (0...sides).map { unit(2 * .pi * Float($0)/Float(sides)) }
        let r = end ?? radius
        // Projected metal needs the original triangle-local UV projection.
        if material == 12 {
            var u = x*samples[0].x+y*samples[0].y
            for n in samples.dropFirst() {
                let v = x*n.x+y*n.y
                let brightness = 0.78 + 0.31*dot((u+v)*0.5,P(-0.5,-0.45,0.74))
                quad(a+u*radius,a+v*radius,b+v*r,b+u*r,color*brightness,material)
                tri(a,a+u*radius,a+v*radius,color*0.82,material)
                if r > 0 { tri(b,b+u*r,b+v*r,color,material) }
                u = v
            }
            return
        }
        // Roll two transformed rim points around the tube. The caps, wall
        // triangles and neighbouring segments all use the same positions.
        let bottom = Vertex(position:Q(world(a),1),color:Q(color*0.82,material))
        let top = Vertex(position:Q(world(b),1),color:Q(color,material))
        func emit(into output: inout [Vertex]) {
            var u = x*samples[0].x+y*samples[0].y
            var lo = Q(world(a+u*radius),1), hi = Q(world(b+u*r),1)
            for n in samples.dropFirst() {
                let v = x*n.x+y*n.y
                let brightness = 0.78 + 0.31*dot((u+v)*0.5,P(-0.5,-0.45,0.74))
                let tint = Q(color*brightness,material)
                let nextLo = Q(world(a+v*radius),1), nextHi = Q(world(b+v*r),1)
                let p = Vertex(position:lo,color:tint), q = Vertex(position:nextHi,color:tint)
                output.append(p); output.append(Vertex(position:nextLo,color:tint)); output.append(q)
                output.append(q); output.append(Vertex(position:hi,color:tint)); output.append(p)
                output.append(bottom); output.append(Vertex(position:lo,color:bottom.color)); output.append(Vertex(position:nextLo,color:bottom.color))
                if r > 0 {
                    output.append(top); output.append(Vertex(position:hi,color:top.color)); output.append(Vertex(position:nextHi,color:top.color))
                }
                u = v; lo = nextLo; hi = nextHi
            }
        }
        emit(into:&vertices)
    }
    func oval(_ center: P, _ size: P, _ color: P, _ sides: Int = 16, rings: Int = 10) {
        func at(_ i: Int, _ j: Int) -> P {
            let a = unit(2 * .pi * Float(i)/Float(sides))
            let b = unit(.pi * (Float(j)/Float(rings)-0.5))
            return P(a.x*b.x,a.y*b.x,b.y)
        }
        for j in 0..<rings {
            for i in 0..<sides {
                let a = at(i,j), b = at(i+1,j), c = at(i+1,j+1), d = at(i,j+1)
                let light = dot((a+c)/2,P(-0.46,-0.36,0.81))
                quad(center+size*a,center+size*b,center+size*c,center+size*d,
                     color*(0.79+light*0.29)+P(repeating:pow(max(0,light),18)*0.19))
            }
        }
    }
    func shadow(_ p: P, _ size: V, _ color: P) {
        for i in 0..<20 {
            tri(p, p+ground(unit(Float(i)*0.314159)*size),p+ground(unit(Float(i+1)*0.314159)*size),color)
        }
    }
    private static let font: [Character:[Int]] = ["Q":[14,17,17,17,21,18,13],"Z":[31,1,2,4,8,16,31],"W":[17,17,17,21,21,21,10],"A":[14,17,17,31,17,17,17],"P":[30,17,17,30,16,16,16],
            "L":[16,16,16,16,16,16,31],"G":[14,17,16,23,17,17,14],"U":[17,17,17,17,17,17,14],
            "F":[31,16,16,30,16,16,16],"B":[30,17,17,30,17,17,30],"Y":[17,17,10,4,4,4,4],
            "C":[14,17,16,16,16,17,14],"O":[14,17,17,17,17,17,14],"K":[17,18,20,24,20,18,17],
            "E":[31,16,16,30,16,16,31],"X":[17,17,10,4,10,17,17],
            "2":[14,17,1,2,4,8,31],"7":[31,1,2,4,8,8,8],"0":[14,17,19,21,25,17,14],
            "&":[12,18,20,8,21,18,13],"H":[17,17,17,31,17,17,17],"I":[14,4,4,4,4,4,14],"N":[17,25,25,21,19,19,17],
            "D":[30,17,17,17,17,17,30],"M":[17,27,21,21,17,17,17],"R":[30,17,17,30,20,18,17],
            "S":[15,16,16,14,1,1,30],"T":[31,4,4,4,4,4,4],
            "/":[1,2,2,4,8,8,16],".":[0,0,0,0,0,6,6],":":[0,6,6,0,6,6,0],"-":[0,0,0,31,0,0,0],
            "4":[2,6,10,18,31,2,2],"6":[14,16,16,30,17,17,14],"8":[14,17,17,14,17,17,14],
            "J":[7, 2, 2, 2, 2, 18, 12],"V":[17, 17, 17, 17, 17, 10, 4],"9":[14,17,17,15,1,1,14],
            "1":[4,12,4,4,4,4,14],"3":[30,1,1,14,1,1,30],"5":[31,16,16,30,1,1,30]]
    func word(_ text: String, _ center: P,_ h: Float, _ color: P, material: Float = 0) {
        let w = h/7
        for (i,ch) in text.enumerated() {
            for (j,bits) in (Self.font[ch] ?? []).enumerated() {
                for k in 0..<5 where bits & (16 >> k) != 0 {
                    let x = Float(i*6+k - text.count*3) + Float(3-j)*0.18
                    let a = center + P(x*w,0,Float(3-j)*w)
                    let dx = P(w*1.01,0,0), dy = P(w*0.18,0,w*1.01)
                    quad(a,a+dx,a+dx+dy,a+dy,color,material)
                }
            }
        }
    }
}


extension Mesh {
    func followGround(_ track: Circuit) {
        guard track.deckRoute == nil, track.hasElevation else { return }
        for i in vertices.indices {
            let p = vertices[i].position
            vertices[i].position.z += track.height(at:V(p.x,p.y))
        }
    }
    func followSlope(_ track: Circuit, at center: V, station: Float, from first: Int = 0) {
        guard track.hasElevation else { return }
        let h = track.height(at:center,station:station), slope = track.gradient(at:center,station:station)
        for i in first..<vertices.count {
            let p = vertices[i].position
            vertices[i].position.z += h+dot(slope,V(p.x,p.y)-center)
        }
    }
}

extension Mesh {
    /// Four padded texture slices form a single 4:1 print. The flat tint
    /// provides a cheap approximation in the secondary reflection pass.
    func emuPrint(center: P,horizontal: P,vertical: P,height: Float,design: Int) {
        let schemes = [0x064736,0x601448,0x994530,0xb88825,0x671b51,0xb89969,0x657521,0x369790]
        if height >= 1 {
            emitters.append(VenueEmitter(world(center),Float(32+4*design),forward,2*height))
        }
        let dx = horizontal*height, dy = vertical*height
        let lo = UInt32(halfBits(0.0625)), hi = UInt32(halfBits(0.9375))
        let corners = [lo|hi<<16,hi|hi<<16,hi|lo<<16,hi|lo<<16,lo|lo<<16,lo|hi<<16]
        for i in 0..<4 {
            let a = center+dx*Float(i-2)-dy*0.5
            let first = vertices.count
            quad(a,a+dx,a+dx+dy,a+dy,rgb(schemes[design]),Float((height < 1 ? 64 : 32)+4*design+i))
            for (j,bits) in corners.enumerated() {
                vertices[first+j].position.w = Float(bitPattern:bits)
            }
        }
    }
}
