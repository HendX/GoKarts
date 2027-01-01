import Foundation

struct Vertex {
    var position, color: SIMD4<Float>
    var normal = SIMD4<Float>.zero
}

/// AKM1 is little-endian with 13-byte records, independent of host SIMD alignment.
/// Keep the original draw order for indexed renderers. The Apple scene builder
/// expands the same indices when composing its triangle batches.
struct IndexedMesh {
    let vertices: [Vertex]
    let indices: [UInt16]

    static func decode(_ data: Data) -> IndexedMesh? {
        guard data.count >= 12, data.prefix(4).elementsEqual("AKM1".utf8) else { return nil }
        return data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> IndexedMesh? in
            func number<T: FixedWidthInteger>(_ offset: Int, _ type: T.Type) -> T {
                T(littleEndian:bytes.loadUnaligned(fromByteOffset:offset,as:type))
            }
            let count = number(4,UInt32.self), indices = number(8,UInt32.self)
            guard (1...65536).contains(count), indices >= 3, indices.isMultiple(of:3),
                  12 + UInt64(count)*13 + UInt64(indices)*2 == UInt64(bytes.count) else { return nil }
            let firstIndex = 12 + Int(count)*13
            var points = [Vertex]()
            points.reserveCapacity(Int(count))
            for i in 0..<Int(count) {
                let base = 12+i*13
                func axis(_ j: Int) -> Float { Float(number(base+2*j,Int16.self))/10000 }
                func normal(_ j: Int) -> Float { Float(Int8(bitPattern:bytes[base+6+j]))/127 }
                func channel(_ j: Int) -> Float { Float(bytes[base+9+j])/255 }
                points.append(Vertex(position:SIMD4(axis(0),axis(1),axis(2),1),
                                     color:SIMD4(channel(0),channel(1),channel(2),0),
                                     normal:SIMD4(normal(0),normal(1),normal(2),channel(3))))
            }
            var order = [UInt16]()
            order.reserveCapacity(Int(indices))
            for i in 0..<Int(indices) {
                let index = number(firstIndex+i*2,UInt16.self)
                guard Int(index) < points.count else { return nil }
                order.append(index)
            }
            return IndexedMesh(vertices:points,indices:order)
        }
    }
}
