import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Centreline digitised between the barriers in the venue's oblique illustration.
/// Coordinates are pixels on a 1050-wide copy. The front straight and long
/// perimeter straight establish the two horizontal axes. Foreshortening is
/// estimated from the apparent widths of those two stretches of pavement.
enum Auscarts {
    static let trace: [V] = [
        V(813,403), V(857.1,340), V(890.7,292), V(906.8,269), V(900,250), V(881,236),
        V(850,226), V(817,224), V(789,230), V(769,244), V(744,275),
        V(710,317), V(679,353), V(656,369), V(621,381), V(541,406),
        V(497,417), V(467,418), V(436,411), V(325,377), V(245,352),
        V(216,337), V(204,320), V(205,305), V(218,287), V(239,274),
        V(266,266), V(290,266), V(313,272), V(364,298), V(428,330),
        V(463,343), V(497,348), V(538,344), V(568,333), V(591,316),
        V(635,269), V(673,224), V(678,210), V(672,196), V(656,187),
        V(589,169), V(544,158), V(523,159), V(506,166), V(496,177),
        V(495,192), V(504,225), V(508,248), V(502,259), V(488,267),
        V(467,269), V(446,264), V(422,253), V(363,224), V(341,211),
        V(333,199), V(334,185), V(346,166), V(367,138), V(374,124),
        V(371,116), V(360,110), V(341,106), V(323,106), V(305,111),
        V(291,121), V(252,166), V(207,215), V(155,266), V(125,296),
        V(115,316), V(115,336), V(122,353), V(138,368), V(163,382),
        V(207,398), V(421,472), V(505,499), V(551,509), V(602,514),
        V(650,512), V(698,501), V(739,485), V(773.8,459)
    ]
    // Entry, apex and release knots on the same continuous ribbon. Compound
    // bends retain their changing curvature through these coaching stations.
    static let turns: [(String,Int,Int,Int)] = [
        ("Banked hairpin",2,6,10), ("Sweep in",11,13,14),
        ("Tightening sweeper",15,17,18), ("Over-centre hairpin",20,24,29),
        ("Return",30,32,35), ("Passing bend",37,38,40),
        ("Switchback left",42,45,47), ("Switchback right",47,50,53),
        ("Sweep",54,56,58), ("Back hairpin",59,63,66),
        ("Long sweeper",70,73,76), ("Home bend",78,82,84)
    ]

    static func plan(_ pixel: V) -> V {
        let d = pixel-trace[0]
        let x = (0.32*d.x-d.y)/1.224
        return V(x,(0.70*x-d.x)/1.45)
    }

    static func ribbon() -> (points: [V], distances: [Float], gates: [Float]) {
        let anchors = trace.map(plan)
        var points = [V](), distances = [Float](), gates = [Float]()
        func append(_ point: V) {
            let gap = points.last.map { distance($0,point) } ?? 0
            distances.append((distances.last ?? 0)+gap)
            points.append(point)
        }
        for i in anchors.indices {
            let count = anchors.count
            let a = anchors[(i+count-1)%count], b = anchors[i]
            let c = anchors[(i+1)%count], d = anchors[(i+2)%count]
            let chord = distance(b,c)
            let m = normalize(normalize(b-a)+normalize(c-b))*chord
            let n = normalize(normalize(c-b)+normalize(d-c))*chord
            let steps = max(4,Int(ceil(chord/2)))
            for j in 0..<steps {
                let t = Float(j)/Float(steps), u = 1-t
                append(b*(u*u*(1+2*t)) + c*(t*t*(3-2*t)) + m*(t*u*u) - n*(t*t*u))
                if j == 0 { gates.append(distances.last!) }
            }
        }
        append(anchors[0])
        return (points,distances,gates)
    }
}

extension Circuit {
    /// Registration used to compare the generated road with additional
    /// barrier cross-sections in the original illustration.
    public func melbourneIllustrationPoint(_ point: V) -> V {
        let p = point/geographicScale
        let dx = 0.70*p.x-1.45*p.y
        return Auscarts.trace[0]+V(dx,0.32*dx-1.224*p.x)
    }
}
