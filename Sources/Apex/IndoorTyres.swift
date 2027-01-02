import Optics
import RacingCore
import simd

/// P1 and Pooraka use pairs of flat road tyres behind a low continuous belt.
/// Local +Y faces traffic. The tyre centre is measured from the belt face,
/// independently of the driving line or the direction of the lap.
enum IndoorTyres {
    static let radius: Float = 0.34
    static let floorZ: Float = -0.028
    static let height: Float = 0.44
    static let flankingGuard: Float = 0.91

    static func column(_ site: Circuit) -> (point: V,forward: V) {
        let bend = site.section(Hindmarsh.columnStation(site))
        return (bend.across(-(site.wallOffset+0.96)),bend.forward)
    }

    static func guards(_ site: Circuit) -> [(point: V,radius: Float)] {
        let c = column(site)
        return [(c.point,0.49),(c.point-c.forward*flankingGuard,0.39),
                (c.point+c.forward*flankingGuard,0.39)]
    }

    static func placements(_ site: Circuit, pit: CircuitPitLane? = nil) -> [[HallPose]] {
        let outside = site.worldCircuit == .pooraka
        var sets = Array(repeating:[HallPose](),count:outside ? 4 : 3)
        var centres = [V]()
        let edge = site.wallOffset
        let pitch: Float = 0.70
        let separation = 2*radius
        let protection = outside ? [] : guards(site)
        // A stack must fit behind both neighbouring belts in a hairpin.
        // Test projected distances to the path segments, including the
        // narrow returns where the offset curve folds back on itself.
        let road = site.road.indices.map { i -> (V,V,Float) in
            let a = site.road[i].point, d = site.road[site.index(i+1)].point-a
            return (a,d,1/max(0.000001,length_squared(d)))
        }
        func fits(_ p: V) -> Bool {
            let gap = edge+radius+0.075
            if let pit {
                // Include the painted mouth even before a kart is fully inside.
                if pit.branches.contains(where:{ branch in
                    branch.contains(where:{ distance_squared(p,$0.point) < powf(pit.halfWidth+radius+0.12,2) })
                }) { return false }
            } else if p.x < -47+radius || p.x > 28-radius || p.y < -3.9+radius || p.y > 50-radius { return false }
            if protection.contains(where:{ distance($0.point,p) < $0.radius+radius }) { return false }
            if centres.contains(where:{ distance_squared(p,$0) < separation*separation }) { return false }
            for (a,d,inv) in road {
                let relative = p-a
                let t = clamp(dot(relative,d)*inv)
                if length_squared(relative-d*t) < gap*gap { return false }
            }
            return true
        }
        for side: Float in [-1,1] {
            var untilNext = pitch, count = 0
            for i in site.road.indices {
                let s = site.road[i], next = site.road[site.index(i+1)]
                let a = s.across(edge*side), b = next.across(edge*side)
                // The deeper red modules and both pit openings replace the
                // belt. Start a fresh belt run on the far side of each break.
                let open = pit?.opensFace(a,b,track:site,station:site.station(i))
                    ?? (site.opensIslandFace(a,b) || Hindmarsh.hasBlock(s.point,side:side))
                if open {
                    untilNext = pitch*0.5
                    count = 0
                    continue
                }
                let start = s.across((edge+0.43)*side)
                let end = next.across((edge+0.43)*side)
                let span = distance(start,end)
                guard span > 0.0001 else { continue }
                while untilNext <= span {
                    let t = untilNext/span
                    untilNext += pitch
                    let p = start+(end-start)*t
                    guard fits(p) else { continue }
                    let inward = -side*left(normalize(s.forward+(next.forward-s.forward)*t))
                    let variant = count%5 == 2 ? 2 : ((i+count)%3 == 0 ? 1 : 0)
                    // The pale inner row runs past the workshop towards the first hairpin.
                    let whiteRow = outside && side > 0 &&
                        (site.station(i) > site.corners.last!.apex || site.station(i) < site.corners[1].start)
                    sets[whiteRow ? 3 : variant].append(HallPose(ground(p,floorZ),inward))
                    centres.append(p)
                    count += 1
                }
                untilNext -= span
            }
        }
        return sets
    }

    static func assets(_ site: Circuit, pit: CircuitPitLane? = nil) -> [Mesh] {
        let sets = placements(site,pit:pit)
        let range: Float = 14
        var result = [Mesh]()
        for (style,poses) in sets.enumerated() where !poses.isEmpty {
            let m = stack(style:style)
            m.instances = HallInstances(m,limit:range,annex:true,edge:site.scenery?.charging?.annexLeft)
            m.instances?.poses = poses
            m.hallCaster = true
            result.append(m)
        }
        // Retain the open bore in the overview and down long straights.
        for (style,poses) in [(0,sets.prefix(3).flatMap { $0 }),(3,sets.count > 3 ? sets[3] : [])] where !poses.isEmpty {
            let far = stack(style:style,distant:true)
            far.instances = HallInstances(far,limit:range,annex:true,edge:site.scenery?.charging?.annexLeft,distant:true)
            far.instances?.poses = poses
            result.append(far)
        }
        return result
    }

    /// Lathe the wall, shoulder and rolled bead. UVs keep the existing
    /// tread shader on the outside barrel, clear of the upward sidewall.
    static func stack(style: Int, distant: Bool = false) -> Mesh {
        let m = Mesh()
        let rubber = rgb(style == 3 ? 0xcac9bf : style == 1 ? 0x464440 : style == 2 ? 0x353535 : 0x3c3c3c)
        typealias Ring = (radius: Float,z: Float,v: Float,shade: Float)
        func lathe(_ profile: [Ring], steps: Int, phase: Float) {
            var previous = [Vertex]()
            for i in 0...steps {
                let u = Float(i)/Float(steps), direction = unit(2*Float.pi*u+phase)
                let row = profile.indices.map { j -> Vertex in
                    let r = profile[j], a = profile[max(j-1,0)], b = profile[min(j+1,profile.count-1)]
                    let n = normalize(V(b.z-a.z,a.radius-b.radius))
                    let uv = UInt32(halfBits(u)) | UInt32(halfBits(r.v))<<16
                    let point = ground(direction*r.radius,r.z)
                    return Vertex(position:Q(point,Float(bitPattern:uv)),color:Q(rubber*r.shade,14),
                                  normal:Q(ground(direction*n.x,n.y),0.08))
                }
                if i > 0 {
                    for j in 1..<row.count {
                        let a = previous[j-1], b = row[j-1], c = row[j], d = previous[j]
                        m.vertices.append(contentsOf:[a,b,c,c,d,a])
                    }
                }
                previous = row
            }
        }
        if distant {
            lathe([(0.332,0,0.2,0.60),(0.338,0.37,0.38,0.81),(0.306,0.426,0.58,0.97),
                   (0.23,height,0.63,1.00),(0.18,0.412,0.70,0.70),(0.18,0,0.84,0.24)],
                  steps:12,phase:0)
            return m
        }
        lathe([(0.30,0,0.04,0.47),(0.338,0.033,0.18,0.72),(0.339,0.184,0.4,0.87),
               (0.317,0.214,0.52,0.61),(0.285,0.22,0.58,0.4),(0.18,0.21,0.71,0.27),
               (0.18,0,0.91,0.15)],steps:20,phase:1.7)
        // Darken the seam and the bottom of the bore. Two moulded ribs
        // catch grazing light without striping the entire sidewall.
        let r = style == 1 ? radius-0.005 : radius
        lathe([(0.18,0.234,0.01,0.26),(0.28,0.22,0.03,0.35),(r-0.016,0.234,0.08,0.68),
               (r,0.261,0.16,0.88),(r,0.389,0.414,0.94),(r-0.006,0.407,0.48,0.99),
               (r-0.022,0.423,0.55,1.03),(0.294,0.433,0.58,1.05),(0.291,0.436,0.59,1.10),
               (0.288,0.434,0.60,1),(0.26,height,0.62,1.08),(0.227,0.437,0.64,0.99),
               (0.222,0.439,0.65,1.05),(0.217,0.435,0.66,0.94),(0.191,0.425,0.69,0.82),
               (0.18,0.412,0.71,0.68),(0.18,0.395,0.73,0.45),(0.194,0.387,0.77,0.37),
               (0.194,0.234,0.90,0.20),(0.18,0.234,0.95,0.20)],steps:32,phase:Float(style)*0.76)
        if style == 2 {
            // Webbing runs under the belt, over the shoulder and down the bore.
            let path: [V] = [V(0.172,0.09),V(0.172,0.416),V(0.19,0.43),V(0.222,0.444),
                             V(0.265,0.445),V(0.301,0.436),V(0.325,0.424),V(0.343,0.394),V(0.344,0.07)]
            for (a,b) in zip(path,path.dropFirst()) {
                m.quad(P(-0.022,a.x,a.y),P(0.022,a.x,a.y),P(0.022,b.x,b.y),P(-0.022,b.x,b.y),
                       rgb(0x202427),7)
            }
            for x: Float in [-0.024,0.024] {
                m.box(P(x,0.237,0.448),P(0.004,0.035,0.006),steel,17)
            }
            for y: Float in [0.221,0.253] {
                m.box(P(0,y,0.448),P(0.048,0.004,0.006),steel,17)
            }
        }
        return m
    }
}
