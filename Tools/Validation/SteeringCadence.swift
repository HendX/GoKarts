import Foundation
@testable import RacingCore
@testable import Apex

// Drive the shipping green clock with a constant 1.8 rad/s rim sweep.
// Isolate steering friction so a changing contact load cannot hide timing error.
@main struct SteeringCadence {
    static func main() {
        let lap = Lap(.provingGround(narrow:false),.electric)
        let kart = Drive(lab:lap,station:40,offset:0,heading:0,speed:10)
        print("clock,hz,jitter,samples,min_rad_s,max_rad_s,rms_error_rad_s,drag_span_Nm")
        let host = !CommandLine.arguments.contains("--simulation")
        for hz in [30,60,75,90,100,120,144,165,240] {
            for jitter in [false,true] {
                var model = ColumnFeedback(), race = SprintRace(lap,withRivals:false)
                race.countdown = 0
                var clock = FeedbackTiming.SampleClock()
                var time = 0.0
                var velocities = [Float](), drag = [Float]()
                for frame in 0..<hz*2 {
                    let step = (jitter ? [1.22,0.97,0.78,1.03][frame%4] : 1)/Double(hz)
                    time += step
                    let ticks = race.localGreenTime(Float(step))
                    guard ticks > 0 else { continue }
                    let read = FeedbackTiming.Poll(start:time,end:time+0.0001)
                    let dt = clock.interval(host ? read : nil,step:ticks)!
                    let wheel = Float(time-1)*1.8/(2.5 * .pi)
                    let sample = model.update(kart,wheel:wheel,range:900,lock:900,limit:0.4,dt:dt,surfaceStep:ticks,enabled:[.friction])
                    if time > 0.1 {
                        velocities.append(sample.velocity)
                        drag.append(sample.friction)
                    }
                }
                let error = sqrt(velocities.reduce(Float(0)) { $0+($1-1.8)*($1-1.8) }/Float(velocities.count))
                print(String(format:(host ? "poll" : "simulation")+",%d,%d,%d,%.6f,%.6f,%.6f,%.6f",hz,jitter ? 1 : 0,velocities.count,
                             velocities.min()!,velocities.max()!,error,drag.max()!-drag.min()!))
            }
        }
    }
}
