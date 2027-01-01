import Foundation
@main enum CoreSmoke {
    struct Failure: Error { let description:String; init(_ message:String){description=message} }
    static func report(_ s:String) { print(s) }
    static func main() throws {
        let g = Weekend()
        g.act(.down); g.act(.confirm); g.act(.up); g.act(.up); g.act(.up); g.act(.left); g.act(.down); g.act(.confirm)
        precondition(g.run.mapCars.count==7)
        let o = try Overlay(URL(fileURLWithPath:CommandLine.arguments[1]).appendingPathComponent("interface.bin"),track:g.course.lap.track)
        let clock = ProcessInfo.processInfo
        var sim=0.0,blend=0.0,sound=0.0
        var pcm = [Int16](repeating:0,count:1600), checksum = 0
        for i in 0..<600 {
            let t = clock.systemUptime
            g.advance(1/60,i<180 ? Controls():pilot(g.run.drive),digital:false)
            let a = clock.systemUptime
            o.draw(g,pad:true)
            let b = clock.systemUptime
            g.mix(&pcm)
            let c = clock.systemUptime
            checksum += Int(o.pixels[(i*1249)%o.pixels.count])+Int(pcm[3])
            sim += a-t; blend += b-a; sound += c-b
        }
        print("600 frames of 8-kart start, Swift -O host, ms/frame simulation",sim/0.6,"overlay",blend/0.6,"800 stereo samples",sound/0.6,"checksum",checksum)
    }
}
