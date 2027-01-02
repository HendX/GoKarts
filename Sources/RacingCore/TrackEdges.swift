#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif
import Foundation

/// Index the actual barrier faces in world space. Adjacent branches and the
/// two sides of a hairpin can share a cell even when far apart in lap distance.
struct TrackEdges {
    struct Segment {
        let start, tangent: V
        let elevation: Float
        let metres: Float
        init?(_ a: V,_ b: V, elevation: Float = 0) {
            self.elevation = elevation
            metres = distance(a,b)
            guard metres > 0.0001 else { return nil }
            start = a
            tangent = (b-a)/metres
        }
        func closest(to p: V) -> V { start+tangent*clamp(dot(p-start,tangent),0,metres) }
    }
    struct Hit {
        let inward: V
        let depth: Float
    }
    private var walls = [SIMD2<Int>: [Segment]]()
    private var paving = [SIMD2<Int>: [(Segment,Float)]]()
    private static func cell(_ p: V) -> SIMD2<Int> { SIMD2(Int(floor(p.x/8)),Int(floor(p.y/8))) }
    private static func cells(_ a: V,_ b: V, padding: Float, _ visit: (SIMD2<Int>)->Void) {
        let start = cell(simd_min(a,b)-padding), end = cell(simd_max(a,b)+padding)
        for x in start.x...end.x { for y in start.y...end.y { visit(SIMD2(x,y)) } }
    }

    let pitLane: CircuitPitLane?

    init(_ track: Circuit) {
        // The Port Melbourne guide identifies a bridge but neither connection.
        // Keep the racing line closed to the synthetic flat service road.
        pitLane = track.grandPrix == nil && track.venue != .auscarts && track.deckRoute != .driftCity && track.deckRoute?.isPowerPlay != true && track.worldCircuit?.isVictorianPlan != true && track.worldCircuit?.isMoorePark != true && track.worldCircuit != .oxley && track.worldCircuit != .kingston && track.worldCircuit != .powerKart && track.worldCircuit != .ozEkarts ? CircuitPitLane(track) : nil
        for i in track.road.indices {
            let j = track.index(i+1)
            if distance(track.road[i].point,track.road[j].point) > 4*track.step { continue }
            for side: Float in [-1,1] where track.hasBarrier(index:i,side:side) {
                let a = track.barrierPoint(index:i,side:side), b = track.barrierPoint(index:j,side:side)
                if pitLane?.opensFace(a,b,track:track,station:track.station(i)) == true { continue }
                let z = track.deckRoute == nil ? 0 : track.height(at:a,station:track.station(i))
                guard let segment = Segment(a,b,elevation:z) else { continue }
                // Covers a Formula car footprint and one 120 Hz integration step.
                Self.cells(a,b,padding:4) { walls[$0,default:[]].append(segment) }
            }
        }
        if let pitLane {
            func obstacle(_ rim: [V]) {
                for i in rim.indices {
                    let a = rim[i], b = rim[(i+1)%rim.count]
                    if let segment = Segment(a,b) {
                        Self.cells(a,b,padding:4) { walls[$0,default:[]].append(segment) }
                    }
                }
            }
            let obstacles = track.installation?.frame.pit.obstacles ?? track.pitObstacles(pitLane)
            for rim in obstacles { obstacle(rim) }
        }
        let tyreWalls = track.worldCircuit == .nuriootpa ? track.siteFrame.map { frame in RobinsonPark.tyreWalls.map { $0.map(frame.point) } } ?? [] : []
        for rail in (pitLane?.rails ?? []) + tyreWalls {
            for (a,b) in zip(rail,rail.dropFirst()) {
                let height = track.deckRoute == nil ? 0 : track.height(at:a,station:pitLane?.gridStation(a,track:track) ?? 0)
                guard let segment = Segment(a,b,elevation:height) else { continue }
                Self.cells(a,b,padding:4) { walls[$0,default:[]].append(segment) }
            }
        }
        if let pitLane {
            for branch in pitLane.branches {
                for (a,b) in zip(branch,branch.dropFirst()) {
                    guard let segment = Segment(a.point,b.point) else { continue }
                    let width = pitLane.halfWidth
                    Self.cells(a.point,b.point,padding:width+0.2) { paving[$0,default:[]].append((segment,width)) }
                }
            }
        }
        if let site = track.siteFrame, let layout = track.kartLayout {
            let lane = track.installation?.site.serviceRoad ?? layout.pitRoad
            let width = track.installation?.frame.pit.width ?? layout.pitHalfWidth
            let roads = track.venueRoads.map { ($0,track.width*0.49) } + [(lane,width)]
            for (road,width) in roads {
                for (p,q) in zip(road,road.dropFirst()) {
                    let a = site.point(p), b = site.point(q)
                    guard let segment = Segment(a,b) else { continue }
                    Self.cells(a,b,padding:width+0.2) { paving[$0,default:[]].append((segment,width)) }
                }
            }
        }
    }
    func onPavement(_ point: V) -> Bool {
        paving[Self.cell(point)]?.contains { segment,width in
            distance_squared(point,segment.closest(to:point)) <= width*width
        } ?? false
    }

    // Sweep the rounded bumper endpoints. A face crossing is resolved on
    // the side where the bumper began, including a complete crossing in one step.
    func hit(from old: V,to new: V, before: V, after: V, radius: Float, halfLength: Float, elevation: Float = 0) -> Hit? {
        guard let nearby = walls[Self.cell(old)] else { return nil }
        var best: Hit?
        for offset in [halfLength-radius,0,radius-halfLength] {
            let a = old+before*offset, b = new+after*offset
            for wall in nearby where abs(wall.elevation-elevation) < 1.25 {
                let foot = wall.closest(to:b)
                let gap = b-foot, squared = length_squared(gap)
                let normal = left(wall.tangent), side: Float = dot(a-wall.start,normal) >= 0 ? 1 : -1
                let inward = normal*side
                let signed = dot(b-wall.start,inward)
                var depth: Float, direction: V
                if signed <= 0 {
                    let previous = dot(a-wall.start,inward)
                    let crossing = a+(b-a)*(previous/max(0.00001,previous-signed))
                    let u = dot(crossing-wall.start,wall.tangent)
                    guard u >= 0 && u <= wall.metres else { continue }
                    depth = radius-signed; direction = inward
                } else {
                    guard squared < radius*radius else { continue }
                    let d = sqrt(squared)
                    depth = radius-d; direction = d > 0.00001 ? gap/d : inward
                }
                if depth > best?.depth ?? 0 { best = Hit(inward:direction,depth:depth) }
            }
        }
        return best
    }
}

extension Circuit {
    func pitObstacles(_ pitLane: CircuitPitLane) -> [[V]] {
        guard worldCircuit == .portElliot, let site = siteFrame else { return [] }
        var result = [[V]]()
        for pixel in PortElliot.lightPoles {
            let centre = site.point(pixel)
            result.append((0..<12).map { centre+unit(Float($0) * .pi/6)*PortElliot.poleGuardRadius })
        }
        for kart in PortElliot.stagedKarts(in:pitLane,site:site) {
            let front = kart.forward*0.88, side = left(kart.forward)*0.60
            result.append([kart.point+front+side,kart.point+front-side,kart.point-front-side,kart.point-front+side])
        }
        return result
    }
}
