import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// The service loop joins the same straight at two gates. It has physical
/// edges of its own, but no extra timing gates or lap distance.
public struct HindmarshPitLane {
    public static let halfWidth: Float = 2.35
    public static let speedLimitKmh = 12  // Simulated marshal setting.
    public static let path: [Section] = {
        var path = [Section(point:V(-32,-4.3),forward:V(0,-1))]
        for i in 0...32 {
            let radial = unit(.pi + Float(i)*(.pi/32))
            path.append(Section(point:V(-27,-19)+radial*5,forward:left(radial)))
        }
        path.append(Section(point:V(-22,-4.3),forward:V(0,1)))
        return path
    }()

    /// Inner and outer rails begin at the exact endpoints of the removed main-track faces.
    public let rails: [[V]]
    private static func gate(_ p: V) -> Int? {
        guard p.y < -1.5 && p.y > -3.25 else { return nil }
        if abs(p.x+32) < halfWidth { return 0 }
        if abs(p.x+22) < halfWidth { return 1 }
        return nil
    }
    public static func opensFace(_ a: V,_ b: V) -> Bool { gate((a+b)/2) != nil }

    init(_ track: Circuit) {
        let side: Float = track.isReversed ? 1 : -1
        var ends = [[V](),[V]()]
        for i in track.road.indices {
            let a = track.barrierPoint(index:i,side:side), b = track.barrierPoint(index:i+1,side:side)
            if let g = Self.gate((a+b)/2) { ends[g].append(contentsOf:[a,b]) }
        }
        let gates = ends.map { $0.sorted { $0.x < $1.x } }
        rails = ([-1,1] as [Float]).map { side in
            var points = Self.path.map { $0.across(side*Self.halfWidth) }
            if let first = side < 0 ? gates[0].first : gates[0].last { points.insert(first,at:0) }
            if let last = side < 0 ? gates[1].last : gates[1].first { points.append(last) }
            return points
        }
    }

    func contains(_ p: V) -> Bool {
        guard p.y < -2.75 && p.y >= -26.5 else { return false }
        if p.y >= -19 { return min(abs(p.x+32),abs(p.x+22)) <= Self.halfWidth+0.12 }
        return abs(distance(p,V(-27,-19))-5) <= Self.halfWidth+0.12
    }
    /// In the two mouths the indexed bumper sweep handles the rail ends.
    /// A continuous station-based road-width clamp would seal the openings.
    func nearMouth(_ p: V) -> Bool {
        p.y < -0.8 && p.y > -4.8 && min(abs(p.x+32),abs(p.x+22)) < Self.halfWidth+1.2
    }
    func gridStation(_ p: V,track: Circuit) -> Float {
        let x = clamp(p.x,-32,-22)
        return wrap(track.isReversed ? -x : x,track.length)
    }
}
