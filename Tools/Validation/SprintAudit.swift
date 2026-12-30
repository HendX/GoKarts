@testable import Apex
import Foundation
import simd
import RacingCore

/// A no-contact lap can still include a spin, excursion or missed apex.
@main struct SprintAudit {
    static func main() {
        let metered = CommandLine.arguments.contains("--meter-throttle")
        print("circuit,reversed,patches,driver,target,laps,noContact,onRoad,peakBetaRad,peakStation,firstExcursion,firstHit,excessM,flyingTime")
        let tracks = [Circuit(world:.nuriootpa)]+KartLayout.allCases.map { Circuit(kartLayout:$0) }
        let wet = CommandLine.arguments.contains("--wet")
        for var site in tracks {
            if wet { site.conditions = TrackConditions(.wet,tyres:TrackWeather.wet.recommendedTyres) }
            for t in [site,site.reversed()] {
                let pilot = P1Benchmark(Lap(t,.two))
                for patches in [false,true] {
                    for preview in [false,true] {
                        for scale: Float in [preview ? 0.94 : 0.92,0.97] {
                            var peak: Float = 0, at: Float = 0, excess: Float = 0
                            var first: Float?, hit: Float?
                            let runs = pilot.drivenLaps(fourContact:patches,previewPilot:preview,targetScale:scale,meterThrottle:metered) { car in
                                let pose = car.pose, s = pose.station, road = t.section(s)
                                let miss = abs(dot(pose.point-road.point,left(road.forward)))-t.width(at:s)/2
                                if miss > 0 && first == nil { first = s }
                                if car.contact > 0 && hit == nil { hit = s }
                                excess = max(excess,miss)
                                if abs(car.sideslip) > peak { peak = abs(car.sideslip); at = s }
                            }
                            let clean = runs.filter(\.clean).count
                            let onRoad = runs.filter(\.stayedOnRoad).count
                            let time = runs.dropFirst().first?.time.description ?? ""
                            let name = t.kartLayout.map { String(describing:$0) } ?? "Nuriootpa"
                            let driver = preview ? "preview" : "original"
                            print("\(name),\(t.isReversed),\(patches),\(driver),\(scale),\(runs.count),\(clean),\(onRoad),\(peak),\(at),\(first?.description ?? ""),\(hit?.description ?? ""),\(excess),\(time)")
                        }
                    }
                }
            }
        }
    }
}
