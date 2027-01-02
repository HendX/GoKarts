import simd
import RacingCore
@testable import Apex

enum ReviewPilot {
    // Independent driver in the actual player slot. Follows the guide and
    // leaves a gap to the kart in front. No AI lane choice or recovery.
    static func command(_ d: Drive, _ race: SprintRace, traffic: Bool = true, pace: Float = 0.91, sprintPace: Float = 0.88) -> Controls {
        let lap = race.lap, t = lap.track, car = d.pose
        let s = car.station, v = car.speed, sprint = lap.vehicle == .two && race.pits == nil
        let look = clamp(0.32*v,2.6,sprint ? 7 : 5)
        let target = lap.pose(at:s+look)
        let box = t.gridBox(race.startingOrder.firstIndex(of:27) ?? 3)
        let q: Float = d.laps > 0 || race.pits != nil ? 1 : clamp((d.distanceRun-box.station-2)/10)
        let line = t.section(s+look).across(box.lane)
        let diff = line+(target.point-line)*(q*q*(3-2*q))-car.point
        let travel = v > 0.1 ? d.velocity/v : car.forward
        let angle = atan(2*lap.vehicle.wheelbase*dot(diff,left(travel))/max(1,length_squared(diff)))
        let front = atan2(v*sin(d.sideslip)+0.59*d.yawRate,max(2,v*cos(d.sideslip)))
        let steer = -clamp(angle,front-0.055,front+0.055)/0.46
        var speed = lap.pose(at:s+v*(sprint ? 0.28 : 0.10)).speed*(sprint ? sprintPace : pace)
        for other in race.entrants where traffic && other.finish == nil {
            let gap = t.delta(s,other.pose.station)
            guard gap > 0 && gap < max(8,2*v) else { continue }
            let delta = other.pose.point-car.point
            if dot(delta,travel) > 0 && abs(dot(delta,left(travel))) < 1.7 {
                speed = min(speed,max(0,other.speed+(gap-2.8)*1.2))
            }
        }
        let error = speed-v
        return Controls(steering:steer,gas:clamp(0.2+error*1.2),brake:clamp((-error-0.2)*0.75))
    }
}
