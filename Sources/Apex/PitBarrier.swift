import simd
import RacingCore

/// A module is about 1.6 m long. Fit whole modules between the gate
/// endpoints and split each face again at every collision-rail vertex.
/// Shared mitres close the outside corners without moving the rub strip.
struct PitBarrier {
    struct Face {
        var a, b, start, end: V
        var module: Int
    }
    var faces = [Face]()
    var joints = [(point: V,forward: V)]()

    init(rail: [V], side: Float) {
        var points = [V](), arc = [Float]()
        for p in rail {
            let d = points.last.map { distance($0,p) } ?? 0
            if !points.isEmpty && d < 0.0001 { continue }
            points.append(p)
            arc.append((arc.last ?? 0)+d)
        }
        guard let length = arc.last, length > 0 else { return }
        let count = max(1,Int((length/1.6).rounded()))
        let step = length/Float(count)
        let normals = zip(points,points.dropFirst()).map { left(normalize($1-$0))*side }
        func mitre(_ i: Int) -> V {
            let a = normals[max(0,i-1)], b = normals[min(i,normals.count-1)]
            return (a+b)/max(1+dot(a,b),1)
        }
        var module = 0
        for i in normals.indices {
            var a = points[i], start = mitre(i)
            let end = mitre(i+1)
            while module+1 < count && Float(module+1)*step <= arc[i+1]+0.0001 {
                let t = clamp((Float(module+1)*step-arc[i])/(arc[i+1]-arc[i]))
                let b = points[i]+(points[i+1]-points[i])*t
                let n = mitre(i)+(end-mitre(i))*t
                faces.append(Face(a:a,b:b,start:start,end:n,module:module))
                joints.append((point:b,forward:normalize(n)))
                module += 1
                a = b
                start = n
            }
            if a != points[i+1] {
                faces.append(Face(a:a,b:points[i+1],start:start,end:end,module:module))
            }
        }
    }

    static func panels(_ lane: CircuitPitLane) -> [PitBarrier] {
        lane.rails.enumerated().map { PitBarrier(rail:$0.element,side:$0.offset == 0 ? -1 : 1) }
    }
}
