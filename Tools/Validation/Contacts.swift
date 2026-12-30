@testable import Apex
import Foundation
import RacingCore

/// Observe the normal pilots without changing their commands. A contact-free
/// lap can still include severe snap oversteer. Count every simulated tick,
/// even when a driver stalls and no lap is recorded.
@main struct ContactAudit {
    static func main() {
        print("venue,vehicle,preview,completed,clean,steps,peakBetaRad,atMetres,peakYawRadSec,peakAligning,minRearN,p95LoadedDriveSlip,maxLoadedDriveSlip,maxShaftErrorMps")
        let venues: [(Venue,Vehicle)] = [(.hindmarsh,.electric),(.indoor,.electric),(.auscarts,.electric),
                                          (.auscarts,.four),(.fortWayne,.electric),(.wandsworth,.electric),
                                          (.stratford,.electric),(.edmonton,.electric),(.warrington,.electric)]
        for (venue,kart) in venues {
            let pilot = P1Benchmark(Lap(Circuit(venue),kart))
            for preview in [false,true] {
                var count = 0, slips = [Float]()
                var beta: Float = 0, station: Float = 0, yaw: Float = 0, aligning: Float = 0
                var load: Float = .infinity, error: Float = 0
                let laps = pilot.drivenLaps(fourContact:true,previewPilot:preview) { d in
                    guard let w = d.kartReadout else { return }
                    count += 1
                    if abs(d.sideslip) > beta { beta = abs(d.sideslip); station = d.pose.station }
                    yaw = max(yaw,abs(d.yawRate))
                    aligning = max(aligning,abs(w.aligning))
                    for i in 0..<2 {
                        load = min(load,w.rearLoad[i])
                        let road = w.rearRoad[i]
                        let reconstructed = road+w.rearRatio[i]*max(2,abs(road))
                        error = max(error,abs(w.rearTread-reconstructed))
                        // Exclude crawl, free spin of the unloaded inside tyre
                        // and brake slip. Keep both tyres in the shaft check.
                        if d.pose.input.gas > 0.1 && road > 3 && w.rearLoad[i] > 0.1*9.81*d.loadedMass {
                            slips.append(max(0,w.rearRatio[i]))
                        }
                    }
                }
                slips.sort()
                let p95 = slips.isEmpty ? "" : String(slips[(slips.count-1)*95/100])
                let peak = slips.last.map { String($0) } ?? ""
                let clean = laps.filter(\.clean).count
                print("\(venue.rawValue),\(kart.rawValue),\(preview),\(laps.count),\(clean),\(count),\(beta),\(station),\(yaw),\(aligning),\(load),\(p95),\(peak),\(error)")
            }
        }
    }
}
