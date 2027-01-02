import Foundation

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
