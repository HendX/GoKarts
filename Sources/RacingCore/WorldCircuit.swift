import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Venue scale and the represented kart class are independent of the kart a
/// player takes out. The plans are estimated training layouts in local metres.
public enum WorldCircuit: String, CaseIterable {
    case nuriootpa = "Nuriootpa · Robinson Park"
    case portElliot = "Port Elliot Pits"
    case volt = "Volt Raceway · Thrill Track"
    case dubai = "Dubai Kartdrome · Indoor"
    case genk = "Karting Genk · Fun Circuit"
    case suzuka = "Suzuka · South Course"
    case algarve = "Kartódromo do Algarve"
    case kranji = "KF1 Kranji · Historic"

    case lonato = "South Garda Karting"
    case leMans = "Le Mans Karting International"
    case wackersdorf = "ProKart Raceland"
    case asum = "Åsum Ring"
    case bahrain = "Bahrain International Karting Circuit"
    case trackhouse = "Trackhouse Motorplex"
    case canary = "K1 Speed Canary Wharf"
    case queenstown = "Game Over Queenstown"
    case granja = "Granja Viana · Traçado 110"
    case killarney = "Killarney Kart Circuit"

    case pooraka = "Pro Karts Pooraka"
    case kartmania = "Kartmania · Gepps Cross"

    case ozEkarts = "OZ EKARTS · Holden Hill · Indoor"
    case bolivar = "Southern Go Kart Club · Championship"
    case bolivarClassic = "Southern Go Kart Club · Classic"
    case xkarts = "X Karts · Adult"
    case xkartsJunior = "X Karts · Junior"

    case mallala = "Mallala Kartdrome"

    case oxley = "Oxley · May 2026 · Custom clockwise"
    case kingston = "Kingston · Indoor Sprint"
    case powerKart = "Power Kart Raceway · Canberra"

    public var southern: Bool { self == .bolivar || self == .bolivarClassic }
    public var evanston: Bool { self == .xkarts || self == .xkartsJunior }

    private var venue: (sign: String, location: String, metres: Float, width: Float, kart: Vehicle, indoor: Bool) {
        switch self {
        case .kingston: ("KINGSTON", "Kingston, Tasmania", 250, 6.5, .electric, true)
        case .oxley: ("OXLEY", "Oxley, Queensland", 285, 5.3, .electric, true)
        case .powerKart: ("POWER KART", "Griffith, ACT", 320, 5.0, .electric, true)
        case .mallala: ("MALLALA", "Mallala, South Australia", 790, 8, .rt8, false)
        case .ozEkarts: ("OZ EKARTS", "Holden Hill, South Australia", 188, 2.85, .electric, true)
        case .bolivar: ("BOLIVAR", "Waterloo Corner, South Australia", 982, 8, .two, false)
        case .bolivarClassic: ("BOLIVAR", "Waterloo Corner, South Australia", 760, 8, .two, false)
        case .xkarts: ("X KARTS", "Evanston South, South Australia", 350, 6, .four, false)
        case .xkartsJunior: ("X JUNIOR", "Evanston South, South Australia", 220, 6, .electric, false)
        case .pooraka: ("PRO KARTS", "Pooraka, South Australia", 393, 6, .four, false)
        case .kartmania: ("KARTMANIA", "Gepps Cross, South Australia", 600, 6.5, .four, false)
        case .nuriootpa: ("BAROSSA", "Nuriootpa, South Australia", 502, 7, .two, false)
        case .portElliot: ("PORT ELLIOT PITS", "Port Elliot, South Australia", 430, 5, .four, false)
        case .volt: ("VOLT", "Bowmanville, Canada", 352, 10, .electric, true)
        case .dubai: ("DUBAI", "Dubai, United Arab Emirates", 620, 7, .four, true)
        case .genk: ("GENK", "Genk, Belgium", 550, 7.5, .four, false)
        case .suzuka: ("SUZUKA", "Suzuka, Japan", 1264.58, 10, .two, false)
        case .algarve: ("ALGARVE", "Portimão, Portugal", 1531, 8, .two, false)
        case .kranji: ("KRANJI", "Singapore", 960, 8, .four, false)
        case .lonato: ("LONATO", "Lonato del Garda, Italy", 1200, 9.5, .two, false)
        case .leMans: ("LE MANS", "Le Mans, France", 1384, 8.3, .two, false)
        case .wackersdorf: ("WACKERSDORF", "Wackersdorf, Germany", 1190, 9, .two, false)
        case .asum: ("ÅSUM", "Kristianstad, Sweden", 1234, 8, .two, false)
        case .bahrain: ("SAKHIR", "Sakhir, Bahrain", 1414, 9, .two, false)
        case .trackhouse: ("TRACKHOUSE", "Mooresville, United States", 1126.54, 8, .two, false)
        case .canary: ("CANARY WHARF", "London, United Kingdom", 600, 6, .electric, true)
        case .queenstown: ("QUEENSTOWN", "Queenstown, New Zealand", 293, 5.5, .electric, true)
        case .granja: ("GRANJA VIANA", "Cotia, Brazil", 1015, 8, .two, false)
        case .killarney: ("KILLARNEY", "Cape Town, South Africa", 1000, 7.5, .two, false)
        }
    }
    public var sign: String { venue.sign }
    public var location: String { venue.location }
    public var metres: Float { venue.metres }
    var width: Float { venue.width }
    public var indoor: Bool { venue.indoor }
    public var kart: Vehicle { venue.kart }

    private typealias Node = (Float,Float,Float)

    private static func bend(_ nodes: [Node], _ i: Int) -> (radius: Float, distance: Float) {
        let node = nodes[i], p = V(node.0,node.1)
        let a = nodes[(i+nodes.count-1)%nodes.count], b = nodes[(i+1)%nodes.count]
        let incoming = p-V(a.0,a.1), outgoing = V(b.0,b.1)-p
        let angle = acos(clamp(dot(normalize(incoming),normalize(outgoing)),-1,1))
        let cut = tan(angle/2)
        let r = min(node.2,0.48*min(length(incoming),length(outgoing))/cut)
        return (r,length(incoming)+r*(angle-2*cut))
    }

    // Training reconstruction. The Classic opening left/right, T3 onto the
    // back straight, quick 4/5, tighter 6/7 and compound finish follow the
    // 2016 Pro Tour guide. The extension location and shape remain estimates.
    private static func southernPlan(extended: Bool) -> [Node] {
        let short: [Node] = [(62,0,21),(80,27,21),(136,27,14),(43,121,32),(-5,100,33),
                             (-183,100,8),(-12,42,11),(-156,36,19),(-122,0,32)]
        guard extended else { return short }
        func distance(_ path: [Node]) -> Float {
            path.indices.reduce(0) { $0 + bend(path,$1).distance }
        }
        // Fit only the two parallel leads. Both routes must retain exactly
        // the same scale, turn radii and start line on the common pavement.
        let goal = distance(short)*WorldCircuit.bolivar.metres/WorldCircuit.bolivarClassic.metres
        func loop(_ rise: Float) -> [Node] {
            let top = 100+rise
            let spur: [Node] = [(-32,100,12),(-32,top-49,20),(16,top-24,18),
                                (16,top,10),(-74,top,21),(-74,100,16)]
            return Array(short[..<5])+spur+Array(short[5...])
        }
        let seed: Float = 120
        return loop(seed+(goal-distance(loop(seed)))/2)
    }

    var plan: [(Float, Float, Float, String)] {
        // Tangent intersections and preferred radii in the plan's own frame.
        let nodes: [(Float,Float,Float)]
        switch self {
        case .mallala:
            // Fitted tangent intersections, NOT points on the asphalt. The
            // hairpins borrow more than half of the adjoining tangent.
            // Local clockwise study, no surveyed radii. See CIRCUIT_ACCURACY.
            return [(50.632,0,16,"Turn 1"),(117.634,-82.741,12,"Turn 2"),
                    (34.847,112.292,12,"Turn 3"),(110.355,48.934,45,"Turn 4"),
                    (201.561,-76.600,14,"Link hairpin"),(137.554,-49.431,17,"Back straight"),
                    (-102.600,-122.854,19,"Hairpin"),(-47.964,-55.384,24,"Esses"),
                    (-67.035,0,19,"Clubhouse")]
        // Local design studies. Length constraints do not establish the
        // sequence or direction of these turns. See CIRCUIT_ACCURACY.md.
        case .ozEkarts: preconditionFailure("Use the numbered Holden Hill map")
        case .xkarts:
            nodes = [(45,0,15),(56,24,12),(36,48,14),(16,21,8),(-6,21,9),
                     (6,54,10),(-44,54,13),(-58,33,12),(-25,21,9),(-25,0,10)]
        case .xkartsJunior:
            nodes = [(29,0,11),(29,32,11),(9,32,8),(5,16,7),(-10,16,7),
                     (-16,34,9),(-35,34,8),(-35,0,11)]
        case .bolivar, .bolivarClassic:
            nodes = Self.southernPlan(extended:self == .bolivar)
        case .oxley, .kingston, .powerKart: preconditionFailure("Use the dedicated indoor map")
        case .pooraka: preconditionFailure("Use the mapped Pooraka centreline")
        case .kartmania:
            nodes = [(80,0,23),(80,49,16),(46,49,11),(41,23,9),(18,23,9),
                     (18,74,13),(-24,74,10),(-35,54,9),(-57,54,10),(-57,34,9),
                     (-26,34,8),(-26,17,8),(-83,17,8),(-83,0,8)]
        case .portElliot: preconditionFailure("Use the mapped Port Elliot centreline")
        case .nuriootpa: preconditionFailure("Use the mapped Robinson Park centreline")
        case .volt:
            nodes = [(44,0,11),(44,20,8),(18,20,8),(18,39,8),(46,39,9),(46,61,10),
                     (8,61,8),(-1,48,7),(-16,48,7),(-23,66,7),(-49,66,10),(-49,39,8),
                     (-25,39,8),(-25,20,8),(-52,20,8),(-52,0,8)]
        case .dubai:
            nodes = [(66,0,13),(84,14,10),(84,56,13),(53,56,9),(53,23,9),(27,23,10),
                     (27,68,12),(-24,68,13),(-24,45,9),(4,40,8),(4,23,8),(-45,23,10),
                     (-45,59,10),(-75,59,12),(-75,0,13)]
        case .genk:
            nodes = [(50,0,14),(73,19,18),(65,53,14),(36,64,12),(16,45,12),
                     (28,23,9),(0,20,9),(-9,54,12),(-47,64,14),(-63,45,10),(-35,25,9),(-62,0,11)]
        case .suzuka:
            // Two long straights (190 m and 157 m), the linked S, hairpin,
            // chicane and final approach from the South Course guide.
            nodes = [(67.25,0,22),(94,-26,22),(100,-129.5,17),(30,-156,20),(19,-107,14),
                     (-16,-123,15),(-35,-69,5.4),(36,-109,21),(40,-68,16),(-34,-50,18),(-72,0,24)]
        case .algarve:
            // The opening right-left, T5 right and T8 left hairpin lead into
            // T9 right. The slight kink onto the main straight is unnumbered.
            nodes = [(65,0,12),(65,-30,13),(139,-30,25),(149,-99,18),(98,-99,17),(98,-63,19),
                     (62,-54,11),(5,-85,9),(67,-76,17),(69,-135,22),(22,-153,24),(-23,-115,15),
                     (-53,-153,17),(-103,-135,18),(-75,-85,16),(-110,-50,16),(-147,-28,18),(-56,0,90)]
        case .kranji:
            nodes = [(80,0,13),(83,-26,11),(45,-26,10),(41,-51,10),(80,-55,11),
                     (70,-89,14),(26,-95,12),(10,-68,10),(-13,-70,9),(-18,-100,11),
                     (-74,-101,15),(-79,-58,11),(-46,-56,10),(-42,-35,9),(-9,-34,10),
                     (-4,-16,8),(-76,-18,10),(-84,0,8)]
        case .lonato:
            nodes = [(110,0,19),(139,-30,21),(133,-73,20),(85,-87,15),(71,-46,15),
                     (29,-42,16),(17,-87,13),(-11,-94,15),(-21,-37,17),(-83,-31,15),
                     (-78,-62,14),(-33,-82,15),(-107,-109,22),(-121,0,23)]
        case .leMans:
            // Anticlockwise. Open entry, infield pif-paf, spectator hairpin
            // and the sweeping exit onto the long pit straight (FFSA guide).
            nodes = [(126,0,48),(174,45,37),(146,89,24),(96,97,20),(68,66,16),
                     (91,43,13),(55,28,16),(26,68,16),(-13,71,14),(-21,115,18),
                     (-86,116,20),(-100,85,15),(-62,43,12),(-112,56,19),
                     (-154,90,19),(-189,62,16),(-155,14,30),(-116,0,38)]
        case .wackersdorf:
            // LeCont's opening left-right sweep, hard T4, right T7 and
            // T10–11 chicane lead to the hairpin on the far side of the site.
            nodes = [(58,0,45),(104,13,34),(146,9,32),(162,-20,15),
                     (123,-54,20),(90,-57,24),(81,-103,14),(48,-91,22),
                     (47,-42,18),(23,-29,14),(14,-48,12),(-51,-59,20),
                     (-77,-90,23),(-131,-99,12),(-141,-85,13),
                     (-95,-44,18),(-121,-18,19),(-99,0,26)]
        case .asum:
            // The club specifies 14 bends and a 170 m start/finish straight.
            nodes = [(68.65,0,20),(112,-24,17),(99,-73,17),(60,-70,14),(53,-33,15),
                     (19,-44,15),(59,-100,15),(25,-130,18),(-63,-126,23),(-91,-89,19),
                     (-35,-62,14),(-15,-89,13),(-27,-37,15),(-51.35,0,17)]
        case .bahrain:
            // Rotax CIK configuration. T2–4 swing left-right-left into the
            // blind right hairpin at T5. The return climbs from T8 to T10.
            nodes = [(80,0,27),(108,-18,29),(140,-20,29),(166,-42,30),
                     (206,-57,15),(121,-85,24),(96,-61,23),(35,-66,14),
                     (86,-163,32),(-26,-149,24),(-114,-185,26),(-173,-85,19),
                     (-238,-75,19),(-209,0,31)]
        case .trackhouse:
            // The numbered operator plan places T1–2 beyond the pits, T3–4
            // around the perimeter and T5–10 on the infield return.
            nodes = [(91,0,20),(118,-22,18),(111,-102,22),(-110,-110,23),(-27,-75,18),
                     (52,-82,17),(53,-35,16),(-27,-27,14),(-9,-59,13),(-78,-58,17),(-95,0,18)]
        case .canary:
            nodes = [(58,0,11),(72,18,10),(67,42,9),(38,42,9),(38,20,8),(14,20,8),
                     (14,64,10),(-18,64,9),(-18,34,8),(-39,29,8),(-43,62,9),
                     (-74,62,10),(-74,22,8),(-54,18,8),(-56,0,9)]
        case .queenstown:
            nodes = [(49,0,10),(53,27,9),(27,37,8),(19,18,8),(-3,21,8),
                     (2,48,9),(-34,55,12),(-55,40,13),(-42,22,12),(-45,0,13)]
        case .granja:
            // Traçado 110 runs clockwise. The paired descending rights
            // feed the compact infield and a return straight past the pits.
            nodes = [(112,0,35),(161,-32,30),(148,-83,22),(122,-98,15),
                     (89,-85,18),(83,-34,14),(47,-32,15),(40,-89,15),
                     (6,-108,17),(-64,-105,21),(-83,-74,12),(-27,-75,12),
                     (-39,-45,15),(-105,-34,21),(-100,0,19)]
        case .killarney:
            nodes = [(64,0,16),(116,19,19),(132,50,18),(104,66,15),(73,37,14),
                     (41,43,14),(50,70,14),(0,87,17),(-28,60,15),(-4,32,14),
                     (-46,25,12),(-72,53,14),(-118,42,18),(-102,9,16),(-71,0,15)]
        }
        return nodes.enumerated().map { i, node in
            // Leave a straight between neighbouring tangent cuts, including
            // compound corners whose incoming and outgoing lengths differ.
            let radius = Self.bend(nodes,i).radius
            let name = self == .algarve && i == nodes.count-1 ? "" : "Turn "+String(i+1)
            return (node.0,node.1,radius,name)
        }
    }
}

// oz.diagram in the circuit register. Screen coordinates, y down.
// Cubic handles approximate the centre of the ribbon. The graphic's
// stroke thickness does not establish physical lane width.
enum HoldenHill {
    static let beam = V(422,350)
    static let turns: [MappedTurn] = {
        let bends: [[V]] = [
            [V(422,230),V(422,171),V(442,115),V(489,75),V(505,61),V(523,54),V(549,54)],
            [V(787,54),V(824,54),V(846,76),V(846,106),V(846,137),V(825,159),V(787,159)],
            [V(624,159),V(580,159),V(553,187),V(553,231)],
            [V(553,361),V(553,386),V(567,400),V(588,400),V(608,400),V(622,385),V(622,361)],
            [V(622,301),V(622,264),V(645,241),V(684,241)],
            [V(741,241),V(797,241),V(829,270),V(829,330)],
            [V(829,477),V(829,505),V(816,520),V(794,520),V(772,520),V(759,505),V(759,477)],
            [V(759,382),V(759,362),V(749,350),V(734,350),V(719,350),V(710,362),V(710,382)],
            [V(710,468),V(710,504),V(694,527),V(664,527)],
            [V(477,527),V(442,527),V(422,505),V(422,471)]
        ]
        return bends.enumerated().map { MappedTurn("Turn "+String($0.offset+1),$0.element) }
    }()
}

// Validation/Circuits/Kingston.md. Centre of the grey ribbon in plan pixels.
// Poster stripe projects onto the lower straight. No connection to the pit box.
enum KingstonSprint {
    static let beam = V(613,630)
    static let turns: [MappedTurn] = {
        let bends: [[V]] = [
            [V(884,630), V(925,630), V(959,596), V(959,555)],
            [V(959,138), V(959,97), V(927,65), V(887,65),
             V(870,65), V(857,65), V(843,65), V(810,65), V(783,92), V(783,125),
             V(783,162), V(817,173), V(817,235)],
            [V(817,350), V(817,431), V(751,496), V(670,496)],
            [V(455,496), V(414,496), V(380,463), V(380,422)],
            [V(380,302), V(380,209), V(522,209), V(522,301)],
            [V(522,301), V(522,378), V(648,381), V(660,302)],
            [V(660,302), V(665,266), V(634,237), V(634,186)],
            [V(634,138), V(634,98), V(600,65), V(560,65)],
            [V(420,65), V(400,65), V(382,72), V(368,86)],
            [V(259,194), V(245,208), V(238,226), V(238,246)],
            [V(238,555), V(238,596), V(271,630), V(312,630)]
        ]
        return bends.enumerated().map { MappedTurn("Turn "+String($0.offset+1),$0.element) }
    }()
}

// Diagram coordinates and custom grid only. See Validation/Circuits/Oxley.md.
enum OxleyPlan {
    static let grid = V(312,785)
    static let turns: [MappedTurn] = {
        let bends: [[V]] = [
            [V(312,630),V(312,565),V(298,506),V(247,469)],
            [V(247,469),V(204,438),V(205,410),V(205,290)],
            [V(205,290),V(205,216),V(226,174),V(300,165)],
            [V(300,165),V(521,138),V(811,108),V(977,147)],
            [V(977,147),V(1037,161),V(1075,177),V(1075,227),
             V(1075,287),V(1035,322),V(978,322)],
            [V(735,322),V(659,322),V(659,435),V(735,435)],
            [V(838,435),V(977,435),V(1042,509),V(1042,667)],
            [V(1042,1018),V(1042,1095),V(1009,1128),V(942,1128),
             V(867,1128),V(822,1093),V(822,1031)],
            [V(822,837),V(822,693),V(832,592),V(710,592),
             V(613,592),V(530,691),V(530,817)],
            [V(530,922),V(530,1000),V(473,1067),V(400,1067),
             V(338,1067),V(312,1031),V(312,968)]
        ]
        return bends.enumerated().map { MappedTurn("Turn "+String($0.offset+1),$0.element) }
    }()
}
