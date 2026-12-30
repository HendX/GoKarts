import Foundation
import RacingCore
import simd

/// Fixed pedal, straight and near full lock. Separate breakaway from
/// rolling equilibrium, then lift completely to check for residual creep.
enum Crawl {
    static func run(_ url: URL) throws {
        let lap = Lap(.provingGround(narrow:false),.electric)
        var csv = "model,startMps,steer,gas,speed1s,speed3s,speed6s,travelM,coastS,stopM,finalMps\n"
        for contacts in [false,true] {
            for start: Float in [0,1.7] {
                for steer: Float in [0,-0.8,0.8] {
                    for pedal: Float in [0,0.05,0.1,0.15,0.17,0.2,0.25] {
                        var drive = Drive(lab:lap,station:0,offset:0,heading:0,speed:start,fourContact:contacts)
                        drive.directPedals = true
                        var travel: Float = 0, coast: Float = 0, samples = [Float]()
                        var lastMotion = 0
                        for tick in 0..<2160 {
                            let powering = tick < 720
                            let point = drive.pose.point
                            let input = Controls(steering:steer*clamp(Float(tick)/30),gas:powering ? pedal : 0)
                            drive.advance(Experiment.dt,input,digital:false)
                            let ds = distance(point,drive.pose.point)
                            guard ds.isFinite, drive.pose.speed.isFinite, drive.impactCount == 0,
                                  !drive.inReverse else { throw LabError.invalidState }
                            if powering {
                                travel += ds
                                if tick == 119 || tick == 359 || tick == 719 { samples.append(drive.pose.speed) }
                            } else {
                                coast += ds
                                if drive.pose.speed > 0 { lastMotion = tick-719 }
                            }
                        }
                        let model = contacts ? "contacts" : "standard"
                        let fields = [start,steer,pedal]+samples+[travel,Float(lastMotion)/120,coast,drive.pose.speed]
                        csv += model+"," + fields.map { String($0) }.joined(separator:",")+"\n"
                    }
                }
            }
        }
        try csv.write(to:url,atomically:true,encoding:.utf8)
    }
}
