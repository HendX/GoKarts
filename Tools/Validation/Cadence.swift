@testable import Apex
import RacingCore
import Foundation

@main struct Cadence {
    static func main() {
        print("fps,driver,time,station,speed,x,y")
        for rate in [30,60,90,120,144,165,240] {
            let s = Session.mainMenu(storage:nil)
            s.chooseMode(.race)
            s.enterGarage()
            s.startEvent()
            s.raceEvent = SprintRace(s.course.lap,seed:17)
            for _ in 0..<(rate*18) {
                s.advanceDrive(1/Float(rate),Controls(),digital:false)
            }
            let race = s.raceEvent!
            for entry in race.entrants {
                let pose = entry.pose
                print("\(rate),\(entry.number),\(race.time),\(pose.station),\(pose.speed),\(pose.point.x),\(pose.point.y)")
            }
        }
    }
}
