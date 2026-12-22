import Foundation
import simd

/// Baked by Tools/BakeHireKart.py from ScadBox's millimetre OBJ and MTL.
enum BakedMesh {
    static func load(_ name: String, directory: String? = nil) -> [Vertex]? {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        guard let url = bundle.url(forResource:name,withExtension:"mesh",subdirectory:directory),
              let data = try? Data(contentsOf:url,options:.mappedIfSafe) else { return nil }
        return decode(data)
    }

    static func decode(_ data: Data) -> [Vertex]? {
        guard data.count >= 12, data.prefix(4).elementsEqual("AKM1".utf8) else { return nil }
        return data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> [Vertex]? in
            func number<T: FixedWidthInteger>(_ offset: Int, _ type: T.Type) -> T {
                T(littleEndian:bytes.loadUnaligned(fromByteOffset:offset,as:type))
            }
            let count = Int(number(4,UInt32.self)), indices = Int(number(8,UInt32.self))
            let firstIndex = 12 + count*13
            guard (1...65536).contains(count), indices >= 3, indices.isMultiple(of:3),
                  firstIndex+indices*2 == bytes.count else { return nil }
            var points = [Vertex]()
            points.reserveCapacity(count)
            for i in 0..<count {
                let base = 12+i*13
                func axis(_ j: Int) -> Float { Float(number(base+2*j,Int16.self))/10000 }
                func normal(_ j: Int) -> Float { Float(Int8(bitPattern:bytes[base+6+j]))/127 }
                func channel(_ j: Int) -> Float { Float(bytes[base+9+j])/255 }
                points.append(Vertex(position:Q(axis(0),axis(1),axis(2),1),
                                     color:Q(channel(0),channel(1),channel(2),0),
                                     normal:Q(normal(0),normal(1),normal(2),channel(3))))
            }
            var triangles = [Vertex]()
            triangles.reserveCapacity(indices)
            for i in 0..<indices {
                let index = Int(number(firstIndex+i*2,UInt16.self))
                guard index < count else { return nil }
                triangles.append(points[index])
            }
            return triangles
        }
    }

}

enum HireKartAsset {
    static let vertices = BakedMesh.load("HireKart")
    static let useOriginalForReview = CommandLine.arguments.contains("--port-elliot-kart-review")
                                   && CommandLine.arguments.contains("--original-body")
}
