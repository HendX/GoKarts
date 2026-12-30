import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

extension WorldCircuit {
    // Heights are relative design estimates at selected corners. Only the
    // total relief at Sakhir and Wackersdorf has an external reference.
    func estimatedTerrain(for track: Circuit) -> TerrainGrid? {
        let anchors: [(turn: Int, metres: Float)]
        let relief: Float
        switch self {
        case .ozEkarts: return nil // Gradient confirmed, station and rise unknown.
        case .kartmania: return banking(for:track)
        case .bahrain:
            relief = 4.8
            anchors = [(0,1.5),(1,2.1),(3,3.0),(5,4.8),(6,2.2),(7,0.1),(8,0),(9,2.6),(10,4.4),(11,2),(12,0.4),(13,0.5),(14,1.4)]
        case .wackersdorf:
            relief = 5
            anchors = [(0,1.4),(2,1.1),(4,0),(7,1.5),(9,2.8),(12,3.3),(14,2.5),(15,3.3),(16,5),(18,2)]
        case .granja:
            relief = 6
            anchors = [(0,4.7),(1,4.1),(2,2.3),(3,0.6),(5,0),(7,2.6),(9,1.5),(11,3.7),(14,6),(15,5.3)]
        case .leMans:
            relief = 1.4
            anchors = [(0,0.5),(2,0.2),(5,0),(8,0.6),(12,1.4),(15,1.1),(18,0.6)]
        default: return nil
        }
        let controls = anchors.map { anchor in
            (track.section(anchor.turn == 0 ? 0 : track.corners[anchor.turn-1].apex).point-track.mapCenter,anchor.metres)
        }
        let side = 65, spacing = (max(track.mapSpan.x,track.mapSpan.y)+44)/Float(side-1)
        var heights = [Float]()
        for y in -32...32 {
            for x in -32...32 {
                let point = V(Float(x),Float(y))*spacing
                var sum: Float = 0, weight: Float = 0
                for (position,height) in controls {
                    let squared = distance_squared(point,position)+90
                    let w = 1/(squared*squared)
                    sum += w*height
                    weight += w
                }
                heights.append(sum/weight)
            }
        }
        guard let field = TerrainGrid(side:side,spacing:spacing,heights:heights) else { return nil }
        let profile = track.road.map { field.height($0.point-track.mapCenter) }
        let range = (profile.max() ?? 0)-(profile.min() ?? 0)
        guard range > 0 else { return nil }
        return TerrainGrid(side:side,spacing:spacing,heights:heights.map { $0*relief/range })
    }
}

extension WorldCircuit {
    /// Single positive-camber bend. Location and 8% design crossfall are
    /// estimates. Store it in the same field used by tyres, walls and camera.
    private func banking(for track: Circuit) -> TerrainGrid? {
        guard let turn = track.corners.first else { return nil }
        let mid = track.section(turn.apex)
        let centre = mid.across(turn.sign*turn.radius)
        let axis = normalize(mid.point-centre)
        let halfAngle = (turn.end-turn.start)/(2*turn.radius)
        let count = 100, pitch = (max(track.mapSpan.x,track.mapSpan.y)+36)/Float(count)
        let half = track.width/2
        var field = [Float]()
        func ease(_ u:Float) -> Float { let t = clamp(u); return t*t*(3-2*t) }
        for j in -50...50 {
            for i in -50...50 {
                let d = track.mapCenter+pitch*V(Float(i),Float(j))-centre
                let cross = length(d)-turn.radius
                let angle = abs(atan2(dot(d,left(axis)),dot(d,axis)))
                let apron = ease((half+11-abs(cross))/8)
                let transition = ease(1+(halfAngle-angle)*turn.radius/14)
                field.append((cross+half)*0.08*apron*transition)
            }
        }
        return TerrainGrid(side:count+1,spacing:pitch,heights:field)
    }
}
