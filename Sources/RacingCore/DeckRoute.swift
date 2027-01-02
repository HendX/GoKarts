import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Venue lengths and Gravity widths are published. The tangent plans, ramp
/// positions, deck clearances and camber are engineering reconstructions.
public enum DeckRoute: String, CaseIterable, Sendable {
    case wandsworth = "Wandsworth", nitro = "Nitro", space = "SpaceKart", combined = "Super Track"
    case edmonton = "Edmonton", warrington = "Warrington"

    case bibraLake = "Bibra Lake", joondalup = "Joondalup", malaga = "Malaga"
    case braybrook = "Braybrook", campbellfield = "Campbellfield", moorabbin = "Moorabbin"
    public var isPowerPlay: Bool { isPerth || isVictorianRental }
    public var isVictorianRental: Bool { self == .braybrook || self == .campbellfield || self == .moorabbin }
    public var isPerth: Bool { self == .bibraLake || self == .joondalup || self == .malaga }
    case driftCity = "Elizabeth South"

    public var venue: Venue {
        switch self {
        case .bibraLake: .bibraLake
        case .joondalup: .joondalup
        case .malaga: .malaga
        case .braybrook: .braybrook
        case .campbellfield: .campbellfield
        case .moorabbin: .moorabbin
        case .driftCity: .driftCity
        case .wandsworth: .wandsworth
        case .nitro, .space, .combined: .stratford
        case .edmonton: .edmonton
        case .warrington: .warrington
        }
    }
    public var name: String { venue == .stratford ? venue.rawValue + " · " + rawValue : venue.rawValue }
    public var metres: Float {
        switch self {
        case .bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin: 200 // Operator family estimate only
        case .driftCity: DriftStudy.guide.distance.last!
        case .wandsworth: 181
        case .nitro: 191
        case .space: 194
        case .combined: 385
        case .edmonton: 800
        case .warrington: 1000
        }
    }
    public var width: Float {
        switch self {
        case .bibraLake,.joondalup,.malaga,.braybrook,.campbellfield,.moorabbin,.driftCity: 5.75
        case .wandsworth: 5
        case .nitro, .combined: 4.5
        case .space: 5.5
        case .edmonton, .warrington: 7
        }
    }

    // In each single loop the timing straight goes through (0,0) towards +x.
    // Stratford's end hairpins open to connect the two modules.
    var plan: [(Float,Float,Float,String)] {
        switch self {
        // Oblique WA drawings, in rectified diagram units. The local x axis
        // follows the start stripe's outward normal. See PowerPlay.md.
        case .bibraLake:
            [(145,0,58,"Return"),
             (145,122,58,"Return"),
             (-465,122,168,"Bridge"),
             (-465,-220,53,"Descent"),
             (-235,-220,49,"Hook"),
             (-235,-116,49,"Hook"),
             (-392,-116,43,"Kink"),
             (-392,-10,43,"Switch"),
             (-550,-10,52,"Tunnel"),
             (-550,164,70,"Tunnel"),
             (-225,164,62,"Exit"),
             (-225,0,49,"Home")]
        case .joondalup:
            [(95,0,110,"Offset"),
             (227,-60,61,"Return"),
             (227,107,59,"Return"),
             (-267,107,157,"Bridge"),
             (-267,-385,54,"Descent"),
             (-94,-385,95,"Offset"),
             (-20,-344,86,"Switch"),
             (72,-344,48,"Hook"),
             (72,-238,48,"Hook"),
             (-134,-238,65,"Infield"),
             (-134,-101,50,"Esses"),
             (-349,-101,45,"Tunnel"),
             (-349,155,66,"Tunnel"),
             (-125,155,53,"Exit"),
             (-125,0,48,"Home")]
        case .malaga:
            [(196,0,56,"Return"),
             (196,120,56,"Return"),
             (-232,120,136,"Climb"),
             (-232,-247,92,"Bridge"),
             (97,-247,56,"Hook"),
             (97,-121,56,"Hook"),
             (-169,-121,92,"Offset"),
             (-268,-173,80,"Switch"),
             (-352,-173,51,"Tunnel"),
             (-352,165,73,"Tunnel"),
             (-144,165,52,"Exit"),
             (-144,0,43,"Home")]
        // Victorian directory tiles, registered as described in PowerPlay.md.
        case .braybrook:
            [(135,0,59,"Return"),
             (135,138,59,"Return"),
             (-246,138,119,"Bridge"),
             (-246,-195,102,"Descent"),
             (-212,-315,105,"Offset"),
             (-212,-553,61,"Hook"),
             (-80,-553,61,"Hook"),
             (-80,-202,50,"Switch"),
             (-188,-202,50,"Link"),
             (-188,-65,81,"Infield"),
             (-283,31,83,"Kink"),
             (-283,185,67,"Tunnel"),
             (-91,185,59,"Exit"),
             (-91,0,54,"Home")]
        case .campbellfield:
            [(168,0,74,"Start"),
             (77,-229,65,"Climb"),
             (-449,-21,116,"Bridge"),
             (-327,287,60,"Hook"),
             (-207,239,60,"Hook"),
             (-274,72,54,"Return"),
             (-434,136,53,"Tunnel"),
             (-502,-36,63,"Exit"),
             (-273,-127,49,"Offset"),
             (-223,0,52,"Home")]
        case .moorabbin:
            [(135,0,54,"Return"),
             (135,116,54,"Return"),
             (-197,116,100,"Bridge"),
             (-197,-180,82,"Descent"),
             (-262,-311,94,"Offset"),
             (-262,-512,59,"Hook"),
             (-126,-512,59,"Hook"),
             (-126,-252,82,"Infield"),
             (-263,-178,85,"Kink"),
             (-263,156,78,"Tunnel"),
             (-117,156,56,"Exit"),
             (-117,0,48,"Home")]
        case .driftCity:
            preconditionFailure("Use the filmed guide via Circuit(deckRoute:)")
        case .wandsworth:
            [(19,0,5.6,"Semi-oval"),(19,23,7,"Gallery"),(-6,23,4.5,"Chicane"),
             (-15,31,7.8,"Spiral ramp"),(-26,23,8.2,"Spiral ramp"),(-24,10,8.6,"Spiral ramp"),
             (-12,7,6,"Spiral ramp"),(6,12,5.5,"Flyover"),(6,-12,5.8,"Descent"),(-24,-12,5.8,"Lower return"),(-24,0,5.8,"Home")]
        case .nitro:
            [(19,0,4.99,"Link hairpin"),(19,10,4.99,"Link hairpin"),(-9,10,4.6,"Gallery"),
             (-9,25,6,"Upper bend"),(-27,25,6,"Bridge approach"),(-27,-14,6,"Down ramp"),
             (-48,-14,6,"Lower hairpin"),(-48,0,6,"Lower hairpin")]
        case .space:
            [(30,0,5.5,"Launch bend"),(30,-13,6,"Lower bowl"),(14,-13,6,"Climb"),
             (14,18,5,"Flyover exit"),(49,18,6,"Upper return"),(49,33,6,"Upper return"),
             (4,33,6,"Descent"),(4,10,4.5,"Link approach"),(-12,10,4.99,"Link hairpin"),(-12,0,4.99,"Link hairpin")]
        case .edmonton:
            [(69,0,15,"First bend"),(66,48,14,"Upper sweeper"),(3,50,12,"Upper hairpin"),
             (4,23,10,"Switchback"),(-29,22,13,"Ramp entry"),(-44,-30,13,"Flyover"),
             (-73,-36,12,"West hairpin"),(-91,-18,11,"Lower bend"),(-85,0,12,"Home")]
        case .warrington:
            [(85,0,11,"Tunnel exit"),(85,22,10,"East hairpin"),(53,22,8,"Esses entry"),
             (44,34,8,"Esses exit"),(24,34,7,"Lower left"),(24,12,6,"Lower right"),
             (5,12,7,"Ramp entry"),(5,49,10,"First landing"),(67,49,10,"Mezzanine"),
             (67,71,10,"Upper return"),(-26,71,11,"Top deck"),(-26,-26,10,"Flyover exit"),
             (-55,-26,10,"Upper hairpin"),(-55,36,8,"Switchback"),(-78,36,8,"Second landing"),
             (-78,14,8,"Down ramp"),(-98,14,8,"Lower esses"),(-98,42,8,"West entry"),
             (-120,42,10,"West hairpin"),(-120,-22,11,"Tunnel approach"),
             (-79,-22,10,"Tunnel bend"),(-79,0,10,"Home")]
        case .combined: preconditionFailure("Built from the two Stratford modules")
        }
    }

    /// Each interval includes the two transitions. The published split does
    /// not specify where the ramps start or their gradients.
    func height(_ s: Float) -> Float {
        func deck(start: Float, span: Float, ramp: Float, rise: Float) -> Float {
            let d = wrap(s-start,metres)
            let t = clamp(min(d,span-d)/ramp)
            return rise*t*t*(3-2*t)
        }
        switch self {
        case .bibraLake: return deck(start:19,span:75,ramp:22,rise:3.2)
        case .joondalup: return deck(start:23,span:68,ramp:22,rise:3.2)
        // Keep both bends on the upper run before descending towards the hook.
        case .malaga: return deck(start:21,span:83,ramp:22,rise:3.2)
        case .braybrook: return deck(start:12,span:78,ramp:22,rise:3.2)
        case .campbellfield: return deck(start:36,span:74,ramp:22,rise:3.2)
        case .moorabbin: return deck(start:16,span:79,ramp:22,rise:3.2)
        case .driftCity: preconditionFailure("Filmed study has its own sampled profile")
        case .wandsworth: return deck(start:62,span:82,ramp:24,rise:3.2)
        case .nitro: return deck(start:48,span:102,ramp:25,rise:3.2)
        case .space: return deck(start:27,span:116,ramp:25,rise:3.2)
        case .edmonton: return deck(start:180,span:405,ramp:65,rise:3.6)
        case .warrington: return deck(start:200,span:562,ramp:41,rise:3.5) + deck(start:345,span:270,ramp:44,rise:3.5)
        case .combined: preconditionFailure("The Super Track inherits both modules' ramps")
        }
    }
}

/// Values at centreline stations. Interpolation stays on the selected deck
/// even when another part of the circuit passes through the same map point.
struct DeckSample {
    var z: Float
    var bank: Float
    var width: Float
}
extension Circuit {
    func deckSample(at s: Float) -> DeckSample {
        let u = wrap(s,length)/step, i = Int(u), f = u-floor(u)
        let a = deckSamples[index(i)], b = deckSamples[index(i+1)]
        return DeckSample(z:lerp(a.z,b.z,f),bank:lerp(a.bank,b.bank,f),width:lerp(a.width,b.width,f))
    }
    public func width(at station: Float) -> Float {
        if worldCircuit == .ozEkarts {
            return barrierOffset(at:station,side:1)+barrierOffset(at:station,side:-1)
        }
        if worldCircuit == .nuriootpa {
            let s = wrap(station,length)
            let fromEnds = max(corners[0].start-s,s-corners.last!.end)
            return width+clamp(fromEnds/5)
        }
        return !usesDeck ? width : deckSample(at:station).width
    }
    public func height(at p: V, station s: Float) -> Float {
        guard usesDeck else { return height(at:p) }
        let q = section(s), offset = p-q.point
        let along = dot(offset,q.forward)
        let data = deckSample(at:s+along)
        return data.z + dot(offset,left(q.forward))*data.bank
    }
    public func gradient(at p: V, station s: Float) -> V {
        guard usesDeck else { return gradient(at:p) }
        let q = section(s), offset = dot(p-q.point,left(q.forward))
        let a = deckSample(at:s-0.5), b = deckSample(at:s+0.5)
        return q.forward*(b.z-a.z+(b.bank-a.bank)*offset)+left(q.forward)*((a.bank+b.bank)*0.5)
    }
}

extension Circuit {
    /// Open the facing link hairpins and join their tangents. Both remaining
    /// modules retain their original size, surface, bank and timing landmarks.
    init(joining nitro: Circuit, to space: Circuit) {
        venue = .stratford
        deckRoute = .combined
        kartLayout = nil
        grandPrix = nil
        siteFrame = nil
        anticlockwise = false
        width = DeckRoute.combined.width
        let nTurn = nitro.corners.first!, sTurn = space.corners.last!
        let from = nitro.section(nTurn.start), to = nitro.section(nTurn.end)
        let enter = space.section(sTurn.end), leave = space.section(sTurn.start)
        let gap = (nTurn.end-nTurn.start+sTurn.end-sTurn.start)/2
        let translation = from.point+V(gap,0)-enter.point
        let spaceStart = nTurn.start+gap
        let spaceSpan = space.length-(sTurn.end-sTurn.start)
        let spaceEnd = spaceStart+spaceSpan
        let nitroReturn = spaceEnd+gap
        length = nitroReturn+nitro.length-nTurn.end
        var turns = nitro.corners.dropFirst().map { c in (c,nitroReturn-nTurn.end) }
        turns += space.corners.dropLast().map { c in (c,spaceStart+space.length-sTurn.end) }
        corners = turns.sorted { $0.0.start+$0.1 < $1.0.start+$1.1 }.enumerated().map { i, pair in
            let (c,d) = pair
            return Corner(name:c.name,number:i+1,start:c.start+d,apex:c.apex+d,end:c.end+d,sign:c.sign,radius:c.radius)
        }
        let count = Int(ceil(length/0.5)), ds = length/Float(count)
        step = ds
        var sections = [Section](), deck = [DeckSample]()
        func append(_ track: Circuit,_ s: Float,_ shift: V = .zero) {
            let q = track.section(s)
            sections.append(Section(point:q.point+shift,forward:q.forward))
            deck.append(track.deckSample(at:s))
        }
        func link(_ a: V,_ b: V,_ t: Float,_ w0: Float,_ w1: Float) {
            let k = t*t*(3-2*t)
            let p = V(lerp(a.x,b.x,t),lerp(a.y,b.y,k))
            let f = normalize(V(b.x-a.x,(b.y-a.y)*6*t*(1-t)))
            sections.append(Section(point:p,forward:f))
            deck.append(DeckSample(z:0,bank:0,width:lerp(w0,w1,k)))
        }
        for i in 0..<count {
            let s = Float(i)*ds
            if s < nTurn.start { append(nitro,s) }
            else if s < spaceStart { link(from.point,enter.point+translation,(s-nTurn.start)/gap,nitro.width,space.width) }
            else if s < spaceEnd { append(space,sTurn.end+s-spaceStart,translation) }
            else if s < nitroReturn { link(leave.point+translation,to.point,(s-spaceEnd)/gap,space.width,nitro.width) }
            else { append(nitro,nTurn.end+s-nitroReturn) }
        }
        road = sections
        deckSamples = deck
        let low = sections.reduce(V.zero) { simd_min($0,$1.point) }
        let high = sections.reduce(V.zero) { simd_max($0,$1.point) }
        mapCenter = (high+low)/2
        mapSpan = high-low
        overpasses = findOverpasses()
    }
}

extension Circuit {
    /// Locate actual segment intersections for drawing the upper strand on maps.
    func findOverpasses() -> [Float] {
        var cells = [SIMD2<Int>: [Int]](), upper = [Float]()
        for i in road.indices {
            let a = road[i].point, b = road[index(i+1)].point, ab = b-a
            let x = Int(floor(a.x/4)), y = Int(floor(a.y/4))
            for u in x-1...x+1 {
                for v in y-1...y+1 {
                    guard let candidates = cells[SIMD2(u,v)] else { continue }
                    for j in candidates where abs(delta(station(i),station(j))) > 8 {
                        let c = road[j].point, cd = road[index(j+1)].point-c
                        let det = dot(left(ab),cd)
                        if abs(det)<0.00001 { continue }
                        let t = dot(left(c-a),cd)/det, f = dot(left(c-a),ab)/det
                        guard (-0.001...1.001).contains(t), (-0.001...1.001).contains(f) else { continue }
                        let s = station(i)+t*step, r = station(j)+f*step
                        let p = a+t*ab
                        let h = height(at:p,station:s)-height(at:p,station:r)
                        let top = h > 0 ? s : r
                        if abs(h)>1.25 && !upper.contains(where:{ abs(delta(top,$0))<1 }) { upper.append(top) }
                    }
                }
            }
            cells[SIMD2(x,y),default:[]].append(i)
        }
        return upper
    }
}

// Non-drivable floor markings from the purple footprints in PowerPlay.md.
// No entry or exit is implied. Endpoints are in the model's start-line frame.
public struct PitApron: Codable, Equatable, Sendable {
    public var a, b: V
    public var halfWidth: Float = 2.1

    public init?(_ route: DeckRoute?) {
        switch route {
        case .bibraLake: (a,b) = (V(-13,-6.3), V(5,-6.3))
        case .joondalup, .braybrook: (a,b) = (V(-4,-6.3), V(5,-6.3))
        case .malaga: (a,b) = (V(21,-1), V(21,-19))
        case .campbellfield: (a,b) = (V(-17,6), V(-14,14))
        case .moorabbin: (a,b) = (V(-9,-6.3), V(7,-6.3))
        default: return nil
        }
    }

    public var corners: [V] {
        let side = left(normalize(b-a))*halfWidth
        return [a+side,a-side,b-side,b+side]
    }
}
