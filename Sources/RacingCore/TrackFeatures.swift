import Foundation

extension TrackDocument {
    /// Site-space placements are shared by every layout and direction.
    public struct Scenery: Codable, Equatable, Sendable {
        public var grounds: Grounds?
        public var warehouse: Warehouse?
        public var complex: RentalComplex?
        public var paddock: Paddock?
        public var district: TerrainGrid?
        public var neighbourhood: Neighbourhood?
        public var charging: Charging?
        public var deck: Deck?
        public var finish: Finish?
        public var blocks: BlockZones?
        public var yard: RentalYard?
        public var park: SprintPark?
        public var tower: ControlTower?
        public var frontage: CoastalFrontage?
    }

    // Locations use the original site frame. Heights and physical lengths use metres.
    public struct RentalYard: Codable, Equatable, Sendable {
        public struct Workshop: Codable, Equatable, Sendable {
            public var point: V
            public var bays, paint: Int
            public var sign: String
            public var solar: Bool
        }
        public var turf: Int
        public var workshops: [Workshop]
        public var trees, fence: [V]
        public var island: V
        public var fenceHeight: Float

        public static let reference = Self(turf:0x827b67,workshops:[
            .init(point:V(82,582),bays:5,paint:0xb2b6b4,sign:"PRO KARTS",solar:false),
            .init(point:V(77,839),bays:6,paint:0xa5aba6,sign:"",solar:true),
            .init(point:V(22,451),bays:3,paint:0xc6cbc7,sign:"",solar:false)],
            trees:[V(222,95),V(229,218),V(565,262),V(566,323),V(579,414),V(563,457),
                   V(566,508),V(583,577),V(573,904),V(584,938)],
            fence:[V(16,311),V(555,311),V(557,968),V(86,968),V(86,702)],
            island:V(228,161),fenceHeight:1.94)
    }

    public struct SprintPark: Codable, Equatable, Sendable {
        public var turf: Int
        public var tyreWalls: [[V]]
        public var poles, trees, bays, sheds: [V]
        public var posts: [SIMD4<Float>]
        public var poleHeight: Float
        public static let reference = Self(turf:0xa58d68,tyreWalls:RobinsonPark.tyreWalls,
            poles:RobinsonPark.poles,trees:RobinsonPark.trees,
            bays:[V(336,456),V(412,458),V(518,471),V(741,307)],sheds:[V(132,1340),V(646,258)],
            posts:[.init(155,1110,395,1060),.init(2291,595,2165,896)],poleHeight:10.2)
    }

    /// Bounds are in the building frame. Reverse travel exchanges sides.
    public struct BlockZones: Codable, Equatable, Sendable {
        public var minX, maxX, maxY, gridEnd, gridHalfWidth: Float
        public static let reference = Self(minX:-35,maxX:18,maxY:37,gridEnd:0.5,gridHalfWidth:0.3)
        func contains(_ point: V,side: Float) -> Bool {
            side < 0 && (point.x > maxX || point.x < minX || point.y > maxY ||
                        (abs(point.y) < gridHalfWidth && point.x < gridEnd))
        }
    }

    public struct ControlTower: Codable, Equatable, Sendable {
        public var steel, concrete, trim, cladding, soffit: Int
        public var supportX, shelterCenter, shelterSpread: V
        public var shelterCount: Int
        public static let reference = Self(steel:0x394144,concrete:0xacaa9e,trim:0x847966,
            cladding:0xd3c6a6,soffit:0xe2dbc9,supportX:V(-1.43,0.61),shelterCenter:V(338,337),
            shelterSpread:V(371,328),shelterCount:70)
    }

    public struct CoastalFrontage: Codable, Equatable, Sendable {
        public var frame: V
        public var extensionLength, eaves, ridge, door, poleHeight: Float
        public var windows: [Float]
        public var sign: String
        public static let reference = Self(frame:V(826,1540),extensionLength:7,eaves:2.85,ridge:3.52,
            door:7.5,poleHeight:8.9,windows:[-8,-4,0,4],sign:"PORT ELLIOT PITS")
    }

    /// A marked holding area beside a closed racing ribbon. There is no
    /// surveyed pit connection, so it must never create rails or a spawn.
    public struct CompactDeck: Codable, Equatable, Sendable {
        public var apron: PitApron
        public var approachStation, cornerReserve: Float

        public init?(_ route: DeckRoute?) {
            guard let footprint = PitApron(route) else { return nil }
            apron = footprint
            approachStation = route == .bibraLake ? 27 : 31
            cornerReserve = 0.78
        }
    }

    /// Building coordinates stay fixed in reverse. The display station and
    /// covered approach are measured in the direction of travel.
    public struct HallFixtures: Codable, Equatable, Sendable {
        public var center, span: V
        public var height: Float
        public var lightGrid, lights: SIMD4<Float>
        public var thirdLevel, slopedBaffles: Bool
        public var coveredApproach: V?
        public var displayStation, displayClearance, displayAim: Float
    }

    // The paddock and landscape are separate so a new combination needs
    // neither another venue identifier nor another procedural builder.
    /// Origins register both forward ribbons in a single local site frame.
    /// A shared spur clips the unused pavement against the active straight.
    public struct TwinPaddock: Codable, Equatable, Sendable {
        public let origins: [String:V]
        public let shared: Bool
        public let sign: String
        public var bays: Int
        public let trim: Int

        public static func reference(shared: Bool, origins: [String:V]) -> Self {
            .init(origins:origins,shared:shared,sign:shared ? "SOUTHERN GO KART CLUB" : "X KARTS",
                  bays:shared ? 8 : 5,trim:shared ? 0x22577a : 0xcb4529)
        }
    }

    /// Wall extents in the local map frame and openings along the front wall.
    public struct Enclosure: Codable, Equatable, Sendable {
        public let bounds: SIMD4<Float>
        public let height: Float
        public let doors: [V]
    }

    public struct Grounds: Codable, Equatable, Sendable {
        public let banner: String
        public let turf: Int
        public let palms, timingBoard: Bool
        public let reverseApex: Float
        public var garage: Garage?
        public var edging: [Int]?
        public var paddock: TwinPaddock?
        public var tieIns: V?
        public var enclosure: Enclosure?
        public var windmillTurn: Int?
        public var mountains: Bool?
        public var layoutBanners: [String:String]?
    }

    public struct Garage: Codable, Equatable, Sendable {
        public enum Roof: String, Codable, Sendable { case tower, terrace, flat, office }
        public enum Surround: String, Codable, Sendable { case dunes, pine, forest, grove }
        public var bays: Int
        public var pitch: Float
        public let wall, trim, shoulder, kerbA, kerbB, barrierA, barrierB: Int
        public let roof: Roof
        public let surround: Surround
        public let lights, trees: Int
        public let moundTurn: Int?
        public let previewDistance, previewHeight: Float

        // Historical input adapter for the reference renderer and extractor.
        // Independent scenes never pass a WorldCircuit to the builder.
        public static func reference(_ site: WorldCircuit, palette: [Int]) -> Self? {
            guard [.leMans,.granja,.bahrain,.wackersdorf].contains(site), palette.count == 6 else { return nil }
            return Self(bays:site == .leMans ? 40 : site == .granja ? 12 : site == .bahrain ? 10 : 8,
                        pitch:site == .leMans ? 2.7 : 4.8,
                        wall:site == .bahrain ? 0xcab49a : site == .granja ? 0xbcb2a3 : 0xd6d7ce,
                        trim:site == .granja ? 0x8b473c : site == .leMans ? 0x496580 : 0x647070,
                        shoulder:palette[1],kerbA:palette[2],kerbB:palette[3],barrierA:palette[4],barrierB:palette[5],
                        roof:site == .leMans ? .tower : site == .granja ? .terrace : site == .bahrain ? .flat : .office,
                        surround:site == .bahrain ? .dunes : site == .wackersdorf ? .pine : site == .granja ? .grove : .forest,
                        lights:site == .bahrain ? 19 : 0,trees:site == .bahrain ? 18 : 165,
                        moundTurn:site == .leMans ? 13 : nil,previewDistance:site == .wackersdorf ? 31 : 20,
                        previewHeight:site == .bahrain ? 8.4 : 5.2)
        }
    }

    public struct Warehouse: Codable, Equatable, Sendable {
        public enum Graphic: String, Codable, Sendable { case skyline, ridge, waves, spikes }
        public let graphic: Graphic
        public let pattern: Int
        public let closed, darkRail, serviceBay: Bool
        public var depth: Float
        public enum Fitout: String, Codable, Sendable { case linked, grandstand }
        public var fitout: Fitout?
        public var stagingStation: Float?
        public var offsetTurn: Int?
        /// Local centre, radius and depth of a smoothly cambered island.
        public var bowl: SIMD4<Float>?
    }

    public struct PetrolDrive: Codable, Equatable, Sendable {
        public let limit, mass, watts, torque: Float
        public var gearing: Float?
        /// A governor can cap the indicated RPM below the mechanical drive ratio.
        public var powerGearing: Float?
        static let standard = PetrolDrive(limit:Vehicle.four.topSpeed,mass:210,watts:6300,torque:19.1)

        func acceleration(at speed: Float) -> Float {
            Vehicle.petrolDrive(speed:speed,top:powerGearing ?? gearing ?? limit,watts:watts,torque:torque,loadedMass:mass)
        }
    }

    /// RGB values use the same sRGB byte order as Mesh.rgb. A print refers
    /// to all four adjacent slices of one mural, never to a loose file.
    public struct Finish: Codable, Equatable, Sendable {
        public var road: Int
        public var hall: Hall?
    }

    public struct Hall: Codable, Equatable, Sendable {
        public let label: String
        public let paint, accent, wall, steelwork, seed: Int
        public let prints: [Int]
        public let mural: Int?
        public let rails: [SIMD4<Float>]
        public let baffles: Bool
    }

    func checkFinish(_ scene: Scenery, _ ribbon: Ribbon, _ fixtures: HallFixtures?) throws {
        guard let finish = scene.finish, (0...0xffffff).contains(finish.road),
              (finish.hall != nil) == (ribbon.environment == "Indoor") else { throw Issue("Missing or invalid scene finish") }
        guard (fixtures != nil) == (schemaVersion >= 6 && finish.hall != nil) else {
            throw Issue("Incompatible hall fixtures")
        }
        if let f = fixtures {
            let g = f.lightGrid, l = f.lights
            guard [f.center.x,f.center.y,g.x,g.y].allSatisfy({ abs($0) < 100000 }),
                  [f.span.x,f.span.y].allSatisfy({ (5...2000).contains($0) }),
                  (3...50).contains(f.height), [g.z,g.w].allSatisfy({ (1...50).contains($0) }),
                  [l.x,l.y].allSatisfy({ (0...127).contains($0) && $0.rounded() == $0 }),
                  (2...f.height).contains(l.z), (0.1...10).contains(abs(l.w)),
                  (0...100).contains(f.displayStation), (0...20).contains(f.displayClearance),
                  (0.01...10).contains(f.displayAim), !(f.slopedBaffles && finish.hall?.baffles == true),
                  f.coveredApproach.map({ $0.x > $0.y && $0.y >= 0 && $0.x <= 2000 }) ?? true
            else { throw Issue("Invalid hall or lighting layout") }
        }
        guard (scene.blocks != nil) == (schemaVersion >= 7 && scene.charging != nil),
              (scene.tower != nil) == (schemaVersion >= 7 && scene.paddock != nil),
              (scene.frontage != nil) == (schemaVersion >= 7 && scene.neighbourhood != nil)
        else { throw Issue("Incompatible building fixtures") }
        if let b = scene.blocks {
            guard b.minX < b.gridEnd, b.gridEnd < b.maxX, (0.01...10).contains(b.gridHalfWidth),
                  [b.minX,b.maxX,b.maxY].allSatisfy({ abs($0) < 10000 }) else { throw Issue("Invalid barrier zones") }
        }
        if let t = scene.tower {
            guard [t.steel,t.concrete,t.trim,t.cladding,t.soffit].allSatisfy({ (0...0xffffff).contains($0) }),
                  t.supportX.x < t.supportX.y, (0...500).contains(t.shelterCount),
                  [t.supportX.x,t.supportX.y,t.shelterCenter.x,t.shelterCenter.y].allSatisfy({ abs($0) < 10000 }),
                  [t.shelterSpread.x,t.shelterSpread.y].allSatisfy({ (1...5000).contains($0) })
            else { throw Issue("Invalid tower or shelter belt") }
        }
        if let f = scene.frontage {
            guard (0...50).contains(f.extensionLength), f.eaves > 1, f.eaves < f.ridge, f.ridge < 25,
                  (2...30).contains(f.poleHeight), (1...48).contains(f.sign.utf8.count),
                  f.windows.count <= 32, (f.windows+[f.door]).allSatisfy({ abs($0) < 100 }),
                  abs(f.frame.x) < 10000, abs(f.frame.y) < 10000 else { throw Issue("Invalid coastal frontage") }
        }
        if let h = finish.hall {
            let designs = h.prints + [h.mural].compactMap { $0 }
            guard !h.label.isEmpty, h.label.utf8.count <= 48, (0...65535).contains(h.seed),
                  [h.paint,h.accent,h.wall,h.steelwork].allSatisfy({ (0...0xffffff).contains($0) }),
                  h.rails.count == 4, h.rails.allSatisfy({ v in (0..<4).allSatisfy { (0...1).contains(v[$0]) } }),
                  (h.mural != nil) == (scene.charging != nil),
                  designs.count == 8, Set(designs) == Set(0..<8) else { throw Issue("Invalid hall palette or print IDs") }
        }
    }

    public struct Shed: Codable, Equatable, Sendable {
        public let point: V
        public let length, width, height: Float
        public let open: Bool
    }

    /// The shared drawing, terrain and service compound outlive any one
    /// layout. Each road still owns its registration, closures and pit path.
    public struct RentalComplex: Codable, Equatable, Sendable {
        public let referencePlan: KartSiteFrame
        public let anchor, along: V
        public let pads: [SIMD4<Float>]
        public let sheds: [Shed]
        public let service: [V]
        public var shelterCenter, shelterSpread: V
        public var shelterCount: Int
        public let soil, roof, belt: Int

        public static let reference = Self(referencePlan:Circuit(kartLayout:.bendGP).siteFrame!,
            anchor:V(495,433),along:V(-0.745,0.667),pads:[.init(245,580,224,104)],
            sheds:[.init(point:V(324,687),length:85,width:6,height:3.6,open:true),
                   .init(point:V(432,594),length:20,width:8,height:4.6,open:false),
                   .init(point:V(272,617),length:16,width:10,height:3.6,open:false)],
            service:[V(299,612),V(311,612),V(359,612),V(402,612)],
            shelterCenter:V(482,444),shelterSpread:V(406,299),shelterCount:70,
            soil:0xb69b75,roof:0x697985,belt:0x384657)
    }

    public struct Paddock: Codable, Equatable, Sendable {
        public let pads: [SIMD4<Float>]
        public let control: V
        public let sheds: [Shed]
        public let service: [V]
        public let closures: [String:[SIMD4<Float>]]

        public static let reference = Paddock(
            pads:[.init(222,558,157,89),.init(480,568,22,36)], control:V(283,545),
            sheds:[.init(point:V(221,594),length:10,width:17,height:3.5,open:false),
                   .init(point:V(488,589),length:13,width:12,height:3.1,open:false),
                   .init(point:V(391,637),length:19,width:8,height:3.5,open:true)],
            service:[V(244,569),V(257,569),V(278,569),V(314,569),V(328,569),V(346,569)],
            closures:[:])
    }

    public struct Charging: Codable, Equatable, Sendable {
        public let island, charger, storage, annexLeft: Float
        public let walls, acousticWalls: [V]
        public let bays: [Float]
        public let signalTurns: [Int]
        public let signalOffset: Float
        public let signals: [Section]
    }

    public struct Deck: Codable, Equatable, Sendable {
        public var fascia, wideFascia: Int
        public var underpass: V?
        public let wideThreshold: Float
        public let beamPitch, lampPitch, fencePitch, columnPitch: Int
        public let columnWidth, clearance: Float

        public static let standard = Deck(fascia:0xff782b,wideFascia:0x34c9ff,wideThreshold:5,
                                         beamPitch:8,lampPitch:24,fencePitch:5,columnPitch:18,
                                         columnWidth:0.19,clearance:0.9)
    }

    public struct House: Codable, Equatable, Sendable {
        public let id: Int, outline: [V], faces: [Int], levels: Int?, kind: String, shape: String?
    }
    public struct Street: Codable, Equatable, Sendable {
        public let a,b: V, width: Float
    }
    public struct Town: Codable, Equatable, Sendable {
        public let buildings: [House], streets: [Street], canopy: [SIMD3<Float>]
    }
    public struct Neighbourhood: Codable, Equatable, Sendable {
        public let town: Town
        public let north: [Int16]
        public let roads: [PortElliotSurvey.Road]
        public let buildings: [PortElliotSurvey.Building]
        public let shop: Int
        public let yard, shed, poles: [V]
        public let guardRadius: Float
        public let parked: [Section]
    }

    /// Marshal rules and driving advice are simulation settings, not surveyed data.
    public struct SessionRules: Codable, Equatable, Sendable {
        public let vehicle: Vehicle
        public let pitStart, reversePitStart: Bool
        public let interval, minimumGrace, graceLaps: Float
        public let missedPlaces: Int
        public let proPreview: Float
        public let cornerReserve: Float?
        public let electricLimit: Float
        public var petrol: PetrolDrive?
        public let coaching: Coaching?
    }

    public struct Coaching: Codable, Equatable, Sendable {
        let lateTurn: Int, delay: Float, linked: [Int]
        let liftFrom, liftTo: Int
        let entryReserve, entryG: Float
        static let rental = Coaching(lateTurn:7,delay:0.38,linked:[2,7,9,11],liftFrom:6,liftTo:8,
                                     entryReserve:0.82,entryG:0.74)
    }

    func checkFeatures(_ scenery: Scenery, _ rules: SessionRules, _ ribbon: Ribbon) throws {
        guard (0.1...30).contains(rules.interval), (1...600).contains(rules.minimumGrace),
              (1...10).contains(rules.graceLaps), (0...7).contains(rules.missedPlaces),
              (0...1).contains(rules.proPreview), (0...1).contains(rules.cornerReserve ?? 0),
              (1...100).contains(rules.electricLimit), (rules.vehicle == .formula) == (schemaVersion == 13),
              (scenery.district != nil) == (ribbon.environment == "Outdoor" && scenery.yard == nil && scenery.complex == nil && scenery.grounds == nil),
              (scenery.deck != nil) == !ribbon.deck.isEmpty,
              (scenery.charging != nil) == (ribbon.environment == "Indoor" && ribbon.deck.isEmpty && scenery.warehouse == nil)
        else { throw Issue("Invalid scenery or session profile") }
        if let g = scenery.grounds {
            guard ribbon.environment == (g.enclosure == nil ? "Outdoor" : "Hybrid"), ribbon.deck.isEmpty,
                  (1...48).contains(g.banner.utf8.count), (0...0xffffff).contains(g.turf),
                  (-1...1).contains(g.reverseApex) else { throw Issue("Invalid outdoor grounds") }
            if let labels = g.layoutBanners {
                guard !labels.isEmpty, Set(labels.keys).isSubset(of:Set(layouts.map(\.id))),
                      labels.values.allSatisfy({ (1...48).contains($0.utf8.count) }) else { throw Issue("Invalid layout banner") }
            }
            if g.mountains != nil {
                guard g.mountains == true, g.edging == nil, g.garage == nil, g.windmillTurn == nil else { throw Issue("Conflicting landscape") }
            }
            if let colours = g.edging {
                guard colours.count == 5, colours.allSatisfy({ (0...0xffffff).contains($0) }),
                      g.garage == nil, [g.paddock != nil,g.tieIns != nil,g.enclosure != nil].filter({ $0 }).count == 1 else { throw Issue("Invalid track edging") }
            } else if g.paddock != nil || g.tieIns != nil || g.enclosure != nil { throw Issue("Missing track edging") }
            if let h = g.enclosure {
                let b = h.bounds
                guard (5...500).contains(b.y-b.x), (10...500).contains(b.w-b.z),
                      abs(b.x) < 10000, abs(b.z) < 10000, (3...30).contains(h.height),
                      h.doors.count == 2, h.doors[0].y < h.doors[1].x,
                      h.doors.allSatisfy({ $0.x > b.z && $0.y < b.w && $0.y-$0.x >= 2 }),
                      site?.ground != nil, rules.vehicle == .four
                else { throw Issue("Invalid enclosure or door clearance") }
            }
            if let t = g.tieIns {
                guard t.x >= 0, t.x < t.y, t.y <= ribbon.length else { throw Issue("Invalid connection stations") }
            }
            if let n = g.windmillTurn {
                guard (1...ribbon.bends.count).contains(n), g.edging == nil, g.garage == nil else { throw Issue("Invalid windmill turn") }
            }
            if let p = g.paddock {
                guard p.origins.count == 2, Set(p.origins.keys) == Set(layouts.map(\.id)),
                      p.origins.values.allSatisfy({ abs($0.x) < 10000 && abs($0.y) < 10000 }),
                      !p.shared || ribbon.bends.count >= 5, (2...40).contains(p.bays),
                      (1...48).contains(p.sign.utf8.count), (0...0xffffff).contains(p.trim) else { throw Issue("Invalid twin paddock") }
            }
            if let b = g.garage {
                guard (1...64).contains(b.bays), (1...12).contains(b.pitch),
                      (0...64).contains(b.lights), (0...500).contains(b.trees),
                      (1...100).contains(b.previewDistance), (1...30).contains(b.previewHeight),
                      b.moundTurn.map({ (1...ribbon.bends.count).contains($0) }) ?? true,
                      [b.wall,b.trim,b.shoulder,b.kerbA,b.kerbB,b.barrierA,b.barrierB].allSatisfy({ (0...0xffffff).contains($0) })
                else { throw Issue("Invalid garage fixtures or landmark turn") }
            }
        }
        if let w = scenery.warehouse {
            if let t = w.offsetTurn {
                guard (1...ribbon.bends.count).contains(t), !ribbon.reversible else { throw Issue("Invalid offset turn") }
            }
            if let s = w.stagingStation {
                guard s >= 0, s < ribbon.length, !ribbon.reversible else { throw Issue("Invalid staging station") }
            }
            if let b = w.bowl {
                guard abs(b.x) < 10000, abs(b.y) < 10000, (1...100).contains(b.z), (0.01...3).contains(b.w)
                else { throw Issue("Invalid cambered island") }
            }
            guard ribbon.environment == "Indoor", ribbon.deck.isEmpty,
                  (0...2).contains(w.pattern), (0.05...1).contains(w.depth),
                  !w.closed || (!rules.pitStart && !rules.reversePitStart && !w.serviceBay)
            else { throw Issue("Invalid warehouse or closed pit access") }
        }
        guard (rules.petrol != nil) == (schemaVersion >= 6 && rules.vehicle == .four) else {
            throw Issue("Missing or incompatible petrol class")
        }
        if let p = rules.petrol {
            guard p.powerGearing.map({ schemaVersion == 12 && p.gearing == nil && (1...100).contains($0) }) ?? true,
                  p.gearing.map({ schemaVersion >= 10 && (1...100).contains($0) }) ?? true, (1...100).contains(p.limit), (50...500).contains(p.mass),
                  (100...50000).contains(p.watts), (1...100).contains(p.torque) else { throw Issue("Invalid petrol class") }
        }
        if let c = rules.coaching {
            guard (c.linked + [c.lateTurn,c.liftFrom,c.liftTo]).allSatisfy({ (1...ribbon.bends.count).contains($0) }),
                  c.liftFrom < c.liftTo, (0...1).contains(c.delay), (0...1).contains(c.entryReserve),
                  (0.1...2).contains(c.entryG) else { throw Issue("Invalid coaching turns") }
        }
        if let c = scenery.charging {
            let turns = min(ribbon.bends.count,ribbon.reverseBends.count)
            guard !c.bays.isEmpty, !c.signals.isEmpty, c.walls.count >= 3, c.acousticWalls.count >= 3,
                  c.signalTurns.allSatisfy({ $0 >= 1 && $0 <= turns }), (0...10).contains(c.signalOffset)
            else { throw Issue("Invalid charging island or signal anchor") }
        }
        if let d = scenery.deck {
            if let span = d.underpass {
                guard span.x >= 0, span.y <= 1, span.y-span.x >= 0.01, !ribbon.reversible,
                      !rules.pitStart, !rules.reversePitStart else { throw Issue("Invalid covered interval") }
            }
            guard [d.beamPitch,d.lampPitch,d.fencePitch,d.columnPitch].allSatisfy({ $0 > 0 }),
                  d.lampPitch.isMultiple(of:d.beamPitch), d.columnWidth > 0, d.clearance > 0,
                  (0...0xffffff).contains(d.fascia), (0...0xffffff).contains(d.wideFascia)
            else { throw Issue("Invalid deck structure") }
        }
    }

    func checkDistrict(_ scenery: Scenery) throws {
        if let grid = scenery.district {
            guard grid.valid, let local = site?.ground, local.spacing == grid.spacing, local.side < grid.side
            else { throw Issue("District must extend the local grid") }
            let pad = (grid.side-local.side)/2
            for i in 0..<local.side {
                for j in 0..<local.side where local.heights[i*local.side+j] != grid.heights[(i+pad)*grid.side+j+pad] {
                    throw Issue("District does not match local heights")
                }
            }
        }
        guard let n = scenery.neighbourhood else { return }
        func roof(_ id: Int,_ p: [V],_ faces: [Int]) -> Bool {
            id >= 0 && p.count >= 3 && faces.count.isMultiple(of:3) && faces.allSatisfy(p.indices.contains)
        }
        guard scenery.district != nil, n.shed.count == 4, n.yard.count >= 3, n.guardRadius > 0,
              n.north.count == 97*49, n.roads.allSatisfy({ $0.points.count >= 2 }),
              n.buildings.allSatisfy({ roof($0.id,$0.outline,$0.roof) }),
              n.town.buildings.allSatisfy({ roof($0.id,$0.outline,$0.faces) })
        else { throw Issue("Invalid survey geometry") }
    }
}

extension Circuit {
    // A document has no legacy venue identity. Branch on the installed
    // components, including when the renderer reverses the circuit.
    public var offsetTurn: Int? { installation?.site.scenery?.warehouse?.offsetTurn ?? (worldCircuit == .ozEkarts ? 8 : nil) }
    public var stagingStation: Float? { installation?.site.scenery?.warehouse?.stagingStation ?? (worldCircuit == .powerKart ? 285 : nil) }
    public var underpass: V? { installation?.site.scenery?.deck?.underpass ?? (deckRoute == .driftCity ? V(0.81,0.93) : nil) }
    public var hasEnclosure: Bool { installation?.site.scenery?.grounds?.enclosure != nil || worldCircuit == .kartmania }
    public var closedWarehouse: Bool {
        if let installation { return installation.site.scenery?.warehouse?.closed ?? false }
        return worldCircuit?.isVictorianPlan == true || worldCircuit?.isMoorePark == true ||
            worldCircuit == .oxley || worldCircuit == .kingston
    }

    public var hasSprintPark: Bool { scenery?.park != nil || worldCircuit == .nuriootpa }
    public var hasRentalYard: Bool { scenery?.yard != nil || worldCircuit == .pooraka }

    /// The mesh, contacts, start panel clearance and editor use the same chains.
    public var tyreChains: [[V]] {
        guard hasSprintPark, let frame = siteFrame else { return [] }
        return (scenery?.park ?? .reference).tyreWalls.map { $0.map(frame.point) }
    }

    public var usesDeck: Bool { !deckSamples.isEmpty || deckRoute != nil }
    public var hasChargingHall: Bool { scenery?.charging != nil || venue == .hindmarsh }
    public var hasCoastalSurvey: Bool { scenery?.neighbourhood != nil || worldCircuit == .portElliot }
    public var hasClubPaddock: Bool { scenery?.paddock != nil || venue == .monarto }
    public var usesSitePlan: Bool { kartLayout != nil || scenery?.paddock != nil || scenery?.complex != nil }
    public var rentalComplex: TrackDocument.RentalComplex? {
        if let installation { return installation.site.scenery?.complex }
        return venue == .theBend ? .reference : nil
    }
    public var serviceLane: [V]? { installation?.site.serviceRoad ?? kartLayout?.pitRoad }
    public var serviceHalfWidth: Float? { installation?.frame.pit?.width ?? kartLayout?.pitHalfWidth }
    public var mapTint: Int {
        if let route = installation?.data.route { return route.tint }
        switch kartLayout {
        case .bendSprint: return 0x8bca6d
        case .bendChallenge: return 0xffbd58
        default: return 0xff7363
        }
    }
    public var isDockHall: Bool {
        if let installation { return installation.site.scenery?.warehouse?.fitout == .linked }
        return venue == .indoor && worldCircuit == nil
    }
    public var hasOvalSeating: Bool { installation?.site.scenery?.warehouse?.fitout == .grandstand || venue == .fortWayne }
    public var unusedLayout: TrackDocument.Layout? { installation?.unused }
    public var installedLayoutID: String? { installation?.layoutID }

    public var routeClosures: [SIMD4<Float>]? {
        guard let installation else { return nil }
        return installation.data.route?.closures ?? scenery?.paddock?.closures[installation.layoutID]
    }
    public var compactDeck: TrackDocument.CompactDeck? {
        if let installation { return installation.data.compact }
        return TrackDocument.CompactDeck(deckRoute)
    }
    public var hasCompactDeck: Bool { installation?.data.compact != nil || deckRoute?.isPowerPlay == true }

    public func usesBlock(_ point: V,side: Float) -> Bool {
        (scenery?.blocks ?? .reference).contains(point,side:isReversed ? -side : side)
    }

    public var hallFixtures: TrackDocument.HallFixtures? { installation?.data.fixtures }
    public var scenery: TrackDocument.Scenery? { installation?.site.scenery }
    public var sessionRules: TrackDocument.SessionRules? { installation?.rules }
    public var proPreview: Float { sessionRules?.proPreview ?? (venue == .hindmarsh ? 0.35 : 0.30) }
    public var rivalReserve: Float? {
        if let sessionRules { return sessionRules.cornerReserve }
        if venue == .hindmarsh { return 0.17 }
        return worldCircuit == .powerKart ? 0.12 : nil
    }
    func coaching(_ vehicle: Vehicle) -> TrackDocument.Coaching? {
        guard !isReversed && vehicle == .electric else { return nil }
        if let sessionRules { return sessionRules.coaching }
        return venue == .hindmarsh ? .rental : nil
    }

    var hasPitStart: Bool {
        if let sessionRules { return isReversed ? sessionRules.reversePitStart : sessionRules.pitStart }
        return venue == .hindmarsh || worldCircuit == .portElliot || venue == .monarto ||
            (worldCircuit == .nuriootpa && !isReversed)
    }

    /// Reference placement is evaluated only on pre-migration circuits. Keep
    /// the floor, numbered plinths and parked karts on the same bay centres.
    public var chargingIsland: TrackDocument.Charging? {
        if let scenery { return scenery.charging }
        guard venue == .hindmarsh, corners.count >= 13 else { return nil }
        let x = HindmarshPitLane.islandX
        let side = HindmarshPitLane.entryX-6
        let bounds = [V(28,-3.9),V(-17,-3.9),V(-17,-29),V(side,-29),V(side,-3.9),V(-47,-3.9),V(-47,50),V(28,50)]
        return .init(island:x,charger:x+0.62,storage:x-1.27,annexLeft:side,
                     walls:bounds,acousticWalls:Self.rentalAcousticWalls,bays:[-7.4,-13.4,-18],
                     signalTurns:[1,4,8,11,13],signalOffset:0.57,
                     signals:[Section(point:V(x+2.2,-4.8),forward:V(0,1))])
    }

    public static var rentalAcousticWalls: [V] {
        let x = HindmarshPitLane.entryX-6
        return [V(27,-3.9),V(-17,-3.9),V(-17,-29),V(x,-29),V(x,-3.9),V(-46,-3.9),V(-46,48),V(27,48)]
    }

    public func opensIslandFace(_ a: V,_ b: V) -> Bool {
        installation?.frame.pit?.loop?.opensFace(a,b) ?? HindmarshPitLane.opensFace(a,b)
    }

    public func surveyPoint(_ offset: V, in frame: KartSiteFrame) -> V {
        if let f = installation?.frame {
            return f.terrainOrigin + f.east*offset.x + frame.mapUp*offset.y
        }
        return frame.portElliotPoint(offset)
    }
}
