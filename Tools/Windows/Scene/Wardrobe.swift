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
        func chip(_ paint:P) -> UInt32 {
            let c = paint*255
            return 0xff000000 | UInt32(c.x) | (UInt32(c.y)<<8) | (UInt32(c.z)<<16)
        }
        let swatches = looks.map { [chip($0.body.paint),chip($0.secondary!.paint),chip($0.pin!.paint)] }
        try JSONEncoder().encode(swatches).write(to:root.appendingPathComponent("swatches.json"))
        // Derive actual vertex colours from the production renderer, including
        // highlights and shadows. Never recolour by matching an RGB value.
        let colours = ClubColour.allCases.filter { $0.unlocked(0,owned:false) }
        let channels = [(0,0),(9,0),(10,0),(4,2),(5,2),(6,1),(15,1),(7,1),(13,2),(21,1),(12,0)]
        // Preserve the original channel indices. A lens or wheel marker has
        // its own colour vocabulary, independent of the unlockable paints.
        func value(_ look:DriverLook,_ flow:StudioFlow) -> String {
            switch flow.part {
            case 13,21,12: return flow.item(look)
            default: return look[keyPath:flow.channel].rawValue
            }
        }
        func set(_ choice:String,_ flow:StudioFlow,_ look:inout DriverLook) {
            switch flow.part {
            case 12: look.board = NumberBoard(rawValue:choice)!
            case 13: look.visor = VisorTint(rawValue:choice)!
            case 21: look.binding = WheelBinding(rawValue:choice)!
            default: look[keyPath:flow.channel] = ClubColour(rawValue:choice)!
            }
        }
        var paints = PaintCatalogue(colours:colours.map(\.rawValue), chips:colours.map { chip($0.paint) },
            regions:channels.map { id,part in
                var flow = StudioFlow(draft:looks[0])
                flow.part = id
                let palette: PaintCatalogue.Palette?
                switch id {
                case 12: palette = .init(names:NumberBoard.allCases.map(\.rawValue),chips:NumberBoard.allCases.map { chip($0.base) })
                case 13: palette = .init(names:VisorTint.allCases.map(\.rawValue),chips:VisorTint.allCases.map { chip($0.lens) })
                case 21: palette = .init(names:WheelBinding.allCases.map(\.rawValue),chips:WheelBinding.allCases.map { chip($0.ink) })
                default: palette = nil
                }
                return .init(id:String(id),name:StudioFlow.parts[id],part:part,cockpit:flow.cockpit,
                    defaults:looks.map { value($0,flow) },palette:palette)
            })
        var patches = [String:[UInt32]]()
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
                    // Recompose a multi-region edit using the same code as the
                    // runtime, including the mixed ink on Prism and rear braces.
                    var check = sections
                    var edited = looks[i]
                    for (region,(id,part)) in channels.enumerated() {
                        var flow = StudioFlow(draft:looks[i])
                        flow.part = id
                        let file = i*3+part
                        let original = value(looks[i],flow)
                        let choices = paints.regions[region].palette?.names ?? paints.colours
                        let testColour = choices.first { $0 != original }!
                        set(testColour,flow,&edited)
                        for colour in choices where colour != original {
                            var variant = looks[i]
                            set(colour,flow,&variant)
                            let vertices = sample(course,drive,camera,step,variant)
                            let key = paints.key(i,region,colour)
                            let runs = try vertices.withUnsafeBytes { bytes in
                                try paints.diff(rebuilt,bytes,offset:files[file].count+4,
                                    ranges:[0..<boundary,boundary..<(boundary+garment.count),
                                            (rebuilt.count-cap.count)..<rebuilt.count],part:part)
                            }
                            patches[key,default:[]].append(contentsOf:runs)
                            if colour == testColour {
                                var local = runs
                                for j in Swift.stride(from:0,to:local.count,by:5) { local[j] -= UInt32(files[file].count+4) }
                                let sample = local.withUnsafeBytes { Data($0) }
                                paints.runs[key] = 0..<sample.count
                                try paints.apply(key,stream:sample,to:&check[part])
                            }
                        }
                    }
                    let combined = check[0].prefix(boundary)+check[1]+check[0].suffix(brace.count)+check[2]
                    let reference = sample(course,drive,camera,step,edited)
                    try combined.withUnsafeBytes { bytes in
                        guard bytes.count == reference.count*48 else { throw CocoaError(.fileReadCorruptFile) }
                        for j in reference.indices {
                            let delta = bytes.loadUnaligned(fromByteOffset:j*48+16,as:SIMD4<Float>.self)-reference[j].color
                            guard abs(delta.x)<0.00001 && abs(delta.y)<0.00001 && abs(delta.z)<0.00001 && delta.w == 0 else {
                                throw NSError(domain:"Mixed paint mismatch / "+names[i]+" / "+String(describing:delta),code:j)
                            }
                        }
                    }
                    for (part,data) in sections.enumerated() {
                        let file = i*3+part
                        withUnsafeBytes(of:UInt32(data.count/48)) { files[file].append(contentsOf:$0) }
                        files[file].append(data)
                    }
                }
            }
        }
        print("Verified mixed colours on \(looks.count) kits in both cameras at five steering positions")
        var stream = Data()
        for key in patches.keys.sorted() {
            // A renderer-only setting can leave an empty mesh patch. Never
            // publish a selector that cannot change the baked appearance.
            guard patches[key]?.isEmpty == false else { throw NSError(domain:"Empty wardrobe patch "+key,code:1) }
            let start = stream.count
            patches[key]!.withUnsafeBytes { stream.append(contentsOf:$0) }
            paints.runs[key] = start..<stream.count
        }
        try stream.write(to:root.appendingPathComponent("paint-v1.bin"),options:.atomic)
        try JSONEncoder().encode(paints).write(to:root.appendingPathComponent("paint-v1.json"),options:.atomic)
        for (i,data) in files.enumerated() {
            try data.write(to:root.appendingPathComponent(names[i/3]+"-\(i%3).ekp"),options:.atomic)
        }
    }
}

// Portable paint metadata uses byte offsets into each ten-pose EKP stream.
// A run adjusts RGB only. Geometry and material channels stay immutable.
struct PaintCatalogue: Codable {
    struct Palette: Codable {
        let names: [String]
        let chips: [UInt32]
    }
    struct Region: Codable {
        let id: String
        let name: String
        let part: Int
        let cockpit: Bool
        let defaults: [String]
        let palette: Palette?
    }
    let colours: [String]
    let chips: [UInt32]
    let regions: [Region]
    var runs = [String:Range<Int>]()
    func key(_ kit:Int,_ region:Int,_ colour:String) -> String { "\(kit)/\(region)/"+colour }
    func apply(_ key:String, stream:Data, to mesh:inout Data) throws {
        guard let range = runs[key], range.lowerBound >= 0, range.upperBound <= stream.count,
              range.count % 20 == 0 else { throw CocoaError(.fileReadCorruptFile) }
        try stream.withUnsafeBytes { bytes in
            try mesh.withUnsafeMutableBytes { (vertices:UnsafeMutableRawBufferPointer) in
                for i in stride(from:range.lowerBound,to:range.upperBound,by:20) {
                    let offset = Int(bytes.loadUnaligned(fromByteOffset:i,as:UInt32.self))
                    let count = Int(bytes.loadUnaligned(fromByteOffset:i+4,as:UInt32.self))
                    guard count > 0, offset+48*(count-1)+12 <= vertices.count else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    for channel in 0..<3 {
                        let change = bytes.loadUnaligned(fromByteOffset:i+8+channel*4,as:Float.self)
                        for n in 0..<count {
                            let pos = offset+n*48+channel*4
                            let value = vertices.loadUnaligned(fromByteOffset:pos,as:Float.self)
                            vertices.storeBytes(of:value+change,toByteOffset:pos,as:Float.self)
                        }
                    }
                }
            }
        }
    }
}

extension PaintCatalogue {
    func diff(_ base:Data,_ variant:UnsafeRawBufferPointer,offset:Int,ranges:[Range<Int>],part:Int) throws -> [UInt32] {
        guard base.count == variant.count else { throw NSError(domain:"Paint changed topology",code:part) }
        return try base.withUnsafeBytes { (raw:UnsafeRawBufferPointer) in
            var result = [UInt32]()
            let a = raw.baseAddress!, b = variant.baseAddress!
            for pos in stride(from:0,to:raw.count,by:48) {
                if memcmp(a+pos,b+pos,48) == 0 { continue }
                // Bodywork also owns the rear braces following the suit.
                let brace = part == 0 && (ranges[1].upperBound..<ranges[2].lowerBound).contains(pos)
                guard memcmp(a+pos,b+pos,16) == 0, memcmp(a+pos+28,b+pos+28,20) == 0,
                      brace || ranges[part].contains(pos) else {
                    throw NSError(domain:"Paint crosses component at "+String(pos)+" in "+String(describing:ranges),code:part)
                }
                let start = UInt32(offset+pos-(brace ? ranges[1].count : ranges[part].lowerBound)+16)
                // Prism mixes base and contrast in the same facets. Add
                // changes relative to the baked kit so both edits survive.
                let old = (a+pos+16).assumingMemoryBound(to:Float.self)
                let new = (b+pos+16).assumingMemoryBound(to:Float.self)
                let rgb = SIMD3((new[0]-old[0]).bitPattern,(new[1]-old[1]).bitPattern,(new[2]-old[2]).bitPattern)
                let n = result.count
                if n >= 5 && result[n-5]+result[n-4]*48 == start &&
                    result[n-3] == rgb[0] && result[n-2] == rgb[1] && result[n-1] == rgb[2] {
                    result[n-4] += 1
                } else { result += [start,1,rgb[0],rgb[1],rgb[2]] }
            }
            return result
        }
    }
}
