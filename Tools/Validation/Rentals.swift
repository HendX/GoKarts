@testable import Apex
import Foundation
import simd
import RacingCore

/// Same drivers and target fractions on both directions. Include standard
/// controls on changed guide geometry, plus the separate 390 cc rental.
@main struct Rentals {
    static func main() {
        print("track,kart,reversed,model,preview,completed,clean,guideSeconds,flyingSeconds,peakBetaRad,peakTrackingErrorM,firstContactM,p95DriveSlip")
        var courses = [(String,Circuit,Vehicle)]()
        for site in [Venue.auscarts,.hindmarsh,.indoor,.fortWayne,.edmonton,.wandsworth,.stratford,.warrington] {
            courses.append((site.rawValue,Circuit(site),.four))
        }
        courses.append(("Port Elliot",Circuit(world:.portElliot),.four))
        courses.append(("Bend GP",Circuit(kartLayout:.bendGP),.rt8))
        courses.append((Venue.auscarts.rawValue,Circuit(.auscarts),.electric))
        for (name,base,vehicle) in courses {
            for reverse in [false,true] {
                let lap = Lap(reverse ? base.reversed() : base,vehicle)
                for four in [false,true] {
                    for preview in [false,true] {
                        var beta: Float = 0, miss: Float = 0, contact: Float?
                        var slips = [Float]()
                        let laps = P1Benchmark(lap).drivenLaps(fourContact:four,previewPilot:preview) { d in
                            let guide = lap.pose(at:d.pose.station)
                            let offset = dot(d.pose.point-guide.point,left(guide.forward))
                            if d.contact > 0 && contact == nil { contact = d.pose.station }
                            if contact == nil { miss = max(miss,abs(offset)) }
                            beta = max(beta,abs(d.sideslip))
                            if let rear = d.kartReadout, d.pose.input.gas > 0.1 {
                                for i in 0..<2 where rear.rearRoad[i] > 3 && rear.rearLoad[i] > 0.981*d.loadedMass {
                                    slips.append(max(0,rear.rearRatio[i]))
                                }
                            }
                        }
                        slips.sort()
                        let slip = slips.isEmpty ? "" : String(slips[(slips.count-1)*95/100])
                        let time = laps.count > 1 ? String(laps[1].time) : ""
                        let clean = laps.filter { $0.clean && $0.stayedOnRoad }.count
                        let hit = contact.map { String($0) } ?? ""
                        print("\(name),\(vehicle.rawValue),\(reverse),\(four ? "patches" : "standard"),\(preview),\(laps.count),\(clean),\(lap.duration),\(time),\(beta),\(miss),\(hit),\(slip)")
                    }
                }
            }
        }
    }
}
