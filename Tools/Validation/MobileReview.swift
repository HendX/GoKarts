import Foundation
import simd
@testable import Apex
import RacingCore

/// Exercise the same SoloRun as iOS in the native host. This does not
/// instantiate UIKit, emulate fingers or measure Apple mobile GPU time.
@main struct MobileReview {
    static func main() {
        // Pure pursuit returns steering demand, whereas SoloRun consumes raw
        // stick travel. Keep the original raw-axis stress run reproducible.
        let calibrated = CommandLine.arguments.contains("--stick")
        func axis(_ demand: Float) -> Float {
            guard calibrated, abs(demand)>0.0001 else { return demand }
            var lo: Float = 0, hi: Float = 1
            for _ in 0..<14 {
                let mid = (lo+hi)/2
                if StickResponse.low.demand(mid)<abs(demand) { lo=mid } else { hi=mid }
            }
            return demand < 0 ? -hi : hi
        }
        let scale = Float(CommandLine.arguments.dropFirst().first ?? "0.75") ?? 0.75
        let event = CommandLine.arguments.contains("--meeting")
        print((event ? "round,player_grid,points," : "")+"layout,entrants,trial_kmh,static_mesh_MiB,one_lap_s,end_station_m,end_kmh,impacts")
        for track in EventTrack.all where GameFeatures.shipping.admitsOffline(track) {
            autoreleasepool {
                let site: CircuitTerrainStore.Site = track.isMonarto ? .monarto : track == .world(.nuriootpa) ? .nuriootpa : .bend
                let circuit = track.circuit(reverse:false,terrain:track.hasTerrain ? CircuitTerrainStore.bundledGrid(site) : nil)
                let course = Course(track:circuit,.electric,versus:.electric)
                var meeting = RaceMeeting.reverseHeats(final:true)
                for _ in 0..<(event ? meeting.rounds.count : 1) {
                    let race = SoloRun(course:course,racing:true,laps:1,difficulty:.club,storage:nil,grid:event ? meeting.grid : nil)
                    let trial = SoloRun(course:course,racing:false,laps:1,difficulty:.club,storage:nil)
                    for _ in 0..<240 {
                        trial.advance(1/60,input:Controls(gas:0.5))
                        race.advance(1/60,input:Controls(gas:0.5))
                    }
                    precondition(trial.approach == nil && trial.drive.pose.speed.isFinite)
                    precondition(race.scene.racers.count == 3 && race.drive.pose.speed > 0)
                    let meshes = [course.landscape,course.roof,course.line,course.secondLine,course.alternative]+course.floorAssets+course.hallAssets
                    let bytes = meshes.reduce(0){ $0+$1.vertices.count*MemoryLayout<Vertex>.stride }
                    // Conservative test driver, using normal stick processing and race contacts.
                    let lap = course.lap
                    for _ in 0..<Int(60*max(150,lap.duration*3)) {
                        if race.field?.playerFinish != nil { break }
                        let p = race.drive.pose, v = p.speed
                        let aim = lap.pose(at:p.station+clamp(v*0.38,3,8))
                        let delta = aim.point-p.point
                        let steer = -atan(2*lap.vehicle.wheelbase*dot(delta,left(p.forward))/max(1,length_squared(delta)))/0.46
                        let e = scale*aim.speed-v
                        race.advance(1/60,input:Controls(steering:axis(clamp(steer,-1,1)),gas:clamp(0.25+e),brake:clamp(-e)))
                    }
                    let finish = race.field?.playerFinish.map { String(format:"%.2f",$0) } ?? "no finish"
                    var prefix = ""
                    if event {
                        let slot = meeting.grid.firstIndex(of:27)!
                        precondition(race.field?.startingOrder == meeting.grid)
                        var score: RaceMeeting?
                        for _ in 0..<130 where score == nil { score = race.resolveMeeting(meeting) }
                        guard let result = score else { fatalError("Unclassified round at "+track.name) }
                        meeting = result
                        prefix = "\(meeting.index),\(slot+1),\(meeting.scores[27]!),"
                    }
                    print(prefix+"\(track.name),\(race.scene.racers.count),\(trial.drive.pose.kmh),\(bytes/1048576),\(finish),\(Int(race.drive.pose.station)),\(race.drive.pose.kmh),\(race.drive.impactCount)")
                }
            }
        }
    }
}
