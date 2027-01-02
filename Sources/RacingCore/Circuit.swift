import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

public typealias V = SIMD2<Float>
public func left(_ v: V) -> V { V(-v.y, v.x) }
public func unit(_ angle: Float) -> V { V(cos(angle), sin(angle)) }
public func clamp(_ x: Float, _ a: Float = 0, _ b: Float = 1) -> Float { min(b, max(a, x)) }
public func wrap(_ x: Float, _ period: Float) -> Float { x - floor(x / period) * period }
public func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

public enum CircuitID: Hashable, Sendable {
    case kart(Venue), layout(KartLayout), deck(DeckRoute), world(WorldCircuit), gp(GrandPrix)
    // Keep the original Australian list order and append the new rental venues together.
    public static let northern: [WorldCircuit] = [.ozEkarts,.bolivar,.bolivarClassic,.xkarts,.xkartsJunior,.mallala]
    public static let all: [Self] = [.kart(.hindmarsh),.kart(.auscarts),.kart(.fortWayne)]
        + KartLayout.allCases.map(Self.layout) + DeckRoute.allCases.filter { $0 != .driftCity && !$0.isPowerPlay }.map(Self.deck)
        + WorldCircuit.allCases.filter { !northern.contains($0) && $0 != .powerKart && $0 != .kingston && $0 != .oxley && !$0.isVictorianPlan && !$0.isMoorePark }.map(Self.world)
        + [.deck(.driftCity)] + northern.map(Self.world) + [.world(.powerKart),.world(.kingston),.world(.oxley),.deck(.bibraLake),.deck(.joondalup),.deck(.malaga),.deck(.braybrook),.deck(.campbellfield),.deck(.moorabbin),
            .world(.moorePark),.world(.mooreInfield),.world(.mooreSprint),.world(.thomastown),.world(.bayswater)]
    public var name: String {
        switch self {
        case .world(let circuit): return circuit.rawValue
        case .deck(let route): return route.name
        case .kart(let venue): return venue.rawValue
        case .layout(let layout): return layout.venue.rawValue+" · "+layout.rawValue
        case .gp(let gp): return gp.rawValue
        }
    }

    /// The caller owns admission, terrain and reversal policy.
    public func makeCircuit(anticlockwise: Bool = false) -> Circuit {
        switch self {
        case .world(let site): return Circuit(world:site)
        case .deck(let route): return Circuit(deckRoute:route)
        case .kart(let venue): return Circuit(venue)
        case .gp(let gp): return Circuit(grandPrix:gp)
        case .layout(let layout): return Circuit(kartLayout:layout,anticlockwise:anticlockwise)
        }
    }
}

public enum Venue: String, CaseIterable, Sendable {
    case outdoor = "Alpine Park", indoor = "Dock 12", hindmarsh = "P1 Hindmarsh"
    case auscarts = "Auscarts Port Melbourne", fortWayne = "Rumble in Fort Wayne"
    case saltpan = "Saltpan Kart Club", theBend = "The Bend Kartdrome", monarto = "Monarto"
    case wandsworth = "Gravity MAX Wandsworth", stratford = "Gravity MAX Stratford"
    case edmonton = "TeamSport Edmonton", warrington = "TeamSport Warrington"
    case bibraLake = "Bibra Lake", joondalup = "Joondalup", malaga = "Malaga"
    case braybrook = "Braybrook", campbellfield = "Campbellfield", moorabbin = "Moorabbin"
    case driftCity = "Drift City · Onboard study"
    public var deckRoutes: [DeckRoute] { DeckRoute.allCases.filter { $0.venue == self } }
    public var kartLayouts: [KartLayout] { KartLayout.allCases.filter { $0.venue == self } }
    public var isIndoor: Bool { self == .indoor || self == .hindmarsh || self == .auscarts || self == .fortWayne || [.wandsworth,.stratford,.edmonton,.warrington,.bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin,.driftCity].contains(self) }
    public var label: String { isIndoor ? "Indoor" : "Outdoor" }
    // Estimated dry-surface grip relative to the tyre model.
    public var grip: Float {
        // The unmeasured Melbourne rental and Australian decks use the same rental tyre baseline
        // as Hindmarsh. Sealed still describes their floor and wear model.
        switch self {
        case .auscarts,.driftCity,.bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin:
            KartSurface.concrete.grip
        default: surface.grip
        }
    }
    // Tangent polygon and fillet radii. P1 is in relative plan units until calibrated below.
    var layout: [(Float, Float, Float, String)] {
        switch self {
        case .wandsworth,.stratford,.edmonton,.warrington,.bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin,.driftCity: return deckRoutes[0].plan
        case .theBend,.monarto: preconditionFailure("Use the aerial layout for this venue")
        case .auscarts: preconditionFailure("Use the illustrated Melbourne layout")
        case .fortWayne: return Self.rumblePlan
        case .saltpan:
            return [(73,0,11,"Clubhouse"),(76,51,17,"Salt Lake"),(30,57,13,"Causeway"),
                    (20,29,12,"Reed Bed"),(-9,33,12,"Esses"),(-24,69,16,"Long Left"),
                    (-70,65,13,"Windmill"),(-82,30,18,"Paddock"),(-59,0,15,"Home")]
        case .outdoor:
            return [(92,0,17,"Summit"),(92,59,21,"The Bowl"),(32,46,14,"Crossover"),
                    (32,106,19,"Ridge"),(-90,106,18,"Pines"),(-90,68,18,"Switchback"),
                    (-17,68,12,"Needle"),(-17,37,12,"Hook"),(-100,37,16,"West Bend"),
                    (-100,0,16,"Home")]
        case .hindmarsh:
            // Perspective-corrected approximation of the supplied map. X is
            // the race direction at the timing stripe. In the onboard the
            // T7/8, T9/10 and T11/12 tyre islands turn continuously. Their tangent
            // cuts nearly meet. The individual radii remain estimates.
            return [(17.2,0,10.2,"First left"),(17.1,30,5.3,"Double left"),
                    (4.5,33,5,"Left exit"),(8.9,6.95,4.55,"Tight right"),
                    (-4.2,6.95,4.55,"Fast right"),(-8.55,22.55,3.3,"Chicane in"),
                    (-2.9,24.5,4.1,"Chicane out"),(-1.8,32.1,4.35,"Back straight"),
                    (-29.45,31.9,6.18,"Long left"),(-30.85,17.7,5.39,"Left return"),
                    (-15.85,23.4,6.30,"Open right"),(-10.38,5.6,6.41,"Right exit"),
                    (-27.45,10.55,4.35,"Hairpin"),(-27.45,0,4.6,"Hairpin")]
        case .indoor:
            return [(47,0,10,"Loading Bay"),(47,43,12,"Gantry"),(19,43,10,"Fork"),
                    (19,18,8,"Infield"),(-7,18,8,"The Link"),(-7,54,13,"Warehouse"),
                    (-52,54,14,"Carousel"),(-52,0,11,"Shutters")]
        }
    }
}

public struct Corner: Codable, Equatable, Sendable {
    public let name: String
    public let number: Int
    public let start, apex, end, sign, radius: Float
    public var direction: String { sign > 0 ? "Left" : "Right" }
    public var code: String { String(format: "T%02d", number) }
}

public struct Section: Codable, Equatable, Sendable {
    public let point, forward: V
    public func across(_ offset: Float) -> V { point + left(forward) * offset }
}

/// Simulated rental-controller programmes, relative to the venue's full electric map.
public enum ElectricPower: String, CaseIterable, Codable {
    case training = "Training", club = "Club", full = "Full"
    public var torqueFraction: Float {
        switch self { case .training: 0.55; case .club: 0.78; case .full: 1 }
    }
    public var speedFraction: Float {
        switch self { case .training: 0.65; case .club: 0.84; case .full: 1 }
    }
}

public struct Circuit {
    var installation: TrackInstallation?
    public var venueRoads: [[V]] { installation?.site.roads ?? kartLayout?.siteRoads ?? [] }

    init(road compiled: TrackDocument.SampledRoad, width: Float, ribbon: TrackDocument.Ribbon,
         site: TrackDocument.Site, data: TrackDocument.Infrastructure, layoutID: String, layoutName: String, rules: TrackDocument.SessionRules?, reverse: Bool, context: CircuitID?) {
        anticlockwise = reverse && ribbon.rotateReverseFrame
        isReversed = reverse && !anticlockwise
        let frame = anticlockwise ? data.rotated! : data.forward
        installation = TrackInstallation(site:site,layoutID:layoutID,layoutName:layoutName,rules:rules,data:data,frame:frame,profile:ribbon.cross,
                                         surface:KartSurface(rawValue:ribbon.surface)!,grip:ribbon.grip)
        // Only older documents have a category. New scenes get an environment
        // and their own features, with no deck, layout or world lookup.
        grandPrix = nil
        if case .layout(let layout)? = context { kartLayout = layout } else { kartLayout = nil }
        switch context {
        case nil: venue = ribbon.environment == "Indoor" ? .indoor : .outdoor
        case .kart(let v): venue = v
        case .layout(let layout): venue = layout.venue
        case .deck(let route): venue = route.venue; deckRoute = route
        case .world(let world): venue = ribbon.environment == "Indoor" ? .indoor : .outdoor; worldCircuit = world
        case .gp: preconditionFailure("Unsupported comparison category")
        }
        self.width = width
        length = ribbon.length
        step = ribbon.step
        mapCenter = frame.center
        mapSpan = frame.span
        geographicScale = frame.scale
        siteFrame = frame.plan
        if kartLayout != nil || ribbon.rotateReverseFrame || site.scenery?.park != nil || site.scenery?.complex != nil { terrain = site.ground } else { venueTerrain = site.ground }
        road = compiled.sections
        corners = compiled.bends
        deckSamples = compiled.deck.map { DeckSample(z:$0.x,bank:$0.y,width:$0.z) }
        overpasses = isReversed ? frame.overpasses.map { wrap(-$0,length) }.sorted() : frame.overpasses
        if site.scenery?.park != nil { mappedKerbs = frame.kerbs }
        else if !frame.kerbs.isEmpty { installKerbs(frame.kerbs) }
    }

    public var kartSetup = KartSetup()
    public var electricPower: ElectricPower = .full
    private var scenario = TrackConditions()
    /// The mixed route closes in rain. No verified wet bypass is available.
    public var dryOnly: Bool { venue.isIndoor || worldCircuit == .kartmania }
    public var conditions: TrackConditions {
        get { scenario }
        set { scenario = sessionConditions(newValue) }
    }
    public func sessionConditions(_ proposed: TrackConditions) -> TrackConditions {
        if venue.isIndoor { return TrackConditions() }
        if dryOnly { return TrackConditions(timeOfDay:proposed.timeOfDay) }
        return proposed
    }
    // The generic indoor venue is shared by different buildings. Use the
    // published ACT floor material with the existing concrete preset. Its
    // coefficient is a transfer estimate, not a Canberra measurement.
    public var surface: KartSurface {
        if let installation { return installation.surface }
        return worldCircuit?.isVictorianPlan == true || worldCircuit?.isMoorePark == true || worldCircuit == .oxley || worldCircuit == .kingston || worldCircuit == .powerKart || worldCircuit == .ozEkarts ? .concrete : venue.surface
    }
    // Use the Hindmarsh rental handling baseline until we have measured
    // Elizabeth tyre data. Keep the sealed floor material for rendering.
    var dryGrip: Float {
        if let installation { return installation.grip }
        return worldCircuit?.isVictorianPlan == true || worldCircuit?.isMoorePark == true || worldCircuit == .oxley || worldCircuit == .kingston || worldCircuit == .powerKart || worldCircuit == .ozEkarts ? surface.grip : venue.grip
    }
    public var grip: Float { dryGrip*scenario.surfaceGrip }
    var geographicScale: Float = 1
    public var terrain: TerrainGrid? = nil
    public private(set) var venueTerrain: TerrainGrid? = nil
    public private(set) var worldCircuit: WorldCircuit? = nil
    public private(set) var isReversed = false
    public let grandPrix: GrandPrix?
    public internal(set) var deckRoute: DeckRoute?
    var deckSamples: [DeckSample] = []
    public internal(set) var overpasses: [Float] = []
    public let kartLayout: KartLayout?
    public let anticlockwise: Bool
    public let siteFrame: KartSiteFrame?
    public var name: String { forwardName + (isReversed ? " · Reverse" : "") }
    private var forwardName: String {
        if let installation, installation.site.scenery?.finish != nil {
            return installation.layoutName + (hasClubPaddock ? (anticlockwise ? " · ACW" : " · CW") : "")
        }
        if let worldCircuit { return worldCircuit.rawValue }
        if let deckRoute { return deckRoute.name }
        if let kartLayout {
            let direction = venue == .monarto ? (anticlockwise ? " · ACW" : " · CW") : ""
            return venue.rawValue+" · "+kartLayout.rawValue+direction
        }
        return grandPrix?.rawValue ?? venue.rawValue
    }
    public let venue: Venue
    public let mapCenter, mapSpan: V
    public let width, length, step: Float
    public internal(set) var corners: [Corner]
    public internal(set) var road: [Section]
    private(set) var mappedKerbs: [UInt8] = []
    private(set) var monartoCells: [SIMD2<UInt16>] = []
    mutating func registerMonarto(_ layout: KartLayout, bends: [Corner], scale: Float) {
        installKerbs(monartoEdges(layout,bends:bends,scale:scale))
    }
    private mutating func installKerbs(_ mask: [UInt8]) {
        mappedKerbs = mask
        monartoCells = .init(repeating:.zero,count:count)
        var n = SIMD2<UInt16>.zero
        for j in road.indices {
            let i = anticlockwise ? count-1-j : j
            monartoCells[i] = n
            for side in 0...1 {
                n[side] = (mappedKerbs[i] & (1 << side)) == 0 ? 0 : n[side]+1
            }
        }
    }
    public static let rippleSpacing: Float = 0.55
    public var kerbWidth: Float {
        if let installation { return installation.data.kerbWidth }
        return worldCircuit == .mallala || worldCircuit == .kartmania || worldCircuit == .pooraka || worldCircuit?.evanston == true || worldCircuit?.indoor == true || usesDeck || venue == .hindmarsh || venue == .auscarts || venue == .fortWayne ? 0 : 0.57
    }
    /// Estimated tie-ins on the two straights. The 386 m / 404 m
    /// resurfacing split is published. Its position relative to the
    /// simulator's timing line is inferred from the six infield turns.
    public func onMallalaLink(at station: Float) -> Bool {
        guard worldCircuit == .mallala else { return false }
        let s = wrap(isReversed ? -station : station,length)
        return (42..<428).contains(s)
    }
    public var kerbStart: Float { width/2 }
    public var wallOffset: Float {
        if let installation { return installation.data.wallOffset }
        if worldCircuit == .pooraka { return width/2+0.22 }
        if worldCircuit == .kartmania || worldCircuit?.evanston == true { return width/2+0.85 }
        if usesSitePlan { return width/2+8 }
        if venue.isIndoor && kerbWidth == 0 { return width/2 }
        return width/2 + (venue.isIndoor ? 0.65 : 2.45)
    }
    /// Pull the inside boundary back before its offset curve folds over
    /// at a tight apex. Outside run-off retains the full width.
    public func barrierOffset(index i: Int, side: Float) -> Float {
        if let installation {
            let reverse = isReversed || anticlockwise
            let c = installation.profile[index(reverse ? -i : i)]
            return (side > 0) != reverse ? c.z : c.w
        }
        if !holdenLimits.isEmpty {
            let q = holdenLimits[index(isReversed ? -i : i)]
            return (side > 0) != isReversed ? q.x : q.y
        }
        if usesDeck { return deckSamples[index(i)].width/2 }
        guard usesSitePlan else { return wallOffset }
        let a = road[index(i-2)].forward, b = road[index(i+2)].forward
        let curvature = atan2(dot(left(a),b),dot(a,b))/(4*step)
        guard curvature*side > 0.001 else { return wallOffset }
        return clamp(0.86/abs(curvature),width/2+0.6,wallOffset)
    }
    public func barrierPoint(index i: Int,side: Float) -> V {
        road[index(i)].across(side*barrierOffset(index:i,side:side))
    }
    public func barrierOffset(at station: Float, side: Float) -> Float {
        if usesDeck { return width(at:station)/2 }
        guard usesSitePlan || worldCircuit == .ozEkarts else { return wallOffset }
        let u = wrap(station,length)/step, i = Int(u)
        return lerp(barrierOffset(index:i,side:side),barrierOffset(index:i+1,side:side),u-Float(i))
    }
    public func hasKerb(at station: Float) -> Bool {
        guard kerbWidth > 0 else { return false }
        if !mappedKerbs.isEmpty { return mappedEdge(at:station) != 0 }
        if siteFrame != nil {
            let c = corner(at:station)
            return station >= c.start && station <= c.end
        }
        if worldCircuit?.southern == true { return southernKerb(station,side:nil) }
        guard grandPrix != nil else { return true }
        return corners.contains { station >= $0.start-9 && station <= $0.end+9 }
    }
    // Only the opening complex and fast chicane have kerb evidence.
    // The insides and T3/T5 exit curbs are estimated from the Pro Tour guide.
    private func southernKerb(_ station: Float,side: Float?) -> Bool {
        let s = wrap(station,length)
        for c in (isReversed ? corners.suffix(5) : corners.prefix(5)) {
            if side == nil || side == c.sign, s >= c.start && s <= c.end { return true }
            let number = isReversed ? corners.count+1-c.number : c.number
            if number == 3 || number == 5, side == nil || side == -c.sign {
                let exit = isReversed ? c.start-s : s-c.end
                if exit >= 0 && exit <= 9 { return true }
            }
        }
        return false
    }

    public func hasKerb(at station: Float,side: Float) -> Bool {
        if worldCircuit?.isVictorianPlan == true || worldCircuit?.isMoorePark == true || worldCircuit == .oxley || worldCircuit == .kingston || worldCircuit == .powerKart || worldCircuit == .ozEkarts { return false }
        if worldCircuit?.southern == true { return southernKerb(station,side:side) }
        if !mappedKerbs.isEmpty { return mappedEdge(at:station) & (side>0 ? 1 : 2) != 0 }
        guard siteFrame != nil else { return hasKerb(at:station) }
        let c = corner(at:station)
        return c.sign == side && station >= c.start && station <= c.end
    }
    public func speedLimit(_ vehicle: Vehicle) -> Float {
        if vehicle == .two { return vehicle.topSpeed/sprintFinalDriveScale }
        if vehicle == .four, let drive = rentalDrive { return drive.limit }
        if worldCircuit == .kranji && vehicle == .four { return 50/3.6 }
        if worldCircuit == .kartmania && vehicle == .four { return min(vehicle.topSpeed,65/3.6) }
        if worldCircuit == .genk && vehicle == .four { return 60/3.6 }
        if venue == .auscarts && vehicle == .four { return 55/3.6 }
        guard vehicle == .electric else { return vehicle.topSpeed }
        if let sessionRules { return sessionRules.electricLimit*electricPower.speedFraction }
        // Junior electric fleet is documented. Governor is a game estimate.
        if worldCircuit == .xkartsJunior { return 30/3.6*electricPower.speedFraction }
        if worldCircuit == .queenstown { return 40/3.6*electricPower.speedFraction }
        return (worldCircuit == .volt || worldCircuit == .ozEkarts ? 35/3.6 : (venue == .hindmarsh || venue == .driftCity || deckRoute?.isPowerPlay == true) ? 50/3.6 : vehicle.topSpeed)*electricPower.speedFraction
    }
    public var count: Int { road.count }
    public func index(_ i: Int) -> Int { (i % count + count) % count }
    public func station(_ i: Int) -> Float { Float(i) * step }
    public func section(_ s: Float) -> Section {
        let u = wrap(s, length) / step
        let a = road[index(Int(u))], b = road[index(Int(u)+1)], t = u - floor(u)
        return Section(point: a.point + (b.point-a.point)*t,
                       forward: planarUnit(a.forward + (b.forward-a.forward)*t))
    }
    public func delta(_ from: Float, _ to: Float) -> Float {
        wrap(to - from + length/2, length) - length/2
    }
    public func corner(at s: Float) -> Corner {
        for (i,c) in corners.enumerated() {
            let next = corners[(i+1)%corners.count]
            let hold = min(5, wrap(next.start-c.end,length)*0.5)
            if s+0.0005 < c.end + hold { return c }
        }
        return corners[0]
    }

    public init(_ venue: Venue) {
        if venue == .auscarts { self.init(melbourneMetres:450) }
        else if let layout = venue.kartLayouts.first { self.init(kartLayout:layout) }
        else if let route = venue.deckRoutes.first { self.init(deckRoute:route) }
        else { self.init(venue:venue,grandPrix:nil) }
    }

    private init(melbourneMetres metres: Float) {
        venue = .auscarts
        grandPrix = nil
        kartLayout = nil
        siteFrame = nil
        anticlockwise = false
        let path = Auscarts.ribbon()
        let scale = metres/path.distances.last!
        geographicScale = scale
        length = metres
        // Representative full width between barriers in the diagram.
        width = 29*scale
        let count = Int(ceil(metres/0.5))
        step = metres/Float(count)
        var index = 0, samples = [V]()
        for i in 0..<count {
            let d = Float(i)*step/scale
            while path.distances[index+1] < d { index += 1 }
            let t = (d-path.distances[index])/(path.distances[index+1]-path.distances[index])
            samples.append((path.points[index]+(path.points[index+1]-path.points[index])*t)*scale)
        }
        let low = samples.reduce(samples[0],simd_min), high = samples.reduce(samples[0],simd_max)
        mapCenter = (low+high)/2
        mapSpan = high-low
        let sections = samples.indices.map { i in
            Section(point:samples[i],forward:planarUnit(samples[(i+1)%count]-samples[(i+count-1)%count]))
        }
        road = sections
        let ds = step
        corners = Auscarts.turns.enumerated().map { turn, item in
            let (name,entry,tip,release) = item
            let apex = path.gates[tip]*scale
            let i = Int((apex/ds).rounded()), span = 3
            let a = sections[i-span].forward, b = sections[i+span].forward
            let angle = atan2(dot(left(a),b),dot(a,b))
            return Corner(name:name,number:turn+1,start:path.gates[entry]*scale,apex:apex,
                          end:path.gates[release]*scale,sign:angle > 0 ? 1 : -1,radius:Float(2*span)*ds/max(0.001,abs(angle)))
        }
    }

    // Keep the map trace fixed. Width is the guaranteed symmetric corridor
    // used by the racing line. The actual pavement extends to both faces.
    private var holdenLimits: [V] = []
    private func holdenFaces() -> [V] {
        // oz.onboard and the grid still, scaled to the game bumper.
        let rail: Float = 0.19
        var limits = road.enumerated().map { i,a -> V in
            let s = station(i)
            // Wider braking approach between the first sweeper and T2.
            let opening = clamp((17-abs(s-31))/9)
            let target: Float = 4.5 + 0.5*opening
            var room = V(repeating:target-wallOffset)
            let normal = left(a.forward)
            for b in road {
                let delta = b.point-a.point
                let projection = dot(delta,normal)
                guard abs(projection) > 0.0001 else { continue }
                // Where the normal meets the bisector with the competing
                // station. Leave rail depth on both sides of the divide.
                let reach = dot(delta,delta)/(2*abs(projection))-rail
                let k = projection > 0 ? 0 : 1
                room[k] = min(room[k],max(wallOffset,reach))
            }
            let half = target/2
            return V(min(room.x,max(half,target-room.y)),min(room.y,max(half,target-room.x)))
        }
        // Smooth the transitions on the closed loop without exceeding a cap.
        for _ in 0..<8 {
            let prior = limits
            for i in prior.indices {
                let avg = (prior[index(i-1)]+2*prior[i]+prior[index(i+1)])*0.25
                limits[i] = V(min(avg.x,prior[i].x),min(avg.y,prior[i].y))
            }
        }
        return limits
    }

    public init(world: WorldCircuit) {
        if world.isMoorePark || world.isVictorianPlan {
            let plan = world.isMoorePark ? MooreParkPlan.layout(world) : VictorianIndoorPlan.layout(world)
            self.init(mappedVenue:.indoor,turns:plan.turns,grid:plan.grid,
                      metres:world.metres,width:world.width,planNorth:V(0,-1),sampleSpacing:0.35)
            worldCircuit = world
        } else if world == .oxley {
            self.init(mappedVenue:.indoor,turns:OxleyPlan.turns,grid:OxleyPlan.grid,
                      metres:world.metres,width:world.width,planNorth:V(0,-1),sampleSpacing:0.35)
            worldCircuit = world
        } else if world == .kingston {
            self.init(mappedVenue:.indoor,turns:KingstonSprint.turns,grid:KingstonSprint.beam,
                      metres:world.metres,width:world.width,planNorth:V(0,-1),sampleSpacing:0.35)
            worldCircuit = world
        } else if world == .ozEkarts {
            self.init(mappedVenue:.indoor,turns:HoldenHill.turns,grid:HoldenHill.beam,metres:world.metres,
                      width:world.width,planNorth:V(0,-1),sampleSpacing:0.35)
            worldCircuit = world
            holdenLimits = holdenFaces()
        } else if world == .powerKart {
            self.init(mappedVenue:.indoor,turns:PowerKart.turns,grid:PowerKart.beam,metres:world.metres,width:world.width,sampleSpacing:0.6)
            worldCircuit = world
        } else if world == .pooraka {
            self.init(mappedVenue:.outdoor,turns:Pooraka.turns,grid:Pooraka.beam,metres:world.metres,
                      width:world.width,planNorth:V(1,0))
            worldCircuit = world
        } else if world == .nuriootpa {
            self.init(mappedVenue:.outdoor,turns:RobinsonPark.turns,grid:RobinsonPark.beam,metres:world.metres,width:world.width)
            worldCircuit = world
            if let siteFrame { mappedKerbs = edgeMask(RobinsonPark.kerbs,frame:siteFrame) }
        } else if world == .portElliot {
            self.init(mappedVenue:.outdoor, turns:PortElliot.turns, grid:V(573,1217),
                      metres:world.metres, width:world.width)
            worldCircuit = world
        } else {
            self.init(venue:world.indoor ? .indoor : .outdoor,grandPrix:nil,world:world)
        }
        venueTerrain = world == .portElliot ? PortElliotSurvey.ground : world.estimatedTerrain(for:self)
    }

    /// Reparameterise the same physical ribbon about the timing line.
    public func reversed() -> Circuit {
        var other = self
        other.isReversed.toggle()
        other.road = road.indices.map { i in
            let q = road[index(-i)]
            return Section(point:q.point,forward:-q.forward)
        }
        other.corners = corners.reversed().enumerated().map { i, c in
            Corner(name:worldCircuit == nil ? c.name : "Turn "+String(i+1),number:i+1,start:length-c.end,
                   apex:length-c.apex,end:length-c.start,sign:-c.sign,radius:c.radius)
        }
        other.deckSamples = deckSamples.indices.map { i in
            var cross = deckSamples[index(-i)]
            cross.bank = -cross.bank
            return cross
        }
        other.overpasses = overpasses.map { wrap(-$0,length) }.sorted()
        return other
    }

    public init(grandPrix: GrandPrix) {
        self.init(venue:.outdoor,grandPrix:grandPrix)
    }

    public init(deckRoute route: DeckRoute) {
        if route == .driftCity { self.init(drift:DriftStudy.guide) }
        else if route == .combined { self.init(joining: Circuit(deckRoute:.nitro), to: Circuit(deckRoute:.space)) }
        else { self.init(venue:route.venue,grandPrix:nil,route:route) }
    }

    // The legacy plan and the document profile use the same tangent, arc,
    // corner grouping and station sampler. Leave surveyed ribbons untouched.
    init(studio: TrackDocument.Layout) {
        self.init(venue:.indoor,grandPrix:nil,studio:studio)
    }

    private init(venue: Venue, grandPrix: GrandPrix?, route: DeckRoute? = nil,
                 world: WorldCircuit? = nil, studio: TrackDocument.Layout? = nil) {
        worldCircuit = world
        deckRoute = route
        kartLayout = nil
        anticlockwise = false
        siteFrame = nil
        self.venue = venue
        self.grandPrix = grandPrix
        let standardWidth: Float = world?.width ?? route?.width ?? grandPrix?.width ?? (venue == .hindmarsh ? 5.5 : (venue == .fortWayne ? 8 : venue.isIndoor ? 6.6 : 9))
        width = studio?.width ?? standardWidth
        let layout: [(Float,Float,Float,String)]
        if let studio {
            layout = studio.turns.map { ($0.x,$0.y,$0.radius,$0.name) }
        } else {
            layout = world?.plan ?? route?.plan ?? grandPrix?.layout ?? venue.layout
        }
        var turns = [Corner](), pieces = [(Float, (Float) -> Section)]()
        var cursor: Float = 0, last = V.zero
        func line(to next: V) {
            let origin = last, dir = planarUnit(next-last)
            pieces.append((cursor, { Section(point: origin + dir*$0, forward: dir) }))
            cursor += distance(last, next)
            last = next
        }
        func point(_ i: Int) -> V {
            let p = layout[(i + layout.count) % layout.count]
            return V(p.0, p.1)
        }
        for (i, item) in layout.enumerated() {
            let p = point(i), incoming = planarUnit(p-point(i-1)), outgoing = planarUnit(point(i+1)-p)
            let angle = acos(clamp(dot(incoming,outgoing), -1, 1))
            let sign: Float = dot(left(incoming),outgoing) > 0 ? 1 : -1
            let r = item.2, cut = r*tan(angle/2)
            let entry = p - incoming*cut, center = entry + left(incoming)*r*sign
            line(to: entry)
            let start = cursor, initial = atan2(incoming.y,incoming.x)
            pieces.append((start, { d in
                let tangent = unit(initial + d*sign/r)
                return Section(point: center - left(tangent)*r*sign, forward: tangent)
            }))
            cursor += r*angle
            last = p + outgoing*cut
            guard !item.3.isEmpty else { continue }
            if let previous = turns.last, previous.name == item.3 {
                // A continuous compound bend is one lesson and one apex.
                turns.removeLast()
                turns.append(Corner(name:item.3,number:previous.number,start:previous.start,
                                    apex:(cursor+previous.start)/2,end:cursor,sign:r < previous.radius ? sign : previous.sign,radius:min(previous.radius,r)))
            } else {
                turns.append(Corner(name:item.3,number:turns.count+1,start:start,apex:(cursor+start)/2,
                                    end:cursor,sign:sign,radius:r))
            }
        }
        line(to: .zero)
        let metres: Float = world?.metres ?? route?.metres ?? grandPrix?.length ?? venue.publishedLength ?? cursor
        let n = Int(ceil(metres / (grandPrix != nil ? 2 : venue == .hindmarsh || route != nil ? 0.5 : 0.8)))
        let ds = metres / Float(n)
        var horizontal: [Float] = [0]
        if let route {
            for i in 0..<n {
                let rise = route.height(Float(i+1)*ds)-route.height(Float(i)*ds)
                horizontal.append(horizontal[i]+sqrt(ds*ds-rise*rise))
            }
        }
        let scale = (route == nil ? metres : horizontal[n])/cursor
        func stationForPlan(_ d: Float) -> Float {
            let x = d*scale
            guard route != nil else { return x }
            var lo = 0, hi = n
            while hi-lo > 1 {
                let mid = (hi+lo)/2
                if horizontal[mid] <= x { lo = mid } else { hi = mid }
            }
            return (Float(lo)+(x-horizontal[lo])/(horizontal[hi]-horizontal[lo]))*ds
        }
        geographicScale = scale
        let low = layout.reduce(V.zero) { simd_min($0,V($1.0,$1.1)) }*scale
        let high = layout.reduce(V.zero) { simd_max($0,V($1.0,$1.1)) }*scale
        mapCenter = (high+low)*0.5
        mapSpan = high-low
        length = metres
        corners = turns.map {
            Corner(name:$0.name,number:$0.number,start:stationForPlan($0.start),apex:stationForPlan($0.apex),
                   end:stationForPlan($0.end),sign:$0.sign,radius:$0.radius*scale)
        }
        step = ds
        road = (0..<n).map { i in
            let s = (route == nil ? ds * Float(i) : horizontal[i])/scale, piece = pieces.last(where: { $0.0 <= s })!
            let sample = piece.1(s - piece.0)
            return Section(point:sample.point*scale,forward:sample.forward)
        }
        if let route {
            // Blend crossfall through the banked upper bends, tapering to
            // level in the merge lane and at the foot of each ramp.
            let banked = venue == .wandsworth || venue == .stratford
            let sections = road
            deckSamples = (0..<n).map { i in
                let a = sections[(i+n-5)%n].forward, b = sections[(i+5)%n].forward
                let z = route.height(ds*Float(i))
                let semiOval = route == .wandsworth && Float(i)*ds < 44
                let blend = semiOval ? Float(1) : clamp(z/2)
                let bank = banked ? clamp(-atan2(dot(left(a),b),dot(a,b))*0.14,-0.10,0.10)*blend : 0
                return DeckSample(z:z,bank:bank,width:route.width)
            }
            overpasses = findOverpasses()
        }
    }
}

// A single continuous test section. The unused ends extend well beyond both
// timing gates. No lap crosses the discontinuity between the two ends.
extension Circuit {
    public init(section shape: FormulaSection) {
        kartLayout = nil
        anticlockwise = false
        siteFrame = nil
        grandPrix = nil
        mapCenter = V(360,0)
        mapSpan = V(800,500)
        venue = .outdoor
        width = 14
        let radius = shape.radius, sign = shape.sign, angle = shape.angle
        let entry: Float = 360, end = entry+radius*angle
        corners = [Corner(name:shape.name,number:1,start:entry,apex:(entry+end)/2,end:end,sign:sign,radius:radius)]
        length = ceil(end+500)
        step = 1
        road = (0..<Int(length)).map { i in
            let s = Float(i)
            let a = clamp((s-entry)/radius,0,angle)
            let f = unit(sign*a)
            let center = V(entry,sign*radius)
            let p = center-left(f)*(radius*sign)+f*(min(0,s-entry)+max(0,s-end))
            return Section(point:p,forward:f)
        }
    }
}
