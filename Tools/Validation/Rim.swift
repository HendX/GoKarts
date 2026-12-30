import Foundation
@testable import RacingCore

/// Host-side model only. Drive a fixed 120 Hz steering tape and sample the
/// force at display cadence. The paired-step case isolates just the filter.
@main struct Rim {
    static func main() {
        print("kart,scenario,hz,lock,sign,samples,opposed,peakOpposed,msToUnload,msToBuild,peak,guarded")
        for vehicle in [Vehicle.electric, .two] {
            let lap = Lap(.provingGround(narrow:false),vehicle)
            let speed: Float = vehicle == .two ? 20 : 10
            func loaded(_ steer: Float) -> Drive {
                var d = Drive(lab:lap,station:40,offset:0,heading:0,speed:speed)
                d.directWheel = true
                for _ in 0..<16 { d.advance(1/120,Controls(steering:steer),digital:false) }
                return d
            }
            for sign: Float in [-1,1] {
                let travel: Float = sign*(vehicle == .two ? 0.11 : 0.2)
                let first = loaded(travel), second = loaded(-travel)
                for scenario in ["step","flick","sweep"] {
                    for hz in [30,60,120] {
                        for lock: Float in [270,900] {
                            let stride = 120/hz
                            var model = ColumnFeedback(), drive = first
                            var opposed = 0, guarded = 0, samples = 0
                            var peak: Float = 0, wrong: Float = 0
                            var changed: Int?, released: Int?, built: Int?
                            for tick in 0..<144 {
                                let ramp: Float = scenario == "flick" ? 14 : 42
                                let t = min(1,max(0,Float(tick-47)/ramp))
                                let input = travel*cos(t*Float.pi)
                                let rim: Float
                                if scenario == "step" {
                                    drive = tick < 48 ? first : second
                                    rim = 0 // isolate an abrupt contact force reversal
                                } else {
                                    drive.advance(1/120,Controls(steering:input),digital:false)
                                    rim = input*lock/900
                                }
                                guard (tick+1).isMultiple(of:stride) else { continue }
                                samples += 1
                                let s = model.update(drive,wheel:rim,range:900,lock:lock,limit:0.4,dt:1/Float(hz))
                                if s.output*s.filtered < 0 && abs(s.output) >= 0.001 {
                                    opposed += 1
                                    wrong = max(wrong,abs(s.output))
                                }
                                if s.unstable { guarded += 1 }
                                peak = max(peak,abs(s.output))
                                if tick >= 48 && s.filtered*sign > 0 && changed == nil { changed = tick }
                                if changed != nil {
                                    if released == nil && s.output*sign >= 0 { released = tick }
                                    if built == nil && s.output*sign > 0.001 { built = tick }
                                }
                                precondition(s.output.isFinite && abs(s.output) <= 0.4)
                            }
                            func ms(_ tick: Int?) -> String {
                                guard let tick, let changed else { return "" }
                                return String(format:"%.2f",Double(tick-changed)*1000/120)
                            }
                            print("\(vehicle),\(scenario),\(hz),\(lock),\(sign),\(samples),\(opposed),\(wrong),\(ms(released)),\(ms(built)),\(peak),\(guarded)")
                        }
                    }
                }
            }
        }
    }
}
