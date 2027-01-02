import SwiftUI
import MetalKit
import simd
import RacingCore

final class Course {
    private(set) var startPanels = [Mesh]()
    private(set) var acoustics: HallAcoustics?
    private(set) var floorAssets = [Mesh]()
    private(set) var ventilators = [P]()
    func ventilation(at pose: Pose) -> V {
        var output = V.zero
        for fan in ventilators {
            let d = V(fan.x,fan.y)-pose.point
            let r2 = length_squared(d)
            if r2 >= 36*36 { continue }
            let pan = dot(d,left(pose.forward))/sqrt(r2+25)
            let falloff = (1-r2/(36*36))/(1+r2/100)
            output += V(1+pan*0.7,1-pan*0.7)*falloff
        }
        return simd_min(output,V(repeating:1))
    }
    private(set) var hallAssets = [Mesh]()
    let lap: Lap
    lazy var mapPlan = CircuitMapPlan(lap.track,pit:lap.pitLane)
    lazy var circuitFraming = CircuitFraming(lap.track,pit:lap.pitLane)
    let reference: Lap
    private var lastGuide: (forecast: PedalForecast, time: Float, station: Float, speed: Float, tyreGrip: Float)?
    func liveGuide(_ p: Pose, time: Float, tyreGrip: Float = 1) -> PedalForecast {
        if let old = lastGuide, old.time == time && old.station == p.station && old.speed == p.speed && old.tyreGrip == tyreGrip { return old.forecast }
        var forecast = lap.pedalGuide.forecast(at:p.station,speed:p.speed,tyreGrip:tyreGrip)
        if let old = lastGuide { forecast.blendPaint(from:old.forecast,segments:lap.track.count,dt:time-old.time) }
        lastGuide = (forecast,time,p.station,p.speed,tyreGrip)
        return forecast
    }
    lazy var kartOnFormulaLine: Lap? = {
        if lap.vehicle == .formula { return lap.drivingFormulaLine(in:reference.vehicle) }
        if reference.vehicle == .formula { return reference.drivingFormulaLine(in:lap.vehicle) }
        return nil
    }()
    // The geometric centre and the closest point on the demo line can
    // differ. Reuse the very same apex measurement as the line lesson.
    private lazy var apexes = lap.track.corners.map { $0.apex+CornerStudy(lap,$0).apexOffset }
    lazy var leanTiming = LeanTiming(lap:lap,apexes:apexes)
    func apex(_ corner: Corner) -> Float { apexes[corner.number-1] }
    private var markers = [Int:Mesh]()
    func gates(for run: CornerRun) -> Mesh {
        if let existing = markers[run.turn.number] { return existing }
        let mesh = Mesh()
        mesh.drillMarkers(run)
        mesh.followGround(lap.track)
        markers[run.turn.number] = mesh
        return mesh
    }
    lazy var timingScreen = TrackTimingScreen(track:lap.track)
    private var screenFaces: [Int:(TimingScreenData,Mesh)] = [:]
    func screenFace(_ display: TrackTimingScreen,data: TimingScreenData,driver: Int) -> Mesh {
        if let cached = screenFaces[driver], cached.0 == data { return cached.1 }
        let mesh = display.mesh(data)
        screenFaces[driver] = (data,mesh)
        return mesh
    }
    // Inspection needs driver placement and fitment, never the full venue.
    init(studio track: Circuit, vehicle: Vehicle) {
        lap = Lap(track,vehicle)
        reference = lap
    }
    lazy var studioStage: Mesh = {
        let mesh = Mesh(), pose = lap.pose(at:0)
        mesh.place(pose.point,pose.forward)
        mesh.origin.z = lap.track.height(at:pose.point,station:0)
        let charcoal = rgb(0x252e34), edge = rgb(0x10181d)
        for i in 0..<128 {
            func radial(_ step: Int) -> P {
                let a = Float(step)*Float.pi/64
                return P(cos(a),sin(a),0)
            }
            let a = radial(i), b = radial(i+1)
            func strip(_ r: Float,_ z: Float,_ r2: Float,_ z2: Float,_ c: P,_ material: Float = 0) {
                mesh.quad(a*r+up*z,a*r2+up*z2,b*r2+up*z2,b*r+up*z,c,material)
            }
            mesh.tri(-up*0.003,a*1.32-up*0.003,b*1.32-up*0.003,charcoal)
            strip(1.32,-0.003,1.35,-0.003,edge)
            strip(1.35,-0.003,1.37,-0.003,i%32 < 22 ? rgb(0xff6726) : edge, i%32 < 22 ? 22 : 0)
            strip(1.37,-0.003,1.47,-0.003,charcoal)
            strip(1.47,-0.003,1.50,-0.055,edge)
            strip(1.50,-0.055,6,-0.055,rgb(0x182327))
            strip(6,-0.055,6.6,0.35,edge)
            strip(6.6,0.35,6.6,0.39,rgb(0x0ca890),22)
            strip(6.6,0.39,6.6,6,i%16 == 0 ? rgb(0x496264) : rgb(0x102529))
        }
        return mesh
    }()
    lazy var kartShells = KartShellCache(portElliot:lap.track.hasCoastalSurvey)
    let runningLights = Mesh(), pausedLights = Mesh(), mapEdges = Mesh()
    let secondLine = Mesh(), roof = Mesh(), landscape = Mesh(), line = Mesh(), alternative = Mesh()
    // The driver can move the braking target between runs on the same
    // course. Keep the track fixed and reuse the guide for each target.
    private var trainingLines = [Float:Mesh]()
    func trainingLine(_ plan: FormulaPlan, brake: Float) -> Mesh {
        if let existing = trainingLines[brake] { return existing }
        let mesh = Mesh()
        mesh.trainingGuide(plan,brake:brake)
        trainingLines[brake] = mesh
        return mesh
    }
    init(_ plan: FormulaPlan) {
        lap = plan.lap
        reference = plan.lap
        landscape.trainingGround(plan)
    }
    convenience init(_ race: GrandPrix, setup: FormulaSetup, conditions: TrackConditions = TrackConditions(), terrain: TerrainGrid? = nil) {
        var track = Circuit(grandPrix:race)
        track.conditions = conditions
        track.terrain = terrain
        self.init(formula:track,setup:setup)
    }
    init(formula track: Circuit,setup: FormulaSetup) {
        lap = Lap(track,.formula,setup:setup)
        reference = lap
        landscape.buildTrack(track,groove:lap)
        line.buildLine(lap,comparison:false)
        landscape.followGround(track)
        line.followGround(track)
    }
    convenience init(_ venue: Venue,_ vehicle: Vehicle, versus: Vehicle) {
        self.init(track:Circuit(venue),vehicle,versus:versus)
    }
    init(track: Circuit,_ vehicle: Vehicle, versus: Vehicle, previewOnly: Bool = false) {
        let venue = track.venue
        lap = Lap(track,vehicle)
        reference = previewOnly ? lap : Lap(track,versus)
        landscape.buildTrack(track,groove:lap)
        let site = track.isReversed ? track.reversed() : track
        if track.hasChargingHall || site.hasRentalYard {
            floorAssets = IndoorTyres.assets(site,pit:site.hasRentalYard ? lap.pitLane : nil)
        }
        if track.hasChargingHall {
            runningLights.hindmarshSignals(site,running:true)
            pausedLights.hindmarshSignals(site,running:false)
        }
        if venue.isIndoor {
            let building = IndoorVenue(lap,mesh:roof)
            building.build(track)
            let stripe = track.section(0)
            roof.emitters.append(VenueEmitter(ground(stripe.point,0.045),25,ground(stripe.forward),track.width(at:0)/2))
            roof.driftUnderpass(site)
            hallAssets = building.assets
            ventilators = building.ventilators
            startPanels = building.startPanels
            acoustics = HallAcoustics(building)
        } else {
            roof.turnMarkers(track,keepingClearOf:site.hasRentalYard ? lap.pitLane : nil)
            if let hall = RentalHall(site) {
                roof.mixedHall(hall,site:site)
                acoustics = HallAcoustics(site:site,hall:hall)
            }
            if let board = GridBoard(lap) {
                startPanels = board.build(in:landscape,track:track)
            }
        }
        if track.usesSitePlan { mapEdges.kartMapEdges(track) }
        if previewOnly {
            landscape.followGround(track); roof.followGround(track)
            return
        }
        line.buildLine(lap,comparison:false)
        secondLine.buildLine(reference,comparison:false)
        alternative.buildLine(reference,comparison:true)
        for mesh in [landscape,roof,mapEdges,line,secondLine,alternative] { mesh.followGround(track) }
    }
}

struct Scene {
    let course: Course
    var pose: Pose
    let camera: Camera
    let guide, compare: Bool
    var motion: Motion
    var posture: Posture = .neutral
    var livePedals: PedalForecast?
    var appearance: DriverLook?
    var driverNumber = 27
    var driverPaint: P? = nil
    var second = false
    var running = false
    var ghost: Pose?
    var lean: LeanReading?
    var racers: [RaceEntry] = []
    var previewConditions: TrackConditions?
    var showroomVehicle: Vehicle?
    var showroom = false
    var studioRear: Bool?
    var studioDetail: Float = 0
    var studioOrbit: Float?
    var studioProtection: WheelProtection?
    var hero = false
    // Home camera only. Azimuth, elevation, focal scale and aim height.
    var showroomShot: Q?
    var circuitPreview = false
    var broadcastTime: Double?
    var trackside = false
    var lookingBack = false
    var rearSide: Float = 1
    var rearAim: Float = 0
    var rearTurn: Float = 0
    var gates: Mesh?
    var trainingLine: Mesh?
    var seatOffset: Float = 0
    var timingScreenData = TimingScreenData()
    var lapElapsed: Float = 0
    var weatherTime: Float = 0
    var emission: WheelEmission?
    var nightLighting = false
    var steadyView = false
    var driverLens: DriverLens?
    var startLights: Int?
    var model: Vehicle { showroomVehicle ?? (second ? course.reference.vehicle : course.lap.vehicle) }
    // The kart has a solid column. Both the driver and the steering rim
    // follow the displayed rack, including interpolated and peak-slip limits.
    // Formula retains its separate input animation.
    private func column(_ p: Pose,_ m: Motion) -> Float {
        model == .formula ? p.input.steering : m.roadAngle/0.46
    }
    var rider: Driver { Driver(motion,model,posture,seatOffset:seatOffset,steering:column(pose,motion)) }
    func castsShadow(_ mesh: Mesh,kart: Mesh) -> Bool {
        mesh.hallCaster || mesh === kart || mesh === course.landscape || (mesh === course.roof && (course.lap.track.venue.isIndoor || course.lap.track.worldCircuit == .kartmania))
    }
    func frame(_ aspect: Float) -> Frame {
        var frame = Frame(camera,pose,model,course.lap.track,aspect,motion,rider,framing:course.circuitFraming,conditions:previewConditions,weatherTime:weatherTime,lens:driverLens ?? .original)
        // above.w encodes 1 = hall, 2 = concrete hall. Bit 2 is visual only.
        if nightLighting && frame.above.w > 0 {
            frame.above.w += 4
            // Share the pair with the reflection and pavement passes. Session
            // time stops on pause and stays continuous across the timing line.
            let track = course.lap.track
            let pair = track.railPalette
            let phase = weatherTime*(2*Float.pi/19)
            frame.railLeft = pair.0+(pair.1-pair.0)*(0.5-0.5*cos(phase))
            frame.railRight = pair.2+(pair.3-pair.2)*(0.5-0.5*cos(phase+1.1))
            // Quadrature for the slow sweep along the hall, shared by both renderers.
            frame.railLeft.w = cos(phase)
            frame.railRight.w = sin(phase)
        }
        if !steadyView && (running || driverLens != nil) && camera == .driver && !lookingBack && !trackside && !showroom && !circuitPreview && model != .formula {
            let lateral = clamp(motion.lateral/12,-1,1)
            let longitudinal = clamp(motion.braking/11,-1,1)
            let buzz: Float = model == .electric ? 0 : clamp(motion.engineRPM/12000)*sin(motion.wheelTravel*9.6)*0.0009
            let right = P(frame.right.x,frame.right.y,frame.right.z)
            let offset = right*(0.018*lateral)+ground(pose.forward)*(0.024*longitudinal)
            frame.eye += Q(offset+up*(0.32*motion.vibration+buzz-0.005*abs(longitudinal)),0)
        }
        if let seconds = broadcastTime {
            // Hold each gantry position for a full shot. Aim slightly left
            // of the pack so it stays visible beside the menu tiles.
            let lap = course.lap, track = lap.track
            let shot = Int(seconds/6)
            let mid = lapElapsed + Float(3-seconds.truncatingRemainder(dividingBy:6))*0.52
            let centre = lap.pose(time:mid)
            let normal = left(centre.forward)
            let inside: Float = dot(track.mapCenter-centre.point,normal) >= 0 ? 1 : -1
            let wide = shot.isMultiple(of:2)
            let scale: Float = track.venue.isIndoor ? 1 : 2.6
            var spot = centre.point + normal*(inside*scale*(wide ? 12 : 7))
            var height: Float = scale*(wide ? 5.1 : 2.65)
            // Keep fixed cameras inside the hall. At Hindmarsh the low
            // infield shot can otherwise sit directly behind the lift.
            if track.venue.isIndoor {
                let extent = track.mapSpan*0.5
                spot = simd_clamp(spot,track.mapCenter-extent,track.mapCenter+extent)
                if track.hasChargingHall, track.corners.count > 9 {
                    let bay = track.section(track.corners[9].apex)
                    let lift = bay.across(track.wallOffset+3.4)
                    if distance(spot,lift) < 5 { height = 5.2 }
                }
            }
            var station = centre.station
            if track.usesDeck {
                // Keep the lens in the lane beneath bridges.
                station = pose.station+6
                spot = track.section(station).across(inside*track.width(at:station)*0.32)
                height = 1.8
            }
            let eye = ground(spot,track.height(at:spot,station:station)+height)
            let subject = ground(pose.point,track.height(at:pose.point,station:pose.station)+0.48)
            let axis = normalize(subject-eye)
            let ahead = normalize(axis-normalize(cross(axis,up))*min(0.48,aspect*0.23))
            let right = normalize(cross(ahead,up))
            frame.eye = Q(eye,wide ? 1.55 : 1.85)
            frame.ahead = Q(ahead,0)
            frame.right = Q(right,aspect)
            frame.above = Q(cross(right,ahead),frame.above.w)
        } else if trackside {
            let track = course.lap.track
            let span = track.venue.isIndoor ? Float(14) : 32
            let station = (floor(pose.station/span)+1)*span
            let q = track.section(station), bend = track.corner(at:pose.station)
            let point = q.across(-bend.sign*track.width(at:station)*0.48)
            let eye = ground(point,track.height(at:point,station:station)+(track.venue.isIndoor ? 2.8 : 4.6))
            let subject = ground(pose.point,track.height(at:pose.point,station:pose.station)+0.4)
            let axis = normalize(subject-eye), side = normalize(cross(axis,up))
            // Keep the classified kart in the clear part of the results view.
            let ahead = normalize(axis-side*0.24), right = normalize(cross(ahead,up))
            frame.eye = Q(eye,2.15); frame.ahead = Q(ahead,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,ahead),frame.above.w)
        } else if circuitPreview, let view = course.lap.track.rentalEntrance {
            let track = course.lap.track
            let roadZ = track.hasCompactDeck ? track.height(at:pose.point,station:pose.station) : 0
            let axis = normalize(ground(pose.point,roadZ+0.65)-view.eye)
            let right = normalize(cross(axis,up))
            frame.eye = Q(view.eye,1.54); frame.ahead = Q(axis,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,axis),frame.above.w)
        } else if circuitPreview && course.lap.track.usesDeck {
            // Look over the perimeter and lift the roof to expose both levels.
            // A camera on the driving line can be underneath another deck.
            let track = course.lap.track, span = max(track.mapSpan.x,track.mapSpan.y)
            let aim = ground(track.mapCenter,1.6)
            let eye = aim+P(-0.23*span,-0.47*span,max(17,0.52*span))
            let forward = normalize(aim-eye), right = normalize(cross(forward,up))
            frame.eye = Q(eye,1.55); frame.ahead = Q(forward,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,forward),frame.above.w)
        } else if circuitPreview, course.lap.track.splitAccess != nil || VenueScenery(course.lap.track.worldCircuit) != nil {
            let site = course.lap.track.worldCircuit
            let track = course.lap.track
            let q = track.section(0)
            let inside: Float = dot(track.mapCenter-q.point,left(q.forward))>=0 ? 1 : -1
            let sight = site == .wackersdorf ? Float(31) : 20
            let spot = q.across(inside*(track.width+5))-q.forward*sight
            let aim = q.across(-inside*(track.wallOffset+5))+q.forward*8
            let eye = ground(spot,track.height(at:spot,station:0)+(site == .bahrain ? 8.4 : 5.2))
            let axis = normalize(ground(aim,track.height(at:aim,station:0)+1.8)-eye)
            let right = normalize(cross(axis,up))
            frame.eye = Q(eye,1.35); frame.ahead = Q(axis,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,axis),frame.above.w)
        } else if circuitPreview {
            let track = course.lap.track, indoor = track.venue.isIndoor
            let station = pose.station-(indoor ? 6 : 22)
            let road = track.section(station)
            let outside = -track.corner(at:pose.station).sign
            let spot = road.across(outside*track.width(at:station)*0.32)
            let eye = ground(spot,track.height(at:spot,station:station)+(indoor ? 3.1 : 7.2))
            let next = track.section(pose.station+(indoor ? 3 : 7))
            let aim = ground(next.point,track.height(at:next.point,station:pose.station)+0.45)
            let forward = normalize(aim-eye), right = normalize(cross(forward,up))
            frame.eye = Q(eye,1.55)
            frame.ahead = Q(forward,0); frame.right = Q(right,aspect)
            frame.above = Q(cross(right,forward),frame.above.w)
        } else if lookingBack || (rearTurn > 0 && !camera.framesHUD) {
            let front = frame
            let h: Float = model == .formula ? 1.03 : 0.93
            let rear = pose.point-pose.forward*(model == .formula ? 1.9 : 0.65)
            let eye = ground(rear,course.lap.track.height(at:rear,station:pose.station)+h)
            let direction = -pose.forward*cos(rearAim)+left(pose.forward)*sin(rearAim)
            let ahead = normalize(ground(direction,-0.075)), right = normalize(cross(ahead,up))
            frame.eye = Q(eye,1.6); frame.ahead = Q(ahead,0)
            frame.right = Q(right,aspect); frame.above = Q(cross(right,ahead),frame.above.w)
            // Overhead and map views would pass through the roof during a sweep.
            if !camera.framesHUD && rearTurn > 0 && rearTurn < 1 {
                // Rotate through the shoulder. Linear direction interpolation collapses at 90°.
                let t = rearTurn*rearTurn*(3-2*rearTurn)
                let from = V(front.ahead.x,front.ahead.y)
                let base = length(from) > 0.001 ? normalize(from) : pose.forward
                let correction = atan2(dot(left(base),pose.forward),dot(base,pose.forward))
                let angle = t*(rearSide*Float.pi-rearAim+correction)
                let heading = base*cos(angle)+left(base)*sin(angle)
                let pitch = lerp(asin(clamp(front.ahead.z,-1,1)),asin(ahead.z),t)
                let axis = ground(heading*cos(pitch),sin(pitch))
                let side = ground(-left(heading))
                frame.eye = front.eye+(frame.eye-front.eye)*t
                frame.ahead = Q(axis,0)
                frame.right = Q(side,aspect)
                frame.above = Q(cross(side,axis),frame.above.w)
            }
        } else if let shot = showroomShot, showroom {
            let floor = course.lap.track.height(at:pose.point,station:pose.station)
            let center = ground(pose.point,floor+shot.w)
            let radial = pose.forward*cos(shot.x)+left(pose.forward)*sin(shot.x)
            let axis = -ground(radial*cos(shot.y),sin(shot.y))
            let right = normalize(cross(axis,up))
            // Keep the subject in the right-hand opening as the lens changes.
            let distance: Float = 3.45
            let zoom = shot.z*clamp(aspect/1.53,0.68,1.28)
            let eye = center-axis*distance-right*(distance*aspect*0.46/zoom)
            frame.eye = Q(eye,zoom)
            frame.ahead = Q(axis,0); frame.right = Q(right,aspect)
            frame.above = Q(cross(right,axis),frame.above.w)
        } else if showroom && camera == .driver && studioRear != nil {
            // Keep the same hand positions as the race view, aimed at the hub.
            let right = P(frame.right.x,frame.right.y,frame.right.z)
            let aim = ground(pose.point,course.lap.track.height(at:pose.point,station:pose.station))
                + ground(pose.forward)*KartSteeringPose.hub.y + up*KartSteeringPose.hub.z
            let axis = normalize(aim-P(frame.eye.x,frame.eye.y,frame.eye.z))
            frame.eye.w *= min(1.85,aspect*1.96)
            frame.ahead = Q(axis,0)
            frame.above = Q(normalize(cross(right,axis)),frame.above.w)
        } else if showroom {
            let size: Float = model == .formula ? 1.6 : 1
            let aim: Float = 0.52 + 0.14*studioDetail + 0.12*max(0,studioDetail-1)
            let center = ground(pose.point,course.lap.track.height(at:pose.point,station:pose.station)+aim*size)
            let orbit = studioOrbit ?? (studioRear == true ? Float(1) : 0)
            let angle = 0.772 + 2.08*orbit
            let along: Float = studioRear == nil ? 3.7 : 5.16*cos(angle)
            let across: Float = studioRear == nil ? 3.6 : 5.16*sin(angle)
            let eye = center+ground(pose.forward*along+left(pose.forward)*across,1.9)*size
            let ahead = normalize(center-eye), right = normalize(cross(ahead,up))
            // The garage reserves its left third for specifications.
            // Protect the entire kart on the taller indoor presentation.
            let garage = showroomVehicle != nil && !hero
            let magnification: Float = 1.07 + 0.58*studioDetail + 1.01*max(0,studioDetail-1)
            let zoom: Float = studioRear != nil ? magnification*min(4.0,aspect*3.55) : hero ? 3.8 : garage ? min(4.6,aspect*(model == .formula ? 1.95 : 2.47)) : 4.3
            let offset: Float = studioRear != nil ? 0 : hero ? 0.46 : garage ? 0.34 : 0
            let shift = right*distance(eye,center)*aspect*offset/zoom
            frame.eye = Q(eye-shift,zoom)
            frame.ahead = Q(ahead,0); frame.right = Q(right,aspect)
            frame.above = Q(cross(right,ahead),frame.above.w)
        }
        if frame.above.w > 0 && frame.ahead.w == 0 && model != .formula {
            let track = course.lap.track
            if nightLighting || appearance != nil || !racers.isEmpty {
                withUnsafeMutableBytes(of:&frame.glow) { bytes in
                    let lamps = bytes.bindMemory(to:Q.self)
                    func add(_ p: Pose,_ colour: P,_ index: Int) {
                        let z = track.height(at:p.point,station:p.station)
                        lamps[2*index] = Q(p.point.x,p.point.y,p.forward.x,p.forward.y)
                        lamps[2*index+1] = Q(z,colour.x,colour.y,colour.z)
                    }
                    let glow = appearance?.glow ?? (nightLighting || appearance != nil ? .amber : .off)
                    if glow != .off { add(pose,glow.light,0) }
                    // Spend the four floor lights on nearby karts. Preserve each
                    // driver's colour when a pass changes the nearest order.
                    let nearby = racers.sorted { distance_squared($0.pose.point,pose.point) < distance_squared($1.pose.point,pose.point) }
                    for (slot,car) in nearby.prefix(glow == .off ? 4 : 3).enumerated() {
                        let i = max(0,car.number-1)%3
                        let tint = i == 0 ? P(0.52,0.95,0.08) : i == 1 ? P(0.35,0.65,1) : P(1,0.15,0.42)
                        add(car.pose,tint,slot+(glow == .off ? 0 : 1))
                    }
                }
            }
            let central = WheelProtection.fitment(for:model,at:track) == .integrated
            let eye = V(frame.eye.x,frame.eye.y)
            var nearest = [Pose]()
            func collect(_ p: Pose) {
                guard p.reverseGear || p.input.brake > 0.04, distance_squared(p.point,eye) < 32*32 else { return }
                let i = nearest.firstIndex { distance_squared($0.point,eye) > distance_squared(p.point,eye) } ?? nearest.count
                if i < 4 {
                    nearest.insert(p,at:i)
                    if nearest.count > 4 { nearest.removeLast() }
                }
            }
            if !lookingBack { collect(pose) }
            for car in racers { collect(car.pose) }
            withUnsafeMutableBytes(of:&frame.brakes) { bytes in
                let lights = bytes.bindMemory(to:Q.self)
                for (i,p) in nearest.enumerated() {
                    let offset = -p.forward * (central ? 0.821 : 0.885)
                    let point = p.point+offset
                    let height: Float = central ? 0.336 : 0.192
                    let z = track.height(at:p.point,station:p.station)+dot(track.gradient(at:p.point,station:p.station),offset)
                    lights[2*i] = Q(point.x,point.y,z+height,central ? 0 : 0.518)
                    lights[2*i+1] = Q(-p.forward.x,-p.forward.y,height,p.reverseGear ? 2 : 1)
                }
            }
        }
        if frame.above.w > 0 && frame.ahead.w == 0 {
            if studioRear == nil { frame.selectEmitters(course.roof.emitters) }
        }
        return frame
    }
    // The viewport owns one CPU staging array. Metal copies the finished
    // vertices before returning. Snapshots use independent storage by default.
    func vehicle(into mesh: Mesh = Mesh()) -> Mesh {
        mesh.vertices.removeAll(keepingCapacity:true)
        mesh.resetTransform()
        let protection = studioProtection ?? WheelProtection.fitment(for:model,at:course.lap.track)
        let defaultPaint = course.lap.track.worldCircuit == .powerKart ? rgb(0x09ad54) : course.lap.track.hasCoastalSurvey && model == .four ? rgb(0xbd5640) : (protection == .integrated ? rgb(0xc92c35) : lime)
        if !lookingBack {
            var displayed = pose
            if showroom { displayed.speed = 0 }
            var glance = motion
            glance.look = lerp(motion.look,rearSide*0.62,clamp(rearTurn*2.5))
            let occupant = rearTurn == 0 ? rider : Driver(glance,model,posture,seatOffset:seatOffset,steering:column(pose,motion))
            mesh.buildVehicle(displayed,model,camera,motion,posture,occupant,lean:lean,
                          kartPaint:defaultPaint,livery:driverPaint,protection:protection,raceNumber:driverNumber,shells:course.kartShells,appearance:appearance,lapElapsed:lapElapsed)
            if studioRear != nil {
                let height = course.lap.track.height(at:pose.point,station:pose.station)
                if height != 0 { for i in mesh.vertices.indices { mesh.vertices[i].position.z += height } }
            } else { mesh.followSlope(course.lap.track,at:pose.point,station:pose.station) }
        }
        for car in racers where distance(car.pose.point,pose.point) < 100 || camera == .map {
            var m = car.motion ?? course.lap.motion(at:car.pose.station)
            if car.motion == nil { m.roadAngle = car.pose.input.steering*0.46 }
            let start = mesh.vertices.count
            mesh.resetTransform()
            mesh.buildVehicle(car.pose,model,.chase,m,.neutral,Driver(m,model,.neutral,steering:column(car.pose,m),attention:car.attention.active ? car.attention : nil),livery:rgb(car.paint),protection:protection, raceNumber:car.number,shells:course.kartShells)
            mesh.followSlope(course.lap.track,at:car.pose.point,station:car.pose.station,from:start)
        }
        if let ghost {
            let delta = ghost.point-pose.point
            let gap = length(delta)
            let fade = clamp((gap-(model == .formula ? 3.4 : 1.45))/4)
            if fade > 0 && gap < 65 && (camera == .high || camera == .map || dot(delta,lookingBack ? -pose.forward : pose.forward) > 0) {
                var m = course.lap.motion(at:ghost.station)
                m.roadAngle = ghost.input.steering*0.46
                let rival = Mesh()
                rival.buildVehicle(ghost,model,.chase,m,.neutral,Driver(m,model,.neutral,steering:column(ghost,m)),protection:protection,shells:course.kartShells)
                rival.followSlope(course.lap.track,at:ghost.point,station:ghost.station)
                mesh.vertices.reserveCapacity(mesh.vertices.count+rival.vertices.count)
                for var v in rival.vertices {
                    let light = (v.color.x+v.color.y+v.color.z)/3
                    v.color = Q(cyan*(0.48+light*0.8)+white*light*0.25,-fade*0.50)
                    mesh.vertices.append(v)
                }
            }
        }
        if model != .formula && !showroom && camera != .map && camera != .high,
           let display = course.timingScreen, distance_squared(display.point,pose.point) < 100*100 {
            mesh.vertices.append(contentsOf:course.screenFace(display,data:timingScreenData,driver:driverNumber).vertices)
        }
        return mesh
    }
    // Header followed by packed RGB colours, indexed from the vehicle's
    // segment. Metal copies this small window into the command buffer.
    var pedalColours: [UInt32] {
        guard let livePedals else { return [0,0,0] }
        var words = [UInt32(course.lap.track.count),UInt32(livePedals.firstSegment),UInt32(livePedals.actions.count)]
        for demand in livePedals.paintDemand {
            let tint = pedalTint(demand)*255
            words.append(UInt32(tint.x.rounded())<<16 | UInt32(tint.y.rounded())<<8 | UInt32(tint.z.rounded()))
        }
        return words
    }

    var staticMeshes: [Mesh] {
        if showroom && studioRear != nil { return [course.studioStage] }
        var meshes = [course.landscape]+course.floorAssets
        if camera == .map && !course.mapEdges.vertices.isEmpty { meshes.append(course.mapEdges) }
        if !course.roof.vertices.isEmpty && (lookingBack || camera != .high && camera != .map) {
            meshes.append(course.roof)
            meshes += course.hallAssets
            if !course.runningLights.vertices.isEmpty {
                let caution = racers.contains { $0.obstructs(pose,on:course.lap.track) }
                meshes.append(running && !caution && (startLights ?? 0) == 0 ? course.runningLights : course.pausedLights)
            }
        }
        if (lookingBack || camera != .high && camera != .map),
           let count = startLights, count > 0, count <= course.startPanels.count {
            meshes.append(course.startPanels[count-1])
        }
        if guide { meshes.append(trainingLine ?? (second ? course.secondLine : course.line)) }
        if compare { meshes.append(course.alternative) }
        if let gates { meshes.append(gates) }
        return meshes
    }
}

#if os(macOS)
struct Viewport: NSViewRepresentable {
    let scene: Scene
    func makeNSView(context: Context) -> NSView {
        if let gpu = MTLCreateSystemDefaultDevice() {
            do { return try MetalScene(gpu) }
            catch { NSLog("Metal setup failed: %@", String(describing:error)) }
        }
        return NSImageView()
    }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by:CGSize(width:800,height:370))
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        if let metal = nsView as? MetalScene {
            metal.scene = scene
            metal.needsDisplay = true
        } else if let image = nsView as? NSImageView {
            image.imageScaling = .scaleAxesIndependently
            let aspect = nsView.bounds.width / max(1,nsView.bounds.height)
            let height = aspect > 0 ? Int(880/max(1,aspect)) : 396
            image.image = NSImage(cgImage: scene.preview(880,max(100,height)),size:.zero)
        }
    }
}


#endif
// World-space sunlight projection. Snap the horizontal and vertical coordinates
// to whole texels so the shadow map stays still as the camera follows the kart.
struct TrackShadow {
    var horizontal, vertical, depth: Q
    init(_ frame: Frame, pixels: Int, range: Float? = nil) {
        let lamp = frame.above.w > 0 ? normalize(P(-0.35,-0.24,0.90)) : P(frame.lighting.sun.x,frame.lighting.sun.y,frame.lighting.sun.z)
        let side = normalize(cross(up,lamp)), top = cross(lamp,side)
        let reach: Float = range ?? (frame.above.w > 0 ? 33 : 84)
        let ahead = P(frame.ahead.x,frame.ahead.y,frame.ahead.z)
        let center = P(frame.eye.x,frame.eye.y,frame.eye.z)+ahead*reach*0.42
        let texel = 2*reach/Float(pixels)
        func axis(_ direction: P) -> Q {
            Q(direction/reach,-(dot(center,direction)/texel).rounded()*texel/reach)
        }
        horizontal = axis(side)
        vertical = axis(top)
        depth = Q(-lamp/(reach*5),0.5+dot(center,lamp)/(reach*5))
    }
}

#if os(macOS)
final class MetalScene: MTKView {
    var scene: Scene?
    private let renderer: MetalRenderer
    init(_ gpu: MTLDevice) throws {
        renderer = try MetalRenderer(gpu)
        super.init(frame:.zero,device:gpu)
        colorPixelFormat = .bgra8Unorm
        isPaused = true
        enableSetNeedsDisplay = true
    }
    required init(coder: NSCoder) { fatalError("Use init(_:)") }
    #if DEBUG
    private var reportStart: CFTimeInterval = 0
    private var frames = 0
    #endif

    override func draw(_ dirtyRect: NSRect) {
        // Let MTKView acquire and retire the drawable even though we use a
        // custom pass with an additional history attachment for presentation.
        guard let scene, currentRenderPassDescriptor != nil, let drawable = currentDrawable else { return }
        let quality = RenderQuality.current
        let scale = quality.macScale(width:drawable.texture.width,height:drawable.texture.height)
        guard renderer.render(scene,to:drawable.texture,drawable:drawable,quality:quality,sceneScale:scale) else { return }
        #if DEBUG
        let now = CACurrentMediaTime()
        if reportStart == 0 {
            reportStart = now
            NSLog("[Drive] Metal %@ · %@ · %.0f×%.0f pt · drawable %d×%d · scene %.0f%%",
                  device?.name ?? "unknown",quality.rawValue,bounds.width,bounds.height,
                  drawable.texture.width,drawable.texture.height,scale*100)
        }
        if scene.running && !scene.showroom && !scene.circuitPreview {
            frames += 1
            if now-reportStart >= 2 {
                NSLog("[Drive] %.1f submitted fps · %@",Double(frames)/(now-reportStart),RenderTelemetry.shared.report)
                reportStart = now
                frames = 0
            }
        } else {
            reportStart = now
            frames = 0
        }
        #endif
    }
}

#endif

extension Circuit {
    var railPalette: (Q,Q,Q,Q) {
        if let rails = scenery?.finish?.hall?.rails { return (rails[0],rails[1],rails[2],rails[3]) }
        let pair: (Q,Q,Q,Q)
        switch worldCircuit {
        case .bayswater:
            pair = (Q(1,0.045,0.32,0),Q(0.72,0.045,1,0),Q(0.02,0.48,1,0),Q(0.04,0.94,0.82,0))
        case .thomastown:
            pair = (Q(0.02,0.94,0.86,0),Q(0.035,0.52,1,0),Q(1,0.29,0.035,0),Q(1,0.65,0.09,0))
        case .ozEkarts:
            pair = (Q(1,0.31,0.015,0),Q(1,0.66,0.02,0),Q(0.02,0.24,1,0),Q(0.07,0.55,1,0))
        case .kingston:
            pair = (Q(1,0.025,0.19,0),Q(1,0.15,0.45,0),Q(0.025,0.65,1,0),Q(0.02,1,0.72,0))
        case .moorePark, .mooreInfield, .mooreSprint:
            pair = (Q(0.01,0.36,1,0),Q(0.01,0.99,1,0),Q(0.68,0.01,0.85,0),Q(1,0.045,0.34,0))
        case .oxley:
            pair = (Q(1,0.47,0.01,0),Q(1,0.81,0.06,0),Q(0.34,0.03,1,0),Q(0.68,0.09,1,0))
        case .powerKart:
            pair = (Q(0.04,1,0.34,0),Q(0.38,1,0.035,0),Q(0.09,0.15,1,0),Q(0.35,0.05,1,0))
        default:
            switch venue {
            case .bibraLake:
                pair = (Q(0.4,1,0.01,0),Q(0.9,1,0.04,0),Q(0.04,0.2,1,0),Q(0.01,0.55,1,0))
            case .joondalup:
                pair = (Q(0.01,0.86,0.44,0),Q(0.03,1,0.87,0),Q(1,0.48,0.01,0),Q(1,0.78,0.04,0))
            case .braybrook:
                pair = (Q(0.04,0.32,1,0),Q(0.02,0.68,1,0),Q(1,0.25,0.02,0),Q(1,0.58,0.05,0))
            case .campbellfield:
                pair = (Q(1,0.02,0.18,0),Q(1,0.04,0.5,0),Q(0.04,1,0.48,0),Q(0.01,0.88,0.9,0))
            case .moorabbin:
                pair = (Q(0.03,0.81,0.26,0),Q(0.08,1,0.56,0),Q(1,0.58,0.04,0),Q(1,0.94,0.09,0))
            case .malaga:
                pair = (Q(0.42,0.04,1,0),Q(0.76,0.03,1,0),Q(0.38,1,0.04,0),Q(0.79,1,0.03,0))
            case .hindmarsh:
                pair = (Q(0.01,1,0.57,0),Q(0.01,0.65,0.86,0),Q(1,0.22,0.015,0),Q(1,0.48,0.03,0))
            case .auscarts:
                pair = (Q(0.04,0.27,1,0),Q(0.16,0.05,1,0),Q(0.99,0.025,0.38,0),Q(0.91,0.035,0.8,0))
            default:
                pair = (Q(0.62,0.035,1,0),Q(1,0.025,0.64,0),Q(0.008,0.76,1,0),Q(0.01,1,0.6,0))
            }
        }
        return pair
    }
}
