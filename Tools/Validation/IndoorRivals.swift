import RacingCore
@testable import Apex

/// Run Tools/Validation/run.sh IndoorRivals after release tests.
/// Default to the comparison set. Pass --all for one crowded run per layout.
@main enum IndoorRivals {
    static func main() {
        if CommandLine.arguments.contains("--player") {
            print("track,seed,finished,passesOnPlayer,repasses,playerImpacts,rivalImpacts,playerTime")
            for site in [EventTrack.kart(.hindmarsh),.world(.powerKart),.kart(.auscarts),.deck(.bibraLake)] {
                let lap = Lap(site.circuit(reverse:false,terrain:nil),.electric)
                let pace: Float = CommandLine.arguments.contains("--slow") ? 0.73 : 0.82
                let seeds = CommandLine.arguments.contains("--second-set") ? 9...16 : 1...8
                for seed in seeds { chase(lap,seed:UInt64(seed),pace:pace) }
            }
            return
        }
        let all = CommandLine.arguments.contains("--all")
        let preview = GameFeatures(edition:.circuitPreview)
        let sites: [EventTrack] = all ? EventTrack.all.filter { preview.admitsOffline($0) } :
            [.kart(.hindmarsh),.world(.powerKart),.kart(.auscarts),.world(.ozEkarts),.deck(.bibraLake),.world(.bayswater)]
        print("track,seed,rivals,finished,winnerSeconds,orderChanges,impacts")
        for site in sites {
            let track = site.circuit(reverse:false,terrain:nil)
            guard track.venue.isIndoor else { continue }
            let lap = Lap(track,.electric)
            for seed: UInt64 in (all ? 17...17 : 1...16) {
                for count in (all ? [7] : [3,7]) {
                    run(lap,seed:seed,count:count)
                }
            }
        }
    }

    static func run(_ lap: Lap,seed: UInt64,count: Int) {
        var field = SprintRace(lap,format:.laps(2),difficulty:.pro,seed:seed,opponents:count)
        var inactive = Drive(lap)
        var previous = [Int:[Int:Bool]](), changes = 0
        for tick in 0..<20000 {
            field.advance(1/120)
            field.resolveContacts(with:&inactive,playerActive:false)
            // Ignore launches, overlaps and cooldown. A reversal counts only
            // once the pair have cleared each other by more than a kart length.
            if tick > 480 && tick.isMultiple(of:12) {
                for a in field.entrants where a.finish == nil {
                    for b in field.entrants where b.finish == nil && a.number < b.number {
                        guard abs(a.distance-b.distance) > 2.4 else { continue }
                        let ahead = a.distance > b.distance
                        if let old = previous[a.number]?[b.number], old != ahead { changes += 1 }
                        previous[a.number,default:[:]][b.number] = ahead
                    }
                }
            }
            if field.entrants.allSatisfy({ $0.finish != nil }) { break }
        }
        let times = field.entrants.compactMap(\.finish)
        let impacts = field.entrants.reduce(0) { $0+($1.dynamics?.impactCount ?? 0) }
        let winner = times.min().map { String($0) } ?? ""
        print("\"\(lap.track.name)\",\(seed),\(count),\(times.count),\(winner),\(changes),\(impacts)")
    }

    // Start a real player kart on pole and hold a repeatable, catchable pace.
    // Ignore the launch and require a full clearance at both ends of a pass.
    static func chase(_ lap: Lap, seed: UInt64, pace: Float) {
        var field = SprintRace(lap,format:.laps(2),difficulty:.pro,seed:seed,grid:[27,7,6,5,4,3,2,1])
        var driver = Drive(lap)
        let box = lap.track.gridBox(0)
        driver.gridLane(box.lane,station:box.station)
        driver.startClock()
        var ahead = [Int:Bool](), passes = 0, returns = 0
        let dt: Float = 1/120
        for i in 0..<20000 {
            let racing = field.playerFinish == nil
            let input = ReviewPilot.command(driver,field,pace:pace)
            field.advance(dt,player:racing ? driver.pose : nil,playerVelocity:driver.velocity)
            if racing { driver.advance(dt,input,digital:false) }
            field.resolveContacts(with:&driver,playerActive:racing)
            if racing && driver.laps >= 2 { field.playerFinish = field.time-driver.elapsed }
            if racing && i > 480 && i.isMultiple(of:12) {
                let distance = Float(driver.laps)*lap.track.length+driver.distanceRun
                for rival in field.entrants where rival.finish == nil && abs(rival.distance-distance)>2.4 {
                    let leading = rival.distance > distance
                    if let old = ahead[rival.number], old != leading {
                        if leading { passes += 1 } else { returns += 1 }
                    }
                    ahead[rival.number] = leading
                }
            }
            if !racing && field.entrants.allSatisfy({ $0.finish != nil }) { break }
        }
        let impacts = field.entrants.reduce(0) { $0+($1.dynamics?.impactCount ?? 0) }
        let finished = field.entrants.compactMap(\.finish).count
        print("\(lap.track.name),\(seed),\(finished),\(passes),\(returns),\(driver.impactCount),\(impacts),\(field.playerFinish ?? 0)")
    }
}
