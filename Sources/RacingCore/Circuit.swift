import Foundation
import simd

public typealias V = SIMD2<Float>
public func left(_ v: V) -> V { V(-v.y, v.x) }
public func unit(_ angle: Float) -> V { V(cos(angle), sin(angle)) }
public func clamp(_ x: Float, _ a: Float = 0, _ b: Float = 1) -> Float { min(b, max(a, x)) }
public func wrap(_ x: Float, _ period: Float) -> Float { x - floor(x / period) * period }
public func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

public enum Venue: String, CaseIterable {
    case outdoor = "Alpine Park", indoor = "Dock 12", hindmarsh = "P1 Hindmarsh"
    case auscarts = "Auscarts Port Melbourne", fortWayne = "Rumble in Fort Wayne"
    case saltpan = "Saltpan Kart Club", theBend = "The Bend Kartdrome", monarto = "Monarto"
    case wandsworth = "Gravity MAX Wandsworth", stratford = "Gravity MAX Stratford"
    case edmonton = "TeamSport Edmonton", warrington = "TeamSport Warrington"
    public var deckRoutes: [DeckRoute] { DeckRoute.allCases.filter { $0.venue == self } }
    public var kartLayouts: [KartLayout] { KartLayout.allCases.filter { $0.venue == self } }
    public var isIndoor: Bool { self == .indoor || self == .hindmarsh || self == .auscarts || self == .fortWayne || [.wandsworth,.stratford,.edmonton,.warrington].contains(self) }
    public var label: String { isIndoor ? "Indoor" : "Outdoor" }
    // Estimated dry-surface grip relative to the tyre model.
    public var grip: Float { surface.grip }
    // Tangent polygon and fillet radii. P1 is in relative plan units until calibrated below.
    var layout: [(Float, Float, Float, String)] {
        switch self {
        case .wandsworth,.stratford,.edmonton,.warrington: return deckRoutes[0].plan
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

public struct Corner {
    public let name: String
    public let number: Int
    public let start, apex, end, sign, radius: Float
    public var direction: String { sign > 0 ? "Left" : "Right" }
    public var code: String { String(format: "T%02d", number) }
}

public struct Section {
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
    public var kartSetup = KartSetup()
    public var electricPower: ElectricPower = .full
    private var scenario = TrackConditions()
    public var conditions: TrackConditions {
        get { scenario }
        set { scenario = venue.isIndoor ? TrackConditions() : newValue }
    }
    public var grip: Float { venue.grip*scenario.surfaceGrip }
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
    public static let rippleSpacing: Float = 0.55
    public var kerbWidth: Float { worldCircuit?.indoor == true || deckRoute != nil || venue == .hindmarsh || venue == .auscarts || venue == .fortWayne ? 0 : 0.57 }
    public var kerbStart: Float { width/2 }
    public var wallOffset: Float {
        if kartLayout != nil { return width/2+8 }
        if venue.isIndoor && kerbWidth == 0 { return width/2 }
        return width/2 + (venue.isIndoor ? 0.65 : 2.45)
    }
    /// Pull the inside boundary back before its offset curve folds over
    /// at a tight apex. Outside run-off retains the full width.
    public func barrierOffset(index i: Int, side: Float) -> Float {
        if deckRoute != nil { return deckSamples[index(i)].width/2 }
        guard kartLayout != nil else { return wallOffset }
        let a = road[index(i-2)].forward, b = road[index(i+2)].forward
        let curvature = atan2(dot(left(a),b),dot(a,b))/(4*step)
        guard curvature*side > 0.001 else { return wallOffset }
        return clamp(0.86/abs(curvature),width/2+0.6,wallOffset)
    }
    public func barrierPoint(index i: Int,side: Float) -> V {
        road[index(i)].across(side*barrierOffset(index:i,side:side))
    }
    public func barrierOffset(at station: Float, side: Float) -> Float {
        if deckRoute != nil { return width(at:station)/2 }
        guard kartLayout != nil else { return wallOffset }
        let u = wrap(station,length)/step, i = Int(u)
        return lerp(barrierOffset(index:i,side:side),barrierOffset(index:i+1,side:side),u-Float(i))
    }
    public func hasKerb(at station: Float) -> Bool {
        guard kerbWidth > 0 else { return false }
        if siteFrame != nil {
            let c = corner(at:station)
            return station >= c.start && station <= c.end
        }
        guard grandPrix != nil else { return true }
        return corners.contains { station >= $0.start-9 && station <= $0.end+9 }
    }
    public func hasKerb(at station: Float,side: Float) -> Bool {
        guard siteFrame != nil else { return hasKerb(at:station) }
        let c = corner(at:station)
        return c.sign == side && station >= c.start && station <= c.end
    }
    public func speedLimit(_ vehicle: Vehicle) -> Float {
        if vehicle == .two { return vehicle.topSpeed/sprintFinalDriveScale }
        if venue == .edmonton && vehicle == .four { return 45*0.44704 }
        if worldCircuit == .kranji && vehicle == .four { return 50/3.6 }
        if worldCircuit == .genk && vehicle == .four { return 60/3.6 }
        if venue == .auscarts && vehicle == .four { return 55/3.6 }
        guard vehicle == .electric else { return vehicle.topSpeed }
        if worldCircuit == .queenstown { return 40/3.6*electricPower.speedFraction }
        return (worldCircuit == .volt ? 35/3.6 : venue == .hindmarsh ? 50/3.6 : vehicle.topSpeed)*electricPower.speedFraction
    }
    public var count: Int { road.count }
    public func index(_ i: Int) -> Int { (i % count + count) % count }
    public func station(_ i: Int) -> Float { Float(i) * step }
    public func section(_ s: Float) -> Section {
        let u = wrap(s, length) / step
        let a = road[index(Int(u))], b = road[index(Int(u)+1)], t = u - floor(u)
        return Section(point: a.point + (b.point-a.point)*t,
                       forward: normalize(a.forward + (b.forward-a.forward)*t))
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
            Section(point:samples[i],forward:normalize(samples[(i+1)%count]-samples[(i+count-1)%count]))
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

    public init(world: WorldCircuit) {
        if world == .nuriootpa {
            self.init(mappedVenue:.outdoor,turns:RobinsonPark.turns,grid:RobinsonPark.beam,metres:world.metres,width:world.width)
            worldCircuit = world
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
        if route == .combined { self.init(joining: Circuit(deckRoute:.nitro), to: Circuit(deckRoute:.space)) }
        else { self.init(venue:route.venue,grandPrix:nil,route:route) }
    }

    private init(venue: Venue, grandPrix: GrandPrix?, route: DeckRoute? = nil, world: WorldCircuit? = nil) {
        worldCircuit = world
        deckRoute = route
        kartLayout = nil
        anticlockwise = false
        siteFrame = nil
        self.venue = venue
        self.grandPrix = grandPrix
        width = world?.width ?? route?.width ?? grandPrix?.width ?? (venue == .hindmarsh ? 5.5 : (venue == .fortWayne ? 8 : venue.isIndoor ? 6.6 : 9))
        let layout = world?.plan ?? route?.plan ?? grandPrix?.layout ?? venue.layout
        var turns = [Corner](), pieces = [(Float, (Float) -> Section)]()
        var cursor: Float = 0, last = V.zero
        func line(to next: V) {
            let origin = last, dir = normalize(next-last)
            pieces.append((cursor, { Section(point: origin + dir*$0, forward: dir) }))
            cursor += distance(last, next)
            last = next
        }
        func point(_ i: Int) -> V {
            let p = layout[(i + layout.count) % layout.count]
            return V(p.0, p.1)
        }
        for (i, item) in layout.enumerated() {
            let p = point(i), incoming = normalize(p-point(i-1)), outgoing = normalize(point(i+1)-p)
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
