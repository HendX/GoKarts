import Foundation
import RacingCore
@testable import Apex

// Timed intervals cover driver decisions, four vehicle integrations and
// contact resolution. Exclude setup, scene building, rendering and I/O.
@main struct RaceCost {
    static func main() {
        print("venue,ticks,mean_us,p50_us,p95_us,p99_us,impacts")
        let dt: Float = 1/120
        let pooraka = CommandLine.arguments.contains("--pooraka")
        let canberra = CommandLine.arguments.contains("--canberra")
        let holden = CommandLine.arguments.contains("--holden")
        let extended = canberra || pooraka || holden
        let tracks: [(String,Circuit,Vehicle)]
        if holden {
            tracks = [("Holden Hill",Circuit(world:.ozEkarts),.electric)]
        } else if canberra {
            tracks = [("Canberra",Circuit(world:.powerKart),.electric)]
        } else if pooraka {
            tracks = [TrackWeather.dry,.wet].map { weather in
                var circuit = Circuit(world:.pooraka)
                circuit.conditions = TrackConditions(weather,tyres:weather.recommendedTyres)
                return ("Pooraka " + String(describing:weather),circuit,.four)
            }
        } else {
            tracks = CommandLine.arguments.contains("--north")
                ? [WorldCircuit.ozEkarts,.bolivar,.bolivarClassic,.xkarts,.xkartsJunior].map { ($0.rawValue,Circuit(world:$0),$0.kart) }
                : [("P1",Circuit(.hindmarsh),.electric),("Dock",Circuit(.indoor),.electric)]
        }
        for (name,track,kart) in tracks {
            let lap = Lap(track,kart)
            let box = lap.track.gridBox(3)
            var times: [UInt64] = []
            var impacts = 0
            for level in RaceDifficulty.allCases {
                for seed: UInt64 in extended ? [0,1,3,5,11,17,49,82] : [1,3,5,11,17,49,82] {
                    var race = SprintRace(lap,difficulty:level,seed:seed)
                    var player = Drive(lap)
                    player.gridLane(box.lane,station:box.station)
                    player.startClock()
                    for _ in 0..<(extended ? 7200 : 1440) {
                        let start = DispatchTime.now().uptimeNanoseconds
                        let input = ReviewPilot.command(player,race)
                        race.advance(dt,player:player.pose,playerVelocity:player.velocity)
                        player.advance(dt,input,digital:false)
                        race.resolveContacts(with:&player)
                        let elapsed = DispatchTime.now().uptimeNanoseconds-start
                        if seed != (extended ? 0 : 1) { times.append(elapsed) }
                    }
                    if seed != (extended ? 0 : 1) {
                        impacts += player.impactCount+race.entrants.reduce(0) { $0+($1.dynamics?.impactCount ?? 0) }
                    }
                }
            }
            times.sort()
            let mean = Double(times.reduce(0,+))/Double(times.count)/1000
            let values = [mean]+[50,95,99].map { Double(times[times.count*$0/100])/1000 }
            print(name+","+String(times.count)+","+values.map { String(format:"%.3f",$0) }.joined(separator:",")+","+String(impacts))
        }
    }
}
