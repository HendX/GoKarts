import Foundation
import RacingCore
import simd
@testable import Apex

/// First passage through the original problem sectors. Retain both sides of
/// the locked axle, even if the inside contact drops to zero.
@main struct LoadTrace {
    enum TraceError: Error { case missingData }
    static func main() throws {
        print("test,tick,s,v,rack,gas,brake,yaw,beta,wheel,fx,grip,frontSlip,rearSlip,frontFy,rearFy,loadL,loadR,fxL,fxR,kL,kR,edge,paint,loose")
        let cases: [(String,Bool,Bool,Float)] = [
            ("wetPreview",true,false,0.94), ("wetOriginal",false,false,0.97),
            ("wetMetered",true,true,0.94), ("dryMonarto",true,false,0.97)
        ]
        for (name,preview,metered,target) in cases {
            let wet = name != "dryMonarto"
            var track = wet ? Circuit(world:.nuriootpa) : Circuit(kartLayout:.monartoA)
            if wet { track.conditions = TrackConditions(.wet,tyres:TrackWeather.wet.recommendedTyres) }
            let range: ClosedRange<Float> = wet ? 275...375 : 211...325
            let pilot = P1Benchmark(Lap(track,.two))
            var tick = 0, recorded = 0
            _ = pilot.drivenLaps(count:1,fourContact:true,previewPilot:preview,
                                 targetScale:target,meterThrottle:metered) { drive in
                tick += 1
                let p = drive.pose, s = p.station
                guard range.contains(s), tick <= 4000, let axle = drive.kartReadout else { return }
                let tyres = drive.tyreContacts, road = track.section(s)
                let offset = dot(p.point-road.point,left(road.forward))
                let row: [Float] = [
                    s,p.speed,drive.motion.roadAngle,p.input.gas,p.input.brake,drive.yawRate,
                    drive.sideslip,axle.rearTread,drive.requestedDriveForce,drive.tyreGrip,
                    drive.frontTyres.slip,drive.rearTyres.slip,tyres[0].fy+tyres[1].fy,
                    tyres[2].fy+tyres[3].fy,axle.rearLoad.x,axle.rearLoad.y,tyres[2].fx,tyres[3].fx,
                    axle.rearRatio.x,axle.rearRatio.y,offset,drive.kerb,drive.verge
                ]
                print("\(name),\(tick),"+row.map { String($0) }.joined(separator:","))
                recorded += 1
            }
            guard recorded > 0 else { throw TraceError.missingData }
        }
    }
}
