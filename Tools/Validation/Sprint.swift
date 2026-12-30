import Foundation
import RacingCore
import simd

/// Independent dry speed-envelope experiment on the existing Nuriootpa
/// guide. Use measured path distances, not centreline station differences.
/// No traction sharing, slope, skid loss, safety margin or driver lag. The
/// results are intentionally optimistic sensitivities, not class predictions.
@main struct SprintReport {
    struct Segment {
        let metres, curvature: Float
    }

    static func guide(_ lap: Lap) -> [Segment] {
        let t = lap.track, p = lap.samples.map(\.point)
        return p.indices.map { i in
            let a = p[i]-p[t.index(i-3)], b = p[t.index(i+3)]-p[i]
            let k = 2*abs(dot(left(normalize(a)),normalize(b)))/length(a+b)
            return Segment(metres:distance(p[i],p[t.index(i+1)]),curvature:k)
        }
    }

    static func time(_ edges: [Segment], _ speeds: [Float]) -> Float {
        edges.indices.reduce(0) { sum,i in
            sum+2*edges[i].metres/(speeds[i]+speeds[(i+1)%speeds.count])
        }
    }

    static func envelope(_ t: Circuit, _ edges: [Segment], _ caps: [Float]) -> [Float] {
        var v = caps
        // The stripe is an ordinary edge. Repeat both monotone passes
        // until the whole loop, including that edge, is consistent.
        for _ in 0..<64 {
            let before = v
            for i in edges.indices.reversed() {
                let j = (i+1)%v.count
                let b = Vehicle.two.braking(v[j])*t.grip
                v[i] = min(v[i],sqrt(v[j]*v[j]+2*b*edges[i].metres))
            }
            for i in edges.indices {
                let j = (i+1)%v.count
                let a = t.power(.two,at:v[i])
                v[j] = min(v[j],sqrt(v[i]*v[i]+2*a*edges[i].metres))
            }
            if v == before { return v }
        }
        preconditionFailure("Cyclic speed envelope did not converge")
    }

    static func main() {
        let reference: Float = 23.244 // supplied TaG 125 Light race lap
        print("rearTeeth,guideMetres,guideTime,capKmh,lateralG,instantTime,driveBrakeTime,lowKmh,highKmh,deltaToRace")
        for teeth in [-6,0,6] {
            var t = Circuit(world:.nuriootpa)
            t.kartSetup.rearTeethChange = teeth
            let lap = Lap(t,.two), edges = guide(lap)
            let distance = edges.reduce(Float(0)) { $0+$1.metres }
            let cap = t.speedLimit(.two)
            var last: Float = .infinity
            for g: Float in [Vehicle.two.lateral(0)*t.grip/9.81,1.75,2,2.5,3,4] {
                let caps = edges.map { min(cap,sqrt(g*9.81/max(0.00001,$0.curvature))) }
                let v = envelope(t,edges,caps)
                let instant = time(edges,caps), seconds = time(edges,v)
                precondition(v.allSatisfy { $0 > 0 && $0 <= cap })
                precondition(seconds >= instant && seconds <= last+0.001)
                last = seconds
                print("\(t.sprintRearTeeth),\(distance),\(lap.duration),\(cap*3.6),\(g),\(instant),\(seconds),\(v.min()!*3.6),\(v.max()!*3.6),\(seconds-reference)")
            }
        }
    }
}
