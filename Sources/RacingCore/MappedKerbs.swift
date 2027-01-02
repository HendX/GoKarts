import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Endpoints in a venue's original plan, ordered with the forward lap.
/// Preserve separate exit paint on the opposite edge through a linked bend.
struct MappedKerb {
    let entry, exit: V
    init(_ a: V, _ b: V) { entry = a; exit = b }
}

extension RobinsonPark {
    // Visible segmented bands in the supplied aerial, including the short
    // outboard bands after T1, the esses and the run onto the main straight.
    // Ends under tree crowns are uncertain. No extrapolation through shade.
    static let kerbs = [
        MappedKerb(V(2170,1422),V(2334,1344)),
        MappedKerb(V(2074,1544),V(2202,1538)),
        MappedKerb(V(2437,1113),V(2343,969)),
        MappedKerb(V(2381,858),V(2075,767)),
        MappedKerb(V(1900,519),V(1813,419)),
        MappedKerb(V(1639,427),V(1557,443)),
        MappedKerb(V(1552,327),V(1355,374)),
        MappedKerb(V(1247,507),V(1152,568)),
        MappedKerb(V(1086,514),V(953,665)),
        MappedKerb(V(1065,682),V(1125,804)),
        MappedKerb(V(1150,915),V(1326,904)),
        MappedKerb(V(1537,887),V(1704,947)),
        MappedKerb(V(1758,1028),V(1703,1125)),
        MappedKerb(V(1713,1227),V(1420,1233)),
        MappedKerb(V(992,1077),V(855,1002)),
        MappedKerb(V(708,977),V(491,989)),
        MappedKerb(V(346,1119),V(368,1293)),
        MappedKerb(V(479,1309),V(621,1445)),
        MappedKerb(V(719,1577),V(912,1571))
    ]
}

extension Circuit {
    /// Clockwise gF0MQYsCilw looks down the left flank. Use the visible
    /// bands and breaks on that edge only. End fractions are estimates in
    /// the master plan (see CIRCUIT_ACCURACY), never GPS measurements.
    /// Compile once in clockwise order so both directions share cells.
    func monartoEdges(_ layout: KartLayout, bends: [Corner], scale: Float) -> [UInt8] {
        var result = [UInt8](repeating:0,count:count)
        func mark(_ turn: Corner, _ first: Float, _ last: Float, leftEdge: Bool) {
            let entry = turn.start*scale/step
            let span = (turn.end-turn.start)*scale/step
            let start = Int((entry+span*first).rounded())
            let end = Int((entry+span*last).rounded())
            precondition(start>=0 && start<end && end<=count)
            for cell in start..<end {
                let i = anticlockwise ? count-1-cell : cell
                result[i] |= leftEdge != anticlockwise ? 1 : 2
            }
        }
        for c in bends {
            // The driver masks most right apexes. Retain nominal extents.
            if c.sign < 0 { mark(c,0,1,leftEdge:false) }
            switch c.name {
            case "Infield hook":
                let longer = layout == .monartoA || layout == .monartoC
                mark(c,0,longer ? 0.77 : 0.94,leftEdge:true)
            case "Inner hairpin":
                // D has an outboard band where the west loop feeds the
                // diagonal. The next white tyre island breaks the paint.
                mark(c,0.86,1.05,leftEdge:true)
            case "North link": mark(c,0.19,0.95,leftEdge:true)
            case "Cross circuit": mark(c,0.12,0.86,leftEdge:true)
            case "Diagonal": mark(c,0.30,0.93,leftEdge:true)
            case "Diagonal exit": mark(c,0.32,0.84,leftEdge:true)
            case "Paddock elbow": mark(c,0.06,0.81,leftEdge:true)
            default: break
            }
        }
        return result
    }

    /// Index within a continuous strip in fixed site order. Keep each
    /// blue/white bay attached to the same ground on the return route.
    public func monartoPaintCell(_ i: Int, side: Float) -> Int {
        let source = isReversed ? count-1-i : i
        return Int(monartoCells[source][(side>0) != isReversed ? 0 : 1])
    }

    /// Project once at load time. Each bit covers the same complete road
    /// segment used to build the corresponding bevelled mesh.
    func edgeMask(_ runs: [MappedKerb], frame: KartSiteFrame) -> [UInt8] {
        var result = [UInt8](repeating:0,count:count)
        func nearest(_ p: V) -> (index: Int, side: Float) {
            let x = frame.point(p)
            var best = Float.infinity, ix = 0
            for i in road.indices {
                let d = distance_squared(road[i].point,x)
                if d < best { ix = i; best = d }
            }
            return (ix, dot(x-road[ix].point,left(road[ix].forward)))
        }
        for run in runs {
            let a = nearest(run.entry), b = nearest(run.exit)
            let n = index(b.index-a.index)
            precondition(n>0 && n<count/4 && a.side*b.side>0,"Check mapped kerb direction or side")
            let mask: UInt8 = a.side>0 ? 1 : 2
            for j in 0..<n { result[index(a.index+j)] |= mask }
        }
        return result
    }

    func mappedEdge(at s: Float) -> UInt8 {
        let segment = index(Int(floor(wrap(s,length)/step + 0.0001)))
        if !isReversed { return mappedKerbs[segment] }
        let mask = mappedKerbs[index(-segment-1)]
        return ((mask & 1) << 1) | ((mask & 2) >> 1)
    }
}

/// Cross section shared by the ribbon mesh and contact response. Height is
/// relative to the pavement. The base skirt below the road is render-only.
public struct RippleProfile {
    public let lift: Float
    public static let fractions: [Float] = [0,0.06,0.19,0.59,0.70,0.80,0.96,1]
    public func height(_ i: Int) -> Float {
        switch i {
        case 0,7: return 0.004
        case 1: return 0.007
        case 2: return lift*0.47
        case 3: return lift*0.96
        case 4: return lift
        case 5: return lift*0.91
        default: return 0.010
        }
    }
    public func height(fraction x: Float) -> Float {
        guard x >= 0 && x <= 1 else { return 0 }
        let samples = Self.fractions
        for i in 1..<samples.count where x <= samples[i] {
            return lerp(height(i-1),height(i),(x-samples[i-1])/(samples[i]-samples[i-1]))
        }
        return 0
    }
}

extension Circuit {
    public var rippleProfile: RippleProfile {
        RippleProfile(lift:installation?.data.rippleLift ?? (worldCircuit == .portElliot ? 0.026 : worldCircuit == .nuriootpa ? 0.036 : 0.046))
    }
}

extension Circuit {
    /// Tread overlap sets the surface material. Profile height drives chassis
    /// twist, rumble and vibration. A tyre beyond a strip can touch both the
    /// bevel and loose ground. Average over a nominal 110 by 80 mm footprint.
    func stripContact(at s: Float, side: Float, edge: Float) -> (rise: Float, paint: Float, dirt: Float) {
        let half: Float = 0.055, width = kerbWidth
        let station = wrap(s,length), along = station/step
        let a = floor(along)*step
        let weight = hasKerb(at:s,side:side) ? Float(1) : 0
        let nearby = min(station-a,a+step-station)
        var coverage = weight
        if nearby < 0.04 {
            let other = hasKerb(at:s+(station-a < step/2 ? -0.04 : 0.04),side:side) ? Float(1) : 0
            coverage = lerp(weight,other,0.5*clamp(1-nearby/0.04))
        }
        let paint = coverage*clamp((min(edge+half,width)-max(edge-half,0))/(2*half))
        let profile = rippleProfile
        let ends = profile.height(fraction:(edge-half)/width)+profile.height(fraction:(edge+half)/width)
        let rise = coverage*(ends+2*profile.height(fraction:edge/width))/(4*profile.lift)
        let dirt = lerp(clamp(edge/0.36),clamp((edge-width)/0.36),coverage)
        return (rise,paint,dirt)
    }
}
