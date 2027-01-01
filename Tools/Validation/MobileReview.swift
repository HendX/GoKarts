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
        let sprint = CommandLine.arguments.contains("--sprint")
        let event = sprint || custom || gp || CommandLine.arguments.contains("--meeting")
        let trialOnly = CommandLine.arguments.contains("--trial")
        let centre = CommandLine.arguments.contains("--centre")
        precondition(!centre || trialOnly)
        if trialOnly {
            precondition(!event && !traffic)
            print("layout,laps,impacts,clean_best_s,restored")
        } else {
            print((event ? "round,player_grid,points," : "")+"layout,entrants,trial_kmh,static_mesh_MiB,"+(gp || custom || timed ? "session_s" : "one_lap_s")+",end_station_m,end_kmh,impacts")
        }
        let features = GameFeatures(edition:CommandLine.arguments.contains("--indoor-preview") ? .circuitPreview : .consumer)
        var failed = false
        for track in EventTrack.all where features.admitsOffline(track) {
            autoreleasepool {
                let suite = UUID().uuidString
                let storage = UserDefaults(suiteName:suite)!
                defer { storage.removePersistentDomain(forName:suite) }
                let site: CircuitTerrainStore.Site = track.isMonarto ? .monarto : track == .world(.nuriootpa) ? .nuriootpa : .bend
                let circuit = track.circuit(reverse:false,terrain:track.hasTerrain ? CircuitTerrainStore.bundledGrid(site) : nil)
                let course = Course(track:circuit,.electric,versus:.electric)
                var meeting = RaceMeeting.make(custom ? .custom : gp ? .grandPrix : sprint ? .sprint : .cup,rules:.init(qualifier:.three,second:.pair,finale:.double))
                for _ in 0..<(event ? meeting.rounds.count : 1) {
                    let gridRun = SoloRun(course:course,racing:true,laps:meeting.qualifying ? meeting.qualifyingLaps : 1,difficulty:.club,storage:nil,grid:event ? meeting.grid : nil,timed:timed && !meeting.qualifying)
                    let trial = SoloRun(course:course,racing:false,laps:1,difficulty:.club,storage:trialOnly ? storage : nil)
                    for _ in 0..<240 {
                        if !trialOnly { trial.advance(1/60,input:Controls(gas:0.5)) }
                        gridRun.advance(1/60,input:Controls(gas:0.5))
                    }
                    if !trialOnly { precondition(trial.approach == nil && trial.drive.pose.speed.isFinite) }
                    precondition(gridRun.scene.racers.count == 3 && gridRun.drive.pose.speed > 0)
                    let race = trialOnly ? trial : gridRun
                    let meshes = [course.landscape,course.roof,course.line,course.secondLine,course.alternative]+course.floorAssets+course.hallAssets
                    let bytes = meshes.reduce(0){ $0+$1.vertices.count*MemoryLayout<Vertex>.stride }
                    // Conservative test driver, using normal stick processing and race contacts.
                    let lap = course.lap
                    let trace = CommandLine.arguments.contains("--trace")
                    for tick in 0..<Int(60*max(trialOnly ? 300 : 150,lap.duration*Float(max(3,meeting.qualifyingLaps*2)))) {
                        if trace && tick.isMultiple(of:120) {
                            let d = race.drive
                            let row = "\(track.name),\(meeting.index),\(tick/60),\(d.laps),\(d.pose.station),\(d.distanceRun),\(d.pose.kmh),\(d.impactCount),\(d.inPitLane)\n"
                            FileHandle.standardError.write(Data(row.utf8))
                        }
                        if race.field?.playerFinish != nil || (trialOnly && race.drive.laps >= 2) { break }
                        if traffic, let field = race.field {
                            let input = ReviewPilot.command(race.drive,field)
                            race.advance(1/60,input:Controls(steering:axis(input.steering),gas:input.gas,brake:input.brake))
                            continue
                        }
                        let p = race.drive.pose, v = p.speed
                        // Compare the pace line with a conservative centreline lap
                        // to distinguish pilot wall contact from a timing failure.
                        let station = p.station + (centre ? clamp(v*0.31,2,6) : clamp(v*0.38,3,8))
                        let aim = lap.pose(at:station)
                        let delta = (centre ? lap.track.section(station).point : aim.point)-p.point
                        let steer = -atan(2*lap.vehicle.wheelbase*dot(delta,left(p.forward))/max(1,length_squared(delta)))/0.46
                        let e = scale*aim.speed-v
                        race.advance(1/60,input:Controls(steering:axis(clamp(steer,-1,1)),gas:clamp(0.25+e),brake:clamp(-e)))
                    }
                    if trialOnly {
                        let pb = race.timing.records.fastest.first
                        let reload = SoloRun(course:course,racing:false,laps:1,difficulty:.club,storage:UserDefaults(suiteName:suite))
                        let restored = pb != nil && reload.timing.records.fastest.first?.time == pb?.time &&
                            reload.timing.best?.duration == pb?.time
                        let seconds = pb.map { String(format:"%.3f",$0.time) } ?? ""
                        print("\(track.name),\(race.drive.laps),\(race.drive.impactCount),\(seconds),\(restored)")
                        if !restored || race.drive.laps < 2 { failed = true }
                        return
                    }
                    let finish = race.field?.playerFinish.map { String(format:"%.2f",$0) } ?? "no finish"
                    if race.field?.playerFinish == nil { failed = true }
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
                        _ = try! MobileMeetingSave.classify(result,after:meeting,track:track,difficulty:.club,
                                                             laps:1,night:true,timed:timed,storage:storage,features:features)
                        let saved = MobileMeetingSave.load(from:UserDefaults(suiteName:suite)!)
                        if !result.complete {
                            precondition(saved?.resumeTrack(features:features) == track && saved?.timed == timed)
                            meeting = saved!.restore(for:track,features:features)!
                            precondition(meeting == result)
                        } else {
                            precondition(saved == nil)
                            meeting = result
                        }
                        prefix = "\(meeting.index),\(slot+1),\(meeting.scores[27]!),"
                    }
                    print(prefix+"\(track.name),\(race.scene.racers.count),\(trial.drive.pose.kmh),\(bytes/1048576),\(finish),\(Int(race.drive.pose.station)),\(race.drive.pose.kmh),\(race.drive.impactCount)")
                }
            }
        }
        if failed { exit(1) }
    }
}
