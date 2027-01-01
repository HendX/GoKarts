import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

public struct Controls {
    public var steering, gas, brake: Float
    /// The electric rental's pedal interlock acts on the motor, downstream of the pedals.
    public func driveThrottle(for vehicle: Vehicle) -> Float {
        vehicle == .electric && brake > 0.001 ? 0 : gas
    }
    public init(steering: Float = 0, gas: Float = 0, brake: Float = 0) {
        self.steering = steering
        self.gas = gas
        self.brake = brake
    }
}

public struct Pose {
    public var reverseGear = false
    public var point, forward: V
    public var speed, station: Float
    public var input: Controls
    public var kmh: Int { Int((speed * 3.6).rounded()) }
    public var phase: String {
        if input.brake > 0.03 { return "Brake" }
        if input.gas > 0.08 { return "Throttle" }
        return "Coast"
    }
}

public struct Lap {
    public let track: Circuit
    public var pitLane: CircuitPitLane? { edges.pitLane }
    let edges: TrackEdges
    public let vehicle: Vehicle
    public let dryGroove: [Float]
    public let pedalGuide: PedalGuide
    public let samples: [Pose]
    public let times: [Float]
    let travel: [Float]
    public var lineLength: Float { travel.last! }
    public var duration: Float { times.last! }

    // Parameterise both lines by the same centreline station. The actual distance
    // travelled (and therefore elapsed time) differs between trajectories.
    static func path(_ track: Circuit, _ vehicle: Vehicle) -> [V] {
        let room = track.width/2 - vehicle.clearance - 0.12
        if track.deckRoute == .driftCity || track.deckRoute?.isPowerPlay == true {
            // Reserve correction room for the linked indoor hairpins.
            // The filmed guide already includes the driver's cut toward the
            // shutters. A second full apex offset clips the inside rail.
            // Fair from the guide in arc distance with recovery room.
            var path = track.road.map(\.point)
            fairKartLine(&path,track,room-vehicle.clearance)
            return path
        }
        if track.worldCircuit == .ozEkarts {
            // The narrowest return only has room for one kart.
            var path = track.road.map(\.point)
            fairKartLine(&path,track,min(room,0.35))
            // Hold a wider arc through the tight return to clear the island.
            for i in path.indices {
                let d = abs(track.station(i)-track.corners[7].apex)
                let q = clamp((7-d)/3)
                path[i] += (track.road[i].across(-0.30)-path[i])*(q*q*(3-2*q))
            }
            return path
        }
        if track.worldCircuit == .pooraka || track.worldCircuit == .powerKart {
            // Room already accounts for the kart and edge buffer. Reserve
            // additional space for traffic corrections. The full extra
            // clearance pinched the ACT esses, none increased pack contacts.
            var path = track.road.map(\.point)
            let recovery = track.worldCircuit == .powerKart ? vehicle.clearance*0.75 : vehicle.clearance
            fairKartLine(&path,track,room-recovery)
            return path
        }
        if track.worldCircuit == .nuriootpa && vehicle == .two {
            // The regular apex targets pinch the T5 hairpin to a 2.7 m
            // radius. Start at the road centre and share the bend between
            // entry, apex and exit using the actual distances along the arc.
            // The nominal 7 m width is conservative on the wider straight.
            var path = track.road.map(\.point)
            fairKartLine(&path,track,room)
            return path
        }
        let rooms = track.road.indices.map { track.width(at:track.station($0))/2 - vehicle.clearance - 0.12 }
        let p1Rental = !track.isReversed && track.venue == .hindmarsh && vehicle == .electric
        let late: Float
        switch vehicle { case .formula: late = 0.19; case .electric: late = 0.09
        case .two: late = 0.04; case .four,.rt8: late = 0 }
        var knots = [(Float, Float)]()
        let turns = track.corners
        for (i, corner) in turns.enumerated() {
            let next = turns[(i+1)%turns.count]
            let gap = wrap(next.start - corner.end,track.length)
            let reach = min(track.width * (vehicle == .formula ? 1.9 : 2.9), gap * 0.5)
            // P1 describes a single double left, then a delayed T7 apex to
            // line up T8. The weights are teaching choices, not telemetry.
            let bias: Float = p1Rental && corner.number == 7 ? 0.38 : late
            knots.append((corner.apex + bias*(corner.end-corner.start), room * corner.sign))
            // Stay on one arc around each continuous tyre island. Inserting
            // an outside target between these apexes creates a false unwind.
            if p1Rental && [2,7,9,11].contains(corner.number) { continue }
            if next.sign == corner.sign || gap > track.width * 2.5 {
                if reach > 0.3 {
                    knots.append((corner.end + reach, -room * corner.sign))
                    if gap > reach*2 + 1 {
                        knots.append((corner.end + gap - reach, -room * next.sign))
                    }
                }
            }
        }
        knots = knots.map { (wrap($0.0,track.length),$0.1) }.sorted { $0.0 < $1.0 }
        knots.insert((knots.last!.0-track.length,knots.last!.1),at:0)
        knots.append((knots[1].0 + track.length,knots[1].1))
        var k = 0
        let targets: [V] = track.road.enumerated().map { i, section in
            let s = track.station(i)
            while knots[k+1].0 < s { k += 1 }
            let a = knots[k], b = knots[k+1], t = (s-a.0)/(b.0-a.0)
            return section.across(lerp(a.1,b.1,t*t*(3-2*t))*(rooms[i]/room))
        }
        // Fair the geometric line in world space to round off curvature changes.
        var p = targets
        for _ in 0..<(!track.venue.isIndoor ? 110 : 49) {
            var q = p
            for i in p.indices {
                let mid = (p[track.index(i-1)] + p[track.index(i+1)]) * 0.5
                let r = track.road[i]
                let smooth = (mid+p[i])*0.499 + targets[i]*0.002
                q[i] = r.across(clamp(dot(smooth-r.point,left(r.forward)), -rooms[i],rooms[i]))
            }
            p = q
        }
        // Minimise rapid steering reversals while keeping some bias toward the
        // requested apex. A wider stencil smooths the tighter linked turns.
        for pass in 0..<96 {
            let stride = pass < 72 ? (!track.venue.isIndoor ? 6 : 4) : 2
            var q = p
            for i in p.indices {
                let before = p[track.index(i-stride)] + p[track.index(i+stride)]
                let far = p[track.index(i-2*stride)] + p[track.index(i+2*stride)]
                let adjustment = (4*before - far - 6*p[i])*0.09
                let r = track.road[i]
                let bias: Float = pass >= 72 ? 0 : (vehicle == .formula ? 0.024 : 0.005)
                let proposed = p[i]+adjustment+(targets[i]-p[i])*bias
                q[i] = r.across(clamp(dot(proposed-r.point,left(r.forward)), -rooms[i],rooms[i]))
            }
            p = q
        }
        if p1Rental {
            roundFirstLeft(&p,track,room)
        }
        if track.venue == .theBend || track.venue == .auscarts {
            fairKartLine(&p,track,room)
            if track.venue == .auscarts && vehicle == .electric {
                // In the linked Melbourne hairpins the electric kart runs
                // outwards by ~0.42 m under power. Keep the first pass's
                // arc, then refit it with exit clearance in both directions.
                fairKartLine(&p,track,room-0.30)
            }
        }
        return p
    }

    // Equalise signed curvature either side of each point. A tight inside
    // apex compresses the spacing between samples, so measure curvature in
    // world metres rather than treating centreline stations as equidistant.
    private static func fairKartLine(_ path: inout [V], _ track: Circuit, _ room: Float) {
        func curvature(_ a: V, _ b: V, _ c: V) -> Float {
            let u = b-a, v = c-b
            return 2*dot(left(u),v)/max(0.0001,length(u)*length(v)*distance(a,c))
        }
        for stride in [12,6,3,1] {
            for _ in 0..<22 {
                var next = path
                for i in path.indices {
                    let a = path[track.index(i-2*stride)], b = path[track.index(i-stride)]
                    let d = path[track.index(i+stride)], e = path[track.index(i+2*stride)]
                    let section = track.road[i], normal = left(section.forward), p = path[i]
                    func residual(_ point: V) -> Float {
                        curvature(b,point,d) - (curvature(a,b,point)+curvature(point,d,e))*0.5
                    }
                    let error = residual(p), slope = (residual(p+normal*0.04)-error)/0.04
                    if abs(slope) > 0.00001 {
                        let offset = dot(p-section.point,normal)-0.42*clamp(error/slope,-1,1)
                        next[i] = section.across(clamp(offset,-room,room))
                    }
                }
                path = next
            }
        }
    }

    // Fit a single arc through the inside apex, tangent to the outside of
    // both straights. Intersect each road normal with the circle so station
    // and lateral clearance remain meaningful to the rest of the simulator.
    private static func roundFirstLeft(_ path: inout [V],_ track: Circuit,_ room: Float) {
        let c = track.corners[0], mid = track.section(c.apex)
        let halfAngle = (c.end-c.start)/(2*c.radius)
        let radius = c.radius+room*(1+cos(halfAngle))/(1-cos(halfAngle))
        let nearest = track.road[Int((c.apex/track.step).rounded())]
        let center = nearest.across(c.radius)+left(mid.forward)*(radius+room-c.radius)
        let extra = (radius+room-c.radius)*sin(halfAngle)
        for (i,r) in track.road.enumerated() {
            let along = track.delta(c.apex,track.station(i))
            let d = abs(along)-(c.end-c.start)/2-extra
            let t = along < 0 ? clamp((d-6)/10) : clamp((d-1)/9)
            if t >= 1 { continue }
            let normal = left(r.forward)
            let ahead = dot(center-r.point,r.forward)
            let side = dot(center-r.point,normal)
            let offset = d > 0 ? -room : side-sqrt(max(0,radius*radius-ahead*ahead))
            let arc = r.across(clamp(offset,-room,room))
            path[i] = arc+(path[i]-arc)*(t*t*(3-2*t))
        }
    }

    public init(_ track: Circuit, _ vehicle: Vehicle, setup: FormulaSetup = FormulaSetup()) {
        let pace = track.grandPrix != nil && vehicle == .formula ? FormulaPace(setup,track:track) : nil
        let dry = Self.path(track,vehicle)
        let guide = Lap(track,vehicle,path:dry,pace:pace)
        // The reverse sprint replay brushes the barrier in the opening
        // sequence. Advancing the lateral targets gave two clean flying laps.
        var chosen = guide
        if track.worldCircuit == .killarney && track.isReversed && vehicle == .two {
            let shifted = guide.lineVariant(widthFraction:1,apexShift:-track.width*0.4)
            chosen = Lap(track,vehicle,path:shifted.samples.map(\.point),pace:pace)
        }
        if !track.venue.isIndoor, vehicle != .formula, track.conditions.weather.water > 0 {
            // Evaluate progressively wider apexes and a delayed turn-in. The
            // original route can win if the grip gain costs too much distance.
            let baseline = chosen
            let water = track.conditions.weather.water
            for (inset,delay): (Float,Float) in [(0.23,0),(0.42,0.25),(0.58,0.46),(0.16,0.50)] {
                let candidate = baseline.lineVariant(widthFraction:1-inset*water,apexShift:delay*track.width*water)
                if candidate.duration < chosen.duration { chosen = candidate }
            }
        }
        self = chosen
    }

    /// Shift the lateral-offset profile along the road and scale its width.
    /// All alternatives share the timing beam, sampled road and clearance.
    public func lineVariant(widthFraction: Float, apexShift: Float) -> Lap {
        let points = track.road.enumerated().map { i, section -> V in
            let s = track.station(i)
            let upstream = s-apexShift
            let source = track.section(upstream)
            let offset = dot(pose(at:upstream).point-source.point,left(source.forward))
            let room = max(0,track.width(at:s)/2-vehicle.clearance-0.12)
            return section.across(clamp(offset*widthFraction,-room,room))
        }
        return Lap(track,vehicle,path:points,dryGroove:dryGroove)
    }

    public var dryRouteInCurrentConditions: Lap {
        let points = track.road.indices.map { track.road[$0].across(dryGroove[$0]) }
        return Lap(track,vehicle,path:points,dryGroove:dryGroove)
    }

    func grooveOffset(at station: Float) -> Float {
        let u = wrap(station,track.length)/track.step, i = Int(u)
        return lerp(dryGroove[track.index(i)],dryGroove[track.index(i+1)],u-floor(u))
    }

    /// Keep every point on this trajectory and solve the speed envelope again.
    /// The narrower kart fits the Formula line, including its wall clearances.
    public func drivingFormulaLine(in kart: Vehicle) -> Lap {
        precondition(vehicle == .formula && kart != .formula)
        return Lap(track,kart,path:samples.map(\.point),dryGroove:dryGroove)
    }

    private init(_ track: Circuit, _ vehicle: Vehicle, path p: [V], dryGroove existingGroove: [Float]? = nil, pace: FormulaPace? = nil,
                 exercise: (pace: FormulaPace, arc: ClosedRange<Float>, minimum: Float)? = nil) {
        self.vehicle = vehicle
        self.track = track
        self.edges = TrackEdges(track)
        let n = p.count
        let offsets = track.road.indices.map { i in dot(p[i]-track.road[i].point,left(track.road[i].forward)) }
        let groove = existingGroove ?? offsets
        self.dryGroove = groove
        let grips: [Float] = offsets.indices.map { i in
            guard vehicle != .formula, track.conditions.weather.water > 0 else { return track.grip }
            let delta = offsets[i]-groove[i]
            let left = TrackConditions.cleanAsphalt(at:delta+0.68,halfTrack:0.57)
            let right = TrackConditions.cleanAsphalt(at:delta-0.68,halfTrack:0.57)
            return track.grip*track.conditions.contactGrip(paint:0,grass:0,cleanAsphalt:(left+right)*0.5)
        }
        let planar = p.indices.map { distance(p[$0],p[($0+1)%n]) }
        var ds = planar
        let gravity: [Float] = p.indices.map { i in
            guard track.hasElevation else { return 0 }
            let rise = track.height(at:p[(i+1)%n],station:track.station(i+1))-track.height(at:p[i],station:track.station(i))
            let travel = hypot(planar[i],rise)
            if track.deckRoute != nil { ds[i] = travel }
            return 9.80665*rise/travel
        }
        var curvature = [Float](), speed = [Float]()
        for i in p.indices {
            let a = p[i]-p[track.index(i-3)], b = p[track.index(i+3)]-p[i]
            let curve = 2 * dot(left(planarUnit(a)), planarUnit(b)) / simd.length(a+b)
            curvature.append(curve)

        }
        // Smooth the curvature estimate used for grip and steering.
        let bankAssist: [Float] = p.indices.map { i in
            guard track.venue == .auscarts || track.deckRoute != nil, abs(curvature[i]) > 0.0001 else { return 0 }
            let tangent = planarUnit(p[track.index(i+1)]-p[track.index(i-1)])
            return -9.80665*dot(track.gradient(at:p[i],station:track.station(i)),left(tangent))*(curvature[i] < 0 ? -1 : 1)
        }
        let raw = curvature
        // At Robinson Park the closing pair shares one run out to the
        // straight. Excess exit speed from the first apex costs the next
        // apex before a driver can unwind. Plan over the linked sequence.
        let closingPair: ClosedRange<Float>?
        if track.worldCircuit == .nuriootpa, vehicle == .two,
           let first = track.corners.suffix(2).first, let last = track.corners.last {
            closingPair = first.start...last.end
        } else {
            closingPair = nil
        }
        for i in p.indices {
            var sum: Float = 0
            for k in -6...6 { sum += raw[track.index(i+k)] * Float(7-abs(k)) }
            curvature[i] = sum/49
            // On the fair sprint line, the smoothed steering demand can hide
            // peak curvature within a single kart length. Keep the centreline
            // and feed-forward steering smooth but plan speed for both axles.
            // On Canberra's linked reversals, signed smoothing cancels the
            // opposite steering demands. Cover both axles once, centred
            // on the kart. The backward solve handles braking in advance.
            let limitCurve: Float
            if track.worldCircuit == .powerKart || track.worldCircuit == .ozEkarts || track.deckRoute?.isPowerPlay == true {
                let reach = Int(ceil(0.5*vehicle.wheelbase/track.step))
                limitCurve = (-reach...reach).reduce(abs(curvature[i])) { max($0,abs(raw[track.index(i+$1)])) }
            } else {
                limitCurve = closingPair?.contains(track.station(i)) == true
                ? max(abs(curvature[i]),abs(raw[track.index(i-1)]),abs(raw[i]),abs(raw[track.index(i+1)])) : abs(curvature[i])
            }
            let aero: Float = pace.map { $0.aero*$0.car.tyre } ?? (vehicle == .formula ? 0.005 : 0)
            let grip = grips[i]
            let baseGrip = pace?.limits(at:0).cornering ?? (track.loadGrip(vehicle)*vehicle.lateral(0)*grip)
            // Leave a turn-in margin on the instructor's fast P1 entry.
            // The player can spend that reserve by turning early and smoothly.
            let station = track.station(i)
            let firstLeft = !track.isReversed && track.venue == .hindmarsh && vehicle == .electric &&
                (station < track.corners[0].end || station > track.corners.last!.end)
            // Teach the venue's brief lift at T1. Keep the demonstration's
            // entry pace independent of the full grip available to a player.
            let reserve: Float = firstLeft ? min(0.82,0.74*9.80665/baseGrip) : track.worldCircuit == .ozEkarts ? 0.70 : track.deckRoute?.isPowerPlay == true ? 0.78 : 0.92
            speed.append(min(pace == nil ? track.speedLimit(vehicle) : 98,
                             sqrt(max(1,baseGrip*reserve+bankAssist[i])/max(limitCurve-aero*grip*reserve,0.0001))))
        }
        // Solve the cyclic speed envelope. Reserve lateral grip on entry and
        // limit acceleration by the motor and the remaining tyre budget.
        // Both electric paths use the same pedal policy. Plan the lift
        // backwards over the timing stripe, and carry speed between the
        // chicane apexes instead of accelerating into a short brake stab.
        let liftOnly = p.indices.map { i in
            guard !track.isReversed && track.venue == .hindmarsh, vehicle == .electric else { return false }
            let s = track.station(i)
            return s >= track.corners.last!.end || s < track.corners[0].end ||
                (s >= track.corners[5].apex && s < track.corners[7].apex)
        }
        // The Formula exercise supplies a calibrated target speed for its
        // constant-radius arc and has open straights at either end.
        let liveLimits: [Float]
        if let exercise {
            let opening = max(8,exercise.minimum*0.34)
            let limits = exercise.pace.limits(at:exercise.minimum)
            let minimumSquared = exercise.minimum*exercise.minimum
            liveLimits = p.indices.map { i in
                let s = track.station(i)
                guard exercise.arc.contains(s) else { return 98 }
                // The reference exercise starts opening the throttle just
                // before the exit tangent. Spend only the unused tyre grip.
                let remaining = exercise.arc.upperBound-s
                let usage = clamp(minimumSquared*abs(curvature[i])/limits.cornering)
                let acceleration = min(limits.acceleration,limits.cornering*sqrt(1-usage*usage))
                let lateralLimit = limits.cornering/max(0.0001,abs(curvature[i]))
                return sqrt(min(max(minimumSquared,lateralLimit),minimumSquared+2*acceleration*max(0,opening-remaining)))
            }
        } else if vehicle != .formula {
            // A driven kart needs front-axle grip to correct its heading.
            // Sustaining the ideal point-mass limit washes it into the exit wall.
            liveLimits = curvature.indices.map { i in
                min(track.speedLimit(vehicle),sqrt(max(1,track.loadGrip(vehicle)*vehicle.lateral(0)*grips[i]*0.85+bankAssist[i])/max(abs(curvature[i]),0.0001)))
            }
        } else {
            liveLimits = speed
        }
        pedalGuide = PedalGuide(track:track,vehicle:vehicle,pace:exercise?.pace ?? pace,
                                curvature:curvature,distances:ds,gravity:gravity,grips:grips,cornerLimits:liveLimits,liftOnly:liftOnly)
        for _ in 0..<3 {
            PedalGuide.limitApproach(&speed,track:track,vehicle:vehicle,grips:grips,pace:pace,
                                     curvature:curvature,distances:ds,gravity:gravity,liftOnly:liftOnly)
            for i in p.indices {
                let next = (i+1)%n, v = speed[i]
                let limits = pace?.limits(at:v)
                let lateral = limits?.cornering ?? (track.loadGrip(vehicle)*vehicle.lateral(v)*grips[i])
                let usage = clamp(v*v*abs(curvature[i]) / lateral)
                let accel = min(limits?.acceleration ?? track.power(vehicle,at:v),lateral*sqrt(1-usage*usage))
                speed[next] = min(speed[next], sqrt(max(0.01,v*v+2*(accel-gravity[i])*ds[i])))
            }
        }
        var poses = [Pose](), clock: [Float] = [0]
        for i in p.indices {
            let next = (i+1)%n, v = speed[i]
            let accel = (speed[next]*speed[next]-v*v)/(2*ds[i])+gravity[i]
            let limits = pace?.limits(at:v)
            let coast = limits?.coasting ?? vehicle.coast
            let pedalCapacity = limits?.fullPedalBraking ?? ((vehicle.braking(v)*track.dryGrip-vehicle.coast)*track.pedalScale(vehicle))
            let brake = clamp((-accel-coast)/pedalCapacity)
            let gas = clamp((accel+coast)/((limits?.acceleration ?? track.power(vehicle,at:v))+coast))
            let steer = -atan(curvature[i]*vehicle.wheelbase)/0.46
            let controls = Controls(steering: steer, gas: gas, brake: brake)
            poses.append(Pose(point: p[i], forward: planarUnit(p[next]-p[track.index(i-1)]),
                              speed: v, station: track.station(i), input: controls))
            clock.append(clock.last! + 2*ds[i]/(v+speed[next]))
        }
        samples = poses
        times = clock
        var metres: [Float] = [0]
        for d in ds { metres.append(metres.last!+d) }
        travel = metres
    }
    public func time(at s: Float) -> Float {
        let u = wrap(s,track.length)/track.step, i = min(Int(u),samples.count-1)
        return lerp(times[i],times[i+1],u-Float(i))
    }
    public func pose(time: Float) -> Pose {
        let t = wrap(time,duration)
        var a = 0, b = samples.count
        while a+1 < b {
            let m = (a+b)/2
            if times[m] <= t { a = m } else { b = m }
        }
        return pose(at: (Float(a)+(t-times[a])/(times[b]-times[a]))*track.step)
    }
    @inline(__always)
    private func cubic(_ v0: V,_ v1: V,_ v2: V,_ v3: V,_ f: Float) -> V {
        let t1 = (v2-v0)*0.5, t2 = (v3-v1)*0.5
        return v1 + (v2-v1)*(f*f*(3-2*f)) + (t1*(1-f)-t2*f)*(f*(1-f))
    }

    /// Same periodic Hermite curve as pose(at:). Traffic previews need
    /// only position, often dozens of times per opponent per physics tick.
    public func linePoint(at s: Float) -> V {
        let u = wrap(s,track.length)/track.step
        let n = samples.count, raw = Int(u)
        let i = raw == n ? 0 : raw
        let j = i+1 == n ? 0 : i+1
        return cubic(samples[i == 0 ? n-1 : i-1].point,samples[i].point,
                     samples[j].point,samples[j+1 == n ? 0 : j+1].point,u-floor(u))
    }

    public func pose(at s: Float) -> Pose {
        let station = wrap(s,track.length), u = station/track.step
        let i = Int(u), f = u-floor(u)
        let a = samples[i%samples.count], b = samples[(i+1)%samples.count]
        // Interpolate a single signed pedal demand to avoid suggesting that
        // the driver should overlap throttle and brake at a phase boundary.
        let demand = lerp(a.input.gas-a.input.brake,b.input.gas-b.input.brake,f)
        let control = Controls(steering: lerp(a.input.steering,b.input.steering,f),
                               gas: max(0,demand), brake: max(0,-demand))
        // Hermite interpolation keeps angular velocity and position continuous
        // across the sampled polyline, including the start/finish seam.
        let before = samples[track.index(i-1)], after = samples[(i+2)%samples.count]
        let point = cubic(before.point,a.point,b.point,after.point,f)
        let direction = cubic(before.forward,a.forward,b.forward,after.forward,f)
        return Pose(point: point, forward: planarUnit(direction),
                    speed: lerp(a.speed,b.speed,f), station: station, input: control)
    }
}

extension Lap {
    // An outside–apex–outside arc tangent to both straights. Intersect it
    // with each road normal so all traces share a distance coordinate.
    public init(training shape: FormulaSection, spread: Float) {
        self.init(training:shape,spread:spread,exercise:nil)
    }

    init(training shape: FormulaSection, spread: Float, exercise: (FormulaSetup, Float)?) {
        let t = Circuit(section:shape), c = t.corners[0]
        let (r,reach) = shape.racingArc(spread:spread)
        let center = t.section(c.start-reach).across((r-spread)*c.sign)
        let path: [V] = t.road.enumerated().map { i, q in
            let s = Float(i)
            if s < c.start-reach || s > c.end+reach { return q.across(-spread*c.sign) }
            let along = dot(center-q.point,q.forward)
            return q.across(dot(center-q.point,left(q.forward))-c.sign*sqrt(max(0,r*r-along*along)))
        }
        let entryTarget = c.start-reach+FormulaPlan.entryTargetDistance(shape)
        let limits = exercise.map { (FormulaPace($0.0,track:t),entryTarget...(c.end+reach),$0.1) }
        self.init(t,.formula,path:path,exercise:limits)
    }
}
