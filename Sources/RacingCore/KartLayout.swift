import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Routes through the two South Australian outdoor complexes.
public enum KartLayout: String, CaseIterable, Sendable {
    case bendGP = "Grand Prix", bendSprint = "Sprint", bendChallenge = "Challenge"
    case monartoA = "A Track", monartoB = "B Track", monartoC = "C Track", monartoD = "D Track"

    public var venue: Venue {
        switch self {
        case .bendGP,.bendSprint,.bendChallenge: .theBend
        default: .monarto
        }
    }
    public var metres: Int {
        switch self {
        case .bendGP: 1172
        case .bendSprint: 440
        case .bendChallenge: 680
        case .monartoA: 1020
        case .monartoB: 840
        case .monartoC: 780
        case .monartoD: 580
        }
    }
    var grid: V {
        switch self {
        case .bendGP: V(403,557)
        case .bendSprint: V(369,557)
        case .bendChallenge: V(476,416)
        default: V(280,513)
        }
    }

    // Hand-traced at the same scale and orientation across each site's
    // routes. Four points describe one cubic, each further triple extends
    // the same numbered bend. Gaps between bends are straight tangents.
    var turns: [MappedTurn] {
        if venue == .monarto { return monartoTurns }
        let t1 = MappedTurn("Paddock sweep", [V(309,557),V(237,557),V(191,549),V(197,485)])
        let t2 = MappedTurn("First hairpin", [V(197,485),V(202,427),V(262,417),V(271,461)])
        let t3 = MappedTurn("Valley", [V(271,461),V(278,510),V(323,512),V(359,492)])
        let t4 = MappedTurn("Crest", [V(359,492),V(387,475),V(399,441),V(423,454),V(439,461),V(447,480),V(460,487)])
        let t5 = MappedTurn("Infield left", [V(460,487),V(480,502),V(507,495),V(517,478)])
        let crest = MappedTurn("Crossover", [V(517,478),V(537,442),V(518,432),V(496,424)])
        let loop = MappedTurn("North entry", [V(468,414),V(418,396),V(409,355),V(439,321)])
        let north = MappedTurn("North sweeper", [V(439,321),V(453,301),V(486,298),V(517,293),V(566,285),V(595,299),V(595,341)])
        let cut = MappedTurn("Return", [V(595,365),V(595,384),V(588,407),V(615,398)])
        let east = MappedTurn("East sweep", [V(615,398),V(675,377),V(756,389),V(783,426),V(796,444),V(791,453),V(773,457)])
        let kink = MappedTurn("East kink", [V(773,457),V(750,460),V(744,475),V(737,488)])
        let esses = MappedTurn("Lower esses", [V(737,488),V(728,511),V(712,516),V(689,520)])
        let hook = MappedTurn("Hook", [V(670,524),V(635,531),V(628,521),V(637,494)])
        let pin = MappedTurn("Switchback", [V(637,494),V(659,440),V(627,444),V(614,457)])
        let approach = MappedTurn("Home approach", [V(590,484),V(581,494),V(572,503),V(573,521)])
        let last = MappedTurn("Main straight", [V(573,521),V(575,547),V(563,557),V(541,557)])
        switch self {
        case .bendSprint:
            let split = MappedTurn("Sprint link", [V(460,487),V(473,495),V(475,515),V(463,532)])
            let finish = MappedTurn("Main straight", [V(463,532),V(454,547),V(434,557),V(409,557)])
            return [t1,t2,t3,t4,split,finish]
        case .bendChallenge:
            let link = MappedTurn("Challenge link", [V(590,484),V(576,500),V(566,516),V(547,508)])
            let elbow = MappedTurn("Link exit", [V(547,508),V(523,501),V(521,483),V(525,468)])
            let startBend = MappedTurn("Timing bend", [V(525,468),V(532,437),V(513,430),V(496,424)])
            return [loop,north,cut,east,kink,esses,hook,pin,link,elbow,startBend]
        default:
            return [t1,t2,t3,t4,t5,crest,loop,north,cut,east,kink,esses,hook,pin,approach,last]
        }
    }

    public var pitRoad: [V] {
        if venue == .theBend {
            return [V(286,566),V(450,566),V(483,577),V(509,580),V(548,580),V(574,565)]
        }
        // North merge to café-side merge in the supplied 2330 × 2674 px aerial.
        // Register the timing stripe (548,1108) to the master venue drawing,
        // using the grid straight and its tangent points to orient and scale it.
        // The two drawings disagree at the mouths. Register each endpoint
        // to its shared master knot (74,479) and (488,484). Align the first
        // handle with the hairpin and the last with the incoming diagonal.
        let pixels = [
            V(684,284),V(589,281),V(453,305),V(391,340),
            V(328,376),V(287,442),V(296,522),
            V(302,586),V(336,679),V(351,735),
            V(361,775),V(360,820),V(371,880),
            V(380,950),V(381,1117),V(386,1185),
            V(389,1285),V(402,1398),V(391,1485),
            V(379,1570),V(354,1652),V(369,1720),
            V(382,1783),V(416,1827),V(489,1868),
            V(552,1904),V(610,1907),V(664,1940)
        ]
        return MappedTurn("Paddock lane",pixels.map {
            grid + V($0.y-1108,548-$0.x)*0.25
        }).sampled(maxStep:3)
    }
    // On the Monarto aerial the paved service lane alongside the timing cabin
    // is about three quarters of the width of the 7.2 m racing straight.
    public var pitHalfWidth: Float { venue == .theBend ? 2.1 : 2.7 }

    /// Unused connections remain visible on the surrounding pavement.
    /// Coordinates use the same aerial frame as the timed road.
    public var siteRoads: [[V]] {
        var paths = venue.kartLayouts.map { layout in
            [layout.turns.last!.points.last!] + layout.turns.flatMap { $0.sampled(maxStep:3) }
        }
        if venue == .theBend {
            let links = [
                [V(291,557),V(200,555),V(159,495),V(170,433),V(178,390),V(191,392),V(237,389),V(269,385),V(268,401),V(271,461)],
                [V(400,454),V(438,424),V(401,331),V(444,280),V(481,236),V(551,239),V(583,295),V(611,350),V(637,380),V(700,389)],
                [V(541,557),V(604,553),V(637,590),V(704,569),V(774,548),V(835,508),V(795,444)]
            ]
            paths += links.map { MappedTurn("",$0).sampled(maxStep:3) }
        }
        return paths
    }

    private var monartoTurns: [MappedTurn] {
        let pit = MappedTurn("Pit hairpin", [V(116,522),V(79,524),V(73,510),V(74,479),V(75,451),V(79,435),V(108,430)])
        let left = MappedTurn("Infield hook", [V(288,402),V(326,396),V(323,372),V(294,346),V(282,334),V(270,330),V(250,332)])
        let west = MappedTurn("West hairpin", [V(154,343),V(112,349),V(108,319),V(132,292)])
        let tip = MappedTurn("Far hairpin", [V(280,148),V(300,128),V(330,139),V(326,173)])
        let link = MappedTurn("Cross circuit", [V(316,237),V(308,267),V(336,287),V(361,266)])
        let top = MappedTurn("Outer loop", [V(501,150),V(527,129),V(587,127),V(594,152),V(598,166),V(599,190),V(597,202),V(596,214),V(586,225),V(572,237)])
        let elbow = MappedTurn("Paddock elbow", [V(450,335),V(430,352),V(437,374),V(459,389)])
        let last = MappedTurn("Home kink", [V(486,405),V(515,422),V(518,438),V(502,462)])
        let grid = MappedTurn("Grid entry", [V(488,484),V(479,499),V(471,503),V(451,504)])
        let innerEntry = MappedTurn("Infield hook", [V(287,402),V(328,394),V(316,368),V(295,348)])
        let shortWest = MappedTurn("West link", [V(295,348),V(271,326),V(243,313),V(247,277),V(250,245),V(289,252),V(313,265)])
        let shortEast = MappedTurn("Diagonal", [V(316,237),V(312,260),V(325,274),V(345,291)])
        let join = MappedTurn("Diagonal exit", [V(405,343),V(429,365),V(452,383),V(476,399)])
        switch self {
        case .monartoA: return [pit,left,west,tip,link,top,elbow,last,grid]
        case .monartoB:
            let joinNorth = MappedTurn("North link", [V(313,265),V(330,276),V(345,280),V(361,266)])
            return [pit,innerEntry,shortWest,joinNorth,top,elbow,last,grid]
        case .monartoC: return [pit,left,west,tip,shortEast,join,last,grid]
        default:
            let inside = MappedTurn("Inner hairpin", [V(295,348),V(271,326),V(243,313),V(247,277),V(251,245),V(299,246),V(340,284)])
            return [pit,innerEntry,inside,join,last,grid]
        }
    }
}

struct MappedTurn {
    let name: String
    let points: [V]
    init(_ name: String,_ points: [V]) { self.name = name; self.points = points }
    func sampled(maxStep: Float) -> [V] {
        var path = [points[0]]
        for j in stride(from:0,to:points.count-1,by:3) {
            let a = points[j], b = points[j+1], c = points[j+2], d = points[j+3]
            let n = max(4,Int(ceil((distance(a,b)+distance(b,c)+distance(c,d))/maxStep)))
            for k in 1...n {
                let t = Float(k)/Float(n), u = 1-t
                path.append(a*(u*u*u)+b*(3*u*u*t)+c*(3*u*t*t)+d*(t*t*t))
            }
        }
        return path
    }

}

/// Converts aerial coordinates to the simulator's grid-centred, forward-X
/// frame. Kept by the circuit so buildings and alternative links share it.
public struct KartSiteFrame: Codable, Equatable, Sendable {
    let origin, direction: V
    let scale: Float
    public func point(_ p: V) -> V {
        let d = (p-origin)*scale
        return V(dot(d,direction),-dot(d,left(direction)))
    }
    public fileprivate(set) var planCenter = V.zero, planSpan = V.zero
    public let mapUp: V
}

extension Circuit {
    public init(kartLayout layout: KartLayout, anticlockwise reverse: Bool = false) {
        self.init(mappedVenue:layout.venue, layout:layout, turns:layout.turns, grid:layout.grid,
                  metres:Float(layout.metres), width:layout.venue == .monarto ? 7.2 : 8,
                  anticlockwise:reverse && layout.venue == .monarto)
    }

    init(mappedVenue: Venue, layout: KartLayout? = nil, turns: [MappedTurn], grid: V,
         metres: Float, width: Float, anticlockwise: Bool = false, planNorth: V? = nil, sampleSpacing: Float = 0.8) {
        venue = mappedVenue
        kartLayout = layout
        self.anticlockwise = anticlockwise
        grandPrix = nil
        self.width = width
        let last = turns.last!.points.last!, first = turns[0].points[0]
        let dir = normalize(first-last)
        let origin = last+dir*dot(grid-last,dir)
        var path = [origin], distances: [Float] = [0], bends = [Corner]()
        func append(_ p: V) {
            let ds = distance(path.last!,p)
            if ds > 0.0001 { distances.append(distances.last!+ds); path.append(p) }
        }
        for (i,turn) in turns.enumerated() {
            let pts = turn.points
            append(pts[0])
            let entry = distances.last!, firstIndex = path.count-1
            for p in turn.sampled(maxStep:1) { append(p) }
            let end = distances.last!
            var angle: Float = 0
            for j in (firstIndex+1)..<(path.count-1) {
                let before = path[j]-path[j-1], after = path[j+1]-path[j]
                angle -= atan2(dot(left(before),after),dot(before,after))
            }
            bends.append(Corner(name:turn.name,number:i+1,start:entry,apex:(entry+end)/2,end:end,
                                sign:angle>0 ? 1 : -1,radius:(end-entry)/max(abs(angle),0.04)))
        }
        append(origin)
        let total = metres, scale = total/distances.last!
        let heading = anticlockwise ? -dir : dir
        // A rotated source must use the same Y reflection as point(_:).
        let north = planNorth.map { V(dot($0,heading),-dot($0,left(heading))) }
            ?? (venue == .monarto ? -heading : left(heading))
        var frame = KartSiteFrame(origin:origin,direction:heading,scale:scale,mapUp:north)
        length = total
        let count = Int(ceil(total/sampleSpacing)), ds = total/Float(count)
        step = ds
        var j = 0
        var sampled = [V]()
        for i in 0..<count {
            let s = Float(i)*ds/scale
            while j+2 < path.count && distances[j+1]<s { j += 1 }
            let t = (s-distances[j])/(distances[j+1]-distances[j])
            sampled.append(frame.point(path[j]+(path[j+1]-path[j])*t))
        }
        if anticlockwise { sampled = [sampled[0]]+sampled.dropFirst().reversed() }
        road = sampled.indices.map { i in
            Section(point:sampled[i],forward:normalize(sampled[(i+1)%count]-sampled[(i+count-1)%count]))
        }
        let low = sampled.reduce(V.zero,simd_min), high = sampled.reduce(V.zero,simd_max)
        mapCenter = (high+low)/2
        mapSpan = high-low
        let east = -left(north)
        let projected = sampled.map { V(dot($0,east),dot($0,north)) }
        let lo = projected.reduce(V.zero,simd_min), hi = projected.reduce(V.zero,simd_max)
        let mid = (lo+hi)/2
        frame.planCenter = mid.x*east+mid.y*north
        frame.planSpan = hi-lo
        siteFrame = frame
        let reversed = anticlockwise
        corners = (reversed ? Array(bends.reversed()) : bends).enumerated().map { i,c in
            Corner(name:c.name,number:i+1,start:reversed ? total-c.end*scale : c.start*scale,
                   apex:reversed ? total-c.apex*scale : c.apex*scale,end:reversed ? total-c.start*scale : c.end*scale,
                   sign:reversed ? -c.sign : c.sign,radius:c.radius*scale)
        }
        if let layout, layout.venue == .monarto {
            registerMonarto(layout,bends:bends,scale:scale)
        }
    }
}
