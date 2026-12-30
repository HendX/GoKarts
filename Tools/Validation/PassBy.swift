@testable import Apex
import RacingCore
import Foundation
import simd

/// Two electric karts swap distance rank once halfway through each pass.
/// Both should be present throughout. A seven-source run stresses the mixer.
@main struct PassBy {
    static func main() throws {
        let lap = Lap(Circuit(.outdoor),.electric)
        var listener = lap.pose(at:0)
        listener.speed = 0
        listener.forward = V(1,0)
        var pcm = Data()
        print("voices,quarter,leftRMS,rightRMS,peak,renderMsPerSecond")
        for count in [1,2,7] {
            var mix = EffectsMixer()
            var state = SoundState(vehicle:.electric,level:1)
            for q in 0..<4 {
                var energy = V.zero, peak: Float = 0
                var seconds = 0.0
                for frame in 0..<30 {
                    let t = Float(30*q+frame)/120-0.5
                    let sources = (0..<count).map { i -> Pose in
                        var kart = listener
                        kart.speed = i == 0 ? 7 : 8+Float(i)
                        let x = kart.speed*(t+(i == 0 ? 0.18 : -0.14))
                        let y = (i%2 == 0 ? 1 : -1)*Float(3+i/2)
                        kart.point += V(x,y)
                        kart.input.gas = 0.75
                        return kart
                    }
                    state.traffic = TrafficSound()
                    for (i,kart) in sources.enumerated() {
                        state.traffic.set(RivalSound(listener:listener,rival:kart,vehicle:.electric),number:i+1)
                    }
                    var buffer = [V](repeating:.zero,count:400)
                    let start = ProcessInfo.processInfo.systemUptime
                    for i in buffer.indices { buffer[i] = mix.sample(state,volume:1) }
                    seconds += ProcessInfo.processInfo.systemUptime-start
                    for sample in buffer {
                        energy += sample*sample
                        peak = max(peak,abs(sample.x),abs(sample.y))
                        var pair = SIMD2(Int16(sample.x*32767),Int16(sample.y*32767))
                        withUnsafeBytes(of:&pair) { pcm.append(contentsOf:$0) }
                    }
                }
                let rms = V(sqrt(energy.x/12000),sqrt(energy.y/12000))
                print("\(count),\(q),\(rms.x),\(rms.y),\(peak),\(seconds*4000)")
            }
        }
        if CommandLine.arguments.count > 1 { try pcm.write(to:URL(fileURLWithPath:CommandLine.arguments[1])) }
    }
}
