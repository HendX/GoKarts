import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

extension SprintRace {
    struct TrafficKart {
        let number: Int
        let pose: Pose
        let velocity: V
        var deceleration: Float = 0
    }

    func trafficPlan(_ car: inout RaceEntry, field: [TrafficKart], aimStation: Float,
                             desiredSpeed: Float, dt: Float) -> (aim: V,speed: Float) {
        let track = lap.track, vehicle = lap.vehicle
        let space = vehicle.clearance*2+0.12
        let closeHairpins = (track.worldCircuit == .pooraka && vehicle == .four) || ((track.deckRoute?.isPowerPlay == true || track.worldCircuit?.isVictorianPlan == true || track.worldCircuit?.isMoorePark == true || track.worldCircuit == .oxley || track.worldCircuit == .kingston || track.worldCircuit == .powerKart || track.worldCircuit == .ozEkarts) && vehicle == .electric)
        let body: Float = vehicle == .formula ? 4.6 : 2.15
        let horizon = body + max(10,car.speed*2.0)
        let attack = track.venue.isIndoor && vehicle == .electric && difficulty == .pro ? car.aggression : 0
        // On the offset Holden Hill barriers keep the normal follow gap.
        let offsetWalls = track.worldCircuit == .ozEkarts
        let margin = lerp(0.90,0.46,car.aggression)-(offsetWalls ? 0 : 0.13)*attack
        let braking = max(1,vehicle.braking(car.speed)*track.grip*0.66)
        // Preview the tightest part of a linked sequence even when the
        // guide is already accelerating out of the first corner. Work back
        // from each local speed limit using the available braking distance.
        // Use more exit throttle on the guide than on a parallel line.
        // Keep the linked Dock bends at guide speed.
        let dock = track.venue == .indoor && track.worldCircuit == nil
        let tight = offsetWalls || track.deckRoute?.isPowerPlay == true
        // On the open indoor profiles, carry an overlap towards the guide
        // within the reserved lane. Keep the existing hairpin policy where
        // a short centreline interval can represent a very different arc.
        let pursuit: Float = !closeHairpins && !tight ? attack : 0
        let inTraffic = !car.alongsideSides.isEmpty || abs(car.trafficLane) > 0.55
        let driveOut: Float
        if dock { driveOut = 0 }
        else if offsetWalls && inTraffic { driveOut = 0.09 }
        else if tight { driveOut = 0.20 }
        else { driveOut = inTraffic ? 0.12 : 0.22 }
        let cornerReserve: Float
        if track.venue == .hindmarsh { cornerReserve = 0.17 }
        else if track.worldCircuit == .powerKart { cornerReserve = 0.12 }
        else { cornerReserve = inTraffic ? 0 : tight ? 0.03 : 0.06 }
        var cruise = desiredSpeed*(1+driveOut*attack)
        let sprint = vehicle == .two && !track.venue.isIndoor
        if vehicle != .formula && (track.venue.isIndoor || sprint) {
            let available = vehicle.lateral(car.speed)*track.grip*(car.dynamics?.tyreGrip ?? 1)
            let interval = clamp(car.speed*0.18,1.6,4.0)
            var p = lap.linePoint(at:car.pose.station-interval)
            var q = lap.linePoint(at:car.pose.station)
            // The rear-braked sprint kart can need more than 24 metres
            // to set up the next direction change. Preview at least the
            // stopping distance, including pedal response and line offset.
            let stopping = car.speed*car.speed/(2*braking)+car.speed*0.15
            let count = sprint ? max(6,min(40,Int(ceil(stopping/interval)))) : 6
            for index in 0...count {
                let room = max(0,Float(index)*interval-car.speed*0.15)
                // Even a complete stop here cannot lower the speed bound.
                // More distant samples have strictly more braking room.
                if 2*braking*room >= cruise*cruise { break }
                let r = lap.linePoint(at:car.pose.station+Float(index+1)*interval)
                let ab = q-p, bc = r-q
                let bend = 2*abs(dot(left(ab),bc))/max(0.1,length(ab)*length(bc)*distance(p,r))
                if bend > 0.004 {
                    let radius = max(1,1/bend-clamp(abs(car.trafficLane),0,1.2))
                    cruise = min(cruise,sqrt(radius*available*(0.80+cornerReserve*attack)+2*braking*room))
                }
                p = q
                q = r
            }
        }
        let current = track.section(car.pose.station)
        let currentLane = dot(car.pose.point-current.point,left(current.forward))
        let velocity = car.dynamics?.velocity ?? car.pose.forward*car.speed
        let along = dot(velocity,current.forward)
        let aimRoad = track.section(aimStation)
        let aimLine = dot(lap.linePoint(at:aimStation)-aimRoad.point,left(aimRoad.forward))
        let roadLimit = track.width(at:aimStation)/2-vehicle.clearance
        var lower = -roadLimit, upper = roadLimit
        var sides: [Int:Float] = [:]
        var crossed = false
        struct Neighbour {
            let gap, speed, lateral, line, room: Float
            let alongside: Bool
        }
        let neighbours: [Neighbour] = field.compactMap { kart in
            guard kart.number != car.number else { return nil }
            let other = kart.pose
            let ds = track.delta(car.pose.station,other.station)
            guard ds > -body-max(3,other.speed*0.55) && ds < horizon else { return nil }
            let road = track.section(other.station), normal = left(road.forward)
            let speed = dot(kart.velocity,road.forward)
            let lateral = dot(other.point-road.point,normal)
            // On the inside of a hairpin the same centreline interval can
            // cover barely half as much road. Use the shorter arc to reserve
            // bumper space and plan braking, not to measure race progress.
            var gap = ds
            if closeHairpins && abs(ds) < 10 {
                let angle = atan2(dot(left(current.forward),road.forward),dot(current.forward,road.forward))
                let lost = 0.5*(lateral+currentLane)*angle
                gap -= clamp(lost,min(0,ds*0.65),max(0,ds*0.65))
            }
            // On turn-in, a kart in another lane can still cross our nose.
            // Limit closing speed only if the projected footprints overlap
            // during the next 750 ms. Use measured world velocities.
            if vehicle == .two && gap > 0 {
                let tangent = current.forward
                let offset = other.point-car.pose.point
                let ahead = dot(offset,tangent)
                let relative = kart.velocity-velocity
                let closing = -dot(relative,tangent)
                // The current velocity is a poor predictor when a kart is
                // sliding sideways. It can regain grip in the direction its
                // nose points. Keep stopping room until that slide settles.
                let scrub = abs(dot(kart.velocity,left(other.forward)))
                if gap > body && along > speed && scrub > max(1.6,other.speed*0.20) {
                    // Allow for a change of heading but also carry forward
                    // lateral travel. A spin already leaving the lane is a
                    // different hazard from a kart sliding back across it.
                    let window: Float = 0.65
                    let separation = lateral-currentLane
                    let drift = dot(kart.velocity,normal)-dot(velocity,left(tangent))
                    let projected = separation+drift*window
                    let grip = vehicle.lateral(other.speed)*track.grip
                    let reach = min(scrub*window,0.5*grip*window*window)
                    if separation*projected <= 0 || abs(projected) < space+reach {
                        let clear = max(0,gap-body-margin-(along-speed)*0.30)
                        cruise = min(cruise,max(0,speed)+clear/1.2)
                    }
                }
                // A rear-braked kart cannot shed closing speed at full
                // straight-line deceleration while turning. Reserve the
                // distance an already slowing leader loses over the preview.
                // Use road coordinates so heading changes do not masquerade
                // as lane changes. Still permit a pass in a clear lane.
                // Apply the extra braking reserve only to a genuine
                // catch. If neither the current closure nor a continuation
                // of the leader's braking would consume one kart length,
                // keep the existing low-speed and passing behaviour.
                if gap > body && speed > 0 && along > speed && kart.deceleration > vehicle.coast {
                    let window: Float = 0.90
                    let drift = dot(kart.velocity,normal)-dot(velocity,left(current.forward))
                    let separation = lateral-currentLane
                    let end = separation+drift*window
                    let loss = min(speed,min(kart.deceleration,braking)*window)
                    let clear = gap-body-margin
                    let closure = (along-speed+0.5*loss)*window
                    let excess = closure-max(body,clear)
                    if excess > 0 && (abs(end)<space || separation*end <= 0) {
                        cruise = min(cruise,max(0,along-2*excess/window))
                    }
                }
                let closestTime = clamp(-dot(relative,offset)/max(0.01,length_squared(relative)),0,0.75)
                let crossing = offset+relative*closestTime
                if ahead > body*0.5 && closing > 0 && closestTime > 0 &&
                    abs(dot(crossing,left(tangent))) < space && abs(dot(crossing,tangent)) < body+margin {
                    let room = max(0,ahead-body-margin-0.2*closing)
                    cruise = min(cruise,max(0,dot(kart.velocity,tangent))+room/0.75)
                }
            }
            let difference = currentLane-lateral
            // A faster kart can run across our line after drawing level.
            // Project each lateral velocity in its own road frame so two
            // parallel lanes turning together aren't treated as a cut-in.
            if vehicle != .formula && gap > -body && gap < body+margin+3 && abs(difference) > 0.4 {
                let side = copysign(Float(1),difference)
                let closing = side*(dot(kart.velocity,normal)-dot(velocity,left(current.forward)))
                let window: Float = 0.58
                let separation = abs(difference)-max(0,closing)*window
                let predicted = gap+(speed-along)*window
                // Side by side on an electric grid, braking for 580 ms
                // often cannot lose a whole kart length. Look ahead by the
                // time needed to shed that distance under braking. Require
                // the other kart to be moving into us, not just our own drift.
                // A faster kart can still be behind us now. Give way only
                // if it will be ahead by the time the lanes overlap.
                if vehicle == .electric && track.venue.isIndoor && gap < body+margin &&
                    closing > 0.30 && side*dot(kart.velocity,normal) > 0.30 {
                    let horizon = min(1.1,sqrt(2*body/braking))
                    let entry = max(0,(abs(difference)-space)/closing)
                    let lead = gap+(speed-along)*entry
                    // A faster passer may clear the actual bumpers between
                    // entering our preferred buffer and crossing the body.
                    let touch = max(0,(abs(difference)-2*vehicle.contactHalfSize.y)/closing)
                    if entry < horizon && lead > 0 && gap+(speed-along)*touch < body+margin {
                        let drop = min(braking*0.35,(body+margin-lead)/max(0.20,entry))
                        cruise = min(cruise,max(0,along-drop))
                    }
                }
                if closing > 0.30 && separation < space && predicted > 0 && predicted < body+margin {
                    let deficit = body+margin-predicted
                    let reduction = min(braking*window,deficit/window)*clamp((space-separation)/0.55)
                    cruise = min(cruise,max(0,along-reduction))
                }
                // At the far end of the window the passing kart may already
                // have cleared us. Check the first instant the lanes overlap.
                if closing > 0.30 && gap > 0 && gap < body {
                    let entry = max(0,(abs(difference)-space)/closing)
                    if entry < window && gap+(speed-along)*entry < body {
                        let need = body-gap-(speed-along)*entry
                        // Bound the demand to 350 ms of available braking and
                        // allow at least 200 ms to release an existing overlap.
                        let drop = min(braking*0.35,need/max(0.2,entry))
                        cruise = min(cruise,max(0,along-drop))
                    }
                }
            }
            let futureGap = gap+(speed-along)*0.48
            let closest = gap*futureGap <= 0 ? 0 : min(abs(gap),abs(futureGap))
            var previousSide = car.alongsideSides[kart.number]
            // A spin or a deflection can leave our assigned lane across
            // the other kart. Once the bodies have fully traded sides,
            // rebuild the reservation from the actual positions.
            if vehicle == .electric && track.venue.isIndoor, let side = previousSide,
               difference*side < -space {
                previousSide = nil
                crossed = true
            }
            // Hold the existing side until the bumpers clear. Only acquire a
            // side once there are two distinct lanes (nose-to-tail is following).
            let overlaps = closest <= body+margin+(previousSide == nil ? 0 : 0.65)
            // Offset on a hairpin changes rapidly even for two drivers following
            // the same line. A trailing kart on that line is not initiating
            // a pass. Compare at each kart's own guide station before
            // committing to parallel lanes. Keep actual overlaps reserved.
            var distinct = abs(difference) >= vehicle.clearance
            if overlaps && distinct && previousSide == nil && abs(gap) > body &&
               closeHairpins {
                let own = dot(car.pose.point-lap.linePoint(at:car.pose.station),left(current.forward))
                let theirs = dot(other.point-lap.linePoint(at:other.station),normal)
                distinct = abs(own-theirs) >= vehicle.clearance
            }
            let alongside = overlaps && (previousSide != nil || distinct)
            if alongside {
                let side: Float = previousSide ?? (difference > 0 ? 1 : -1)
                sides[kart.number] = side
                // Remember the side until the bumpers clear. Two karts
                // drifting together have no lateral closing speed.
                let drift: Float
                if vehicle == .two {
                    let approach = side*(dot(kart.velocity,normal)-dot(velocity,left(current.forward)))
                    drift = side*clamp(approach*0.45,0,space)
                } else {
                    drift = clamp(dot(kart.velocity,normal)*0.30,-0.65,0.65)
                }
                let yawExtent = min(0.55,abs(dot(other.forward,normal))*body*0.5)
                let border = lateral+side*(space+0.22+yawExtent+max(0,side*drift))
                if side > 0 { lower = max(lower,border) } else { upper = min(upper,border) }
            }
            return Neighbour(gap:gap,speed:max(0,speed),lateral:lateral,
                             line:dot(lap.linePoint(at:other.station)-road.point,normal),
                             room:track.width(at:other.station)/2-vehicle.clearance,alongside:alongside)
        }
        car.alongsideSides = sides
        if crossed { car.alongsideLane = nil }
        func safeSpeed(lineOffset: Float, roadLane: Float? = nil) -> Float {
            var allowed = cruise
            for other in neighbours where !other.alongside {
                let y = clamp(roadLane ?? (other.line+lineOffset),-other.room,other.room)
                guard abs(y-other.lateral) < space else { continue }
                if other.gap <= 0 { continue }
                let clear = max(0,other.gap-body-margin-max(0,car.speed-other.speed)*0.30)
                // A time headway damps oscillation behind a moving kart. The
                // braking envelope also brings us to rest behind a stopped one.
                let follow = min(other.speed+clear/lerp(0.92,0.56,car.aggression),sqrt(other.speed*other.speed+2*braking*clear))
                allowed = min(allowed,follow)
            }
            return allowed
        }
        // Steering response followed by the distance to arrest lateral
        // velocity at the available grip. Both lane policies use metres.
        func stoppingDrift(_ speed: Float, grip: Float) -> Float {
            abs(speed)*0.15+speed*speed/(2*max(1,grip))
        }
        if !sides.isEmpty {
            // Reserve a lane on the road itself. A fixed offset from the racing
            // line would still cut across an opponent as the guide turns in.
            let heldLane = car.alongsideLane ?? currentLane
            car.alongsideLane = heldLane
            let lateralDrift = dot(car.dynamics?.velocity ?? .zero,left(current.forward))
            let parallelLane = lerp(heldLane,aimLine,pursuit*0.5)-clamp(lateralDrift*0.34,-0.65,0.65)
            var aimLane = lower <= upper ? clamp(parallelLane,lower,upper) : clamp((lower+upper)/2,-roadLimit,roadLimit)
            let grip = vehicle.lateral(car.speed)*track.grip*(car.dynamics?.tyreGrip ?? 1)
            // Reservations persist past physical overlap. Following a pass,
            // aiming all the way to that boundary can carry the nose into
            // the wall. Unwind within the lane once the bumpers stay clear
            // through the steering preview. Keep the assigned side.
            if vehicle == .electric && track.venue.isIndoor && along > 3 && aimLane*lateralDrift > 0 {
                let overlap = neighbours.contains { other in
                    let end = other.gap+(other.speed-along)*0.30
                    return (other.alongside && abs(other.gap) < body) ||
                           abs(end) < body || other.gap*end < 0
                }
                if !overlap {
                    let limit = max(0,roadLimit-stoppingDrift(lateralDrift,grip:grip))
                    aimLane = clamp(aimLane,-limit,limit)
                }
            }
            var speed = safeSpeed(lineOffset:0,roadLane:aimLane)
            if lower > upper {
                for other in neighbours where other.alongside && other.gap >= 0 {
                    speed = min(speed,max(0,other.speed-1.1))
                }
            }
            // A kart on a parallel lane cannot straighten a left/right as the
            // guide does. Leave grip for unwinding the steering between apexes.
            func curvature(_ station: Float) -> Float {
                let entry = track.section(station-2), exit = track.section(station+2)
                return atan2(dot(left(entry.forward),exit.forward),dot(entry.forward,exit.forward))/4
            }
            let preview = max(body,car.speed*0.40)
            let here = curvature(car.pose.station), next = curvature(aimStation), beyond = curvature(aimStation+preview)
            let steeringChange = vehicle.wheelbase*max(abs(next-here),abs(beyond-next))
            let reserve = clamp(0.78+(tight ? 0 : attack*0.06)-steeringChange,0.48,0.84)
            // The curvature at the steering target is still ahead. Allow
            // a fraction of that travel for braking, none at the current axle.
            let approach = pursuit*car.speed*0.12
            for (bend,brakingRoom) in [(here,Float(0)),(next,approach),(beyond,preview+approach)] where abs(bend) > 0.005 {
                let radius = max(1,(1-bend*aimLane)/abs(bend))
                speed = min(speed,sqrt(radius*grip*reserve+2*braking*brakingRoom))
            }
            // A sprint kart can take longer than the steering preview to
            // slow down. Look through the stopping distance on the lane it
            // must actually hold, including the shorter inside arc.
            if vehicle == .two {
                let interval = clamp(car.speed*0.12,1.5,3.0)
                let stopping = car.speed*car.speed/(2*braking)
                let stoppingDistance = max(12,stopping+car.speed*0.3)
                let count = min(48,Int(ceil(stoppingDistance/interval)))
                var near = track.section(car.pose.station).across(aimLane)
                var prior = track.section(car.pose.station-interval).across(aimLane)
                var travel: Float = 0
                for index in 0...count {
                    let s = car.pose.station+Float(index+1)*interval
                    let road = track.section(s)
                    let far = road.across(aimLane)
                    let a = near-prior, b = far-near
                    let curvature = 2*abs(dot(left(a),b))/max(0.1,length(a)*length(b)*distance(prior,far))
                    if curvature > 0.003 {
                        let room = max(0,travel-car.speed*0.24)
                        speed = min(speed,sqrt(0.72*grip/curvature+2*braking*room))
                    }
                    travel += length(b)
                    prior = near
                    near = far
                }
            }
            car.trafficLane = aimLane-aimLine
            return (aimRoad.across(aimLane),speed)
        }
        car.alongsideLane = nil

        func clearToMove(_ lane: Float) -> Bool {
            neighbours.allSatisfy { other in
                guard abs(other.gap) < body+margin else { return true }
                let now = clamp(other.line+car.trafficLane,-other.room,other.room)
                let end = clamp(other.line+lane,-other.room,other.room)
                let passesThrough = (now-other.lateral)*(end-other.lateral) < 0
                return !passesThrough && (abs(end-other.lateral) >= space || abs(end-other.lateral) >= abs(now-other.lateral))
            }
        }
        // Choose a lane before a catch forces us onto the brakes. Project
        // closure over the time needed to pull out, but keep the actual
        // pedal request on the present lane's braking envelope.
        let blocker = neighbours.filter { $0.gap > 0 }.min { $0.gap < $1.gap }
        let turn = dot(left(current.forward),aimRoad.forward)
        // Project closure on straights. On turn-in the leader may already
        // be at the apex, making the apparent speed difference temporary.
        let project = pursuit == 0 || abs(turn) < 0.40
        func laneScore(_ lane: Float) -> Float {
            let speed = safeSpeed(lineOffset:lane)
            guard attack > 0, project, let lead = blocker, along > lead.speed+0.25,
                  lead.speed > 1, car.speed > 5 else { return speed }
            let offset = clamp(lead.line+lane,-lead.room,lead.room)
            guard abs(offset-lead.lateral) < space else { return speed }
            let remaining = lead.gap-body-margin-(along-lead.speed)*1.8
            return min(speed,lead.speed+max(0,remaining)/0.65)
        }
        var goal = car.trafficLane, score = laneScore(goal)
        if clearToMove(car.lane) {
            let normal = laneScore(car.lane)
            if normal >= score-0.15 {
                goal = car.lane
                score = normal
            }
        }
        let around = blocker.map { $0.lateral-$0.line } ?? 0
        // Prefer the inside, but finish a move on an open side instead of
        // switching back across the leader when the next bend changes sign.
        var side: Float = attack > 0 && turn > 0 ? 1 : -1
        if attack > 0 && abs(car.trafficLane-around) > space*0.4 {
            side = car.trafficLane > around ? 1 : -1
        }
        let move = side*(space+0.30-0.15*attack)
        for candidate in [around+move,around-move] where clearToMove(candidate) {
            let improvement = laneScore(candidate)
            if improvement > score+pursuit*0.35+lerp(0.55,0.22,car.aggression)-0.14*attack { goal = candidate; score = improvement }
        }
        let slew = min(2.1+(tight ? 0.6 : 1.35)*attack,car.speed*0.75)*dt
        let lane = car.trafficLane+clamp(goal-car.trafficLane,-slew,slew)
        var aimLane = clamp(aimLine+lane,-roadLimit,roadLimit)
        if let box = car.gridBox {
            let progress = clamp((car.distance-box.station-2)/10)
            aimLane = lerp(box.lane,aimLane,progress*progress*(3-2*progress))
        }
        car.trafficLane = lane
        // A legal target can still send a rotating bumper into the wall.
        // Allow for steering response and the distance to arrest drift
        // using the available lateral grip. Leave side-by-side reservations
        // and the persistent passing intent alone.
        if vehicle == .electric && track.venue.isIndoor && along > 3 {
            let normal = left(current.forward)
            let crossSpeed = dot(velocity,normal)
            let side: Float = crossSpeed >= 0 ? 1 : -1
            let reach = ElectricFootprint.lateralExtent(along:dot(car.pose.forward,current.forward),
                                                        across:dot(car.pose.forward,normal))
            let clearance = track.barrierOffset(at:car.pose.station,side:side)-side*currentLane-reach
            let grip = vehicle.lateral(car.speed)*track.grip*(car.dynamics?.tyreGrip ?? 1)
            let shift = stoppingDrift(crossSpeed,grip:grip)
            if shift > clearance && abs(crossSpeed) > 0.01 {
                aimLane = clamp(aimLane-side*min(0.9,shift-clearance),-roadLimit,roadLimit)
            }
        }
        let target = aimRoad.across(aimLane)
        let safe = safeSpeed(lineOffset:lane)
        // The racing line can accelerate before a rental kart has finished
        // turning. Check the arc from actual velocity to our chosen lane.
        if vehicle == .four, track.worldCircuit == .pooraka, along > 3 {
            let delta = target-car.pose.point
            let bend = 2*dot(delta,left(velocity/car.speed))/max(1,length_squared(delta))
            let curvature = abs(bend)
            let outward = -copysign(Float(1),bend)*dot(velocity,left(current.forward))
            // Blend over a lateral speed of 1.5 m/s (roughly one kart half-width
            // in half a second). Preserve pursuit on the way back into lane.
            let risk = clamp(outward/1.5)
            let available = vehicle.lateral(car.speed)*track.grip*(car.dynamics?.tyreGrip ?? 1)
            let bound = sqrt(available/max(curvature,0.001))
            // Only bleed speed, never override a traffic or braking limit.
            return (target,lerp(safe,min(safe,max(0.95*car.speed,bound)),risk))
        }
        // After being forced wide the guide may already be accelerating.
        // Check the actual pursuit arc from the kart's velocity to its aim
        // point. Small corrections, parallel traffic and spin recovery keep
        // their existing plans.
        guard (vehicle == .electric || vehicle == .two), car.speed > 3, along > 3 else { return (target,safe) }
        let guide = lap.linePoint(at:car.pose.station)
        let error = abs(dot(guide-car.pose.point,left(current.forward)))
        let rejoining = clamp((error-1.7)/1.2)
        guard rejoining > 0 else { return (target,safe) }
        let delta = target-car.pose.point
        let curvature = 2*abs(dot(delta,left(velocity/car.speed)))/max(1,length_squared(delta))
        let available = vehicle.lateral(car.speed)*track.grip*(car.dynamics?.tyreGrip ?? 1)
        let cornerSpeed = sqrt(available/max(curvature,0.001))
        // A close target can imply a very tight arc. Limit the extra speed
        // error sent to the pedal controller, retaining stricter traffic stops.
        let request = max(0.93*car.speed,cornerSpeed)
        return (target,min(safe,lerp(safe,request,rejoining)))
    }
}
