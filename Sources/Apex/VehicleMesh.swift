import RacingCore
import simd

extension Vehicle {
    func handwheelAngle(input: Float) -> Float {
        clamp(input,-1,1)*(self == .formula ? Float.pi : Float.pi*0.55)
    }
}

extension Mesh {
    func buildVehicle(_ pose: Pose,_ vehicle: Vehicle,_ camera: Camera, _ motion: Motion, _ posture: Posture, _ rider: Driver, lean: LeanReading? = nil, kartPaint: P = lime, livery: P? = nil, rentalNumber: Int? = nil, raceNumber: Int = 27, shells: KartShellCache? = nil) {
        vertices.reserveCapacity(63000)
        place(pose.point,pose.forward)
        let car = vehicle == .formula
        let hireKart = shells?.usesHireKartAsset(for:vehicle) == true
        let driverView = camera == .driver
        let paint = livery ?? (car ? rgb(0x129eaa) : vehicle == .rt8 ? rgb(0x2784b7) : kartPaint)
        let black = rgb(0x11131c), suit = rgb(0x27314a)
        // The handwheel shows applied driver input. The front tyres below
        // use the actual rack angle after speed-sensitive steering.
        let handwheel = vehicle.handwheelAngle(input:pose.input.steering)
        let rear = motion.rightRearShare(vehicle,posture)
        func lift(_ side: Float) -> Float {
            let load = side > 0 ? rear : 1-rear
            return car ? 0 : KartRear.lift(load)
        }
        let body: Float = car ? 0.12 : 0
        translation = up*motion.vibration
        for s: Float in [-1,1] {
            let radius: Float = car ? 0.36 : KartRear.radius
            for f: Float in [-1,1] {
                let y = f*(car ? 1.58 : -KartRear.longitudinal)
                let x = s*(car ? 0.82 : KartRear.halfTrack)
                let hub = P(x,y,radius+(f < 0 ? lift(s) : 0)), half: Float = car ? (f < 0 ? 0.197 : 0.154) : (f < 0 ? 0.115 : 0.092)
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
                slick(hub,axle,P(sin(heading),cos(heading),0),half,radius,paint,motion.wheelTravel,
                      highlight:f < 0 && !car ? lean?.tyre(left:s < 0) : nil,hireRim:hireKart)
            }
            if car {
                formulaSidepod(s,paint:paint)
            } else if !hireKart {
                tube(P(0.31*s,-0.68,0.13),P(0.31*s,0.8,0.13),0.032,red)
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
                  across,up,paint,0.7) { _,i in
                if i == 4 || i == 8 { return rgb(0xe9c674) }
                return (5...7).contains(i) ? rgb(0x24465a) : paint
            }
            formulaAero(paint,number:raceNumber)
        } else {
            if let shells {
                let parts = shells.body(vehicle,paint:paint,braking:pose.input.brake>0.04,number:raceNumber)
                appendRigidBody(parts.vertices)
            } else {
                fixedKartBody(vehicle,paint:paint,braking:pose.input.brake>0.04,raceNumber:raceNumber)
            }
            tube(P(-0.54,-0.53,0.15+lift(-1)),P(0.54,-0.53,0.15+lift(1)),0.024,steel)
            if let rentalNumber, !driverView {
                pipe([P(-0.23,-0.45,0.25),P(-0.22,-0.5,0.99),P(-0.16,-0.51,1.12),
                      P(0.16,-0.51,1.12),P(0.22,-0.5,0.99),P(0.23,-0.45,0.25)],0.021,steel)
                mould(P(0,-0.53,0.92),P(0.37,0.04,0.32),rgb(0xeebb4e))
                word(String(rentalNumber),P(0,-0.553,0.92),0.19,ink)
            }
            if !driverView {
                translation.y += rider.seatOffset
                seat()
                translation.y -= rider.seatOffset
            }
        }

        rotation = simd_float3x3(simd_quatf(angle:motion.roll,axis:P(0,1,0)))
        let hub = P(0,car ? 0.313 : 0.255,(car ? 0.49 : 0.462)+body)
        tube(P(0,0.52,0.2),hub,0.026,steel)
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
            kartPedals(pose.input,rider,suit,paint,detailed:driverView)
            if driverView { kartFootwell(hub) }
            kartWheel(hub,handwheel,rider,suit,paint,detailed:driverView)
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
                  across,along,suit,0.1,32) { j,i in
                if j==4 { return paint }
                if j==3 { return i>20 && i<27 ? suit : paint }
                return i==20 || i==27 ? white : suit
            }
        } else {
            let torso = [Ring(P(0,0.012,0.01),0.140,0.106),Ring(up*0.057,0.160,0.121),
                         Ring(up*0.094,0.151,0.119),Ring(up*0.106,0.157,0.125),
                         Ring(P(0,-0.006,0.126),0.156,0.121),Ring(P(0,-0.006,0.193),0.172,0.136),
                         Ring(P(0,-0.009,0.273),0.197,0.143),Ring(up*0.316,0.207,0.137),
                         Ring(up*0.339,0.197,0.126),Ring(up*0.363,0.152,0.108),
                         Ring(up*0.382,0.104,0.086),Ring(up*0.396,0.099,0.085)]
            shell(torso,across,along,suit,0.1,32,garment:.cloth,creases:[3:0.012,4:0.014]) { j,i in
                let side = min(i%16,15-i%16)
                if j == 10 { return graphite }
                if j >= 7 && side < (j == 7 ? 3 : 5) { return paint*0.85 }
                if side == 3 { return rgb(0xc4c7c3) }
                if side < 3 { return rgb(0x4a5b69) }
                if i == 8 && j > 2 { return graphite }
                return suit
            }
        }
        word("APEX",P(0,-0.159,0.29),0.047,white)
        if vehicle == .rt8 { rt8Harness() }
        for side: Float in [-1,1] {
            tube(P(0.11*side,-0.136,0.28),P(0.165*side,-0.096,0.19),0.015,paint)
        }
        translation = base+frame*rider.head
        rotation = frame*rider.helmet
        helmet(paint)
    }
}


/// Share rigid bodywork between frames. Wheels, pedals, steering and the
/// driver's pose are still articulated afresh on every frame.
final class KartShellCache {
    struct Key: Hashable { let vehicle: Vehicle, paint: P, braking: Bool, number: Int }
    private var bodies = [Key:Mesh]()
    private let portElliot: Bool
    init(portElliot: Bool = false) { self.portElliot = portElliot }
    func usesHireKartAsset(for vehicle: Vehicle) -> Bool {
        portElliot && vehicle == .four && !HireKartAsset.useOriginalForReview && HireKartAsset.vertices != nil
    }
    private lazy var historicBody: Mesh = {
        let mesh = Mesh()
        mesh.portElliotRentalBody()
        return mesh
    }()
    func body(_ vehicle: Vehicle,paint: P,braking: Bool,number: Int) -> Mesh {
        if portElliot && vehicle == .four { return historicBody }
        let key = Key(vehicle:vehicle,paint:paint,braking:braking,number:number)
        if let body = bodies[key] { return body }
        let body = Mesh()
        body.fixedKartBody(vehicle,paint:paint,braking:braking,raceNumber:number)
        bodies[key] = body
        return body
    }
}

extension Mesh {
    fileprivate func fixedKartBody(_ vehicle: Vehicle,paint: P,braking: Bool,raceNumber: Int) {
        for side: Float in [-1,1] { sidePod(side,paint) }
        mould(P(0,0,0.095),P(0.68,1.41,0.045),rubber)
        bumpers(paint,braking,number:raceNumber)
        let fairing = [Ring(P(0,0.426,0.410),0.099,0.029,0.64),
                       Ring(P(0,0.448,0.414),0.118,0.037,0.61),
                       Ring(P(0,0.519,0.384),0.133,0.050,0.56),
                       Ring(P(0,0.637,0.317),0.151,0.061,0.54),
                       Ring(P(0,0.785,0.245),0.164,0.058,0.56),
                       Ring(P(0,0.822,0.235),0.147,0.051,0.61)]
        paintedPanel(fairing,across,up,paint,mirror:true)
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
        if let unit = PaddockMeshes.drive(for:vehicle) {
            appendRigidBody(unit)
            if vehicle != .electric { rearBrakeDisc() }
        } else {
            powerUnit(vehicle)
        }
        if vehicle == .rt8 { rt8Bodywork() }
    }
}
