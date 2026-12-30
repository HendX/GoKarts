import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Offline driving guide from the seven-pass study in Validation/Rentals.
/// The moving camera is a proxy only. No surveyed centreline, z or bay.
enum DriftStudy {
    // Mean XY arc stations, x right and y down. Keep both stripe observations
    // so the closure adjustment is explicit. Reviewed against drift-path.csv.
    static let observations: [V] = [
        V(-0.3674, 0.0561), V(-0.554, -0.9239), V(-0.6556, -1.9163), V(-0.6641, -2.9147),
        V(-0.5874, -3.9102), V(-0.4185, -4.8937), V(-0.1507, -5.8542), V(0.2191, -6.7782),
        V(0.7158, -7.6394), V(1.3494, -8.404), V(2.123, -9.0272), V(3.0147, -9.461),
        V(3.9809, -9.6762), V(4.9609, -9.6309), V(5.8534, -9.2638), V(6.5461, -8.6134),
        V(6.9755, -7.7812), V(7.1004, -6.8308), V(7.036, -5.8418), V(6.8582, -4.8587),
        V(6.6102, -3.8925), V(6.3009, -2.9457), V(5.995, -1.9984), V(5.7053, -1.044),
        V(5.4125, -0.0903), V(5.1225, 0.8637), V(4.8475, 1.8187), V(4.5635, 2.7697),
        V(4.2553, 3.7145), V(3.9139, 4.6469), V(3.5584, 5.5769), V(3.1448, 6.4856),
        V(2.6434, 7.3478), V(2.0518, 8.1475), V(1.361, 8.8613), V(0.5624, 9.4548),
        V(-0.3097, 9.9354), V(-1.2333, 10.3033), V(-2.1973, 10.5513), V(-3.1834, 10.7071),
        V(-4.1785, 10.7886), V(-5.1774, 10.7944), V(-6.1751, 10.7371), V(-7.1666, 10.6135),
        V(-8.1538, 10.4596), V(-9.1408, 10.3011), V(-10.1275, 10.1391), V(-11.1119, 9.9646),
        V(-12.0931, 9.7734), V(-13.0701, 9.5651), V(-14.035, 9.3065), V(-14.9741, 8.9661),
        V(-15.8747, 8.5333), V(-16.7225, 8.0069), V(-17.4574, 7.3366), V(-18.0722, 6.5554),
        V(-18.5645, 5.6913), V(-18.9378, 4.7656), V(-19.2192, 3.8064), V(-19.3939, 2.8236),
        V(-19.4474, 1.8312), V(-19.3588, 0.8457), V(-19.1329, -0.1163), V(-18.7488, -1.022),
        V(-18.173, -1.8019), V(-17.4384, -2.4294), V(-16.5713, -2.8549), V(-15.6112, -3.0455),
        V(-14.6357, -2.9991), V(-13.7187, -2.7274), V(-12.912, -2.2005), V(-12.2139, -1.5096),
        V(-11.609, -0.7235), V(-11.1272, 0.1459), V(-10.737, 1.0619), V(-10.408, 2.0028),
        V(-10.1197, 2.9577), V(-9.8237, 3.9103), V(-9.5112, 4.8584), V(-9.1718, 5.7977),
        V(-8.7899, 6.7187), V(-8.3394, 7.602), V(-7.8074, 8.4271), V(-7.1737, 9.1567),
        V(-6.4235, 9.7304), V(-5.5729, 10.1285), V(-4.6378, 10.3241), V(-3.6635, 10.2861),
        V(-2.7033, 10.0915), V(-1.7823, 9.7521), V(-0.9393, 9.2468), V(-0.2059, 8.5883),
        V(0.3517, 7.7696), V(0.7201, 6.8481), V(0.8882, 5.8691), V(0.8389, 4.8745),
        V(0.6217, 3.9007), V(0.3029, 2.9539), V(0.0092, 1.9999), V(-0.2352, 1.0307),
        V(-0.4451, 0.0531),
    ]

    struct Guide {
        let points: [V], heights: [Float], distance: [Float]
    }

    // One scale for both axes from the approximate operator length. Never
    // rescale individual bends, or adjust the resulting lap to hit a target.
    static let guide: Guide = {
        var xy = Array(observations.dropLast())
        xy[0] = (xy[0] + observations.last!) / 2
        let zero = xy[0]
        let count = xy.count
        for i in xy.indices {
            let q = xy[i] - zero
            xy[i] = V(-q.y, -q.x) * 1.75  // up the page becomes forward, right stays right
        }
        // One periodic binomial pass to suppress head motion at individual
        // stations. Keep the seam in the same filter as every other corner.
        let smooth: [V] = xy.indices.map { i in
            let a = xy[(i+count-2)%count] + xy[(i+2)%count]
            let b = xy[(i+count-1)%count] + xy[(i+1)%count]
            return (a + b*4 + xy[i]*6) / 16
        }
        // The observed ramp zones constrain order only. Use a constant grade
        // with eased ends for a simulation clearance of 3.2 m.
        func height(_ phase: Float) -> Float {
            let t = clamp(min(phase-16,80-phase) / 10)
            let blend: Float = 0.13
            let x = min(t,1-t)
            let f = x < blend ? x*x/(2*blend) : x-blend/2
            let z = 3.2*f/(1-blend)
            return t < 0.5 ? z : 3.2-z
        }
        var points = [V](), z = [Float](), arc = [Float]()
        for k in 0...count*8 {
            let i = (k/8)%count, t = Float(k%8)/8, t2 = t*t, t3 = t*t2
            let a = smooth[i], b = smooth[(i+1)%count]
            let u = (b-smooth[(i+count-1)%count])/2
            let v = (smooth[(i+2)%count]-a)/2
            let p = a+(b-a)*(3*t2-2*t3) + u*(t3-2*t2+t) + v*(t3-t2)
            let h = height(Float(k)/8)
            let ds = k == 0 ? 0 : hypot(simd_distance(p,points[k-1]),h-z[k-1])
            arc.append((arc.last ?? 0) + ds)
            points.append(p)
            z.append(h)
        }
        return Guide(points:points,heights:z,distance:arc)
    }()
}

extension Circuit {
    init(drift guide: DriftStudy.Guide) {
        venue = .driftCity
        deckRoute = .driftCity
        kartLayout = nil
        grandPrix = nil
        siteFrame = nil
        anticlockwise = false
        width = DeckRoute.driftCity.width
        length = guide.distance.last!
        let n = Int(ceil(length/0.4)), ds = length/Float(n)
        step = ds
        var positions = [V](), levels = [DeckSample]()
        var j = 0
        for i in 0..<n {
            let s = ds*Float(i)
            while guide.distance[j+1] < s { j += 1 }
            let f = (s-guide.distance[j])/(guide.distance[j+1]-guide.distance[j])
            let p = guide.points[j]+(guide.points[j+1]-guide.points[j])*f
            positions.append(p)
            let h = lerp(guide.heights[j],guide.heights[j+1],f)
            levels.append(DeckSample(z:h,bank:0,width:width))
        }
        let low = positions.reduce(positions[0],simd_min), high = positions.reduce(positions[0],simd_max)
        mapCenter = (low+high)/2
        mapSpan = high-low
        let samples = positions.indices.map { i in
            Section(point:positions[i],forward:normalize(positions[(i+1)%n]-positions[(i+n-1)%n]))
        }
        road = samples
        deckSamples = levels
        // Coaching segments only. The long compound rights are continuous
        // in the recording. Apex and radius are taken from the sampled path.
        let zones = [("Shutters",2,21),("Glazing",28,44),("Upper rail",48,58),
                     ("Chevrons",59,76),("Covered left",78,97),("Stripe",97,100)]
        corners = zones.enumerated().map { k, zone in
            let (title,begin,end) = zone
            let s = guide.distance[8*begin], t = guide.distance[8*end]
            let span = 4
            func angle(_ i: Int) -> Float {
                let a = samples[(i+n-span)%n].forward, b = samples[(i+span)%n].forward
                return atan2(dot(left(a),b),dot(a,b))
            }
            let range = Int(ceil(s/ds))...Int(floor(t/ds))-1
            let peak = range.max { abs(angle($0)) < abs(angle($1)) }!
            let turn = angle(peak)
            return Corner(name:title,number:k+1,start:s,apex:Float(peak)*ds,end:t,
                          sign:turn > 0 ? 1 : -1,radius:Float(2*span)*ds/max(abs(turn),0.001))
        }
        // Parallel covered bends can overlap without a centreline intersection.
        // Locate the closest high/low pair for the bridge marker on the map.
        var nearest = Float.infinity, upper = 0
        for i in samples.indices where levels[i].z>3 {
            for k in samples.indices where levels[k].z<0.1 {
                let d = distance_squared(positions[i],positions[k])
                if d < nearest { nearest = d; upper = i }
            }
        }
        if nearest < width*width { overpasses = [Float(upper)*ds] }
    }
}
