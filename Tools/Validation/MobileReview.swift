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
        let traffic = CommandLine.arguments.contains("--traffic")
        let gp = CommandLine.arguments.contains("--gp")
        let timed = CommandLine.arguments.contains("--timed")
        let custom = CommandLine.arguments.contains("--custom")
        let event = custom || gp || CommandLine.arguments.contains("--meeting")
        print((event ? "round,player_grid,points," : "")+"layout,entrants,trial_kmh,static_mesh_MiB,"+(gp || custom ? "session_s" : "one_lap_s")+",end_station_m,end_kmh,impacts")
        var failed = false
        for track in EventTrack.all where GameFeatures.shipping.admitsOffline(track) {
            autoreleasepool {
                let site: CircuitTerrainStore.Site = track.isMonarto ? .monarto : track == .world(.nuriootpa) ? .nuriootpa : .bend
                let circuit = track.circuit(reverse:false,terrain:track.hasTerrain ? CircuitTerrainStore.bundledGrid(site) : nil)
                let course = Course(track:circuit,.electric,versus:.electric)
                var meeting = RaceMeeting.make(custom ? .custom : gp ? .grandPrix : .cup,rules:.init(qualifier:.three,second:.pair,finale:.double))
                for _ in 0..<(event ? meeting.rounds.count : 1) {
                    let race = SoloRun(course:course,racing:true,laps:meeting.qualifying ? meeting.qualifyingLaps : 1,difficulty:.club,storage:nil,grid:event ? meeting.grid : nil,timed:timed && !meeting.qualifying)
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
                    let trace = CommandLine.arguments.contains("--trace")
                    for tick in 0..<Int(60*max(150,lap.duration*Float(max(3,meeting.qualifyingLaps*2)))) {
                        if trace && tick.isMultiple(of:120) {
                            let d = race.drive
                            let row = "\(track.name),\(meeting.index),\(tick/60),\(d.laps),\(d.pose.station),\(d.distanceRun),\(d.pose.kmh),\(d.impactCount),\(d.inPitLane)\n"
                            FileHandle.standardError.write(Data(row.utf8))
                        }
                        if race.field?.playerFinish != nil { break }
                        if traffic, let field = race.field {
                            let input = ReviewPilot.command(race.drive,field)
                            race.advance(1/60,input:Controls(steering:axis(input.steering),gas:input.gas,brake:input.brake))
                            continue
                        }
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
                        guard race.field?.playerFinish != nil else {
                            failed = true
                            FileHandle.standardError.write(Data("Pilot timeout at \(track.name) round \(meeting.index), lap \(race.drive.laps), station \(race.drive.pose.station), speed \(race.drive.pose.kmh), impacts \(race.drive.impactCount)\n".utf8))
                            return
                        }
                        var score: RaceMeeting?
                        for _ in 0..<130 where score == nil { score = race.resolveMeeting(meeting) }
                        guard let result = score else { fatalError("Unclassified round at "+track.name) }
                        if !result.complete {
                            let save = MobileMeetingSave(result,track:track,difficulty:.club,laps:1,night:true,timed:timed)!
                            let data = try! PropertyListEncoder().encode(save)
                            let decoded = try! PropertyListDecoder().decode(MobileMeetingSave.self,from:data)
                            precondition(decoded.timed == timed)
                            meeting = decoded.restore(for:track)!
                            precondition(meeting == result)
                        } else { meeting = result }
                        prefix = "\(meeting.index),\(slot+1),\(meeting.scores[27]!),"
                    }
                    print(prefix+"\(track.name),\(race.scene.racers.count),\(trial.drive.pose.kmh),\(bytes/1048576),\(finish),\(Int(race.drive.pose.station)),\(race.drive.pose.kmh),\(race.drive.impactCount)")
                }
            }
        }
        if failed { exit(1) }
    }
}
