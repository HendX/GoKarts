import RacingCore
import simd

// Visual fitment only. Race numbers, paint and physics never select a shell.
enum WheelProtection {
    case open, integrated
    static func fitment(for vehicle: Vehicle, at track: Circuit) -> Self {
        vehicle == .electric && track.venue == .hindmarsh ? .integrated : .open
    }
}

extension Vehicle {
    func handwheelAngle(input: Float) -> Float {
        clamp(input,-1,1)*(self == .formula ? Float.pi : Float.pi*0.55)
    }
}

extension Mesh {
    func buildVehicle(_ pose: Pose,_ vehicle: Vehicle,_ camera: Camera, _ motion: Motion, _ posture: Posture, _ rider: Driver, lean: LeanReading? = nil, kartPaint: P = lime, livery: P? = nil, protection: WheelProtection = .open, raceNumber: Int = 27, shells: KartShellCache? = nil, appearance: DriverLook? = nil, lapElapsed: Float = 0) {
        vertices.reserveCapacity(63000)
        place(pose.point,pose.forward)
        let car = vehicle == .formula
        let fleet = protection == .integrated && vehicle == .electric
        let hireKart = shells?.usesHireKartAsset(for:vehicle) == true
        let driverView = camera == .driver
        let paint = livery ?? (car ? rgb(0x129eaa) : vehicle == .rt8 ? rgb(0x2784b7) : kartPaint)
        let black = rgb(0x11131c), suit = appearance?.suit.paint ?? rgb(0x27314a)
        let handwheel = rider.handwheel
        let rear = motion.rightRearShare(vehicle,posture)
        func lift(_ side: Float) -> Float {
            if let gap = motion.rearClearance { return side > 0 ? gap.y : gap.x }
            let load = side > 0 ? rear : 1-rear
            return car ? 0 : KartRear.lift(load)
        }
        let body: Float = car ? 0.12 : 0
        translation = up*motion.vibration
        for s: Float in [-1,1] {
            for f: Float in [-1,1] {
                let radius: Float = car ? 0.36 : (fleet && f > 0 ? FleetTyre.frontRadius : KartRear.radius)
                let y = f*(car ? 1.58 : -KartRear.longitudinal)
                let x = s*(car ? 0.82 : KartRear.halfTrack)
                let hub = P(x,y,radius+(f < 0 ? lift(s) : 0))
                let half: Float
                if car { half = f < 0 ? 0.197 : 0.154 }
                else if fleet { half = f < 0 ? FleetTyre.rearHalfWidth : FleetTyre.frontHalfWidth }
                else { half = f < 0 ? 0.115 : 0.092 }
                let heading = f > 0 ? vehicle.frontWheelAngle(rack:motion.roadAngle,offset:x) : 0
                let axle = P(s*cos(heading),-s*sin(heading),0)
                if car {
                    for h: Float in [0.11,0.19] {
                        tube(P(0,y+0.15,h+body),hub,0.021,steel)
                        tube(P(0,y-0.14,h+body),hub,0.02,black)
                    }
                } else if f > 0 {
                    // Kart stub axles mount on kingpins on the welded frame.
                    let pin = P(s*0.465,y,radius)
                    tube(P(s*0.30,y-0.09,0.115),pin,0.025,hireKart ? rgb(0xd5a32d) : paint)
                    tube(pin-up*0.042,pin+up*0.04,0.013,alloy)
                    tube(pin,hub,0.016,steel)
                    let forward = P(sin(heading),cos(heading),0)
                    let arm = pin-axle*0.033-forward*0.068+up*0.024
                    tube(pin,arm,0.010,graphite)
                    let joint = P(0,0.43,0.195), rod = normalize(arm-joint)
                    tube(joint,arm,0.0055,alloy,8,material:12)
                    if driverView {
                        tube(joint+rod*0.054,arm-rod*0.046,0.009,alloy,10,material:12)
                        for nut in [joint+rod*0.056,arm-rod*0.053] {
                            tube(nut,nut+rod*0.008,0.012,graphite,6)
                        }
                        tube(arm-up*0.011,arm+up*0.011,0.015,alloy,10,material:12)
                        tube(arm+up*0.011,arm+up*0.018,0.009,graphite,6)
                    }
                }
                let share = f < 0 ? rear : motion.rightFrontShare(vehicle)
                let pressure = s > 0 ? share : 1-share
                let squash: Float = car ? 0 : 0.009*clamp(pressure*1.35)
                slick(hub,axle,P(sin(heading),cos(heading),0),half,radius,paint,motion.wheelTravel,
                      highlight:f < 0 && !car ? lean?.tyre(left:s < 0) : nil,hireRim:hireKart,squash:squash,speed:pose.speed)
            }
            if car {
                formulaSidepod(s,paint:paint)
            } else if !hireKart {
                tube(P(0.31*s,-0.68,0.13),P(0.31*s,0.8,0.13),0.032,red,16,material:18)
                tube(P(0.31*s,-0.25,0.15),P(0.44*s,-0.255,0.2),0.017,alloy)
                tube(P(0.31*s,0.22,0.15),P(0.44*s,0.22,0.2),0.017,alloy)
            }
        }
        if car {
            // Form the halo around the helmet and taper its centre support
            // towards the driver so the sightline into a corner stays open.
            for side: Float in [-1,1] {
                let rim = (0...14).map { i -> P in
                    let angle = Float(i)*Float.pi/28
                    return P(side*0.384*sin(angle),0.52*cos(angle)-0.025,1.205+0.025*sin(angle))
                }
                pipe(rim,0.026,graphite)
                tube(rim.last!,P(side*0.337,-0.41,0.74),0.027,graphite,end:0.049)
                tube(P(side*0.32,0.28,0.58),P(side*0.61,0.38,0.64),0.017,carbon)
                mould(P(side*0.63,0.39,0.67),P(0.19,0.095,0.086),paint)
                box(P(side*0.63,0.34,0.67),P(0.153,0.009,0.056),rgb(0x78909d))
            }
            shell([Ring(P(0,0.66,0.61),0.031,0.072),Ring(P(0,0.57,0.93),0.015,0.051),
                   Ring(P(0,0.495,1.207),0.022,0.059)],across,along,graphite,0.28,14)
            mould(P(0,0,0.14),P(1.62,2.71,0.13),black)
            shell([Ring(P(0,0.35,0.385),0.32,0.28,0.72),Ring(P(0,0.7,0.391),0.29,0.264,0.68),
                   Ring(P(0,1.7,0.32),0.15,0.18,0.75),Ring(P(0,2.17,0.22),0.095,0.098)],
                  across,up,paint,0.7,pattern: { _,i in
                if i == 4 || i == 8 { return rgb(0xe9c674) }
                return (5...7).contains(i) ? rgb(0x24465a) : paint
            })
            formulaAero(paint,number:raceNumber)
        } else {
            let bodyStart = vertices.count
            if let shells {
                let parts = shells.body(vehicle,paint:paint,braking:pose.reverseGear || pose.input.brake>0.04,number:raceNumber,fleet:fleet,wrap:appearance?.vinyl ?? .classic,decal:appearance?.decal)
                appendRigidBody(parts.vertices)
            } else {
                fixedKartBody(vehicle,paint:paint,braking:pose.reverseGear || pose.input.brake>0.04,raceNumber:raceNumber,fleet:fleet,wrap:appearance?.vinyl ?? .classic,decal:appearance?.decal)
            }
            // Recolour only this instance, never the cached brake-on shell.
            if pose.reverseGear {
                for i in bodyStart..<vertices.count where vertices[i].color.w == 24 {
                    vertices[i].color = Q(0.86,0.94,1,24)
                }
            }
            tube(P(-0.54,-0.53,0.15+lift(-1)),P(0.54,-0.53,0.15+lift(1)),0.024,steel,14,material:12)
            if !driverView {
                translation.y += rider.seatOffset
                seat()
                translation.y -= rider.seatOffset
            }
        }

        rotation = simd_float3x3(simd_quatf(angle:motion.roll,axis:P(0,1,0)))
        let hub = car ? P(0,0.313,0.49+body) : KartSteeringPose.hub
        if car {
            tube(KartSteeringPose.base,hub,0.026,steel)
        } else {
            // An angled boss joins the inclined column to the grip axis.
            let joint = KartSteeringPose.joint
            tube(KartSteeringPose.base,joint,0.018,steel)
            oval(joint,P(repeating:0.028),graphite,12,rings:6)
            tube(joint,hub,0.024,alloy)
            if driverView {
                let shaft = normalize(joint-KartSteeringPose.base)
                let collar = joint-shaft*0.064
                tube(collar-shaft*0.014,collar+shaft*0.014,0.026,graphite,16)
                for side: Float in [-1,1] {
                    tube(collar+shaft*side*0.014,collar+shaft*side*0.019,0.022,alloy,16,material:12)
                }
            }
        }
        if car {
            func rim(_ i: Int) -> P {
                let spoke = unit(Float(i)*Float.pi/10)
                let profile = V(clamp(spoke.x*1.37,-1,1),clamp(spoke.y,-0.68,0.72))
                let v = V(profile.x*cos(handwheel)+profile.y*sin(handwheel),
                          profile.y*cos(handwheel)-profile.x*sin(handwheel))
                return hub+P(v.x*0.166,v.y*0.063,v.y*0.146)
            }
            for i in 0..<20 { tube(rim(i),rim(i+1),0.017,i==5 ? paint : black,6) }
            tube(rim(0),rim(10),0.023,steel)
            tube(hub,rim(15),0.016,steel)
            oval(hub,P(0.057,0.036,0.054),rubber,10,rings:5)
            tube(rim(5),rim(5)+(hub-rim(5))*0.23,0.019,white,8)
            for s: Float in [-1,1] {
                let hand = rim(s>0 ? 0 : 10)
                let shoulder = rider.pivot+rider.spine*P(0.166*s,0.036,0.315)
                let elbow = rider.elbow(shoulder,hand,s)
                tube(elbow,hand,0.059,suit,10,end:0.043)
                oval(hand,P(0.053,0.064,0.061),paint,10,rings:6)
                if !driverView {
                    tube(shoulder,elbow,0.083,suit,12,end:0.059)
                    oval(shoulder,P(0.08,0.095,0.077),paint,12,rings:6)
                }
            }
        } else {
            let tailoring = appearance?.tailoring ?? .club
            kartPedals(pose.input,rider,suit,appearance?.trimColour.paint ?? paint,detailed:driverView,design:tailoring)
            if driverView { kartFootwell() }
            kartWheel(handwheel,rider,suit,appearance?.trimColour.paint ?? paint,detailed:driverView,gloves:appearance?.gloves.paint,
                      design:tailoring,gloveDesign:appearance?.gloveDesign ?? .race,rim:appearance?.rim ?? .sport,binding:appearance?.binding ?? .amber,speed:pose.speed,elapsed:lapElapsed)
        }
        if car {
            for side: Float in [-1,1] {
                tube(P(side*0.335,-0.02,0.645),P(side*0.29,0.6,0.626),0.043,carbon,8)
                tube(P(side*0.29,0.6,0.626),P(0,0.63,0.637),0.035,carbon,8)
            }
            // Mount the display, shift lights and buttons on the same column
            // as the grips, leaving the cockpit surround fixed to the chassis.
            let chassis = rotation
            translation += chassis*hub
            let column = normalize(P(0,-0.146,0.063))
            rotation = chassis*simd_float3x3(simd_quatf(angle:-handwheel,axis:column))
            let dash = P(0,0.007,0.07)
            mould(dash,P(0.28,0.085,0.129),carbon)
            box(dash+P(0,-0.049,0.01),P(0.153,0.014,0.06),ink)
            for i in -6...6 {
                let color = i < 0 ? lime : i < 4 ? red : cyan
                let lit = motion.engineRPM > 8100+Float(i+6)*312
                box(dash+P(Float(i)*0.016,-0.048,0.06),P(0.011,0.012,0.009),lit ? color : color*0.25)
            }
            for side: Float in [-1,1] {
                oval(dash+P(side*0.111,-0.048,0.01),P(repeating:0.017),side < 0 ? red : lime,8,rings:4)
            }
            // Other scene geometry is placed using the same mesh.
            rotation = chassis
            translation -= chassis*hub
        }
        if driverView { return }
        let frame = rotation, base = translation
        if car { oval(rider.pivot+P(0,-0.077,0.092),P(0.24,0.133,0.21),ink) }
        tube(rider.pivot+rider.spine*(up*0.34),rider.head-up*0.09,0.09,black)
        translation = base+frame*rider.pivot
        rotation = frame*rider.spine
        if car {
            shell([Ring(up*0.03,0.167,0.129),Ring(up*0.2,0.192,0.153),
                   Ring(up*0.29,0.213,0.157),Ring(up*0.336,0.212,0.143),
                   Ring(up*0.373,0.163,0.108),Ring(up*0.39,0.109,0.097)],
                  across,along,suit,0.1,32,pattern: { j,i in
                if j==4 { return paint }
                if j==3 { return i>20 && i<27 ? suit : paint }
                return i==20 || i==27 ? white : suit
            })
        } else {
            // Lumbar support against the bucket, upper back into the
            // shoulder yoke and neck pitched slightly forwards under the chin.
            let torso = [Ring(P(0,0.012,-0.075),0.142,0.107),Ring(up*0.023,0.160,0.122),
                         Ring(up*0.092,0.150,0.119),Ring(up*0.110,0.157,0.125),
                         Ring(P(0,-0.010,0.144),0.156,0.121),Ring(P(0,-0.028,0.215),0.172,0.136),
                         Ring(P(0,-0.034,0.304),0.194,0.141),Ring(P(0,-0.028,0.354),0.202,0.135),
                         Ring(P(0,-0.023,0.383),0.196,0.125),Ring(P(0,-0.019,0.408),0.152,0.107),
                         Ring(P(0,-0.014,0.426),0.104,0.086),Ring(P(0,-0.012,0.438),0.099,0.085)]
            let collar = [Ring(P(0,-0.015,0.420),0.104,0.102),
                          Ring(P(0,-0.014,0.432),0.112,0.100),
                          Ring(P(0,-0.012,0.453),0.104,0.095),
                          Ring(P(0,-0.012,0.457),0.100,0.093)]
            shell(collar,across,along,graphite,0.1,24,garment:.cloth,pattern: { j,_ in
                j == 2 ? (appearance?.trimColour.paint ?? paint)*0.65 : graphite
            })
            // Blend each sleeve root into the upper chest while keeping
            // the collar, harness centre and lumbar seam on the spine.
            let rim = KartSteeringPose(angle:handwheel)
            let lhs = rider.shoulderShift(-1,grip:rim.grip(-1))
            let rhs = rider.shoulderShift(1,grip:rim.grip(1))
            let yoke: [Float] = [0,0,0,0,0,0.22,0.65,1,1,0.48,0,0]
            shell(torso,across,along,suit,0.1,32,garment:.cloth,creases:[3:0.012,4:0.014],
                  skin:{ j,d in (d.x < 0 ? lhs : rhs)*(yoke[j]*d.x*d.x) }) { j,i in
                let side = min(i%16,15-i%16)
                if j == 10 { return graphite }
                let trim = appearance?.trimColour.paint ?? paint
                switch appearance?.tailoring ?? .club {
                case .heritage:
                    if side == 3 || side == 5 { return white }
                    if side == 4 || side < 2 { return trim }
                    if j == 7 { return trim*0.82 }
                case .chevron:
                    let band = 4 + side/2
                    if j == band { return white }
                    if j == band+1 || j == band+2 { return trim }
                    if side < 3 { return graphite }
                case .enduro:
                    if j == 8 || j == 4 { return trim }
                    if j == 7 { return trim*0.72 }
                    if side < 4 { return carbon }
                case .club: break
                }
                if j >= 7 && side < (j == 7 ? 3 : 5) { return (appearance?.trimColour.paint ?? paint)*0.85 }
                if side == 3 { return rgb(0xc4c7c3) }
                if side < 3 { return rgb(0x4a5b69) }
                if i == 8 && j > 2 { return graphite }
                return suit
            }
        }
        word("EMU KARTS",car ? P(0,-0.159,0.29) : P(0,-0.176,0.301),0.026,white)
        if vehicle == .rt8 { rt8Harness() }
        for side: Float in [-1,1] {
            tube(P(0.11*side,-0.136,0.28),P(0.165*side,-0.096,0.19),0.015,paint)
        }
        translation = base+frame*rider.head
        rotation = frame*rider.helmet
        let start = vertices.count
        helmet(appearance?.stripe.paint ?? paint,scale:car ? 1 : 0.80,primary:appearance?.helmet.paint ?? rgb(0xf4f6fc),
               tint:appearance?.visor ?? .smoke,graphic:appearance?.graphic ?? .classic,style:appearance?.shell ?? .club)
        helmetRange = start..<vertices.count
    }
}


/// Share rigid bodywork between frames. Wheels, pedals, steering and the
/// driver's pose are still articulated afresh on every frame.
final class KartShellCache {
    struct Key: Hashable { let vehicle: Vehicle, paint: P, braking: Bool, number: Int, fleet: Bool, wrap: KartVinyl, decal: KartDecal? }
    private var bodies = [Key:Mesh]()
    private let portElliot: Bool
    private let platePrinter: Mesh.PlatePrinter?
    init(portElliot: Bool = false,platePrinter: Mesh.PlatePrinter? = nil) {
        self.portElliot = portElliot
        self.platePrinter = platePrinter
    }
    func usesHireKartAsset(for vehicle: Vehicle) -> Bool {
        portElliot && vehicle == .four && !HireKartAsset.useOriginalForReview && HireKartAsset.vertices != nil
    }
    private lazy var historicBody: Mesh = {
        let mesh = Mesh()
        mesh.portElliotRentalBody()
        return mesh
    }()
    func body(_ vehicle: Vehicle,paint: P,braking: Bool,number: Int,fleet: Bool,wrap: KartWrap,decal: KartDecal?) -> Mesh {
        body(vehicle,paint:paint,braking:braking,number:number,fleet:fleet,wrap:KartVinyl(style:wrap,custom:true),decal:decal)
    }
    func body(_ vehicle: Vehicle,paint: P,braking: Bool,number: Int,fleet: Bool = false,wrap: KartVinyl = .classic,decal: KartDecal? = nil) -> Mesh {
        if portElliot && vehicle == .four { return historicBody }
        let key = Key(vehicle:vehicle,paint:paint,braking:braking,number:number,fleet:fleet,wrap:wrap,decal:decal)
        if let body = bodies[key] { return body }
        let body = Mesh()
        body.platePrinter = platePrinter
        body.fixedKartBody(vehicle,paint:paint,braking:braking,raceNumber:number,fleet:fleet,wrap:wrap,decal:decal)
        if bodies.count >= 32 { bodies.removeAll(keepingCapacity:true) }
        bodies[key] = body
        return body
    }
}

extension Mesh {
    fileprivate func fixedKartBody(_ vehicle: Vehicle,paint: P,braking: Bool,raceNumber: Int,fleet: Bool,wrap: KartVinyl,decal: KartDecal?) {
        if vehicle == .electric && decal != .clean {
            // Fixed team artwork, independent of grid order and braking.
            let design: Int
            if let decal, decal != .automatic { design = decal.index } else { switch paint {
            case rgb(0xf28a39): design = 5 // Blake
            case rgb(0x31baf0): design = 7 // Morgan
            case rgb(0xd05da1): design = 1 // Ellis
            default: design = KartDecal.standard(raceNumber).index
            } }
            for side: Float in [-1,1] {
                let center = fleet ? P(side*0.52,-0.088,0.336) : P(side*0.542,-0.067,0.292)
                let slope = fleet ? Float(-0.033) : -0.022
                emuPrint(center:center,horizontal:normalize(P(0,side,slope*side)),
                         vertical:-across*side,height:fleet ? 0.046 : 0.084,design:design)
            }
            if fleet {
                emuPrint(center:P(0,-0.921,0.266),horizontal:across,
                         vertical:normalize(P(0,1,0.34)),height:0.072,design:design)
                emuPrint(center:P(0,0.87,0.284),horizontal:-across,
                         vertical:normalize(P(0,-1,0.17)),height:0.065,design:design)
            } else {
                emuPrint(center:P(0,0.832,0.293),horizontal:-across,
                         vertical:normalize(P(0,-1,0.02)),height:0.114,design:design)
                for side: Float in [-1,1] {
                    emuPrint(center:P(side*0.30,-0.884,0.14),horizontal:across,vertical:up,height:0.06,design:design)
                }
            }
        }
        if fleet && vehicle == .electric {
            chassisHardware(vehicle)
            hindmarshBody(paint,braking:braking,number:raceNumber,wrap:wrap)
            return
        }
        for side: Float in [-1,1] { sidePod(side,paint,wrap:wrap,vehicle:vehicle) }
        mould(P(0,0,0.095),P(0.68,1.41,0.045),rubber)
        bumpers(paint,braking,number:raceNumber,wrap:wrap)
        let fairing = [Ring(P(0,0.426,0.410),0.099,0.029,0.64),
                       Ring(P(0,0.448,0.414),0.118,0.037,0.61),
                       Ring(P(0,0.519,0.384),0.133,0.050,0.56),
                       Ring(P(0,0.637,0.317),0.151,0.061,0.54),
                       Ring(P(0,0.785,0.245),0.164,0.058,0.56),
                       Ring(P(0,0.822,0.235),0.147,0.051,0.61)]
        paintedPanel(fairing,across,up,paint,mirror:true,wrap:wrap)
        let facing = normalize(P(0,0.43,0.90))
        for s: Float in [-1,1] {
            panelFastener(P(s*0.077,0.518,0.433),normal:facing)
            tube(P(s*0.08,0.454,0.39),P(s*0.113,0.526,0.133),0.008,alloy,8)
        }
        // Cast brake master cylinder, hose union and reservoir on the left rail.
        let cylinder = P(-0.374,0.668,0.158)
        tube(cylinder,cylinder+along*0.092,0.023,rgb(0x747b7e),12,material:12)
        box(cylinder+P(0,0.04,0.028),P(0.050,0.069,0.040),rgb(0xb8afa0))
        box(cylinder+P(0,0.04,0.054),P(0.055,0.073,0.013),graphite)
        for dy: Float in [0.018,0.062] {
            let bolt = cylinder+P(0,dy,0.060)
            tube(bolt,bolt+up*0.003,0.005,alloy,6,material:12)
        }
        chassisHardware(vehicle)
        if vehicle == .rt8 { rt8Bodywork() }
    }

    func chassisHardware(_ vehicle: Vehicle) {
        kartHardware(vehicle)
        if let unit = PaddockMeshes.drive(for:vehicle) {
            let first = vertices.count
            appendRigidBody(unit)
            for j in first..<vertices.count {
                let c = vertices[j].color
                if c.x>0.31 && abs(c.z-c.x)<0.16 || (vehicle == .two && vertices[j].position.z>0.24 && c.x>c.z*1.18) {
                    vertices[j].color.w = 17
                }
            }
            if vehicle != .electric { rearBrakeDisc() }
        } else {
            powerUnit(vehicle)
        }
    }
}
