import RacingCore
import simd

/// Kart-local metres. The pedal rotates about its pin and the ball of the
/// boot follows the face. The rigid boot rocks and slides on the heel tray.
struct KartPedalPose {
    let pivot, face, tangent, normal, heel, toe, ankle: P

    init(side: Float, pressure: Float) {
        let angle = -0.28 + clamp(pressure)*(side < 0 ? 0.18 : 0.25)
        tangent = P(0,sin(angle),cos(angle))
        normal = P(0,-cos(angle),sin(angle))
        pivot = P(side*0.245,0.748,0.143)
        face = pivot+tangent*0.166
        toe = face+normal*0.014
        let heelX = side*0.215, heelZ: Float = 0.125, bootLength: Float = 0.272
        let dy = sqrt(bootLength*bootLength-pow(toe.x-heelX,2)-pow(toe.z-heelZ,2))
        heel = P(heelX,toe.y-dy,heelZ)
        let sole = normalize(toe-heel)
        ankle = heel + P(0,-sole.z,sole.y)*0.068 + sole*0.038
    }
}

struct KartSteeringPose {
    static let base = P(0,0.52,0.2)
    static let hub = P(0,0.321,0.554)
    static let joint = hub+KartSteeringPose(angle:0).axes.columns.1*0.048
    let angle: Float
    let axes: simd_float3x3

    func grip(_ side: Float) -> P { Self.hub+axes*P(side*0.162,0,0.022) }

    init(angle: Float) {
        self.angle = angle
        let top = normalize(P(0,0.43,0.90)), depth = normalize(P(0,0.90,-0.43))
        let x = across*cos(angle)-top*sin(angle), z = top*cos(angle)+across*sin(angle)
        axes = simd_float3x3(columns:(x,depth,z))
    }

}

struct KartArm {
    let shoulder, elbow, wrist, grip: P

    // Transport the rim frame onto the forearm without a pole at radial
    // alignment. Choose the continuous angle branch nearest wheel rotation.
    func cuffRoll(_ side: Float, wheel: KartSteeringPose) -> Float {
        let fore = normalize(wrist-elbow)
        let seam = normalize(cross(elbow-shoulder,fore))*side
        let palm = simd_quatf(from:wheel.axes.columns.1,to:fore).act(wheel.axes.columns.0*side)
        let angle = atan2(dot(palm,cross(seam,fore)),dot(palm,seam))
        let delta = angle+wheel.angle
        let travel = atan2(sin(delta),cos(delta))-wheel.angle
        // The glove rolls on the rim. Only part of that rotation pulls
        // the cuff, and the sleeve absorbs less as the fabric tightens.
        return 1.32*tanh(0.64*travel)
    }
}

extension Driver {
    func kartLeg(_ side: Float, ankle: P) -> (hip: P, knee: P) {
        // The hips sit down in the bucket, below the torso pivot. Spread the
        // knees towards the pedals to leave space for the wheel between them.
        let hip = pivot + P(side*0.112,-0.008,-0.085)
        let leg = ankle-hip, span = length(leg), hipAxis = leg/span
        let pole = P(side*0.99,0,1)
        let bend = normalize(pole-hipAxis*dot(pole,hipAxis))
        let thigh: Float = 0.380, shin: Float = 0.384
        let reach = (span*span+thigh*thigh-shin*shin)/(2*span)
        return (hip, hip+hipAxis*reach+bend*sqrt(max(0,thigh*thigh-reach*reach)))
    }

    // Chest coordinates. Use the same collarbone for the suit and IK.
    func shoulderShift(_ side: Float, grip: P) -> P {
        // Protraction rotates a fixed-length collarbone from a thoracic
        // anchor. Resolve in chest coordinates, then return to the kart.
        let root = pivot+spine*P(side*0.023,0.015,0.363)
        let rest = P(0.159*side,-0.042,0.008)
        let reserve = distance(root+spine*rest,grip)-0.591
        let slide = 0.5*(reserve+sqrt(reserve*reserve+0.000256))
        // Let the unloaded scapula retract instead of holding the
        // shoulder forward while the elbow runs out of room over the thigh.
        let room = clamp((-reserve-0.012)/0.072)
        let retreat = 0.026*room*room*(3-2*room)
        let clavicle = normalize(rest + P(0,min(0.052,slide)-retreat,0))*length(rest)
        return clavicle-rest
    }

    func kartArm(_ side: Float, wheel: KartSteeringPose) -> KartArm {
        let grip = wheel.grip(side)
        let rest = P(side*0.182,-0.027,0.371)
        let shoulder = pivot+spine*(rest+shoulderShift(side,grip:grip))
        let axis = normalize(grip-shoulder)
        let upper: Float = 0.277, lower: Float = 0.262, hand: Float = 0.077
        let span = length(grip-shoulder)
        let extensionLength = lower+hand
        let advance = (upper*upper-extensionLength*extensionLength+span*span)/(2*span)
        let centre = shoulder+axis*advance
        let radius = sqrt(max(0,upper*upper-advance*advance))
        let outward = normalize(cross(axis,up))*side
        let down = normalize(axis*axis.z-up)
        let normal = normalize(wheel.axes*P(0,1,0.45))
        // Solve to the rim first. The palm can roll towards the incoming
        // forearm, but the fingers never slide along the grip. Re-solve the
        // two actual bones to the resulting wrist, preserving the swivel.
        func pose(_ swivel: Float) -> KartArm {
            let bend = down*cos(swivel)+outward*sin(swivel)
            let e = centre+bend*radius
            // Resolve swing along the short arc. The grip axis stays
            // fixed as the palm rolls on the rim at large deflections.
            let approach = normalize(grip-e)
            let tangent = normal-approach*dot(approach,normal)
            let sine = length(tangent)
            let swing = 0.22*tanh(atan2(sine,dot(approach,normal))*1.20)
            let palm = approach*cos(swing)+tangent*(sin(swing)/max(0.00001,sine))
            let wrist = grip-palm*hand
            let dir = normalize(wrist-shoulder)
            let distance = length(wrist-shoulder)
            let run = (upper*upper-lower*lower+distance*distance)/(2*distance)
            let elbow = shoulder+dir*run+normalize(bend-dir*dot(dir,bend))*sqrt(max(0,upper*upper-run*run))
            return KartArm(shoulder:shoulder,elbow:elbow,wrist:wrist,grip:grip)
        }
        // The released pedal is the upper envelope. Reserve that space even
        // on full throttle so ankle motion can never kick the driver's arm.
        let ankle = KartPedalPose(side:side,pressure:0).ankle
        let (hip,knee) = kartLeg(side,ankle:ankle)
        let plane = normalize(P(-0.10*side,-0.25,1))
        let stop = max(dot(plane,knee),dot(plane,hip))+0.152
        // A second support plane over the knee guards the proximal
        // forearm as the lower hand crosses in front of the inside leg.
        let inner = normalize(P(-0.15*side,0,1))
        func clear(_ p: KartArm) -> Bool {
            let mid = p.elbow*0.67+p.wrist*0.33
            return dot(p.elbow,plane) > stop && dot(mid-knee,inner)>0.15
        }
        var low: Float = 0.40, high: Float = 2.1
        let resting = pose(low)
        if clear(resting) { return resting }
        for _ in 0..<13 {
            let mid = (low+high)*0.5
            if clear(pose(mid)) { high = mid } else { low = mid }
        }
        return pose(high)
    }
}

extension Mesh {
    func kartFootwell() {
        let tray = rgb(0x41474b)
        let hub = KartSteeringPose.joint, column = hub-KartSteeringPose.base
        let support = KartSteeringPose.base + column*0.4
        for s: Float in [-1,1] {
            quad(P(0,0.03,0.12),P(s*0.28,0.07,0.12),P(s*0.39,0.67,0.12),P(0,0.72,0.12),tray,12)
            for i in 0..<3 {
                let x = s*(0.088+Float(i)*0.065)
                tube(P(x,0.19,0.122),P(x*1.20,0.59,0.122),0.0032,rgb(0x596063),6)
            }
            tube(P(s*0.086,0.34,0.125),support,0.011,graphite)
            for y: Float in [0.18,0.61] {
                let screw = P(s*0.27,y,0.122)
                tube(screw,screw+up*0.004,0.006,alloy,6)
            }
        }
        // The brake line runs around the left heel, held to the tray by two clips.
        let line = [P(-0.287,0.748,0.155),P(-0.332,0.595,0.148),P(-0.342,0.52,0.145),
                    P(-0.352,0.27,0.144),P(-0.324,0.15,0.14),P(-0.31,0.08,0.15)]
        for (a,b) in zip(line,line.dropFirst()) { tube(a,b,0.006,graphite,8) }
        for i in [1,3] {
            let p = line[i], d = normalize(line[i+1]-p)
            tube(p-d*0.006,p+d*0.006,0.008,alloy,8,material:12)
        }
        let fitting = line[0], axis = normalize(line[1]-fitting)
        tube(fitting,fitting+axis*0.026,0.010,rgb(0xa7a592),6,material:12)
        let shaft = normalize(column), collar = hub-shaft*0.125
        tube(collar-shaft*0.010,collar+shaft*0.011,0.032,graphite,18)
        tube(collar+shaft*0.011,collar+shaft*0.014,0.029,alloy,18)
    }

    func kartPedals(_ controls: Controls,_ rider: Driver,_ suit: P,_ trim: P, detailed: Bool) {
        for side: Float in [-1,1] {
            let p = KartPedalPose(side:side,pressure:side < 0 ? controls.brake : controls.gas)
            let (hip,knee) = rider.kartLeg(side,ankle:p.ankle)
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
                let stay = P(0.31*side,0.748,0.13)
                tube(stay,p.pivot,0.016,steel,10,material:12)
                tube(p.pivot-across*0.063,p.pivot+across*0.063,0.013,graphite)
                tube(p.pivot+p.tangent*0.065,p.pivot+P(side*0.027,0.13,0.011),0.0045,alloy,8)
                for x: Float in [-0.044,0.044] {
                    tube(P(p.heel.x+x,0.372,0.118),P(p.heel.x+x,0.68,0.118),0.005,steel,6)
                }
            }
        }
    }

    func kartWheel(_ angle: Float,_ rider: Driver,_ suit: P,_ trim: P, detailed: Bool, gloves: P? = nil) {
        let chassis = rotation, base = translation
        let wheel = KartSteeringPose(angle:angle)
        // Build arms in chassis space. Wrists and fingers use the same rotating
        // wheel frame as the grip, including on full opposite lock.
        let left = rider.kartArm(-1,wheel:wheel), rightArm = rider.kartArm(1,wheel:wheel)
        func dress(_ arm: KartArm,_ side: Float) {
            kartSleeve(arm.shoulder,arm.elbow,arm.wrist,side:side,roll:arm.cuffRoll(side,wheel:wheel),suit:suit,trim:trim,detailed:detailed)
        }
        dress(left,-1)
        dress(rightArm,1)
        translation = base+chassis*KartSteeringPose.hub
        rotation = chassis*wheel.axes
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
        for side: Float in [-1,1] {
            let arm = side < 0 ? left : rightArm
            let wrist = wheel.axes.transpose*(arm.wrist-KartSteeringPose.hub)
            kartGlove(side,wrist:wrist,trim:gloves ?? trim,detailed:detailed)
        }
    }

    private func kartSleeve(_ shoulder: P,_ elbow: P,_ wrist: P,side: Float,roll: Float,suit: P,trim: P,detailed: Bool) {
        let upper = normalize(elbow-shoulder), lower = normalize(wrist-elbow)
        let sections = [
            Ring(shoulder-upper*0.069,0.018,0.019), Ring(shoulder-upper*0.047,0.059,0.060),
            Ring(shoulder-upper*0.017,0.076,0.075), Ring(shoulder+upper*0.021,0.078,0.080),
            Ring(shoulder+upper*0.078,0.075,0.074), Ring(shoulder+upper*0.15,0.064,0.066),
            Ring(elbow-upper*0.051,0.061,0.062), Ring(elbow-upper*0.029,0.065,0.064),
            Ring(elbow-upper*0.013,0.056,0.058), Ring(elbow+lower*0.002,0.062,0.061),
            Ring(elbow+lower*0.021,0.055,0.055), Ring(elbow+lower*0.039,0.060,0.058),
            Ring(elbow+lower*0.067,0.060,0.058), Ring(elbow*0.54+wrist*0.46,0.056,0.054),
            Ring(wrist-lower*0.092,0.048,0.048), Ring(wrist-lower*0.068,0.050,0.047),
            Ring(wrist-lower*0.051,0.043,0.043), Ring(wrist-lower*0.030,0.046,0.042),
            Ring(wrist,0.038,0.036)]
        let sides = detailed ? 32 : 14
        // Keep the stripe and cuff together when the forearm swings across
        // the kart. The bend normal stays perpendicular to both sleeve halves.
        let seam = normalize(cross(upper,lower))*side
        // Distribute the cuff rotation from the elbow to the gauntlet.
        let dorsal = normalize(cross(seam,lower))
        let twist = sections.enumerated().map { index,section -> Float in
            if index < 9 { return 0 }
            let t = clamp(dot(section.center-elbow,lower)/0.19)
            return t*t*(3-2*t)*roll
        }
        shell(sections,seam,along,suit,0.10,sides,garment:.cloth,followPath:true,
              twist:twist,creases:[6:0.012,7:0.016,8:0.014,9:-0.008,10:-0.009,15:0.012,16:0.014,17:0.008],
              relief:{ j,d in
                  let bulge = (6...11).contains(j) ? Float(0.004) : 0.002
                  return bulge*(d.x*d.y*3*d.x-d.y*d.y*d.y)*(j.isMultiple(of:2) ? 1 : -0.53)
              }) { j,i in
            let outer = min(i,sides-1-i)
            let panel = j < 5 ? sides/4 : (j < 11 ? sides/6 : sides/4)
            if j < 4 { return outer < panel ? trim*0.84 : suit }
            if outer == panel { return rgb(0x8996a0) }
            if outer < panel { return j < 12 ? rgb(0x536375) : rgb(0x526477) }
            return suit
        }
        // The gauntlet overlaps the sleeve and meets the palm in all wheel poses.
        let cuff = [Ring(wrist-lower*0.074,0.048,0.046),Ring(wrist-lower*0.071,0.052,0.051),
                    Ring(wrist-lower*0.068,0.052,0.051),Ring(wrist-lower*0.065,0.050,0.049),
                    Ring(wrist-lower*0.056,0.049,0.048),Ring(wrist-lower*0.035,0.046,0.045),
                    Ring(wrist-lower*0.030,0.043,0.042),Ring(wrist-lower*0.027,0.045,0.044),
                    Ring(wrist-lower*0.023,0.045,0.044),Ring(wrist-lower*0.019,0.041,0.040),
                    Ring(wrist-lower*0.012,0.042,0.041),Ring(wrist+lower*0.010,0.040,0.038)]
        shell(cuff,seam*cos(roll)+dorsal*sin(roll),along,graphite,0.18,sides,garment:.leather,followPath:true,
              creases:[3:0.002,4:0.006,5:0.005,6:0.003,7:0.003,8:0.003]) { j,i in
            if j == 1 || j == 7 { return rgb(0x949e9f) }
            let outside = min(i,sides-1-i) < sides/3
            return outside && (3...4).contains(j) ? trim*0.72 : graphite
        }
    }

    private func kartGlove(_ side: Float,wrist: P,trim: P,detailed: Bool) {
        // Skin the proximal palm and backhand to the solved cuff. The
        // knuckles, curled digits and thumb stay in the rotating grip frame.
        let grip = P(side*0.162,0,0.022)
        let towards = normalize(grip-wrist)
        let swing = simd_quatf(from:along,to:towards)
        func pt(_ x: Float,_ y: Float,_ z: Float) -> P {
            let t = clamp((-y-0.044)/0.039)
            let point = P(side*x,y,z)
            let delta = point-P(side*0.160,-0.083,-0.031)
            return point+(wrist+swing.act(delta)-point)*(t*t*(3-2*t))
        }
        let palm = rgb(0x34383c), suede = rgb(0x24292e), bone = rgb(0xdcd9cd)
        let radial = across*side
        // Loft along the solved hand axis. A fixed wheel-plane loft
        // folded back through the cuff at the lower grip on full lock.
        let sections = [Ring(wrist-towards*0.006,0.034,0.031),
                        Ring(wrist+towards*0.008,0.036,0.035),
                        Ring(wrist+towards*0.021,0.040,0.039),
                        Ring(wrist+towards*0.035,0.041,0.043),
                        Ring(wrist+towards*0.048,0.038,0.044),
                        Ring(wrist+towards*0.060,0.031,0.041)]
        let sides = detailed ? 24 : 12
        shell(sections,swing.act(radial),swing.act(up),palm,0.19,sides,garment:.leather) { j,i in
            if i >= sides/2 { return suede }
            if i < sides/6 { return palm }
            if i > sides*3/8 { return trim*0.8 }
            return j < 2 ? trim : bone
        }
        if detailed {
            // The floating backhand insert is stitched to the gauntlet below
            // the knuckles. Its thin margins settle into the leather underneath.
            let backAxis = swing.act(radial)
            let widthAxis = swing.act(up)
            func pad(_ run: Float, _ rise: Float, _ width: Float) -> Ring {
                Ring(wrist+towards*run+backAxis*rise,width,0.004)
            }
            // Follow the metacarpals from the wrist instead of blending
            // between two unrelated lock poses in wheel coordinates.
            let back = [pad(0.006,0.034,0.012),pad(0.012,0.036,0.019),
                        pad(0.025,0.040,0.023),pad(0.033,0.041,0.024),
                        pad(0.042,0.039,0.021),pad(0.052,0.035,0.014)]
            shell(back,widthAxis,backAxis,bone,0.12,20,garment:.leather) { j,i in
                if j == 0 || i == 2 || i == 8 { return suede }
                return j == 3 ? bone : trim*0.86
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
