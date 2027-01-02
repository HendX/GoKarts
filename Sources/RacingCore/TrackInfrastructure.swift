import Foundation

extension TrackDocument {
    /// Local coordinate inputs shared by all layouts. Terrain is stored once,
    /// in its original grid units. Only its registration changes by layout.
    public struct Site: Codable, Equatable, Sendable {
        let ground: TerrainGrid?
        let roads: [[V]]
        let serviceRoad: [V]
        var scenery: Scenery?
    }

    public struct Infrastructure: Codable, Equatable, Sendable {
        let kerbWidth, rippleLift, wallOffset: Float
        let forward: Frame
        // A different plan frame is only necessary when the source survey
        // rotates with the direction of travel.
        let rotated: Frame?
        let reverseGrid: [GridBox]
        let reverseFaces: [UInt8]
        // Some layouts use a different part of the same building.
        public var compact: CompactDeck?
        public var fixtures: HallFixtures?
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
        let places = schemaVersion >= 5 ? 10 : 8
        guard let site, let data = layout.infrastructure,
              (data.rotated != nil) == ribbon.rotateReverseFrame, ribbon.reversible || data.compact != nil,
              data.reverseGrid.count == (ribbon.reversible ? places : 0), data.kerbWidth >= 0, data.kerbWidth <= 3,
              data.wallOffset > 0, data.rippleLift > 0,
              site.roads.count <= 128, site.roads.allSatisfy({ $0.count >= 2 }),
              (ribbon.environment == "Outdoor") == (site.ground != nil),
              site.ground?.valid != false else { throw Issue("Invalid site or directional infrastructure") }
        if let d = data.compact {
            let delta = d.apron.b-d.apron.a
            guard !ribbon.reversible, !ribbon.deck.isEmpty, data.rotated == nil, data.reverseFaces.isEmpty,
                  layout.session?.pitStart == false, layout.session?.reversePitStart == false,
                  d.approachStation >= 0, d.approachStation < ribbon.length, (0.1...1).contains(d.cornerReserve),
                  (0.5...10).contains(d.apron.halfWidth), delta.x*delta.x+delta.y*delta.y >= 1,
                  [d.apron.a.x,d.apron.a.y,d.apron.b.x,d.apron.b.y].allSatisfy({ abs($0) < 10000 })
            else { throw Issue("Invalid apron or unsupported pit access") }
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
                  frame.grid.allSatisfy(validBox), (frame.pit == nil) == (data.compact != nil),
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
        return Circuit(road:road,width:layout.width,ribbon:ribbon,site:site,data:data,layoutID:id,layoutName:layout.name,rules:layout.session,reverse:reverse,context:context)
    }
}

/// The physical state for a migrated layout. Direction changes may happen
/// inside the renderer, so retain both grid orders and both face masks.
struct TrackInstallation {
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
