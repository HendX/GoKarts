import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

extension TrackDocument {
    /// Local coordinate inputs shared by all layouts. Terrain is stored once,
    /// in its original grid units. Only its registration changes by layout.
    public struct Site: Codable, Equatable, Sendable {
        let ground: TerrainGrid?
        let roads: [[V]]
        let serviceRoad: [V]
        var scenery: Scenery?
    }

    public struct RouteMarkings: Codable, Equatable, Sendable {
        public var tint: Int
        public var closures: [SIMD4<Float>]
    }

    public struct Infrastructure: Codable, Equatable, Sendable {
        let kerbWidth, rippleLift: Float
        public let wallOffset: Float
        let forward: Frame
        // A different plan frame is only necessary when the source survey
        // rotates with the direction of travel.
        let rotated: Frame?
        let reverseGrid: [GridBox]
        let reverseFaces: [UInt8]
        public var route: RouteMarkings?
        public var split: SplitAccess?
        public var compact: CompactDeck?
        public var fixtures: HallFixtures?
        public var formula: FormulaFacilities?
    }

    public struct Frame: Codable, Equatable, Sendable {
        let center, span: V
        let scale: Float
        let plan: KartSiteFrame?
        let terrainOrigin, east: V
        let terrainScale: Float
        let overpasses: [Float]
        let kerbs, faces: [UInt8]
        let grid: [GridBox]
        let pit: Lane?
    }

    /// Preserve independent source paths. Resample only the arrival branch
    /// after direction selection, just as for the original mapped circuits.
    public struct SplitAccess: Codable, Equatable, Sendable {
        public var arrival, departure: [V]
        public var halfWidth: Float = 1.85
        public var stopOffset: Float = 1.45

        // Stored in forward site coordinates. The return becomes the exit
        // when reversed. Studio edits the same anchors the lane builder uses.
        public subscript(returning returning: Bool, reversed reverse: Bool) -> [V] {
            get {
                let points = returning != reverse ? arrival : departure
                return reverse ? Array(points.reversed()) : points
            }
            set {
                let points = reverse ? Array(newValue.reversed()) : newValue
                if returning != reverse { arrival = points } else { departure = points }
            }
        }
    }

    public struct Lane: Codable, Equatable, Sendable {
        let width: Float
        let path: [Section]
        let rails: [[V]]
        let stations: [Float]
        let adjacent: [Section]
        let accessGrid: Section?
        let loop: PitLoop?
        let obstacles: [[V]]
    }

    func checkInfrastructure(_ layout: Layout, _ ribbon: Ribbon) throws {
        // The renderer paints two extra boxes behind the eight race slots.
        let places = schemaVersion == 13 ? 18 : schemaVersion >= 5 ? 10 : 8
        guard let site, let data = layout.infrastructure,
              (data.rotated != nil) == ribbon.rotateReverseFrame, schemaVersion >= 10 || ribbon.reversible || data.compact != nil || data.split != nil,
              data.reverseGrid.count == (ribbon.reversible ? places : 0), data.kerbWidth >= 0, data.kerbWidth <= 3,
              data.wallOffset > 0, data.rippleLift > 0,
              site.roads.count <= 128, site.roads.allSatisfy({ $0.count >= 2 }),
              (site.scenery?.grounds != nil || (ribbon.environment == "Outdoor" && site.scenery?.yard == nil) == (site.ground != nil)),
              site.ground?.valid != false else { throw Issue("Invalid site or directional infrastructure") }
        let yard = site.scenery?.yard, park = site.scenery?.park
        guard (data.split != nil) == (yard != nil || park != nil) else { throw Issue("Missing split pit inputs") }
        if let split = data.split {
            guard let plan = data.forward.plan, data.rotated == nil, data.compact == nil,
                  ribbon.environment == "Outdoor", ribbon.deck.isEmpty,
                  (yard != nil) != (park != nil), ribbon.reversible == (yard != nil),
                  ribbon.reversible || data.reverseFaces.isEmpty,
                  (1...6).contains(split.halfWidth), (0.5...6).contains(split.stopOffset),
                  layout.session?.reversePitStart == false, layout.session?.pitStart == (park != nil),
                  abs(dot(plan.direction,plan.direction)-1) < 0.001,
                  abs(dot(plan.mapUp,plan.mapUp)-1) < 0.001, abs(plan.origin.x) < 10000, abs(plan.origin.y) < 10000,
                  (0.001...10).contains(plan.scale) else { throw Issue("Incompatible split pit layout") }
            func validPoint(_ p: V) -> Bool { abs(p.x) < 10000 && abs(p.y) < 10000 }
            func chain(_ points: [V]) -> Bool {
                guard (2...2048).contains(points.count), points.allSatisfy(validPoint) else { return false }
                let world = points.map(plan.point)
                var length: Float = 0
                for i in 1..<world.count {
                    let span = distance(world[i-1],world[i])
                    if span < 0.03 || (i > 1 && distance(world[i-2],world[i]) < 0.001) { return false }
                    length += span
                }
                return length < 2000
            }
            guard chain(split.arrival), chain(split.departure) else { throw Issue("Invalid pit branch") }
            if let y = yard {
                guard (0...0xffffff).contains(y.turf), chain(y.fence), validPoint(y.island),
                      (1...5).contains(y.fenceHeight), y.trees.count <= 256, y.trees.allSatisfy(validPoint),
                      (1...32).contains(y.workshops.count), y.workshops.allSatisfy({
                          validPoint($0.point) && (1...24).contains($0.bays) && (0...0xffffff).contains($0.paint) && $0.sign.utf8.count <= 48
                      }) else { throw Issue("Invalid rental yard") }
            }
            if let p = park {
                guard (0...0xffffff).contains(p.turf), (1...64).contains(p.tyreWalls.count),
                      p.tyreWalls.allSatisfy(chain), (2...30).contains(p.poleHeight),
                      [p.trees,p.poles,p.bays,p.sheds].allSatisfy({ $0.count <= 256 && $0.allSatisfy(validPoint) }),
                      p.bays.allSatisfy({ $0.y != 1000 }), p.posts.count <= 32,
                      p.posts.allSatisfy({ chain([V($0.x,$0.y),V($0.z,$0.w)]) })
                else { throw Issue("Invalid sprint park fixtures") }
            }
        }
        if let c = site.scenery?.complex, let route = data.route {
            func point(_ v: V) -> Bool { abs(v.x) <= 10000 && abs(v.y) <= 10000 }
            func registration(_ p: KartSiteFrame) -> Bool {
                point(p.origin) && (0.001...2).contains(p.scale) &&
                    abs(dot(p.direction,p.direction)-1) < 0.001 && abs(dot(p.mapUp,p.mapUp)-1) < 0.001
            }
            guard let plan = data.forward.plan, registration(plan), registration(c.referencePlan),
                  ribbon.environment == "Outdoor", ribbon.deck.isEmpty, ribbon.reversible,
                  data.rotated == nil, data.split == nil, data.compact == nil, site.scenery?.paddock == nil,
                  point(c.anchor), abs(dot(c.along,c.along)-1) < 0.002,
                  [c.soil,c.roof,c.belt,route.tint].allSatisfy({ (0...0xffffff).contains($0) }),
                  point(c.shelterCenter), (1...5000).contains(c.shelterSpread.x), (1...5000).contains(c.shelterSpread.y),
                  (0...500).contains(c.shelterCount), c.service.count <= 128, c.service.allSatisfy(point),
                  c.sheds.count <= 64, c.sheds.allSatisfy({ point($0.point) && (1...250).contains($0.length)
                    && (1...100).contains($0.width) && (1...50).contains($0.height) }),
                  c.pads.count <= 32, c.pads.allSatisfy({ point(V($0.x,$0.y)) && (1...500).contains($0.z) && (1...500).contains($0.w) }),
                  route.closures.count <= 128, route.closures.allSatisfy({
                      let a = V($0.x,$0.y), b = V($0.z,$0.w)
                      return point(a) && point(b) && distance(plan.point(a),plan.point(b)) > 0.01
                  }),
                  (2...2048).contains(site.serviceRoad.count), !site.roads.isEmpty,
                  site.roads.allSatisfy({ $0.count <= 4096 }),
                  (site.roads+[site.serviceRoad]).allSatisfy({ path in
                      path.allSatisfy(point) && zip(path,path.dropFirst()).reduce(Float(0)) {
                          $0 + distance($1.0,$1.1)*plan.scale
                      } < 5000
                  })
            else { throw Issue("Invalid plan, service road or route markings for \(layout.id)") }
        }
        if let d = data.compact {
            let delta = d.apron.b-d.apron.a
            guard !ribbon.reversible, !ribbon.deck.isEmpty, data.rotated == nil, data.reverseFaces.isEmpty,
                  layout.session?.pitStart == false, layout.session?.reversePitStart == false,
                  d.approachStation >= 0, d.approachStation < ribbon.length, (0.1...1).contains(d.cornerReserve),
                  (0.5...10).contains(d.apron.halfWidth), delta.x*delta.x+delta.y*delta.y >= 1,
                  [d.apron.a.x,d.apron.a.y,d.apron.b.x,d.apron.b.y].allSatisfy({ abs($0) < 10000 })
            else { throw Issue("Invalid apron or unsupported pit access") }
        }
        guard (data.formula != nil) == (schemaVersion == 13) else { throw Issue("Missing or incompatible formula facilities") }
        if let f = data.formula {
            func local(_ v: V) -> Bool { abs(v.x) < 10000 && abs(v.y) < 10000 }
            guard !ribbon.reversible, ribbon.environment == "Outdoor", ribbon.deck.isEmpty,
                  data.forward.plan == nil, data.forward.scale >= 0.001, data.forward.scale <= 10,
                  layout.session?.pitStart == false, layout.session?.reversePitStart == false,
                  (1...48).contains(f.lettering.utf8.count), (1...32).contains(f.bays), abs(f.bridge) < ribbon.length,
                  (f.street != nil) == (site.ground != nil), (f.street == nil) == (f.shore != nil),
                  site.scenery?.grounds?.timingBoard == false, site.scenery?.grounds?.edging == nil,
                  site.scenery?.grounds?.garage == nil, site.scenery?.grounds?.mountains == nil,
                  site.scenery?.grounds?.windmillTurn == nil
            else { throw Issue("Invalid formula facilities") }
            if let city = f.street {
                guard local(city.origin), local(city.translation), abs(dot(city.forward,city.forward)-1) < 0.001,
                      city.frontage.x >= 0, city.frontage.x < city.frontage.y, city.frontage.y <= ribbon.length,
                      (1...128).contains(city.skyline.count), city.skyline.allSatisfy(local), f.turbines.isEmpty
                else { throw Issue("Invalid street frame or skyline") }
            } else {
                guard let shore = f.shore, abs(shore) < 10000, (1...64).contains(f.turbines.count), f.turbines.allSatisfy(local)
                else { throw Issue("Invalid coastline") }
            }
        }
        let n = ribbon.centre.count
        func mask(_ a: [UInt8]) -> Bool { a.isEmpty || (a.count == n && a.allSatisfy { $0 <= 3 }) }
        func valid(_ s: Section) -> Bool {
            abs(s.point.x) < 100000 && abs(s.point.y) < 100000 &&
            abs(s.forward.x*s.forward.x + s.forward.y*s.forward.y - 1) < 0.002
        }
        func validBox(_ box: GridBox) -> Bool {
            valid(box.section) && (0.1...10).contains(box.width) && (0.1...10).contains(box.length)
        }
        guard mask(data.reverseFaces), data.reverseGrid.allSatisfy(validBox) else {
            throw Issue("Invalid reverse grid or barrier mask")
        }
        for frame in [data.forward,data.rotated].compactMap({ $0 }) {
            guard mask(frame.kerbs), mask(frame.faces), frame.grid.count == places,
                  frame.grid.allSatisfy(validBox), (frame.pit == nil) == (data.formula != nil || data.compact != nil || data.split != nil || site.scenery?.warehouse?.closed == true || site.scenery?.deck?.underpass != nil),
                  frame.overpasses.isEmpty == ribbon.deck.isEmpty,
                  frame.span.x > 0, frame.span.y > 0, frame.scale > 0,
                  frame.plan?.scale ?? 1 > 0, abs(frame.terrainScale) > 0,
                  frame.overpasses.allSatisfy({ $0 >= 0 && $0 < ribbon.length }),
                  frame.center.x.isFinite, frame.center.y.isFinite else { throw Issue("Invalid layout frame") }
            guard let p = frame.pit else { continue }
            let loop = p.loop != nil
            guard p.accessGrid.map(valid) ?? true, (1...10).contains(p.width), (2...8192).contains(p.path.count),
                  p.stations.count == (loop ? 0 : p.path.count), p.adjacent.count == p.stations.count,
                  p.path.allSatisfy(valid), p.adjacent.allSatisfy(valid),
                  p.stations.allSatisfy({ $0 >= 0 && $0 < ribbon.length }),
                  p.rails.allSatisfy({ $0.count >= 2 }), p.obstacles.allSatisfy({ $0.count >= 3 }),
                  p.loop.map({ $0.halfWidth == p.width && $0.radius > p.width }) ?? true else {
                throw Issue("Invalid map, pit or collision data for \(layout.id)")
            }
        }
    }

    /// Earlier physical profiles require a catalogue identity. Refuse it on
    /// standalone comparisons so missing components cannot use its defaults.
    func comparisonCircuit(layout id: String, reverse: Bool, context: CircuitID? = nil) throws -> Circuit {
        guard (schemaVersion >= 5) == (context == nil) else { throw Issue("Invalid comparison context") }
        if case .gp? = context { throw Issue("Unsupported circuit category") }
        let road = try compileRoad(layout:id,reverse:reverse)
        guard let layout = layouts.first(where: { $0.id == id }), let ribbon = layout.ribbon,
              let data = layout.infrastructure, let site else { throw Issue("Missing physical definition") }
        let unused = site.scenery?.grounds?.paddock == nil ? nil : layouts.first { $0.id != id }
        return Circuit(road:road,unused:unused,width:layout.width,ribbon:ribbon,site:site,data:data,layoutID:id,layoutName:layout.name,rules:layout.session,reverse:reverse,context:context)
    }
}

/// The physical state for a migrated layout. Direction changes may happen
/// inside the renderer, so retain both grid orders and both face masks.
// Circuit is copied frequently during terrain and scene queries. Share the
// immutable installation instead of retaining every collection on each copy.
final class TrackInstallation {
    let unused: TrackDocument.Layout?
    let bowl: SIMD4<Float>?
    let centeredGrid: Bool
    let planGrid: PlanGrid?
    init(site: TrackDocument.Site, unused: TrackDocument.Layout?, layoutID: String, layoutName: String, rules: TrackDocument.SessionRules?,
         data: TrackDocument.Infrastructure, frame: TrackDocument.Frame, profile: [SIMD4<Float>],
         surface: KartSurface, grip: Float) {
        bowl = site.scenery?.warehouse?.bowl
        self.unused = unused
        planGrid = site.scenery?.complex.map(PlanGrid.init)
        centeredGrid = site.scenery?.complex == nil && frame.terrainOrigin == frame.center &&
            frame.terrainScale == 1 && frame.east == V(1,0)
        self.site = site
        self.layoutID = layoutID
        self.layoutName = layoutName
        self.rules = rules
        self.data = data
        self.frame = frame
        self.profile = profile
        self.surface = surface
        self.grip = grip
    }

    let site: TrackDocument.Site
    let layoutID: String
    let layoutName: String
    let rules: TrackDocument.SessionRules?
    let data: TrackDocument.Infrastructure
    let frame: TrackDocument.Frame
    let profile: [SIMD4<Float>]
    let surface: KartSurface
    let grip: Float
}
