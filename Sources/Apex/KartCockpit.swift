import RacingCore
import simd

/// Kart-local metres. The pedal rotates about its pin and the ball of the
/// boot follows the face. The rigid boot rocks and slides on the heel tray.
struct KartPedalPose {
    let pivot, face, tangent, normal, heel, toe, ankle: P

    init(side: Float, pressure: Float) {
        let angle = -0.52 + clamp(pressure)*(side < 0 ? 0.41 : 0.54)
        tangent = P(0,sin(angle),cos(angle))
        normal = P(0,-cos(angle),sin(angle))
        pivot = P(side*0.356,0.717,0.143)
        face = pivot+tangent*0.166
        toe = face+normal*0.014
        let heelX = side*0.317, heelZ: Float = 0.125, bootLength: Float = 0.272
        let dy = sqrt(bootLength*bootLength-pow(toe.x-heelX,2)-pow(toe.z-heelZ,2))
        heel = P(heelX,toe.y-dy,heelZ)
        let sole = normalize(toe-heel)
        ankle = heel + P(0,-sole.z,sole.y)*0.068 + sole*0.038
    }
}

extension Mesh {
    func kartFootwell(_ hub: P) {
        let tray = rgb(0x41474b)
        for s: Float in [-1,1] {
            quad(P(0,0.03,0.12),P(s*0.28,0.07,0.12),P(s*0.39,0.67,0.12),P(0,0.72,0.12),tray,12)
            for i in 0..<3 {
                let x = s*(0.088+Float(i)*0.065)
                tube(P(x,0.19,0.122),P(x*1.20,0.59,0.122),0.0032,rgb(0x596063),6)
            }
            tube(P(s*0.086,0.34,0.125),P(0,0.404,0.277),0.011,graphite)
            for y: Float in [0.18,0.61] {
                let screw = P(s*0.27,y,0.122)
                tube(screw,screw+up*0.004,0.006,alloy,6)
            }
        }
        // The brake line runs around the left heel, held to the tray by two clips.
        let line = [P(-0.374,0.66,0.155),P(-0.402,0.595,0.148),P(-0.402,0.52,0.145),
                    P(-0.352,0.27,0.144),P(-0.324,0.15,0.14),P(-0.31,0.08,0.15)]
        for (a,b) in zip(line,line.dropFirst()) { tube(a,b,0.006,graphite,8) }
        for i in [1,3] {
            let p = line[i], d = normalize(line[i+1]-p)
            tube(p-d*0.006,p+d*0.006,0.008,alloy,8,material:12)
        }
        let fitting = line[0], axis = normalize(line[1]-fitting)
        tube(fitting,fitting+axis*0.026,0.010,rgb(0xa7a592),6,material:12)
        let shaft = normalize(hub-P(0,0.52,0.2)), collar = hub-shaft*0.125
        tube(collar-shaft*0.010,collar+shaft*0.011,0.032,graphite,18)
        tube(collar+shaft*0.011,collar+shaft*0.014,0.029,alloy,18)
    }

    func kartPedals(_ controls: Controls,_ rider: Driver,_ suit: P,_ trim: P, detailed: Bool) {
        for side: Float in [-1,1] {
            let p = KartPedalPose(side:side,pressure:side < 0 ? controls.brake : controls.gas)
            let hip = rider.pivot+P(side*0.112,-0.008,-0.018)
            let leg = p.ankle-hip, span = length(leg), hipAxis = leg/span
            let pole = P(side*0.47,0,0.90)
            let bend = normalize(pole-hipAxis*dot(pole,hipAxis))
            let thigh: Float = 0.407, shin: Float = 0.411
            let reach = (span*span+thigh*thigh-shin*shin)/(2*span)
            let knee = hip+hipAxis*reach+bend*sqrt(max(0,thigh*thigh-reach*reach))
            let leather = rgb(0xaba99f)
            let upper = normalize(knee-hip), lower = normalize(p.ankle-knee)
            let legSections = [
                Ring(hip,0.087,0.090), Ring(hip+upper*0.10,0.097,0.092),
                Ring(hip+upper*0.24,0.090,0.085), Ring(knee-upper*0.080,0.084,0.076),
                Ring(knee-upper*0.040,0.080,0.074), Ring(knee-upper*0.014,0.079,0.072),
                Ring(knee,0.079,0.071), Ring(knee+lower*0.030,0.073,0.067),
                Ring(knee+lower*0.062,0.066,0.061), Ring(knee+lower*0.078,0.069,0.064),
                Ring(knee+lower*0.096,0.064,0.058), Ring(knee+lower*0.20,0.064,0.059),
                Ring(p.ankle-lower*0.055,0.047,0.045), Ring(p.ankle,0.040,0.039)
            ]
            let legSides = detailed ? 24 : 12
            // The knee reinforcement is sewn into the curved trouser shell.
            // Vary its thickness along the knee so the flex channels compress.
            let quilting: [Float] = [0,0,0,0.002,0.004,0.002,0.006,0.005,0.001,0.003,0,0,0,0]
            shell(legSections,across*side,along,suit,0.1,legSides,garment:.cloth,followPath:true,
                  creases:[4:0.012,5:0.014,8:-0.014,9:-0.016], relief:{ j,d in
                      quilting[j]*clamp((side*d.y-0.10)/0.75)
                  }) { j,i in
                let stripe = min(i,legSides-1-i)
                if stripe == 0 { return rgb(0xc4c6bf) }
                if stripe == 1 { return trim*0.80 }
                let face = side > 0 ? i : legSides-1-i
                if (3...9).contains(j) && (legSides/9...legSides*4/9).contains(face) {
                    return (j == 4 || j == 8) ? rgb(0x3c4958) : rgb(0x435160)
                }
                return stripe < legSides/4 ? rgb(0x485769) : suit
            }
            let sole = normalize(p.toe-p.heel)
            let instep = normalize(cross(across,sole))
            let footLength = distance(p.heel,p.toe)
            func shoe(_ t: Float,_ h: Float) -> P { p.heel + sole*(footLength*t) + instep*h }
            shell([Ring(shoe(-0.025,0.028),0.032,0.025),Ring(shoe(0.08,0.046),0.044,0.045,0.7),
                   Ring(shoe(0.22,0.052),0.047,0.052),Ring(shoe(0.47,0.039),0.046,0.039),
                   Ring(shoe(0.75,0.027),0.050,0.027,0.72),Ring(shoe(0.94,0.023),0.045,0.023,0.72),
                   Ring(shoe(1,0.015),0.033,0.014)],across,instep,leather,0.24,20) { j,i in
                if i >= 8 { return carbon }
                if j == 4 { return rgb(0x63686b) }
                if (i == 1 || i == 6) && j < 4 { return trim }
                if j <= 1 { return graphite }
                return leather
            }
            if detailed {
                for t: Float in [0.35,0.42,0.49] {
                    tube(shoe(t,0.081)-across*0.030,shoe(t+0.035,0.075)+across*0.030,0.0032,carbon,8)
                }
                // Front edge of the plate and its ribs remain visible past the toe.
                let plate = p.face+p.tangent*0.015
                shell([Ring(plate-p.normal*0.010,0.058,0.061,0.45),Ring(plate,0.057,0.060,0.45)],
                      across,p.tangent,alloy,0.63,16)
                for x: Float in [-0.029,0,0.029] {
                    let hole = plate+across*x+p.tangent*0.04+p.normal*0.0008
                    tube(hole,hole+p.normal*0.0004,0.0052,graphite,10)
                }
                for h: Float in [0.025,0.050] {
                    tube(plate+p.tangent*h-across*0.042,plate+p.tangent*h+across*0.042,0.0025,graphite,6)
                }
                tube(p.pivot,p.face,0.009,steel)
                tube(p.pivot-across*0.063,p.pivot+across*0.063,0.013,graphite)
                tube(p.pivot+p.tangent*0.065,p.pivot+P(side*0.027,0.13,0.011),0.0045,alloy,8)
                for x: Float in [-0.044,0.044] {
                    tube(P(p.heel.x+x,0.372,0.118),P(p.heel.x+x,0.68,0.118),0.005,steel,6)
                }
            }
        }
    }

    func kartWheel(_ hub: P,_ angle: Float,_ rider: Driver,_ suit: P,_ trim: P, detailed: Bool) {
        let chassis = rotation, base = translation
        let top = normalize(P(0,0.43,0.90)), depth = normalize(P(0,0.90,-0.43))
        let x = across*cos(angle)-top*sin(angle), z = top*cos(angle)+across*sin(angle)
        let axes = simd_float3x3(columns:(x,depth,z))
        // Build arms in chassis space. Wrists and fingers use the same rotating
        // wheel frame as the grip, including on full opposite lock.
        for side: Float in [-1,1] {
            let wrist = hub+axes*P(side*0.160,-0.079,-0.030)
            let shoulder = rider.pivot+rider.spine*P(side*0.174,0.036,0.313)
            let elbow = rider.elbow(shoulder,wrist,side)
            kartSleeve(shoulder,elbow,wrist,side:side,suit:suit,trim:trim,detailed:detailed)
        }
        translation = base+chassis*hub
        rotation = chassis*axes
        defer { rotation = chassis; translation = base }

        let grip = rgb(0x292a2b), plate = rgb(0x353b3e)
        let segments = detailed ? 64 : 32, sides = detailed ? 12 : 8
        func outline(_ i: Int) -> P {
            let d = unit(2 * .pi * Float(i)/Float(segments))
            return P(copysign(pow(abs(d.x),0.83),d.x)*0.162,0,
                     copysign(pow(abs(d.y),0.83),d.y)*(d.y < 0 ? 0.126 : 0.144))
        }
        // Smooth wraparound grip with an indexed twelve-o'clock band.
        let normals = simd_float3x3(columns:(right,forward,up))*rotation
        var ring = [Vertex]()
        ring.reserveCapacity(segments*sides)
        for i in 0..<segments {
            let centre = outline(i), tangent = normalize(outline(i+1)-outline(i-1))
            let out = normalize(cross(along,tangent))
            for j in 0..<sides {
                let d = unit(2 * .pi * Float(j)/Float(sides))
                let n = out*d.x + along*d.y
                let radius: Float = 0.016 + 0.004*abs(centre.x)/0.162
                let point = centre + n*radius
                ring.append(Vertex(position:Q(world(point),1),color:Q(grip,0),normal:Q(normals*n,0.22)))
            }
        }
        for i in 0..<segments {
            let color: P = i == segments/4 || i == segments/4-1 ? rgb(0xeeb750) : grip
            for j in 0..<sides {
                let k = (j+1)%sides, next = ((i+1)%segments)*sides
                for index in [i*sides+j,next+j,next+k,next+k,i*sides+k,i*sides+j] {
                    var v = ring[index]; v.color = Q(color,0); vertices.append(v)
                }
            }
        }
        // Split spokes leave daylight through the web of the wheel.
        func spoke(_ a: P,_ b: P,_ r: Float,_ tip: Float) {
            let dir = normalize(b-a), wide = normalize(cross(dir,along))
            shell([Ring(a,r,0.005,0.42),Ring(b,tip,0.005,0.42)],wide,along,plate,0.57,10)
        }
        for s: Float in [-1,1] {
            spoke(P(s*0.023,0.002,0.018),P(s*0.154,0.005,0.058),0.018,0.013)
            spoke(P(s*0.027,0.002,-0.012),P(s*0.154,0.005,0.023),0.012,0.009)
            spoke(P(s*0.020,0,-0.018),P(s*0.032,0.004,-0.119),0.009,0.012)
        }
        tube(P(0,0.016,0),P(0,-0.006,0),0.040,graphite,30)
        tube(P(0,-0.007,0),P(0,-0.011,0),0.035,rgb(0x70787e),30,material:12)
        tube(P(0,-0.012,0),P(0,-0.014,0),0.023,carbon,26)
        tube(P(0,-0.015,0),P(0,-0.020,0),0.012,steel,6,material:12)
        if detailed {
            for i in 0..<6 {
                let v = unit(Float(i)*Float.pi/3)
                let bolt = P(v.x*0.029,-0.012,v.y*0.029)
                tube(bolt,bolt-along*0.003,0.0043,graphite,6)
            }
        }
        if detailed {
            // Short saddle stitches follow the inner seam of the leather wrap.
            for i in 0..<segments {
                let a = outline(i), b = outline(i+1), inward = -normalize(a+b)
                let seam = inward*0.009-along*0.016
                let p = a+(b-a)*0.12+seam, q = a+(b-a)*0.67+seam+inward*0.0018
                let width = inward*0.0011
                quad(p-width,p+width,q+width,q-width,rgb(0x76736a))
            }
        }
        for side: Float in [-1,1] { kartGlove(side,trim:trim,detailed:detailed) }
    }

    private func kartSleeve(_ shoulder: P,_ elbow: P,_ wrist: P,side: Float,suit: P,trim: P,detailed: Bool) {
        let upper = normalize(elbow-shoulder), lower = normalize(wrist-elbow)
        let sections = [
            Ring(shoulder-upper*0.025,0.060,0.066), Ring(shoulder+upper*0.021,0.078,0.080),
            Ring(shoulder+upper*0.078,0.075,0.074), Ring(shoulder+upper*0.15,0.064,0.066),
            Ring(elbow-upper*0.051,0.061,0.062), Ring(elbow-upper*0.029,0.065,0.064),
            Ring(elbow-upper*0.013,0.056,0.058), Ring(elbow+lower*0.002,0.062,0.061),
            Ring(elbow+lower*0.021,0.055,0.055), Ring(elbow+lower*0.039,0.060,0.058),
            Ring(elbow+lower*0.067,0.060,0.058), Ring(elbow*0.54+wrist*0.46,0.056,0.054),
            Ring(wrist-lower*0.092,0.048,0.048), Ring(wrist-lower*0.068,0.050,0.047),
            Ring(wrist-lower*0.051,0.043,0.043), Ring(wrist-lower*0.030,0.046,0.042),
            Ring(wrist,0.038,0.036)]
        let sides = detailed ? 28 : 14
        shell(sections,across*side,along,suit,0.10,sides,garment:.cloth,followPath:true,
              creases:[4:0.012,5:0.016,6:0.014,7:-0.008,8:-0.009,13:0.012,14:0.014,15:0.008]) { j,i in
            let outer = min(i,sides-1-i)
            let panel = j < 3 ? sides/4 : (j < 9 ? sides/6 : sides/4)
            if j < 2 { return outer < panel ? trim*0.84 : suit }
            if outer == panel { return rgb(0x8996a0) }
            if outer < panel { return j < 10 ? rgb(0x536375) : rgb(0x526477) }
            return suit
        }
        // The gauntlet overlaps the sleeve and meets the palm in all wheel poses.
        let cuff = [Ring(wrist-lower*0.070,0.049,0.048),Ring(wrist-lower*0.065,0.050,0.049),
                    Ring(wrist-lower*0.056,0.049,0.048),Ring(wrist-lower*0.027,0.044,0.043),
                    Ring(wrist-lower*0.021,0.043,0.042),Ring(wrist+lower*0.010,0.040,0.038)]
        shell(cuff,across*side,along,graphite,0.18,sides,garment:.leather,followPath:true) { j,i in
            if j == 0 { return rgb(0x949e9f) }
            let outside = min(i,sides-1-i) < sides/3
            return outside && (1...2).contains(j) ? trim*0.72 : graphite
        }
    }

    private func kartGlove(_ side: Float,trim: P,detailed: Bool) {
        func pt(_ x: Float,_ y: Float,_ z: Float) -> P { P(side*x,y,z) }
        let palm = rgb(0x34383c), suede = rgb(0x24292e), bone = rgb(0xdcd9cd)
        let radial = across*side
        let sections = [Ring(pt(0.160,-0.083,-0.031),0.034,0.031),
                        Ring(pt(0.163,-0.072,-0.020),0.036,0.035),
                        Ring(pt(0.165,-0.061,-0.002),0.040,0.039),
                        Ring(pt(0.164,-0.045,0.015),0.041,0.043),
                        Ring(pt(0.164,-0.032,0.023),0.038,0.044),
                        Ring(pt(0.166,-0.022,0.025),0.031,0.041)]
        let sides = detailed ? 24 : 12
        shell(sections,radial,up,palm,0.19,sides,garment:.leather) { j,i in
            if i >= sides/2 { return suede }
            if i < sides/6 { return palm }
            if i > sides*3/8 { return trim*0.8 }
            return j < 2 ? trim : bone
        }
        if detailed {
            // The floating backhand insert is stitched to the gauntlet below
            // the knuckles. Its thin margins settle into the leather underneath.
            let back = [Ring(pt(0.158,-0.085,-0.026),0.017,0.005),
                        Ring(pt(0.159,-0.081,-0.014),0.026,0.006),
                        Ring(pt(0.162,-0.075,0.000),0.032,0.007),
                        Ring(pt(0.165,-0.066,0.018),0.035,0.008),
                        Ring(pt(0.167,-0.057,0.033),0.030,0.007),
                        Ring(pt(0.171,-0.050,0.044),0.022,0.005),
                        Ring(pt(0.173,-0.046,0.049),0.012,0.003)]
            shell(back,radial,along,bone,0.12,20,garment:.leather) { j,i in
                if j == 0 || (i >= 12 && i <= 13) { return suede }
                if (14...16).contains(i) { return bone }
                return trim*0.86
            }
            // Articulated knuckle pads, set into the back of each finger
            // with a short expansion gap between pads.
            for index in 0..<4 {
                let z = 0.056-Float(index)*0.019
                let outer: Float = index == 0 ? 0.179 : index == 3 ? 0.178 : 0.186
                let root = pt(outer,-0.043,z)
                shell([Ring(root-radial*0.010-along*0.004,0.006,0.003),
                       Ring(root-radial*0.004-along*0.004,0.008,0.005),
                       Ring(root+radial*0.005,0.0085,0.006),
                       Ring(root+radial*0.009+along*0.005,0.006,0.004)],
                      up,along,suede,0.13,12,garment:.leather)
            }
        }
        // Four separate bent digits roll around the outer edge, with their distal
        // pads resting on the far side of the rim. The index sits highest.
        for finger in 0..<4 {
            let z = 0.057-Float(finger)*0.019
            let outer: Float = finger == 0 ? 0.183 : (finger == 3 ? 0.184 : 0.190)
            let r: Float = finger == 3 ? 0.0081 : 0.0096
            let route = [Ring(pt(outer-0.020,-0.048,z-0.009),r*1.20,r*1.2),
                         Ring(pt(outer-0.006,-0.037,z),r*1.20,r*1.13),
                         Ring(pt(outer,-0.021,z+0.003),r*1.08,r*1.06),
                         Ring(pt(outer+0.001,-0.003,z+0.002),r,r),
                         Ring(pt(outer-0.006,0.012,z),r*0.91,r),
                         Ring(pt(outer-0.019,0.018,z-0.004),r*0.78,r*0.90),
                         Ring(pt(outer-0.027,0.013,z-0.008),r*0.42,r*0.58)]
            shell(route,up,along,suede,0.16,detailed ? 12 : 6,garment:.leather,followPath:true) { j,_ in
                j < 2 ? bone*0.91 : (j == 2 ? trim*0.66 : suede)
            }
        }
        let thumb = [Ring(pt(0.146,-0.060,0.009),0.020,0.020),Ring(pt(0.136,-0.048,0.029),0.019,0.018),
                     Ring(pt(0.130,-0.029,0.047),0.016,0.016),Ring(pt(0.133,-0.011,0.055),0.013,0.014),
                     Ring(pt(0.144,0.001,0.054),0.011,0.012),Ring(pt(0.152,0.004,0.050),0.006,0.009)]
        shell(thumb,radial,up,palm,0.15,detailed ? 16 : 8,garment:.leather,followPath:true) { j,_ in j < 2 ? trim*0.86 : suede }
    }
}
