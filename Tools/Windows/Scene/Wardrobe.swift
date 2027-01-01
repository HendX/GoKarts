@testable import Apex
import RacingCore
import Foundation

extension Export {
    // Find the common garment and helmet boundaries from real production mesh
    // differences. No hard-coded vertex indices. Reject overlapping components.
    static func wardrobe(_ root:URL,course:Course,drive:Drive) throws {
        let center = course.lap.pose(at:0).point
        var stage = course.studioStage.vertices
        for i in stage.indices {
            stage[i].position.x -= center.x
            stage[i].position.y -= center.y
        }
        try stage.withUnsafeBytes { try Data($0).write(to:root.appendingPathComponent("studio.ekp"),options:.atomic) }
        let kits = TeamKit.allCases
        let looks = kits.map { $0.applying(to:DriverLook()) }
        let names = kits.map(\.rawValue)
        let manifest = looks.enumerated().map { i,look in
            [names[i],look.wrap!.rawValue.capitalized,look.shell!.rawValue,look.graphic!.rawValue,
             look.tailoring!.rawValue,look.gloveDesign!.rawValue]
        }
        try JSONEncoder().encode(manifest).write(to:root.appendingPathComponent("garage.json"))
        func chip(_ colour:ClubColour) -> UInt32 {
            let c = colour.paint*255
            return 0xff000000 | UInt32(c.x) | (UInt32(c.y)<<8) | (UInt32(c.z)<<16)
        }
        let swatches = looks.map { [chip($0.body),chip($0.secondary!),chip($0.pin!)] }
        try JSONEncoder().encode(swatches).write(to:root.appendingPathComponent("swatches.json"))
        var files = Array(repeating:Data(),count:looks.count*3)
        for camera in [Camera.driver,.chase] {
            for step in -2...2 {
                func render(_ body:Int,_ driver:Int,_ head:Int) -> Data {
                    var look = looks[body]
                    let suit = looks[driver], helmet = looks[head]
                    look.suit = suit.suit
                    look.suitTrim = suit.suitTrim
                    look.tailoring = suit.tailoring
                    look.gloves = suit.gloves
                    look.gloveDesign = suit.gloveDesign
                    look.binding = suit.binding
                    look.helmet = helmet.helmet
                    look.stripe = helmet.stripe
                    look.graphic = helmet.graphic
                    look.shell = helmet.shell
                    look.visor = helmet.visor
                    let vertices = sample(course,drive,camera,step,look)
                    return vertices.withUnsafeBytes { Data($0) }
                }
                let bodies = looks.indices.map { render($0,0,0) }
                let suits = looks.indices.map { render(0,$0,0) }
                let heads = looks.indices.map { render(0,0,$0) }
                let stride = 48*3
                func prefix(_ samples:[Data],reversed:Bool = false) -> Int {
                    let base = samples[0]
                    var count = base.count
                    for sample in samples.dropFirst() {
                        count = min(count,sample.count)
                        sample.withUnsafeBytes { (a:UnsafeRawBufferPointer) in
                            base.withUnsafeBytes { (b:UnsafeRawBufferPointer) in
                                for i in Swift.stride(from:0,to:count,by:stride) {
                                    let j = reversed ? sample.count-i-stride : i
                                    let k = reversed ? base.count-i-stride : i
                                    if memcmp(a.baseAddress!+j,b.baseAddress!+k,stride) != 0 { count = i; break }
                                }
                            }
                        }
                    }
                    return count
                }
                let base = bodies[0].count
                let begin = prefix(suits), tail = prefix(suits,reversed:true)
                let helmet = prefix(heads)
                precondition(begin+tail <= base && helmet >= base-tail)
                for i in looks.indices {
                    let boundary = bodies[i].count-(base-begin)
                    let shell = bodies[i].prefix(boundary)
                    let garment = suits[i][begin..<(suits[i].count-tail)]
                    let cap = heads[i].suffix(from:helmet)
                    // Keep the painted rear braces with the bodywork.
                    let brace = bodies[i][(bodies[i].count-tail)..<(bodies[i].count-base+helmet)]
                    let sections = [Data(shell)+brace,Data(garment),Data(cap)]
                    let rebuilt = Data(shell)+garment+brace+cap
                    guard rebuilt == render(i,i,i) else {
                        throw NSError(domain:"Garage component mismatch / "+names[i],code:step)
                    }
                    for (part,data) in sections.enumerated() {
                        let file = i*3+part
                        withUnsafeBytes(of:UInt32(data.count/48)) { files[file].append(contentsOf:$0) }
                        files[file].append(data)
                    }
                }
            }
        }
        for (i,data) in files.enumerated() {
            try data.write(to:root.appendingPathComponent(names[i/3]+"-\(i%3).ekp"),options:.atomic)
        }
    }
}
