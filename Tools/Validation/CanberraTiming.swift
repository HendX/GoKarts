import Foundation
import RacingCore
@testable import Apex

/// Replay only. Keep the physical lap, groove, kart and game inputs unchanged.
@main enum CanberraTiming {
    static func main() {
        let reference = Lap(Circuit(world:.powerKart),.electric)
        if CommandLine.arguments.contains("--corners") {
            compare(reference)
            return
        }
        if CommandLine.arguments.contains("--film") {
            // See Validation/Canberra/Video.md for visual anchors. Windows are
            // readings of the overlay, not timing loops or statistical errors.
            let laps = P1Benchmark(reference).drivenLaps(count:2)
            precondition(laps.count == 2)
            let lap = laps[1]
            precondition(lap.clean && lap.stayedOnRoad && lap.apexTimes.count == 15)
            let windows: [(Int,Float,Float)] = [(4,4.72,5.48),(5,7.72,8.48),
                                                (10,15.91,16.66),(15,26.12,26.87),
                                                (16,27.739,27.739)]
            print("gate,film_early_s,film_late_s,model_s,cumulative_gap_min_s,cumulative_gap_max_s,interval_gap_min_s,interval_gap_max_s")
            var previous: (Float,Float) = (0,0)
            for (turn,early,late) in windows {
                let time = turn == 16 ? lap.time : lap.apexTimes[turn-1]
                let low = time-late, high = time-early
                let row = [early,late,time,low,high,low-previous.1,high-previous.0]
                print((turn == 16 ? "stripe" : "T"+String(turn))+","+row.map { String(format:"%.3f",$0) }.joined(separator:","))
                previous = (low,high)
            }
            return
        }
        print("guide_width_factor,apex_shift_m,target_factor,planned_s,lap2_s,lap3_s,valid,mean_s,mean_path_m,peak_kmh")
        for width: Float in [1,0.8,1.2,1.4] {
            for shift: Float in [0,-0.5,0.5] {
                let guide = width == 1 && shift == 0 ? reference :
                    reference.lineVariant(widthFraction:width,apexShift:shift)
                for factor: Float in [0.97,1,1.03,1.06,1.09,1.12,1.15,1.18,1.21] {
                    let runs = P1Benchmark(guide).drivenLaps(on:reference,targetScale:factor).dropFirst()
                    let valid = runs.count == 2 && runs.allSatisfy {
                        $0.clean && $0.stayedOnRoad && $0.apexTimes.count == 15
                    }
                    let mean = runs.reduce(Float.zero) { $0+$1.time }/2
                    let distance = runs.reduce(Float.zero) { $0+$1.metres }/2
                    let times = runs.count == 2 ? runs.map { String($0.time) }.joined(separator:",") : ","
                    let metrics = valid ? "\(mean),\(distance),\(runs.map(\.maximum).max() ?? 0)" : ",,"
                    print("\(width),\(shift),\(factor),\(guide.duration),\(times),\(valid),\(metrics)")
                }
            }
        }
    }
}

extension CanberraTiming {
    // Elapsed timer windows from the uncut GArVBENdIOk lap. These are
    // visual cues, not measured transponder sectors. Never used by the AI.
    static func compare(_ lap: Lap) {
        let film: [(Float,Float)] = [
            (1.0,1.5),(1.75,2.25),(2.5,3.0),(4.72,5.48),(7.72,8.48),
            (10.75,11.5),(12.25,12.95),(13,13.65),(13.85,14.5),
            (15.91,16.66),(16.95,17.75),(20.25,21.25),(22.5,23.25),
            (23.5,24.25),(26.12,26.87),(27.739,27.739)
        ]
        let benchmark = P1Benchmark(lap)
        var speeds = Array(repeating:[Float](),count:film.count)
        var braking = Array(repeating:0,count:film.count)
        var gate = 0
        let runs = benchmark.drivenLaps(count:3) { car in
            guard car.laps == 1 else { return }
            let p = car.pose
            if gate < lap.track.corners.count && p.station >= lap.track.corners[gate].apex { gate += 1 }
            speeds[gate].append(p.speed*3.6)
            if p.input.brake > 0.01 { braking[gate] += 1 }
        }
        precondition(runs.count == 3 && runs.allSatisfy { $0.clean && $0.stayedOnRoad && $0.apexTimes.count == 15 })
        let times = runs[1].apexTimes+[runs[1].time]
        print("gate,film_early_s,film_late_s,model_s,segment_s,segment_loss_min_s,segment_loss_max_s,min_kmh,max_kmh,brake_s")
        for i in times.indices {
            let dt = times[i] - (i == 0 ? 0 : times[i-1])
            let prev: (Float,Float) = i == 0 ? (0,0) : film[i-1]
            let row = [film[i].0,film[i].1,times[i],dt,dt-film[i].1+prev.0,dt-film[i].0+prev.1,
                       speeds[i].min()!,speeds[i].max()!,Float(braking[i])/120]
            print((i == 15 ? "stripe" : "T"+String(i+1))+","+row.map { String(format:"%.3f",$0) }.joined(separator:","))
        }
    }
}
