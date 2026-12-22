import Foundation
import simd
import RacingCore

extension SprintRace {
    struct TrafficKart {
        let number: Int
        let pose: Pose
        let velocity: V
    }

    func trafficPlan(_ car: inout RaceEntry, field: [TrafficKart], aimStation: Float,
                             desiredSpeed: Float, dt: Float) -> (aim: V,speed: Float) {
        let track = lap.track, vehicle = lap.vehicle
        let space = vehicle.clearance*2+0.12
        let body: Float = vehicle == .formula ? 4.6 : 2.15
        let horizon = body + max(10,car.speed*2.0)
        let margin = lerp(0.90,0.46,car.aggression)
        let braking = max(1,vehicle.braking(car.speed)*track.grip*0.66)
        let current = track.section(car.pose.station)
        let currentLane = dot(car.pose.point-current.point,left(current.forward))
        let along = dot(car.dynamics?.velocity ?? car.pose.forward*car.speed,current.forward)
        let aimRoad = track.section(aimStation)
        let aimLine = dot(lap.pose(at:aimStation).point-aimRoad.point,left(aimRoad.forward))
        let roadLimit = track.width(at:aimStation)/2-vehicle.clearance
        var lower = -roadLimit, upper = roadLimit
        var sides: [Int:Float] = [:]
        struct Neighbour {
            let gap, speed, lateral, line, room: Float
            let alongside: Bool
        }
        let neighbours: [Neighbour] = field.compactMap { kart in
            guard kart.number != car.number else { return nil }
            let other = kart.pose
            let gap = track.delta(car.pose.station,other.station)
            guard gap > -body-max(3,other.speed*0.55) && gap < horizon else { return nil }
            let road = track.section(other.station), normal = left(road.forward)
            let speed = dot(kart.velocity,road.forward)
            let lateral = dot(other.point-road.point,normal)
            let difference = currentLane-lateral
            let futureGap = gap+(speed-along)*0.48
            let closest = gap*futureGap <= 0 ? 0 : min(abs(gap),abs(futureGap))
            let previousSide = car.alongsideSides[kart.number]
            // Hold the existing side until the bumpers clear. Only acquire a
            // side once there are two distinct lanes (nose-to-tail is following).
            let overlaps = closest <= body+margin+(previousSide == nil ? 0 : 0.65)
            let alongside = overlaps && (previousSide != nil || abs(difference) >= vehicle.clearance)
            if alongside {
                let side: Float = previousSide ?? (difference > 0 ? 1 : -1)
                sides[kart.number] = side
                let drift = clamp(dot(kart.velocity,normal)*0.30,-0.65,0.65)
                let yawExtent = min(0.55,abs(dot(other.forward,normal))*body*0.5)
                let border = lateral+side*(space+0.22+yawExtent+max(0,side*drift))
                if side > 0 { lower = max(lower,border) } else { upper = min(upper,border) }
            }
            return Neighbour(gap:gap,speed:max(0,speed),lateral:lateral,
                             line:dot(lap.pose(at:other.station).point-road.point,normal),
                             room:track.width(at:other.station)/2-vehicle.clearance,alongside:alongside)
        }
        car.alongsideSides = sides
        func safeSpeed(lineOffset: Float, roadLane: Float? = nil) -> Float {
            var allowed = desiredSpeed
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
        if !sides.isEmpty {
            // Reserve a lane on the road itself. A fixed offset from the racing
            // line would still cut across an opponent as the guide turns in.
            let heldLane = car.alongsideLane ?? currentLane
            car.alongsideLane = heldLane
            let lateralDrift = dot(car.dynamics?.velocity ?? .zero,left(current.forward))
            let parallelLane = heldLane-clamp(lateralDrift*0.34,-0.65,0.65)
            let aimLane = lower <= upper ? clamp(parallelLane,lower,upper) : clamp((lower+upper)/2,-roadLimit,roadLimit)
            var speed = safeSpeed(lineOffset:0,roadLane:aimLane)
            if lower > upper {
                for other in neighbours where other.alongside && other.gap >= 0 {
                    speed = min(speed,max(0,other.speed-1.1))
                }
            }
            // A kart on a parallel lane cannot straighten a left/right as the
            // guide does. Leave grip for unwinding the steering between apexes.
            let grip = vehicle.lateral(car.speed)*track.grip*(car.dynamics?.tyreGrip ?? 1)
            func curvature(_ station: Float) -> Float {
                let entry = track.section(station-2), exit = track.section(station+2)
                return atan2(dot(left(entry.forward),exit.forward),dot(entry.forward,exit.forward))/4
            }
            let preview = max(body,car.speed*0.40)
            let here = curvature(car.pose.station), next = curvature(aimStation), beyond = curvature(aimStation+preview)
            let steeringChange = vehicle.wheelbase*max(abs(next-here),abs(beyond-next))
            let reserve = clamp(0.78-steeringChange,0.48,0.78)
            for (bend,brakingRoom) in [(here,Float(0)),(next,0),(beyond,preview)] where abs(bend) > 0.005 {
                let radius = max(1,(1-bend*aimLane)/abs(bend))
                speed = min(speed,sqrt(radius*grip*reserve+2*braking*brakingRoom))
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
        var goal = car.trafficLane, score = safeSpeed(lineOffset:goal)
        // Prefer the normal line unless moving out materially improves the pass.
        if clearToMove(car.lane) && safeSpeed(lineOffset:car.lane) >= score-0.15 {
            goal = car.lane
            score = safeSpeed(lineOffset:goal)
        }
        let blocker = neighbours.filter { $0.gap > 0 }.min { $0.gap < $1.gap }
        let around = blocker.map { $0.lateral-$0.line } ?? 0
        let passingOffsets = [around-space-0.30,around+space+0.30]
        for candidate in passingOffsets where clearToMove(candidate) {
            let improvement = safeSpeed(lineOffset:candidate)
            if improvement > score+lerp(0.55,0.22,car.aggression) { goal = candidate; score = improvement }
        }
        let slew = min(2.1,car.speed*0.75)*dt
        let lane = car.trafficLane+clamp(goal-car.trafficLane,-slew,slew)
        var aimLane = clamp(aimLine+lane,-roadLimit,roadLimit)
        if let box = car.gridBox {
            let progress = clamp((car.distance-box.station-2)/10)
            aimLane = lerp(box.lane,aimLane,progress*progress*(3-2*progress))
        }
        car.trafficLane = lane
        return (aimRoad.across(aimLane),safeSpeed(lineOffset:lane))
    }
}
