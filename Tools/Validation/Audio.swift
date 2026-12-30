@testable import Apex
import RacingCore
import Foundation
import simd
@main struct Compare {
 static func main() throws {
  var output = Data()
  for venue in [Venue.hindmarsh,.indoor] {
   let c = Course(track:Circuit(venue),.electric,versus:.electric,previewOnly:true)
   let pose = c.lap.pose(at:0)
   var mix = EffectsMixer()
   var s = SoundState(vehicle:.electric,speed:0,level:1,indoor:true)
   s.reflections = c.acoustics!.returns(at:pose)
   var peak: Float = 0, energy = Float.zero, tail = Float.zero
   for i in 0..<144000 {
    let t = Float(i)/48000
    s.speed = min(13,3+t*9)
    s.throttle = t < 1 ? 0.9 : 0.05
    if i == 57600 { mix.trigger(.impact) }
    if i == 62400 { s.level = 0 }
    let sample = mix.sample(s,volume:0.8)
    peak = max(peak,max(abs(sample.x),abs(sample.y)))
    if i<62400 { energy += length_squared(sample) }
    if i>=81600 { tail += length_squared(sample) }
    var frame = SIMD2(Int16(sample.x*32767),Int16(sample.y*32767))
    withUnsafeBytes(of:&frame) { output.append(contentsOf:$0) }
   }
   print(venue, "peak",peak,"active RMS",sqrt(energy/124800),"tail after 400 ms RMS",sqrt(tail/124800))
  }
  try output.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
 }
}
