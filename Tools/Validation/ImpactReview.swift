import Foundation
import RacingCore
import simd
@testable import Apex
@main struct ImpactReview {
    static func main() throws {
        var pcm = Data()
        for indoor in [false,true] {
            var mixer = EffectsMixer()
            var state = SoundState()
            state.indoor = indoor
            if indoor {
                let c = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
                state.reflections = c.acoustics!.returns(at:c.lap.pose(at:0))
            }
            for (i,gain) in [Float(0.18),0.58,1,0.75].enumerated() {
                var sum:Float = 0, peak:Float = 0, clipped = 0
                for frame in 0..<38400 {
                    if frame == 2400 { mixer.hit(ImpactSound(strength:gain,surface:[.tyres,.plastic,.bumper,.kart][i],pan:i.isMultiple(of:2) ? -0.7 : 0.7)) }
                    let out = mixer.sample(state,volume:1)
                    peak = max(peak,abs(out.x),abs(out.y))
                    if max(abs(out.x),abs(out.y)) >= 0.929 { clipped += 1 }
                    sum += length_squared(out)
                    var pair = SIMD2(Int16(out.x*32767),Int16(out.y*32767))
                    withUnsafeBytes(of:&pair) { pcm.append(contentsOf:$0) }
                }
                print(indoor,i,peak,sqrt(sum/76800),clipped)
            }
        }
        try pcm.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
    }
}
