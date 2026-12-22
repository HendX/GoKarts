import Foundation
import simd

public struct Drive {
    public let lap: Lap
    public var formula: FormulaSystem?
    public private(set) var pose: Pose
    public private(set) var motion = Motion()
    public private(set) var elapsed: Float = 0
    public private(set) var lastTime: Float?
    public private(set) var best: Float?
    public private(set) var laps = 0
    public private(set) var scraping: Float = 0
    public private(set) var contact: Float = 0
    public private(set) var kerb: Float = 0
    /// Left and right in the driver's frame, including when reversing.
    public private(set) var kerbBySide = V.zero
    public private(set) var looseBySide = V.zero
    public private(set) var sliding = false
    public var posture: Posture = .neutral
    public var sensitivity: Float = 1
    public var thumbstickSteering = false
    public var directWheel = false
    public var stickResponse: StickResponse = .low
    public var leanInput: Float = 0
    public var driverMass: Float = 75
    public var loadedMass: Float { lap.track.referenceMass(lap.vehicle)-75+max(1,driverMass)+lap.track.kartSetup.validated(for:lap.vehicle).extraLoad }
    public private(set) var distanceRun: Float = 0
    public private(set) var touchedWall = false
    public private(set) var lastWasContactFree = false
    private var wallTouchSeconds: Float = 0
    private var wallTouchDistance: Float = 0
    // Invalidation belongs to the active sector, even after spinning back across a gate.
    private var timingSector = 0
    public private(set) var contactSectors = Set<Int>()
    /// Starts on the first infringement of a lap and counts down in simulation time.
    public private(set) var invalidNoticeRemaining: Float = 0
    private mutating func invalidateSector() {
        if contactSectors.isEmpty { invalidNoticeRemaining = 2 }
        contactSectors.insert(timingSector)
    }
    public private(set) var lastContactSectors = Set<Int>()
    public private(set) var lastWasClean = false
    public var realisticDamage = false {
        didSet { if oldValue && !realisticDamage { damage = 0 } }
    }
    public private(set) var damage: Float = 0
    public var retired: Bool { damage >= 1 }
    public private(set) var inPitLane = false
    public var pitSpeedZone: PitSpeedZone? { inPitLane ? lap.pitLane?.speedZone(at:pose.point) : nil }
    public private(set) var wrongWay = false
    public private(set) var inReverse = false
    private var reverseReady = false
    private var reverseTime: Float = 0
    private var hasStarted = false
    public mutating func startClock() { hasStarted = true }
    public private(set) var frontTread, rearTread: TreadState
    public private(set) var verge: Float = 0
    public private(set) var impactSpeed: Float = 0
    public private(set) var impactCount = 0
    public var tyreGrip: Float { min(frontTread.grip,rearTread.grip)/(formula?.setup.tyre ?? 1) }
    private var chassis = Chassis()
    public var frontTyres: TyreState { chassis.front }
    public var rearTyres: TyreState { chassis.rear }
    public var yawRate: Float { chassis.yaw }
    /// Tread speed lost under braking. Slip builds as brake torque spins the
    /// rear axle down and recedes as it catches up with the road on release.
    public var brakingSkid: Float {
        if frontTyres.locked || (formula != nil && rearTyres.locked) { return 1 }
        let ratio = chassis.rearSpeedDeficit/max(1,pose.speed)
        return clamp((ratio-0.10)/0.90)
    }
    public var cornerScrub: Float {
        let slide = max(frontTyres.scrub,rearTyres.scrub)
        let work = frontTyres.lateralScrubWorkPerMetre+rearTyres.lateralScrubWorkPerMetre
        let squeak = clamp((work-0.10)/(lap.track.venue.isIndoor ? 0.65 : 1.05))
        return max(formula?.spin == true ? 0.70 : 0,max(slide,squeak))
    }
    public var tyreNoise: Float { max(cornerScrub,brakingSkid) }
    public var sideslip: Float { atan2(dot(travelDirection,left(pose.forward)),dot(travelDirection,pose.forward)) }
    private var travelDirection: V

    public init(_ lap: Lap, setup: FormulaSetup = FormulaSetup()) {
        self.init(lap, start:lap.samples[0], speed:0, used:lap.vehicle == .formula && setup.worn)
        if lap.track.grandPrix != nil && lap.vehicle == .formula {
            formula = FormulaSystem(setup,lap.track.corners[0],standing:true,tyreTemperature:frontTread.temperature)
        }
    }

    public private(set) var awaitingTimingLine = false

    /// Seed the manual kart from the guided approach, with the first beam still ahead.
    init(trialApproach lap: Lap, at station: Float, speed: Float) {
        let road = lap.track.section(station)
        let pose = Pose(point:road.point,forward:road.forward,speed:speed,
                        station:wrap(station,lap.track.length),input:Controls())
        self.init(lap,start:pose,speed:speed)
        hasStarted = true
        awaitingTimingLine = true
        distanceRun = pose.station-lap.track.length
    }

    public init(rolling lap: Lap, at station: Float) {
        let p = lap.pose(at:station)
        self.init(lap,start:p,speed:p.speed)
        pose.input = p.input
        motion = lap.motion(at:station)
        chassis.yaw = motion.lateral/max(1,p.speed)
        // The lap tangent is the velocity direction. Seed the body's
        // orientation with steady rear slip when starting mid-corner.
        let rearSlip = motion.lateral/(lap.vehicle.lateral(p.speed)*lap.track.grip*Chassis.kartStiffness)
        let beta = atan2(chassis.yaw*lap.vehicle.wheelbase*lap.vehicle.frontShare,p.speed)-rearSlip
        pose.forward = unit(atan2(p.forward.y,p.forward.x)-beta)
        hasStarted = true
    }

    init(_ lap: Lap, start: Pose, speed: Float, used: Bool = false) {
        frontTread = TreadState(vehicle:lap.vehicle,conditions:lap.track.conditions,rolling:speed > 0,used:used)
        rearTread = frontTread
        self.lap = lap
        driverMass = Float(lap.track.kartSetup.validated(for:lap.vehicle).driverKg)
        pose = start
        pose.speed = speed
        pose.input = Controls()
        travelDirection = pose.forward
        motion.chaseDirection = pose.forward
    }

    public mutating func advance(_ seconds: Float, _ input: Controls, digital: Bool) {
        guard seconds > 0, seconds.isFinite else { return }
        let count = max(1, Int(ceil(seconds*120)))
        for _ in 0..<count { step(seconds/Float(count), input, digital) }
    }

    private mutating func applyDamage(_ normalSpeed: Float) {
        guard realisticDamage, lap.vehicle == .formula, normalSpeed > 3 else { return }
        damage = min(1,damage+powf((normalSpeed-3)/13,1.65))
        if retired { pose.speed = 0 }
    }

    public mutating func gridLane(_ metres: Float, station: Float = 0) {
        guard !hasStarted && pose.speed == 0 else { return }
        let road = lap.track.section(station)
        distanceRun = station
        pose.station = wrap(station,lap.track.length)
        pose.point = road.across(metres)
        pose.forward = road.forward
        travelDirection = road.forward
        motion.chaseDirection = road.forward
    }

    private mutating func markWallContact(normalSpeed: Float, speed: Float, dt: Float) {
        touchedWall = true
        wallTouchSeconds += dt
        wallTouchDistance += speed*dt
        // Timing policy for rental/sprint karts. Accumulating contact across
        // substeps also catches a kart repeatedly bouncing along a barrier.
        if lap.vehicle == .formula || normalSpeed >= 1.2 || wallTouchSeconds >= 0.22 || wallTouchDistance >= 1.3 {
            invalidateSector()
        }
    }

    public var velocity: V { travelDirection*pose.speed }

    private var wallElevation: Float { lap.track.deckRoute == nil ? 0 : lap.track.height(at:pose.point,station:pose.station) }

    public mutating func carContact(displacement: V, impulse: V, closing: Float, angularImpulse: Float = 0) {
        let from = pose.point
        pose.point += displacement
        let car = lap.vehicle == .formula
        if let wall = lap.edges.hit(from:from,to:pose.point,before:pose.forward,after:pose.forward,
                                    radius:car ? 1 : 0.68,halfLength:car ? 2.17 : 1.02, elevation:wallElevation) {
            pose.point += wall.inward*wall.depth
        }
        chassis.yaw += angularImpulse
        let newVelocity = velocity+impulse
        pose.speed = length(newVelocity)
        if pose.speed > 0.05 { travelDirection = newVelocity/pose.speed }
        if closing > 0.65 && contact == 0 {
            impactCount += 1
            impactSpeed = closing
            applyDamage(closing*0.65)
        }
        contact = 0.18
        touchedWall = true
        invalidateSector()
        if retired { pose.speed = 0 }
    }

    /// Map a binary brake key to pedal travel. No track or reference inputs.
    /// A short tap gives partial pressure. At walking speed even full lock
    /// needs little lateral grip, so the driver can still come to a stop.
    private func keyboardBrake(_ key: Float, steering: Float, dt: Float) -> Float {
        let vehicle = lap.vehicle
        let speed = pose.speed
        let demand = abs(tan(steering*0.46))*speed*speed / (vehicle.wheelbase*vehicle.lateral(speed)*lap.track.conditions.surfaceGrip*tyreGrip)
        let turn = min(abs(steering),demand)
        // Rear-braked karts need to shed pressure earlier than the Formula car.
        // Formula can carry more pressure while it still has downforce.
        // Blend between slow corners (30 m/s) and fast sweepers (70 m/s).
        let formulaTaper = lerp(0.65,0.30,clamp((speed-30)/40))
        let taper = vehicle == .formula ? formulaTaper*turn*turn : 0.8*turn
        let target = clamp(key)*(1-taper)
        let current = pose.input.brake
        if target < current {
            return lerp(current,target,1-exp(-30*dt))
        }
        let rise: Float = vehicle == .formula ? 9 : 5
        return min(target,current+rise*dt)
    }

    var frontDirection: Float {
        let vx = dot(travelDirection,pose.forward)*pose.speed
        let vy = dot(travelDirection,left(pose.forward))*pose.speed
        return chassis.frontDirection(lap.vehicle,vx:vx,vy:vy)
    }

    private func limitedRoadAngle(_ steering: Float, brake: Float, lateral: Float) -> Float {
        let vehicle = lap.vehicle, v = pose.speed
        let kart = vehicle != .formula
        // Allow for the difference between front and rear slip at speed.
        // Keep the reduction in lock under rear-axle braking.
        let demand: Float = kart ? 1.08*(1-0.4*brake) : 1.20
        // A thumbstick can travel from centre to lock in a single frame.
        // Bound low-speed yaw demand while the tyres have enough grip to
        // rotate much faster. At racing speed lateral grip sets the limit.
        var acceleration = demand*lateral
        if !kart && thumbstickSteering {
            // The driven rear tyres spend part of their force budget on thrust.
            // Request a sustainable radius on power, then progressively restore
            // lock as the driver lifts. A real steering wheel keeps its direct rack.
            let traction = clamp(max(0,rearTyres.longitudinal)/max(2,lateral*0.68))
            // Thrust is shared with lateral force in the tyre solver. Reserve
            // steering headroom while the rear is tracking, then take it out
            // progressively as measured rear slip grows.
            acceleration *= sqrt(1-0.60*traction*traction)
            acceleration *= 1-0.40*clamp((abs(rearTyres.slip)-0.026)/0.045)
        }
        if thumbstickSteering { acceleration = min(acceleration,(kart ? 1.4 : 1.22)*v) }
        let geometric = v < 0.5 ? Float(0.46) : atan(acceleration*vehicle.wheelbase/max(0.25,v*v))
        let allowance: Float = kart ? 0.012*(1-brake) : 0.008*clamp((v-30)/30)
        let angle = steering*min(0.46,geometric+allowance)
        let rollingSpeed: Float = thumbstickSteering ? 1.4 : 3
        let transition: Float = thumbstickSteering ? 3.8 : 2
        guard v > rollingSpeed else { return angle }

        // The tyre solver is left-positive, while the input is right-positive.
        // Stop adding lock at peak front slip, without ever changing the
        // requested direction. Let the wheels reach full lock at walking speed.
        let direction = frontDirection
        let peak = TyreState.peakDemand/(kart ? Chassis.kartStiffness : Chassis.formulaStiffness)
        let limit = max(0,peak-(steering > 0 ? direction : -direction))
        let t = clamp((v-rollingSpeed)/transition)
        return lerp(angle,clamp(angle,-limit,limit),thumbstickSteering ? t*t*(3-2*t) : t)
    }

    private mutating func step(_ dt: Float, _ input: Controls, _ digital: Bool) {
        invalidNoticeRemaining = max(0,invalidNoticeRemaining-dt)
        let track = lap.track, vehicle = lap.vehicle, kart = vehicle != .formula
        if retired { return }
        let old = pose.station, v = pose.speed
        if v > 0 || input.gas > 0.05 { reverseReady = false }
        else if input.brake < 0.05 { reverseReady = true }
        if !inReverse && reverseReady && v == 0 && input.brake > 0.12 && input.gas < 0.05 {
            inReverse = true
            reverseReady = false
            travelDirection = -pose.forward
            chassis = Chassis()
        }
        if inReverse { travelDirection = -pose.forward }
        else if v == 0 { travelDirection = pose.forward }
        if inReverse && v <= 0.12 && input.gas > 0.05 {
            inReverse = false
            travelDirection = pose.forward
            chassis = Chassis()
        }
        func blend(_ hz: Float) -> Float { 1-exp(-dt*hz) }
        let counter = pose.input.steering*input.steering < 0
        let response: Float
        if !digital {
            response = 25
        } else if kart {
            // A kart's rack is quick. At walking speed the available lock
            // is much larger, so take more time to reach it.
            let turnIn = lerp(7,12,clamp((v-3)/6))
            response = (input.steering == 0 ? 13 : counter ? 17 : turnIn)*sensitivity
        } else {
            response = (input.steering == 0 ? 14 : counter ? 17 : 7)*sensitivity
        }
        let usingStick = thumbstickSteering && !digital
        let axis = clamp(input.steering,-1,1)
        let steering = usingStick ? stickResponse.steering(axis,from:pose.input.steering,dt:dt) :
            directWheel && !digital ? axis : lerp(pose.input.steering,axis,blend(response))
        let brake: Float
        if input.gas > 0 && input.brake == 0 { brake = 0 }
        else if digital { brake = keyboardBrake(input.brake,steering:steering,dt:dt) }
        else { brake = lerp(pose.input.brake,clamp(input.brake),blend(40)) }
        let gas = lerp(pose.input.gas,clamp(input.gas),blend(digital ? 10 : 32))
        pose.input = Controls(steering:steering,gas:gas,brake:brake)
        if gas > 0 || inReverse || pose.speed > 0.05 { hasStarted = true }
        if hasStarted && !awaitingTimingLine { elapsed += dt }

        // Kerbs and grass are surfaces. Test individual wheel footprints so
        // that they can run over the paint without hitting an invisible wall.
        let width: Float = kart ? 0.68 : 1.0
        let halfBase = vehicle.wheelbase/2
        let centre = track.section(old)
        let conditions = track.conditions
        let halfTrack: Float = kart ? 0.57 : 0.82
        func axleSurface(_ longitudinal: Float, rightShare: Float) -> (paint: Float,grass: Float,paintBySide: V,looseBySide: V,grip: Float) {
            let axle = pose.point+pose.forward*longitudinal
            let station = wrap(old+dot(axle-centre.point,centre.forward),track.length)
            let road = track.section(station)
            let n = left(road.forward)
            let groove = conditions.weather == .dry && track.venue.surface != .prepared ? 0 : lap.grooveOffset(at:station)
            func wheel(_ side: Float) -> (paint: Float,grass: Float,grip: Float) {
                let point = axle+left(pose.forward)*(width*side)
                let lateral = dot(point-road.point,n)
                let edge = abs(lateral)-track.width(at:station)/2
                let painted = edge > 0 && track.hasKerb(at:station,side:lateral >= 0 ? 1 : -1)
                let shoulder = track.kartLayout == nil || painted ? track.kerbWidth : 0
                var loose = !track.venue.isIndoor && track.grandPrix?.isStreet != true ? clamp((edge-shoulder)/0.36) : 0
                if loose > 0 && lap.edges.onPavement(point) { loose = 0 }
                let paint = painted ? clamp(edge/0.18)*clamp((track.kerbWidth+0.12-edge)/0.12) : 0
                let offLine = TrackConditions.cleanAsphalt(at:lateral-groove,halfTrack:halfTrack)
                return (paint,loose,conditions.contactGrip(paint:paint,grass:loose,cleanAsphalt:offLine)*track.venue.surface.grooveGrip(outside:offLine))
            }
            let l = wheel(1), r = wheel(-1)
            return (lerp(l.paint,r.paint,rightShare),lerp(l.grass,r.grass,rightShare),
                    V(l.paint,r.paint),V(l.grass,r.grass),lerp(l.grip,r.grip,rightShare))
        }
        let front = axleSurface(halfBase,rightShare:motion.rightFrontShare(vehicle))
        let rear = axleSurface(-halfBase,rightShare:motion.rightRearShare(vehicle,posture))
        let grass = (front.grass+rear.grass)*0.5
        let paintBySide = simd_max(front.paintBySide,rear.paintBySide)
        kerb = lerp(kerb,max(paintBySide.x,paintBySide.y),blend(25))
        kerbBySide += (paintBySide-kerbBySide)*blend(25)
        looseBySide += (simd_max(front.looseBySide,rear.looseBySide)-looseBySide)*blend(25)
        verge = grass
        let grip = track.grip
        let power: Powertrain
        var straightZone: Bool?
        if track.grandPrix != nil {
            let corner = track.corner(at:old)
            let previous = track.corners[(corner.number+track.corners.count-2)%track.corners.count]
            straightZone = track.delta(old,corner.start) > 25 && wrap(old-previous.end,track.length) > 26
        }
        if inReverse {
            power = Powertrain(lateral:9.81,drive:0,brake:0,drag:0,brakeLimit:0,driveLimit:0)
        } else if var forces = formula?.dynamics(v,old,pose.input,grip,dt,straightZone:straightZone) {
            forces.lateral *= 1-0.42*damage
            forces.drive *= 1-0.55*damage
            power = forces
        } else {
            let limit = vehicle.lateral(v)*grip*pow(track.referenceMass(vehicle)/loadedMass,0.14)
            let maxBrake = vehicle.braking(v)*grip-vehicle.coast
            // Limit motor force before resolving tyre grip and load transfer.
            // A speed clamp alone leaves the front unloaded at governed speed.
            let motor = pose.input.driveThrottle(for:vehicle)
            let requested = motor*track.power(vehicle,at:v)*(track.setupMass(vehicle)/loadedMass)
            let headroom = max(0,track.speedLimit(vehicle)-v)
            let drive = kart ? min(requested,headroom/max(dt,0.001)) : requested
            power = Powertrain(lateral:limit,drive:drive,brake:brake*track.pedalScale(vehicle)*(vehicle.braking(v)*track.venue.grip-vehicle.coast),
                               drag:(1-motor)*vehicle.coast,brakeLimit:maxBrake,driveLimit:limit*0.78,
                               bias:kart ? 0 : 0.55,canLock:kart && v > 1.5)
        }
        motion.engineRPM = formula?.rpm ?? track.kartRPM(vehicle,speed:v,throttle:gas) ?? 0
        motion.roadAngle = digital || usingStick ? limitedRoadAngle(steering,brake:brake,lateral:power.lateral*tyreGrip) : steering*0.46
        // On a solid axle a loaded inside rear resists rotation. This small
        // scrub term is an approximation, separate from the tyre grip limit.
        let target = kart && posture == .neutral ? clamp(leanInput,-1,1) : 0
        let responseRate: Float = target == 0 || motion.torsoShift*target < 0 ? 14 : 9
        motion.torsoShift = lerp(motion.torsoShift,target,blend(responseRate))
        let axle = motion.axleEffect(vehicle,posture)
        let previousYaw = yawRate, beta = sideslip
        let baseline = formula?.setup.tyre ?? 1
        let update: (speed: Float,course: Float,lateral: Float)
        if inReverse {
            motion.roadAngle = steering*0.46
            chassis.yaw = v*tan(motion.roadAngle)/vehicle.wheelbase
            let acceleration = gas > 0.05 ? -7*gas-0.75 : 2.8*brake-0.75
            update = (min(v+acceleration*dt,3.5),(previousYaw+yawRate)*0.5*dt,0)
        } else {
            update = chassis.solve(vehicle:vehicle,speed:v,dt:dt,delta:-motion.roadAngle,
                                   beta:beta,power:power,axle:axle,trim:formula?.trim,
                                   frontBump:front.paint,rearBump:rear.paint,
                                   frontGrip:frontTread.grip/baseline*front.grip,
                                   rearGrip:rearTread.grip/baseline*rear.grip)
        }
        frontTread.advance(axle:frontTyres,speed:v,spin:false,conditions:conditions,dt:dt,wearScale:track.venue.surface.wearScale)
        let netRearDrive = power.drive-power.brake*(1-power.bias)
        let rearSpinning = kart && !inReverse && netRearDrive > 0 && rearTyres.usage >= 0.995 && netRearDrive > rearTyres.longitudinal+0.35
        rearTread.advance(axle:rearTyres,speed:v,spin:formula?.spin == true || rearSpinning,conditions:conditions,dt:dt,wearScale:track.venue.surface.wearScale)
        if !inReverse { formula?.account(v,dt,power,front:chassis.front,rear:chassis.rear,
                         temperature:(frontTread.temperature+rearTread.temperature)/2) }
        sliding = v > 3 && max(frontTyres.scrub,rearTyres.scrub) > 0.20
        // Loose aggregate deforms under the tyre. Keep low-speed recovery
        // possible while dissipating substantially more energy at racing speed.
        let looseResistance = track.kartLayout == nil ? min(3,v*0.24) : min(7.5,0.34*v+0.008*v*v)
        // Additional rolling loss from tread deformation under lateral slip.
        // The chassis already projects the tyre forces into the travel direction.
        let lateralWork = frontTyres.lateralScrubWorkPerMetre+rearTyres.lateralScrubWorkPerMetre
        let treadLoss: Float = kart && !inReverse ? min(0.85,0.46*max(0,lateralWork-0.12))*clamp((v-2)/3) : 0
        let drag = grass*looseResistance + kerb*0.14 + axle.drag + treadLoss
        let slope = track.gradient(at:pose.point,station:pose.station)
        let grade = dot(slope,travelDirection)
        let normalGravity = 9.80665/sqrt(1+length_squared(slope))
        let gravity = normalGravity*grade
        let downhillTurn = -normalGravity*dot(slope,left(travelDirection))*dt/max(1,v)*clamp(v/2)
        let courseChange = update.course+downhillTurn
        pose.speed = clamp(update.speed-(drag+gravity)*dt,0,formula == nil ? track.speedLimit(vehicle) : 98)
        if let zone = pitSpeedZone {
            pose.speed = min(pose.speed,max(Float(zone.limitKmh)/3.6,v-3*dt))
        }
        let direction = atan2(travelDirection.y,travelDirection.x)
        let previousPoint = pose.point, previousHeading = pose.forward
        let angle = atan2(pose.forward.y,pose.forward.x) + (previousYaw+yawRate)*0.5*dt
        pose.forward = unit(angle)
        travelDirection = unit(direction+courseChange)
        let distance = (pose.speed+v)*0.5*dt
        let horizontal = track.deckRoute == nil ? distance : distance/sqrt(1+grade*grade)
        pose.point += unit(direction+courseChange*0.5)*horizontal
        motion.wheelTravel += dot(travelDirection,pose.forward) < 0 ? -distance : distance

        // Local projection keeps nearby parallel stretches independent.
        var s = old
        let pit = lap.pitLane
        let approach = track.section(old)
        let beyondRoad = abs(dot(pose.point-approach.point,left(approach.forward))) > track.width(at:old)/2+0.18
        let besidePitRoad = pit?.contains(pose.point) == true
        let atServiceLane = pit.map {
            (besidePitRoad || $0.nearMouth(pose.point)) && $0.sharesLevel(pose.point,track:track,station:old)
        } ?? false
        let usingServiceRoad = atServiceLane && (inPitLane || beyondRoad) && besidePitRoad
        if let pit, usingServiceRoad {
            s = pit.gridStation(pose.point,track:track)
        } else {
            for _ in 0..<5 {
                let section = track.section(s)
                s += dot(pose.point-section.point,section.forward)
            }
        }
        pose.station = wrap(s,track.length)
        contact = max(0,contact-dt)
        let section = track.section(s)
        let offset = dot(pose.point-section.point,left(section.forward))
        let side: Float = offset > 0 ? 1 : -1
        var outward = left(section.forward)*side
        let alongRoad = abs(dot(pose.forward,section.forward)), acrossRoad = abs(dot(pose.forward,outward))
        // A rounded bumper projects progressively farther toward a wall as
        // the kart rotates. The N35 envelope uses its published dimensions.
        let extent: Float
        if vehicle == .electric {
            let rounding: Float = 0.24
            extent = (1.410/2-rounding)*alongRoad + (2.036/2-rounding)*acrossRoad + rounding
        } else {
            extent = width*alongRoad + (kart ? 0.77 : 2.17)*acrossRoad
        }
        var overlap = abs(offset)+extent-track.barrierOffset(at:s,side:side)
        if atServiceLane || !track.hasBarrier(index:Int(pose.station/track.step),side:side) { overlap = 0 }
        if let hit = lap.edges.hit(from:previousPoint,to:pose.point,before:previousHeading,after:pose.forward,
                                   radius:vehicle == .electric ? 0.705 : width,halfLength:kart ? (vehicle == .electric ? 1.018 : 0.9) : 2.17, elevation:wallElevation) {
            // Follow the actual face on tapered walls and on adjacent branches.
            overlap = hit.depth
            outward = -hit.inward
        }
        scraping = 0
        if overlap > 0 {
            pose.point -= outward*overlap
            let into = max(0,dot(travelDirection,outward))
            let wall = left(outward)
            let tangent = wall*(dot(travelDirection,wall) >= 0 ? Float(1) : -1)
            scraping = clamp(pose.speed*abs(dot(travelDirection,wall))/6)
            let corrected = track.section(s)
            pose.station = wrap(s+dot(pose.point-corrected.point,corrected.forward),track.length)
            if contact == 0 && v*into > 0.45 {
                impactSpeed = v*into
                impactCount += 1
                applyDamage(impactSpeed)
            }
            if into > 0 {
                // Cancel only normal velocity. Tangential speed survives a
                // glancing brush and drag is time-based during a long scrape.
                pose.speed *= abs(dot(travelDirection,wall))*exp(-(kart ? 0.65 : 1.25)*dt)
                travelDirection = tangent
            }
            // A held steering input into the wall cannot turn engine power into
            // forward speed or wind yaw up again between successive contacts.
            if dot(left(pose.forward),outward)*yawRate > 0 { chassis.yaw *= exp(-28*dt) }
            let nose = dot(pose.forward,outward)
            if nose > 0 && !inReverse {
                let correction = blend(10+min(8,v))
                let aligned = normalize(tangent-outward*0.02)
                let error = atan2(dot(left(pose.forward),aligned),dot(pose.forward,aligned))
                let maxRotation = (kart ? Float(1.8) : 1.2)*dt
                let rotation = clamp(error*correction,-maxRotation,maxRotation)
                pose.forward = unit(atan2(pose.forward.y,pose.forward.x)+rotation)
                if yawRate*dot(left(pose.forward),outward)>0 { chassis.yaw *= 1-correction }
            }
            contact = 0.28
            markWallContact(normalSpeed:v*into,speed:v,dt:dt)
        }

        let enteredPit = usingServiceRoad && pit?.contains(pose.point) == true
        if let pit, enteredPit {
            pose.station = pit.gridStation(pose.point,track:track)
            if !inPitLane { invalidateSector() }
        }
        inPitLane = enteredPit
        if retired { pose.speed = 0 }
        let along = dot(travelDirection,section.forward)
        reverseTime = !inPitLane && pose.speed > 1.5 && along < -0.35 ? min(1,reverseTime+dt) : max(0,reverseTime-2*dt)
        if reverseTime > 0.60 { wrongWay = true }
        if reverseTime < 0.10 { wrongWay = false }
        motion.followChase(inReverse ? pose.forward : travelDirection,dt:dt)
        let speedRatio = clamp(pose.speed/7)
        motion.lateral = lerp(motion.lateral,update.lateral,blend(10))
        motion.braking = lerp(motion.braking,clamp((v-pose.speed)/dt,-14,20),blend(12))
        motion.lag = lerp(motion.lag,clamp(-yawRate*0.10+beta*0.42,-0.24,0.24),blend(9))
        motion.look = lerp(motion.look,clamp(yawRate*0.22+beta*0.52-steering*0.10*speedRatio,-0.58,0.58),blend(10))
        let wave = sin(2 * .pi * motion.wheelTravel/Circuit.rippleSpacing)
        motion.vibration = (wave*0.009+0.007)*kerb*speedRatio
        motion.roll = motion.vibration*(offset > 0 ? 1 : -1)
        let progress = track.delta(old,pose.station)
        distanceRun += progress
        if awaitingTimingLine {
            if progress > 0, old > track.length/2, pose.station < track.length/2, distanceRun >= -0.05, !inPitLane {
                awaitingTimingLine = false
                distanceRun = pose.station
                elapsed = dt*clamp(pose.station/progress)
                contactSectors.removeAll()
                timingSector = 0
                touchedWall = false
                wallTouchDistance = 0
                wallTouchSeconds = 0
                invalidNoticeRemaining = 0
            }
            return
        }
        timingSector = max(timingSector,min(2,Int(3*max(0,distanceRun)/track.length)))
        if distanceRun >= track.length-0.05 && old > track.length/2 && pose.station < track.length/2 {
            // Split this step at the stripe, preserving the remainder for
            // the new lap even when the display frame rate varies.
            let remainder = dt*clamp(pose.station/max(progress,0.00001))
            let finish = elapsed-remainder
            lastTime = finish
            lastWasContactFree = !touchedWall
            lastWasClean = contactSectors.isEmpty
            lastContactSectors = contactSectors
            contactSectors.removeAll(keepingCapacity:true)
            timingSector = 0
            touchedWall = false
            wallTouchSeconds = 0
            wallTouchDistance = 0
            if lastWasClean { best = min(best ?? finish,finish) }
            formula?.crossTimingLine()
            laps += 1
            elapsed = remainder
            distanceRun = pose.station
        }
    }
}
