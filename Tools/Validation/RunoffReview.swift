import Foundation
import SwiftUI
import simd
import RacingCore
@testable import Apex

/// Run the same scripted inputs from the same box with and without
/// race contacts. Flag the first centre outside the model ribbon.
@main struct RunoffReview {
    @MainActor static func main() {
        var exercisedRecovery = false
        let track = EventTrack.world(.nuriootpa)
        let circuit = track.circuit(reverse:false,terrain:CircuitTerrainStore.bundledGrid(.nuriootpa))
        let course = Course(track:circuit,track.recommended,versus:track.recommended)
        let lap = course.lap
        print("scale,lookahead_s,traffic,first_exit_m,exit_kmh,exit_command,peak_offset_m,behind_s,end_nearest_m,finish")
        for scale: Float in [0.55,0.60,0.75] {
            for horizon: Float in [0.25,0.38,0.50] {
                for traffic in [true,false] {
                    let run = SoloRun(course:course,racing:true,laps:1,difficulty:.club,storage:nil)
                    for _ in 0..<240 { run.advance(1/60,input:Controls(gas:0.5)) }
                    // Fork once the lights have cleared. Retain grid and launch state.
                    var free = run.drive
                    var exit = "none,,"
                    var peak: Float = 0
                    var behind = 0
                    for _ in 0..<9000 {
                        let car = traffic ? run.drive : free
                        if car.laps > 0 { break }
                        let p = car.pose, v = p.speed
                        let aim = lap.pose(at:p.station+clamp(v*horizon,3,8))
                        let delta = aim.point-p.point
                        if dot(delta,p.forward) < 0 { behind += 1 }
                        let steer = -atan(2*lap.vehicle.wheelbase*dot(delta,left(p.forward))/max(1,length_squared(delta)))/0.46
                        let e = scale*aim.speed-v
                        let input = Controls(steering:clamp(steer,-1,1),gas:clamp(0.25+e),brake:clamp(-e))
                        let segment = circuit.section(p.station)
                        let offset = abs(dot(p.point-segment.point,left(segment.forward)))
                        peak = max(peak,offset)
                        if exit == "none,," && offset > circuit.width(at:p.station)/2 {
                            exit = String(format:"%.2f,%d,%.3f",p.station,Int(p.kmh),input.steering)
                        }
                        if traffic {
                            run.advance(1/60,input:input)
                            if scale == 0.75 && horizon == 0.38 && !exercisedRecovery && run.drive.outsideVenue {
                                precondition(!car.outsideVenue && !run.drive.contactSectors.isEmpty)
                                let session = Session.mainMenu(storage:nil,features:.shipping)
                                session.chooseMode(.trial)
                                session.pickTrack(track)
                                session.enterGarage()
                                session.startEvent()
                                for _ in 0..<240 { session.advanceDrive(1/60,Controls(),digital:false) }
                                // Replay the boundary crossing through the shipping pause path.
                                session.drive = car
                                for _ in 0..<3 where session.menu.isEmpty {
                                    session.advanceDrive(1/60,input,digital:false)
                                }
                                precondition(session.menu == [.pause] && session.drive.outsideVenue)
                                if let imagePath = CommandLine.arguments.dropFirst().first {
                                    let content = Dashboard(session:session,preview:true)
                                        .frame(width:1000,height:700).preferredColorScheme(.dark)
                                    let review = ImageRenderer(content:content)
                                    review.proposedSize = ProposedViewSize(width:1000,height:700)
                                    guard let image = review.cgImage,
                                          let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
                                    else { preconditionFailure("Missing recovery capture") }
                                    try! png.write(to:URL(fileURLWithPath:imagePath))
                                }
                                session.resumeEvent()
                                session.advanceDrive(1/60,input,digital:false)
                                precondition(session.menu.isEmpty && session.playing)
                                session.restartEvent()
                                precondition(!session.drive.outsideVenue && session.drive.contactSectors.isEmpty)
                                session.leaveEvent()
                                exercisedRecovery = true
                            }
                        }
                        else { for _ in 0..<2 { free.advance(1/120,input,digital:false) } }
                    }
                    let point = (traffic ? run.drive : free).pose.point
                    let nearest = stride(from:Float(0),to:circuit.length,by:circuit.step).map {
                        simd_distance(point,circuit.section($0).point)
                    }.min()!
                    print("\(scale),\(horizon),\(traffic),\(exit),\(String(format:"%.2f",peak)),\(String(format:"%.2f,%.2f",Float(behind)/60,nearest)),\((traffic ? run.drive : free).laps>0)")
                }
            }
        }
        precondition(exercisedRecovery)
    }
}
