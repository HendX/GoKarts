import Metal
import simd

/// Preserve triangle order (especially for coplanar decals). Contiguous blocks
/// are rejected only when the whole box lies beyond a single clip plane.
struct RenderVisibility {
    struct Block {
        let center, radius: Q
        let range: Range<Int>
        func outside(_ plane: Q) -> Bool {
            dot(center,plane)+dot(radius,abs(plane)) < -0.02
        }
    }
    private let blocks: [Block]

    init(_ mesh: Mesh) {
        let count = mesh.vertices.count
        let strideSize = 3*384
        blocks = stride(from:0,to:count,by:strideSize).map { start in
            let range = start..<min(count,start+strideSize)
            var lo = P(repeating:.infinity), hi = -lo
            for v in mesh.vertices[range] {
                let p = P(v.position.x,v.position.y,v.position.z)
                lo = simd_min(lo,p)
                hi = simd_max(hi,p)
            }
            return Block(center:Q((lo+hi)*0.5,1),radius:Q((hi-lo)*0.5,0),range:range)
        }
    }

    static func cameraPlanes(_ frame: Frame, mirror: Q? = nil) -> [Q] {
        let eye = Q(frame.eye.x,frame.eye.y,frame.eye.z,1)
        func axis(_ v: Q) -> Q {
            let a = Q(v.x,v.y,v.z,0)
            var plane = Q(v.x,v.y,v.z,-dot(a,eye))
            if let mirror { plane -= 2*dot(a,mirror)*mirror }
            return plane
        }
        // One percent guard covers subpixel jitter at the edges.
        let z = axis(frame.ahead)*1.01
        let x = axis(frame.right)*(frame.eye.w/frame.right.w)
        let y = axis(frame.above)*frame.eye.w
        return [z,z+x,z-x,z+y,z-y]
    }
    static func lightPlanes(_ s: TrackShadow) -> [Q] {
        let edge = Q(0,0,0,1)
        return [edge+s.horizontal,edge-s.horizontal,edge+s.vertical,edge-s.vertical,s.depth,edge-s.depth]
    }

    func visible(_ planes: [Q]) -> [Range<Int>] {
        var spans = [Range<Int>]()
        for block in blocks where !planes.contains(where:block.outside) {
            // A few extra triangles are cheaper than another draw.
            if let last = spans.last, block.range.lowerBound-last.upperBound<=2304 {
                spans[spans.count-1] = last.lowerBound..<block.range.upperBound
            } else { spans.append(block.range) }
        }
        return spans
    }
}

/// Record timestamps once Metal has completed. The render thread never waits
/// on a GPU sample or updates the SwiftUI hierarchy to publish a measurement.
final class RenderTelemetry: @unchecked Sendable {
    static let shared = RenderTelemetry()
    private let lock = NSLock()
    private var samples = [Double]()
    private var label = ""
    func record(_ elapsed: Double, mode: String) {
        guard elapsed>0 else { return }
        lock.lock()
        defer { lock.unlock() }
        if label != mode { samples.removeAll(keepingCapacity:true); label = mode }
        if samples.count>=120 { samples.removeFirst() }
        samples.append(elapsed*1000)
    }
    var report: String {
        lock.lock()
        defer { lock.unlock() }
        guard !samples.isEmpty else { return "Metal · no driving frames measured" }
        let sorted = samples.sorted(), n = sorted.count
        return label+String(format:" · GPU median %.2f ms · p95 %.2f ms (%d frames)",sorted[n/2],sorted[Int(ceil(Double(n)*0.95))-1],n)
    }
}
