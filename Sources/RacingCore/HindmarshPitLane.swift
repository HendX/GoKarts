import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// The pit lane continues straight at the last left and rejoins on the grid. It has physical
/// edges of its own, but no extra timing gates or lap distance.
public struct HindmarshPitLane {
    public static let halfWidth: Float = 2.35
    public static let speedLimitKmh = 12  // Simulated marshal setting.
    // The diagram fixes the branch direction. Keep the estimated island
    // spacing and depth, but anchor the loop to the scaled T13 approach.
    public static let approach: V = {
        let track = Circuit(.hindmarsh)
        return track.section(track.corners.last!.apex).point
    }()
    public static let entryX = approach.x
    public static let islandX = entryX + 5
    public static let exitX = islandX + 5
    public static let path: [Section] = {
        var path = [Section(point:V(entryX,-4.3),forward:V(0,-1))]
        for i in 0...32 {
            let radial = unit(.pi + Float(i)*(.pi/32))
            path.append(Section(point:V(Self.islandX,-19)+radial*5,forward:left(radial)))
        }
        path.append(Section(point:V(exitX,-4.3),forward:V(0,1)))
        return path
    }()

    /// Inner and outer rails begin at the exact endpoints of the removed main-track faces.
    public let rails: [[V]]
    static let loop = PitLoop(approach:approach,islandX:islandX,exitX:exitX,halfWidth:halfWidth,
                              radius:5,islandY:-19,bottom:-26.5,roadEdge:-2.75,gateFloor:-3.25,
                              exitCeiling:-1.5,mouthFloor:-4.8,mouthCeiling:-0.8)
    public static func opensFace(_ a: V,_ b: V) -> Bool { loop.opensFace(a,b) }

    init(_ track: Circuit) {
        let side: Float = track.isReversed ? 1 : -1
        // Internal vertices occur twice. On the curved approach the
        // leftmost vertex can be inside the cut, leaving a gap in the rail.
        var ends = [Set<V>(),Set<V>()]
        for i in track.road.indices {
            let a = track.barrierPoint(index:i,side:side), b = track.barrierPoint(index:i+1,side:side)
            if let g = Self.loop.gate((a+b)/2) { ends[g].formSymmetricDifference([a,b]) }
        }
        let gates = ends.map { $0.sorted { $0.x < $1.x } }
        rails = ([-1,1] as [Float]).map { side in
            var points = Self.path.map { $0.across(side*Self.halfWidth) }
            if let first = side < 0 ? gates[0].first : gates[0].last { points.insert(first,at:0) }
            if let last = side < 0 ? gates[1].last : gates[1].first { points.append(last) }
            return points
        }
    }

    func contains(_ p: V) -> Bool { Self.loop.contains(p) }
    func nearMouth(_ p: V) -> Bool { Self.loop.nearMouth(p) }
    func gridStation(_ p: V,track: Circuit) -> Float { Self.loop.gridStation(p,track:track) }
}

/// Two parallel branches around a circular island in the timing-line frame.
struct PitLoop: Codable, Equatable, Sendable {
    let approach: V
    let islandX, exitX, halfWidth, radius, islandY, bottom, roadEdge: Float
    let gateFloor, exitCeiling, mouthFloor, mouthCeiling: Float
    var entryX: Float { approach.x }
    func gate(_ p: V) -> Int? {
        // Remove only the outer arc. Its inside counterpart must still
        // protect the tyre island, including when driving in reverse.
        if p.y < approach.y && p.y > gateFloor && p.x < entryX + halfWidth { return 0 }
        if p.y < exitCeiling && p.y > gateFloor && abs(p.x-exitX) < halfWidth { return 1 }
        return nil
    }
    func opensFace(_ a: V,_ b: V) -> Bool { gate((a+b)/2) != nil }

    func contains(_ p: V) -> Bool {
        guard p.y < roadEdge && p.y >= bottom else { return false }
        if p.y >= islandY { return min(abs(p.x-entryX),abs(p.x-exitX)) <= halfWidth+0.12 }
        return abs(distance(p,V(islandX,islandY))-radius) <= halfWidth+0.12
    }
    /// In the two mouths the indexed bumper sweep handles the rail ends.
    /// A continuous station-based road-width clamp would seal the openings.
    func nearMouth(_ p: V) -> Bool {
        guard p.y > mouthFloor else { return false }
        return (p.y < approach.y && abs(p.x-entryX) < halfWidth+1.2)
            || (p.y < mouthCeiling && abs(p.x-exitX) < halfWidth+1.2)
    }
    func gridStation(_ p: V,track: Circuit) -> Float {
        let x = clamp(p.x,entryX,exitX)
        return wrap(track.isReversed ? -x : x,track.length)
    }
}
