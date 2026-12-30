import Foundation
import RacingCore
import simd

/// Fixed observations for checking future layouts. Timing residuals also include
/// the kart, line and driver. Spatial residuals use only the physical road mesh.
struct P1Accuracy {
    struct Gate: Codable {
        let name: String
        let fromTurn, throughTurn: Int
        let left, right: V
    }
    struct Error: LocalizedError {
        let errorDescription: String?
        init(_ description: String) { errorDescription = description }
    }
    var benchmark = P1Benchmark()

    // Frozen projective registration of the supplied 950 x 612 perspective
    // illustration. The controls used outside T6–T8 are listed in Calibration.md.
    static func plan(_ p: V) -> V {
        let w = 1 + 0.00494984*p.x - 0.00548127*p.y
        return V(-2.31844*p.x-8.98779*p.y+504.841,-2.38070*p.x+0.89582*p.y+199.455)/w
    }
    private let planGates = [
        Gate(name:"T4–5",fromTurn:4,throughTurn:5,left:V(415,174),right:V(415,224)),
        Gate(name:"T5–6",fromTurn:5,throughTurn:6,left:V(415,266),right:V(415,321)),
        Gate(name:"T7 island",fromTurn:6,throughTurn:8,left:V(291,264),right:V(291,341)),
        Gate(name:"T7–8 link",fromTurn:7,throughTurn:8,left:V(222,286),right:V(222,324)),
        Gate(name:"T11–12",fromTurn:11,throughTurn:12,left:V(500,298),right:V(500,345))
    ]

    // Intersect the cross-section's infinite line with each model edge.
    // An intersection outside the observed lane remains a measurable error.
    static func crossing(_ points: [V], _ gate: Gate) -> Float? {
        let axis = gate.right-gate.left
        func cross(_ a: V,_ b: V) -> Float { a.x*b.y-a.y*b.x }
        var hits = [Float]()
        for (start,end) in zip(points,points.dropFirst()) {
            let d = end-start, determinant = cross(d,axis)
            guard abs(determinant) > 1e-6 else { continue }
            // Classify a shared vertex once using the same signed distance
            // on both sides. Two rounded segment parameters can both hit 1/0
            // (or both miss) at a timing seam.
            let a = cross(start-gate.left,axis), b = cross(end-gate.left,axis)
            if a == 0 || (a < 0 && b > 0) || (a > 0 && b < 0) {
                hits.append(cross(gate.left-start,d)/determinant)
            }
        }
        return hits.count == 1 ? hits[0] : nil
    }

    // Barrier-face observations between the Melbourne centreline trace knots.
    // Pixel spans are from the 1050-wide operator illustration.
    static let melbourneGates = [
        Gate(name:"Front straight",fromTurn:12,throughTurn:1,left:V(829,350),right:V(886,350)),
        Gate(name:"T3–4",fromTurn:3,throughTurn:4,left:V(353,369),right:V(353,401)),
        Gate(name:"T4–5",fromTurn:4,throughTurn:5,left:V(370,275),right:V(370,316)),
        Gate(name:"T6–7",fromTurn:6,throughTurn:7,left:V(610,163),right:V(610,187)),
        Gate(name:"T10–11",fromTurn:10,throughTurn:11,left:V(134,255),right:V(188,255)),
        Gate(name:"T11–12",fromTurn:11,throughTurn:12,left:V(360,431),right:V(360,470))
    ]

    @discardableResult
    func spatial(_ gates: [Gate], surveyed: Bool, project: (V) -> V = P1Accuracy.plan) throws -> (centreRMS: Float, widthRMS: Float) {
        let t = benchmark.lap.track
        guard !gates.isEmpty else { throw Error("Supply at least one measured cross-section.") }
        var squares: Float = 0, widthSquares: Float = 0, worst: Float = 0, count = 0
        for g in gates {
            guard (1...t.corners.count).contains(g.fromTurn), (1...t.corners.count).contains(g.throughTurn),
                  distance(g.left,g.right) > 0.01 else { throw Error("Invalid gate: "+g.name) }
            let start = Int(t.corners[g.fromTurn-1].apex/t.step)
            var end = Int(ceil(t.corners[g.throughTurn-1].apex/t.step))
            if end < start { end += t.count }
            func positions(side: Float) -> [V] {
                (start...end).map { i in
                    let j = t.index(i)
                    let p = t.road[j].across(side*t.width(at:t.station(j))/2)
                    return surveyed ? p : project(p)
                }
            }
            guard let mid = Self.crossing(positions(side:0),g),
                  let l = Self.crossing(positions(side:1),g),
                  let r = Self.crossing(positions(side:-1),g) else {
                print("  "+g.name+"  missing or ambiguous crossing"); continue
            }
            if surveyed && l >= r {
                throw Error("Reversed left/right edges at "+g.name+". Check the driven direction and survey frame.")
            }
            let unit: Float = surveyed ? distance(g.left,g.right) : 100
            let bias = (mid-0.5)*unit, widthError = (abs(l-r)-1)*unit
            squares += bias*bias; widthSquares += widthError*widthError; worst = max(worst,abs(bias)); count += 1
            print(String(format:"  %@  centre %+.2f  span %+.2f",g.name,bias,widthError))
        }
        if count > 0 {
            print(String(format:"  %d/%d gates. Centre RMS %.2f, max %.2f. Span RMS %.2f.",
                         count,gates.count,sqrt(squares/Float(count)),worst,sqrt(widthSquares/Float(count))))
        }
        if count != gates.count { throw Error("Incomplete gate coverage. Check the layout or the gate's turn range.") }
        return (sqrt(squares/Float(count)),sqrt(widthSquares/Float(count)))
    }

    static func selection(_ name: String) throws -> (EventTrack,Bool) {
        let direction = [" · ACW", " · CW", " · REVERSE"].first { name.uppercased().hasSuffix($0) }
        let reverse = direction == " · ACW" || direction == " · REVERSE"
        let lookup = String(name.dropLast(direction?.count ?? 0))
        let tracks = EventTrack.all.filter { !$0.isGP }
        guard let track = tracks.first(where: { $0.name.caseInsensitiveCompare(lookup) == .orderedSame }),
              (!reverse || track.allowsReverse),
              direction == nil || direction == " · REVERSE" || track.isMonarto else {
            throw Error("Choose a kart circuit: "+tracks.map(\.name).joined(separator:", "))
        }
        return (track,reverse)
    }

    static func trackReport(_ name: String, surveyFile: String?) throws {
        let (track,reverse) = try selection(name)
        print(track.admission.detail+" · "+track.directionName(reverse:reverse))
        let circuit = track.circuit(reverse:reverse,terrain:nil), venue = circuit.venue
        if venue == .hindmarsh && !reverse { try P1Accuracy().report(surveyFile:surveyFile); return }
        let kart = track.recommended
        let benchmark = P1Benchmark(Lap(circuit,kart))
        let centres = circuit.road.map(\.point)
        let length = centres.indices.reduce(Float(0)) { sum,i in
            let j = circuit.index(i+1)
            let dz = circuit.height(at:centres[j],station:circuit.station(j))-circuit.height(at:centres[i],station:circuit.station(i))
            return sum+hypot(distance(centres[i],centres[j]),dz)
        }
        print(String(format:"%@ · %@ · %@ · sampled centreline %.2f m, nominal %.2f m · %d turns",
                     circuit.name,kart.rawValue,venue.surface.rawValue,length,circuit.length,circuit.corners.count))
        if circuit.deckRoute != nil {
            let z = centres.indices.map { circuit.height(at:centres[$0],station:circuit.station($0)) }
            let raised = Float(z.filter { $0 > 0.001 }.count)*circuit.step
            print(String(format:"Modelled deck rise %.2f m, ramps and elevated running %.1f m.",z.max() ?? 0,raised))
        }
        if venue == .auscarts && !reverse {
            print("Illustrated barrier cross-sections · residuals in percent of local road width")
            try P1Accuracy(benchmark:benchmark).spatial(melbourneGates,surveyed:false,project:circuit.melbourneIllustrationPoint)
        }
        if let path = surveyFile {
            let gates = try JSONDecoder().decode([Gate].self,from:Data(contentsOf:URL(fileURLWithPath:path)))
            try P1Accuracy(benchmark:benchmark).spatial(gates,surveyed:true)
        } else { print("No surveyed track-edge cross-sections supplied. Absolute geometric error unknown.") }
        if let lap = benchmark.drivenLaps().last, lap.clean {
            print(String(format:"Driven %.3f s, peak %.1f km/h, path %.1f m. %d corner gates.",lap.time,lap.maximum,lap.metres,lap.apexTimes.count))
            if venue == .auscarts && !reverse {
                let sweeper = circuit.corners[10]
                let flat = benchmark.drivenLaps(count:2,fullThrottle:(sweeper.start-8)...sweeper.end).last
                print("T11 with full throttle from 8 m before entry: "+(flat?.clean == true && flat?.stayedOnRoad == true ? "clean flying lap" : "unverified"))
                print("Venue fleet page separately lists an outright record of 26.387 s.")
                let monthly: Float = 26.887, twentieth: Float = 27.774, cap = circuit.speedLimit(kart)
                print(String(format:"Supplied monthly board: first %.3f s, twentieth %.3f s. For first place, a 450 m path requires %.1f km/h average. At the published %.0f km/h maximum, the driven path could be at most %.1f m.",
                             monthly,twentieth,3.6*circuit.length/monthly,cap*3.6,monthly*cap))
                print(String(format:"On this simulated path, continuous limiter speed alone takes %.3f s. The replay is %+.3f s from monthly first. Real timing route, fleet settings and track-edge measurements are unverified.",
                             lap.metres/cap,lap.time-monthly))
            }
        } else { throw Error("The benchmark did not complete a clean lap.") }
    }

    func report(surveyFile: String?) throws {
        let t = benchmark.lap.track, seven = t.corners[6], eight = t.corners[7]
        print(String(format:"P1 electric · physical centreline %.1f m · T7–8 tangent gap %.2f m · apex spacing %.2f m",
                     t.length,eight.start-seven.end,eight.apex-seven.apex))
        guard let run = benchmark.drivenLaps().last, run.clean, run.apexTimes.count == 13 else {
            throw Error("Benchmark driver did not produce a clean flying lap through all 13 gates.")
        }
        print(String(format:"Driven lap %.3f s. Signed differences below are simulated minus observed.",run.time))
        // Video times bracket the front of the kart passing the end of each
        // inside tyre stack. Half-second brackets allow for the head-mounted view.
        let clips: [(String,[ClosedRange<Float>])] = [
            ("Lap 19 · fit",[519.0...519.5,520.5...521.0,524.1...524.65]),
            ("Second onboard · validation",[310.7...311.2,312.0...312.5,315.75...316.25])]
        for (label,gates) in clips {
            for (i,span) in [("T6→T8",(5,7)),("T8→T9",(7,8))].enumerated() {
                let lo = gates[i+1].lowerBound-gates[i].upperBound
                let hi = gates[i+1].upperBound-gates[i].lowerBound
                let sim = run.apexTimes[span.1.1]-run.apexTimes[span.1.0]
                print(String(format:"%@ %@  observed %.2f–%.2f s  driven %.2f s  residual %+.2f s  %@",
                             label,span.0,lo,hi,sim,sim-(lo+hi)/2,(lo...hi).contains(sim) ? "in bracket" : "outside bracket"))
            }
        }
        if let path = surveyFile {
            let gates = try JSONDecoder().decode([Gate].self,from:Data(contentsOf:URL(fileURLWithPath:path)))
            print("Measured cross-sections · metres in the timing-stripe frame")
            try spatial(gates,surveyed:true)
        } else {
            print("Illustrated plan · error as % of each drawn cross-section (schematic check)")
            try spatial(planGates,surveyed:false)
        }
    }
}
