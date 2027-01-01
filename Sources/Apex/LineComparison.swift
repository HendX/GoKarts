import SwiftUI
import RacingCore

struct LineComparison {
    struct Result: Identifiable {
        let name: String
        let flyingTimes: [Float]
        var id: String { name }
        var mean: Float? {
            flyingTimes.count == 2 ? (flyingTimes[0]+flyingTimes[1])/2 : nil
        }
    }

    let results: [Result]
    var best: Result? {
        results.filter { $0.mean != nil }.min { $0.mean! < $1.mean! }
    }
    init(_ guide: Lap) {
        let shift = min(4,guide.track.width*0.4)
        let candidates: [(String,Float,Float)] = [
            ("Displayed guide",1,0),("Centreline",0,0),("Narrower line",0.72,0),
            ("Earlier apex",1,-shift),("Later apex",1,shift)
        ]
        var runs = candidates.enumerated().map { index, candidate in
            let (name,width,offset) = candidate
            let line = index == 0 ? guide : guide.lineVariant(widthFraction:width,apexShift:offset)
            let laps = P1Benchmark(line).drivenLaps(on:guide).dropFirst()
            let valid = laps.filter { $0.clean && $0.stayedOnRoad && $0.apexTimes.count == guide.track.corners.count }
            return Result(name:name,flyingTimes:valid.map(\.time))
        }
        if guide.track.conditions.weather.water > 0 {
            let dry = P1Benchmark(guide.dryRouteInCurrentConditions).drivenLaps(on:guide).dropFirst()
            runs.append(Result(name:"Dry route in these conditions",flyingTimes:dry.filter {
                $0.clean && $0.stayedOnRoad && $0.apexTimes.count == guide.track.corners.count
            }.map(\.time)))
        }
        results = runs
    }

    static func report(_ args: [String]) throws {
        guard (1...5).contains(args.count) else {
            throw P1Accuracy.Error("Usage: --line-check 'circuit name' [kart] [Clear|Damp|Rain|Showers] [Slicks|Wets] [Morning|Day|Dusk]")
        }
        let (site,reverse) = try P1Accuracy.selection(args[0])
        func option<T: CaseIterable & RawRepresentable>(_ i: Int, _ fallback: T, options: [T]) throws -> T where T.RawValue == String {
            guard args.indices.contains(i) else { return fallback }
            guard let found = options.first(where:{ $0.rawValue.caseInsensitiveCompare(args[i]) == .orderedSame }) else {
                throw P1Accuracy.Error("Choose one of "+options.map(\.rawValue).joined(separator:", ")+".")
            }
            return found
        }
        let kart = try option(1,site.recommended,options:Vehicle.allCases.filter { $0 != .formula })
        let weather: TrackWeather
        if args.indices.contains(2), let preset = TrackWeather.allCases.first(where:{ $0.title.caseInsensitiveCompare(args[2]) == .orderedSame }) {
            weather = preset
        } else {
            weather = try option(2,.dry,options:TrackWeather.allCases)
        }
        let tyres = try option(3,weather.recommendedTyres,options:TyreFitment.allCases)
        let time = try option(4,TimeOfDay.day,options:TimeOfDay.allCases)
        let terrain = site.hasTerrain ? CircuitTerrainStore(site == .world(.nuriootpa) ? .nuriootpa : site.isMonarto ? .monarto : .bend).grid : nil
        var track = site.circuit(reverse:reverse,terrain:terrain)
        track.conditions = TrackConditions(weather,tyres:tyres,timeOfDay:time)
        guard track.conditions == TrackConditions(weather,tyres:tyres,timeOfDay:time) else {
            throw P1Accuracy.Error("Indoor events use fixed lighting, dry conditions and slicks.")
        }
        let audit = Self(Lap(track,kart))
        print("\(track.name) · \(kart.rawValue) · \(track.surface.rawValue) · \(weather.rawValue) / \(tyres.rawValue) · \(time.rawValue)")
        if site.hasTerrain { print(track.terrain == nil ? "Elevation tile unavailable · level terrain" : "Using cached elevation tile") }
        print("120 Hz driver · standing warm-up · mean of two clean flying laps · kart centre on road, all apex gates")
        for row in audit.results {
            let times = row.flyingTimes.map { String(format:"%.3f",$0) }.joined(separator:" / ")
            print(row.name+"   "+(row.mean.map { String(format:"%.3f s",$0) } ?? "unranked")+"   ["+times+"]")
        }
        print("Quickest tested: "+(audit.best?.name ?? "no qualifying pair"))
    }
}

struct CompareLinesView: View {
    let lap: Lap
    @State private var requested = false
    @State private var comparison: LineComparison?
    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            if let comparison {
                Text("Clean flying average · highlighted time is quickest").font(.caption.bold()).foregroundStyle(Color.muted)
                ForEach(comparison.results) { row in
                    HStack {
                        Text(row.name)
                        Spacer()
                        Text(row.mean.map(clockText) ?? "No clean pair").monospacedDigit()
                    }.foregroundStyle(row.id == comparison.best?.id ? Color.acid : .white)
                }.font(.callout)
            } else if requested {
                Text("Driving comparison laps…").font(.callout)
            } else {
                Button { requested = true } label: {
                    Label("Compare racing lines",systemImage:"stopwatch").padding(.horizontal,12).frame(height:34).background(Color.panel,in:Capsule())
                }
            }
        }.frame(maxWidth:330,alignment:.leading)
        .task(id:requested) {
            guard requested else { return }
            let result = await Task.detached(priority:.userInitiated) { [lap] in LineComparison(lap) }.value
            if !Task.isCancelled { comparison = result }
        }
    }
}
