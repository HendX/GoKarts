import Optics
import Foundation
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

// Shared by the cockpit mesh and the touch wheel.
extension KartRim {
    func outline(_ i: Int, segments: Int) -> P {
        let d = unit(2 * .pi * Float(i)/Float(segments))
        if self == .round { return P(d.x*0.162,0,d.y*0.162) }
        let x = copysign(pow(abs(d.x),0.83),d.x)*0.162
        let z = copysign(pow(abs(d.y),0.83),d.y)
        switch self {
        case .flat: return P(x,0,max(-0.103,z*0.152))
        case .yoke: return P(x,0,max(-0.088,z*0.135))
        default: return P(x,0,z*(z < 0 ? 0.126 : 0.144))
        }
    }
    /// Invert the rim profile at each knuckle, in steering-wheel coordinates.
    func gripX(at z: Float) -> Float {
        if self == .round { return sqrt(max(0,0.162*0.162-z*z)) }
        let scale: Float = self == .yoke ? 0.135 : self == .flat ? 0.152 : z < 0 ? 0.126 : 0.144
        let sine = pow(abs(z)/scale,1/0.83)
        return 0.162*pow(max(0,1-sine*sine),0.415)
    }
    func contact(_ side: Float) -> P { P(side*gripX(at:0.022),0,0.022) }
    func openTop(_ i: Int, segments: Int) -> Bool {
        self == .yoke && (segments/8..<3*segments/8).contains(i)
    }
}

struct KartSteeringPose {
    static let base = P(0,0.52,0.2)
    static let hub = P(0,0.321,0.554)
    static let joint = hub+KartSteeringPose(angle:0).axes.columns.1*0.048
    let angle: Float
    let axes: simd_float3x3

    let rim: KartRim
    func grip(_ side: Float) -> P { Self.hub+axes*rim.contact(side) }

    init(angle: Float, rim: KartRim = .sport) {
        self.rim = rim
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
        // A high grip lifts the collarbone slightly. Let the loaded shoulder
        // take the push instead of raising both shoulders with each turn.
        let elevation = clamp((grip.z-KartSteeringPose.hub.z-0.02)*0.074,-0.009,0.012)
        let brace = 0.006*brakeSupport + 0.004*max(0,side*cornerSupport)
        let clavicle = normalize(rest + P(0,min(0.052,slide)-retreat,elevation+brace))*length(rest)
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
        // Let the outside arm carry more of the load. Braking opens both
        // elbows, then releases gradually. Keep the wrist on the same rim.
        let outside = max(0,side*cornerSupport)
        // Add swivel beyond the knee clearance limit. Applying it before
        // solving clearance would cancel the response on the low hand.
        let opening = 0.16*outside + 0.10*brakeSupport
        var low: Float = 0.40, high: Float = 2.1
        // Ease away from the clearance envelope before it meets the
        // resting arm. Keep the whole blend above the solved knee limit.
        if clear(pose(low)) {
            high = low
        } else {
            for _ in 0..<13 {
                let mid = (low+high)*0.5
                if clear(pose(mid)) { high = mid } else { low = mid }
            }
        }
        let room = max(0,0.81-high)
        return pose(min(2.1,high + room*room/0.82 + opening))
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
            let foot = P(s*0.086,0.34,0.125)
            tube(foot,support,0.011,graphite)
            mould(foot,P(0.058,0.042,0.009),steel)
            for side: Float in [-1,1] {
                let bolt = foot+across*side*0.021
                tube(bolt,bolt+up*0.008,0.005,graphite,6)
            }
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

    func kartPedals(_ controls: Controls,_ rider: Driver,_ suit: P,_ trim: P, detailed: Bool,design: SuitDesign = .club) {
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
                  },pattern: { j,i in
                let stripe = min(i,legSides-1-i)
                if design == .heritage && (stripe == 2 || stripe == 4) { return white }
                if design == .chevron && (j == 3 || j == 9) { return trim }
                if design == .enduro && stripe < legSides/5 { return graphite }
                if stripe == 0 { return rgb(0xc4c6bf) }
                if stripe == 1 { return trim*0.80 }
                let face = side > 0 ? i : legSides-1-i
                if (3...9).contains(j) && (legSides/9...legSides*4/9).contains(face) {
                    return (j == 4 || j == 8) ? rgb(0x3c4958) : rgb(0x435160)
                }
                return stripe < legSides/4 ? rgb(0x485769) : suit
            })
            let sole = normalize(p.toe-p.heel)
            let instep = normalize(cross(across,sole))
            let footLength = distance(p.heel,p.toe)
            func shoe(_ t: Float,_ h: Float) -> P { p.heel + sole*(footLength*t) + instep*h }
            shell([Ring(shoe(-0.025,0.028),0.032,0.025),Ring(shoe(0.08,0.046),0.044,0.045,0.7),
                   Ring(shoe(0.22,0.052),0.047,0.052),Ring(shoe(0.47,0.039),0.046,0.039),
                   Ring(shoe(0.75,0.027),0.050,0.027,0.72),Ring(shoe(0.94,0.023),0.045,0.023,0.72),
                   Ring(shoe(1,0.015),0.033,0.014)],across,instep,leather,0.24,20,pattern: { j,i in
                if i >= 8 { return carbon }
                if j == 4 { return rgb(0x63686b) }
                if (i == 1 || i == 6) && j < 4 { return trim }
                if j <= 1 { return graphite }
                return leather
            })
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

    func kartWheel(_ angle: Float,_ rider: Driver,_ suit: P,_ trim: P, detailed: Bool, gloves: P? = nil,
                   design: SuitDesign = .club, gloveDesign: GloveDesign = .race,
                   rim: KartRim = .sport, binding: WheelBinding = .amber, speed: Float = 0, elapsed: Float = 0) {
        let chassis = rotation, base = translation
        let wheel = KartSteeringPose(angle:angle,rim:rim)
        // Build arms in chassis space. Wrists and fingers use the same rotating
        // wheel frame as the grip, including on full opposite lock.
        let left = rider.kartArm(-1,wheel:wheel), rightArm = rider.kartArm(1,wheel:wheel)
        func dress(_ arm: KartArm,_ side: Float) {
            kartSleeve(arm.shoulder,arm.elbow,arm.wrist,side:side,roll:arm.cuffRoll(side,wheel:wheel),suit:suit,trim:trim,gauntlet:gloves ?? trim,detailed:detailed,design:design,glove:gloveDesign)
        }
        dress(left,-1)
        dress(rightArm,1)
        translation = base+chassis*KartSteeringPose.hub
        rotation = chassis*wheel.axes
        defer { rotation = chassis; translation = base }

        let grip = rgb(0x25262a)
        let plate = rim == .round ? rgb(0x878b8c) : rgb(0x353b3e)
        let indexInk = binding.ink
        let segments = detailed ? 96 : 32, sides = detailed ? 16 : 8
        func outline(_ i: Int) -> P { rim.outline(i,segments:segments) }
        func openTop(_ i: Int) -> Bool { rim.openTop(i,segments:segments) }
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
                let shoulder = clamp((abs(centre.x)-0.10)/0.06)
                let thumb = shoulder * max(0,1-abs(centre.z-0.074)/0.033)
                let radius: Float = 0.016 + 0.004*shoulder + thumb*max(0,-d.x)*0.006
                let point = centre + n*radius
                ring.append(Vertex(position:Q(world(point),1),color:Q(grip,0),normal:Q(normals*n,0.22)))
            }
        }
        for i in 0..<segments {
            if openTop(i) {
                if i == segments/8 || i == 3*segments/8-1 {
                    let end = i == segments/8 ? i : i+1
                    let dir = normalize(outline(end+1)-outline(end-1)) * (i == end ? Float(1) : -1)
                    let tip = outline(end)
                    // Raised collar and recessed end plug, on the exposed grip axis.
                    tube(tip-dir*0.004,tip+dir*0.002,0.0194,carbon,16)
                    tube(tip+dir*0.002,tip+dir*0.006,0.0188,indexInk,16)
                    tube(tip+dir*0.006,tip+dir*0.007,0.014,grip,16)
                }
                continue
            }
            let marker = abs(Float(i)+0.5-Float(segments)/4)/Float(segments)
            let centre = (outline(i)+outline(i+1))*0.5
            let panel = abs(centre.x) > 0.124
            let band = marker < 0.014
            let color = band ? indexInk : marker < 0.027 ? carbon : panel ? rgb(0x383c42) : grip
            for j in 0..<sides {
                let k = (j+1)%sides, next = ((i+1)%segments)*sides
                func sector(_ index: Int, _ u: Int, _ v: Int) -> Vertex {
                    var point = ring[index]
                    if detailed {
                        let arc = Float(u)/Float(segments)*0.96
                        let width = Float(v)/Float(sides)*0.114
                        point.position.w = Float(bitPattern:UInt32(halfBits(arc)) | UInt32(halfBits(width))<<16)
                    }
                    // Inlaid piping at the seam ends where the grip panels meet.
                    let welt = detailed && panel && j == sides*5/8 && abs(centre.z) > 0.068
                    point.color = Q(welt ? indexInk*0.65 : color,detailed ? 30 : 0)
                    return point
                }
                let a = sector(i*sides+j,i,j), b = sector(next+j,i+1,j)
                let c = sector(next+k,i+1,j+1), e = sector(i*sides+k,i,j+1)
                vertices.append(contentsOf:[a,b,c,c,e,a])
            }
        }
        // Split spokes leave daylight through the web of the wheel.
        func spoke(_ a: P,_ b: P,_ r: Float,_ tip: Float) {
            let dir = normalize(b-a), wide = normalize(cross(dir,along))
            let web = detailed ? [
                Ring(a,r,0.006,0.42),Ring(a+(b-a)*0.32,r*0.84,0.005,0.36),
                Ring(a+(b-a)*0.72,tip*0.78,0.004,0.37),Ring(b,tip*1.24,0.006,0.42)
            ] : [Ring(a,r,0.005,0.42),Ring(b,tip,0.005,0.42)]
            shell(web,wide,along,plate,0.57,12,pattern: { _,i in
                i == 7 || i == 10 ? rgb(0x78838a) : plate
            })
        }
        let bottom = outline(segments*3/4).z
        for s: Float in [-1,1] {
            switch rim {
            case .round:
                // Three broad pressed alloy arms, one common lower web.
                spoke(P(s*0.022,0,0.008),P(s*0.156,0.003,0.017),0.024,0.016)
            case .flat:
                spoke(P(s*0.025,0,0.008),P(s*0.155,0.003,0.037),0.021,0.017)
                spoke(P(s*0.016,0,-0.024),P(s*0.082,0.004,bottom),0.013,0.010)
            case .yoke:
                spoke(P(s*0.022,0,0.015),P(s*0.150,0.005,0.054),0.016,0.011)
                spoke(P(s*0.020,0,-0.017),P(s*0.150,0.005,-0.028),0.016,0.013)
            case .sport:
                spoke(P(s*0.023,0.002,0.018),P(s*0.154,0.005,0.058),0.018,0.013)
                spoke(P(s*0.027,0.002,-0.012),P(s*0.154,0.005,0.023),0.012,0.009)
                spoke(P(s*0.020,0,-0.018),P(s*0.032,0.004,bottom+0.006),0.009,0.012)
            }
        }
        if rim == .round { spoke(P(0,0,-0.022),P(0,0.003,bottom),0.022,0.014) }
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
        // Keep the screen, fasteners and text in rim space. Shrink around the
        // mounting face so the housing still meets the hub at full steering lock.
        tube(P(0,-0.019,0),P(0,-0.032,0),0.019,graphite,16)
        let rimAxes = rotation, hub = translation
        let mount = P(0,-0.029,0.017)
        rotation = rimAxes * Float(0.89)
        translation = hub + rimAxes * mount - rotation * mount
        kartDisplay(speed:speed,elapsed:elapsed,detailed:detailed,ink:indexInk)
        rotation = rimAxes
        translation = hub
        if detailed {
            // Interpolate the actual leather facets so the thread follows
            // variable grip thickness, including the corners of a D-cut.
            func seam(_ i: Int, _ t: Float, _ cross: Float) -> P {
                func node(_ segment: Int) -> P {
                    let n = (segment % segments)*sides + sides*5/8
                    let v = ring[n], w = ring[n+1]
                    let p = v.position+(w.position-v.position)*cross
                    let normal = v.normal+(w.normal-v.normal)*cross
                    return P(p.x,p.y,p.z)+P(normal.x,normal.y,normal.z)*0.00065
                }
                let a = node(i)
                return a+(node(i+1)-a)*t
            }
            let thread = binding.ink*0.74
            for i in 0..<segments where !openTop(i) && abs(Float(i)+0.5-Float(segments/4)) > 2 {
                if abs(outline(i).x) > 0.144 { continue }
                let a = seam(i,0.08,0.18), b = seam(i,0.78,0.78)
                let c = seam(i,0.08,0.43), d = seam(i,0.78,1.0)
                // seam is already in world space.
                let normal = normalize(cross(c-a,b-a))
                for x in [a,c,d,d,b,a] {
                    vertices.append(Vertex(position:Q(x,1),color:Q(thread,0),normal:Q(normal,0.17)))
                }
            }
        }
        for side: Float in [-1,1] {
            let arm = side < 0 ? left : rightArm
            let wrist = wheel.axes.transpose*(arm.wrist-KartSteeringPose.hub)
            kartGlove(side,wrist:wrist,rim:rim,trim:gloves ?? trim,detailed:detailed,design:gloveDesign)
        }
    }

    private func kartDisplay(speed: Float,elapsed: Float,detailed: Bool,ink: P) {
        let units = SpeedDisplay.current
        // Extrude an octagonal housing along the steering axis. The flange
        // seats on the rotating hub and the glass sits behind the raised sealing lip.
        let housing = P(0,-0.038,0.017)
        func edge(_ inset: Float,_ depth: Float) -> [P] {
            let x = 0.093-inset, z = 0.055-inset
            return [P(-x+0.011,0,z),P(x-0.011,0,z),P(x,0,z-0.012),
                    P(x-0.004,0,-z+0.012),P(x-0.016,0,-z),P(-x+0.016,0,-z),
                    P(-x+0.004,0,-z+0.012),P(-x,0,z-0.012)].map { housing+$0-along*depth }
        }
        func bridge(_ a: [P],_ b: [P],_ paint: P) {
            for i in a.indices {
                let j = (i+1)%a.count
                quad(a[i],a[j],b[j],b[i],paint)
            }
        }
        let back = edge(0.009,-0.009), rim = edge(0,0.017), lip = edge(0.003,0.021)
        let seal = edge(0.009,0.021), lens = edge(0.011,0.018)
        bridge(back,rim,graphite)
        bridge(rim,lip,rgb(0x646e76))
        bridge(lip,seal,rgb(0x212830))
        bridge(seal,lens,rgb(0x080b11))
        let screen = housing-along*0.0186
        for i in back.indices {
            let j = (i+1)%back.count
            tri(housing+along*0.009,back[j],back[i],carbon)
            tri(housing-along*0.018,lens[i],lens[j],rgb(0x071018),20)
        }
        guard detailed else { return }
        for side: Float in [-1,1] {
            for height: Float in [-0.034,0.035] {
                let socket = housing+P(side*(height > 0 ? 0.086 : 0.083),-0.0211,height)
                tube(socket,socket-along*0.001,0.0034,alloy,12,material:12)
                tube(socket-along*0.001,socket-along*0.0012,0.0018,carbon,6)
            }
        }
        // Inset registration strip on the bezel, aligned with the
        // rotating centre marker at neutral. The rubber surround stays dark.
        for s: Float in [-1,1] {
            let a = housing+P(0.016*s,-0.0213,0.048)
            let b = a+across*(0.051*s)
            quad(a,b,b+up*0.0025-across*(0.003*s),a+up*0.0025,ink)
        }
        let divider = screen-up*0.007
        quad(divider-across*0.067,divider+across*0.067,divider+across*0.067+up*0.001,divider-across*0.067+up*0.001,rgb(0x465660))
        word(units == .metric ? "KM/H" : "MPH",screen+P(0.043,0,0.013),0.015,rgb(0xffbd42),material:22)
        if let instrumentDigits {
            instrumentDigits(self,screen)
            return
        }
        let seconds = Int(max(0,elapsed)*100)
        let time = String(format:"%d:%02d.%02d",seconds/6000,seconds/100%60,seconds%100)
        word(String(units.reading(speed)),screen+P(-0.026,0,0.015),0.034,rgb(0xd9e6ec),material:22)
        word(time,screen-up*0.023,0.021,rgb(0x54dfc3),material:22)
    }

    private func kartSleeve(_ shoulder: P,_ elbow: P,_ wrist: P,side: Float,roll: Float,suit: P,trim: P,gauntlet: P,detailed: Bool,design: SuitDesign,glove: GloveDesign) {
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
        // Cloth bunches on the inside of a flexing elbow. Keep the outside
        // seam stretched and blend continuously as the arm extends.
        let bend = clamp((1-dot(upper,lower))*0.86)
        let inside = normalize(lower-upper+seam*0.0001)
        shell(sections,seam,along,suit,0.10,sides,garment:.cloth,followPath:true,
              twist:twist,creases:[6:0.012,7:0.016,8:0.014,9:-0.008,10:-0.009,15:0.012,16:0.014,17:0.008],
              relief:{ j,d in
                  let compression = max(0,d.y*dot(dorsal,inside))
                  let bulge: Float = (6...11).contains(j) ? 0.002+0.005*bend*compression : 0.0018
                  let fold = d.x*d.y*3*d.x-d.y*d.y*d.y
                  return bulge*fold*(j.isMultiple(of:2) ? 1 : -0.53)
              },pattern: { j,i in
            let outer = min(i,sides-1-i)
            let panel = j < 5 ? sides/4 : (j < 11 ? sides/6 : sides/4)
            // Keep the fabric layout registered to the twisted sleeve at
            // both detail levels. Match the shoulder and leg panel colours.
            let panelIndex = outer*16/sides
            switch design {
            case .heritage:
                if panelIndex == 2 || panelIndex == 4 { return white }
                if panelIndex == 3 || j < 3 { return trim }
                return suit
            case .chevron:
                let band = 12 + panelIndex/2
                if j == band { return white }
                if j == band+1 || j == band+2 || j < 4 { return trim }
                return panelIndex < 2 ? graphite : suit
            case .enduro:
                if j == 5 || j == 14 { return trim }
                if j == 13 { return trim*0.72 }
                return panelIndex < 3 || (7...10).contains(j) ? graphite : suit
            case .club: break
            }
            if j < 4 { return outer < panel ? trim*0.84 : suit }
            if outer == panel { return rgb(0xb6c5ce) }
            if outer == panel-1 && j >= 11 { return trim }
            if outer == panel-2 && j >= 11 { return suit*0.67 }
            if outer < panel { return j < 12 ? rgb(0x536375) : rgb(0x526477) }
            return suit
        })
        // The gauntlet overlaps the sleeve and meets the palm in all wheel poses.
        let cuff = [Ring(wrist-lower*0.074,0.048,0.046),Ring(wrist-lower*0.071,0.052,0.051),
                    Ring(wrist-lower*0.068,0.052,0.051),Ring(wrist-lower*0.065,0.050,0.049),
                    Ring(wrist-lower*0.056,0.049,0.048),Ring(wrist-lower*0.035,0.046,0.045),
                    Ring(wrist-lower*0.030,0.043,0.042),Ring(wrist-lower*0.027,0.045,0.044),
                    Ring(wrist-lower*0.023,0.045,0.044),Ring(wrist-lower*0.019,0.041,0.040),
                    Ring(wrist-lower*0.012,0.042,0.041),Ring(wrist+lower*0.010,0.040,0.038)]
        shell(cuff,seam*cos(roll)+dorsal*sin(roll),along,graphite,0.18,sides,garment:.leather,followPath:true,
              creases:[3:0.002,4:0.006,5:0.005,6:0.003,7:0.003,8:0.003],pattern: { j,i in
            if glove == .classic { return j == 3 || j == 5 ? white : gauntlet*0.87 }
            if glove == .stealth { return j == 7 ? gauntlet : graphite*0.46 }
            if glove == .split && j < 6 { return j < 3 ? white : gauntlet }
            if j == 1 || j == 7 { return rgb(0x949e9f) }
            let outside = min(i,sides-1-i) < sides/3
            if j == 4 && outside { return gauntlet*0.82 }
            if j == 3 && outside { return gauntlet }
            if j == 8 { return gauntlet*0.58 }
            return graphite
        })
    }

    private func kartGlove(_ side: Float,wrist: P,rim: KartRim,trim: P,detailed: Bool,design: GloveDesign) {
        // Skin the proximal palm and backhand to the solved cuff. The
        // knuckles, curled digits and thumb stay in the rotating grip frame.
        let grip = rim.contact(side)
        let towards = normalize(grip-wrist)
        let swing = simd_quatf(from:along,to:towards)
        func pt(_ x: Float,_ y: Float,_ z: Float) -> P {
            let t = clamp((-y-0.044)/0.039)
            let point = P(side*x,y,z)
            let delta = point-P(side*0.160,-0.083,-0.031)
            return point+(wrist+swing.act(delta)-point)*(t*t*(3-2*t))
        }
        let palm = rgb(0x34383c), suede = rgb(0x24292e)
        let bone: P = design == .stealth ? rgb(0x454951) : design == .classic ? trim : rgb(0xdcd9cd)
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
        shell(sections,swing.act(radial),swing.act(up),palm,0.19,sides,garment:.leather,pattern: { j,i in
            if i >= sides/2 { return suede }
            if i < sides/6 { return palm }
            if i > sides*3/8 { return trim*0.8 }
            return j < 2 ? trim : bone
        })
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
            shell(back,widthAxis,backAxis,bone,0.12,20,garment:.leather,pattern: { j,i in
                if design == .stealth { return j == 2 ? trim : suede }
                if design == .classic { return j == 1 || j == 3 ? white : trim }
                if design == .split { return i < 5 ? trim : bone }
                if j == 0 || i == 2 || i == 8 { return suede }
                return j == 3 ? bone : trim*0.86
            })
            // Articulated knuckle pads, set into the back of each finger
            // with a short expansion gap between pads.
            for index in 0..<4 {
                let z = 0.056-Float(index)*0.019
                let outer = rim.gripX(at:z) + (index == 3 ? 0.018 : 0.022)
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
            let r: Float = finger == 3 ? 0.0081 : 0.0096
            let x = rim.gripX(at:z)
            let curl: Float = finger == 3 ? 0.83 : finger == 0 ? 0.92 : 1
            var route = [Ring(pt(x+0.008,-0.048,z-0.009),r*1.20,r*1.2),
                         Ring(pt(x+0.021,-0.036,z),r*1.20,r*1.13)]
            // Curl the phalanges around the outside of the actual rim,
            // allowing a small compression of the pads at the contact patch.
            let count = detailed ? 9 : 5
            for i in 0...count {
                let t = Float(i)/Float(count)
                let angle = -0.74 + t*2.94*curl
                let height = z+0.003-0.008*t*t
                let thickness = r*(1-0.24*t)
                let radius = 0.019+thickness
                let point = pt(rim.gripX(at:height)+cos(angle)*radius,sin(angle)*radius,height)
                route.append(Ring(point,r*(1.05-0.20*t),thickness))
            }
            let end = route.last!.center
            let axis = normalize(end-route[route.count-2].center)
            route.append(Ring(end+axis*r*0.52,r*0.62,r*0.58))
            route.append(Ring(end+axis*r*0.82,0.0004,0.0004))
            shell(route,up,along,suede,0.16,detailed ? 12 : 6,garment:.leather,followPath:true,pattern: { j,i in
                if design == .split && finger >= 2 && j < 6 { return bone }
                if design == .stealth && j < 6 { return j == 2 ? trim : suede }
                if j < 2 { return trim*0.89 }
                if j == 2 || j == 4 { return suede }
                if j < 6 { return i == 0 ? trim : bone*0.93 }
                return palm
            })
        }
        let thumb = [Ring(pt(0.146,-0.060,0.009),0.020,0.020),Ring(pt(0.136,-0.048,0.029),0.019,0.018),
                     Ring(pt(0.130,-0.029,0.047),0.016,0.016),Ring(pt(0.133,-0.011,0.055),0.013,0.014),
                     Ring(pt(0.132,0.003,0.054),0.011,0.012),Ring(pt(0.135,0.013,0.050),0.009,0.010),
                     Ring(pt(0.139,0.018,0.048),0.003,0.004)]
        shell(thumb,radial,up,palm,0.15,detailed ? 16 : 8,garment:.leather,followPath:true,pattern: { j,_ in j < 2 ? trim*0.86 : suede })
    }
}
