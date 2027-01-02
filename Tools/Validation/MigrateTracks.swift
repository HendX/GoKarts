import AppKit
@testable import RacingCore
@testable import Apex

typealias Document = TrackDocument

private func extract(_ event: CircuitID) throws -> Document.Layout {
    let track = event.referenceCircuit(false)
    let course = makeCourse(track,event)
    let opposite = event.directions.count == 2 ? event.referenceCircuit(true) : nil
    let back = opposite.map { Dictionary(uniqueKeysWithValues:batches(makeCourse($0,event))) }
    var lights = [Document.Ribbon.Light]()
    for (key,mesh) in batches(course) {
        let other = back?[key]?.emitters ?? mesh.emitters
        guard other.count == mesh.emitters.count else { throw Document.Issue("Directional emitter count") }
        for (a,b) in zip(mesh.emitters,other) {
            // Preserve signed zero in packed shader channels.
            func changed(_ a: Q,_ b: Q) -> Q? {
                (0..<4).contains { a[$0].bitPattern != b[$0].bitPattern } ? b : nil
            }
            lights.append(.init(batch:key,center:a.center,axis:a.axis,
                                reverseCenter:changed(a.center,b.center),reverseAxis:changed(a.axis,b.axis)))
        }
    }
    let cross: [Q] = track.road.indices.map { i in
        let s = track.station(i)
        return Q(track.width(at:s),track.height(at:track.road[i].point,station:s),
                 track.barrierOffset(index:i,side:1),track.barrierOffset(index:i,side:-1))
    }
    let reverse = event.directions.count == 2
    let r = Document.Ribbon(length:track.length,step:track.step,grip:track.grip,
        surface:track.surface.rawValue,environment:event.environment,reversible:reverse,rotateReverseFrame:opposite?.anticlockwise == true,
        centre:track.road.map { Q($0.point.x,$0.point.y,$0.forward.x,$0.forward.y) },
        cross:cross,deck:track.deckSamples.map { P($0.z,$0.bank,$0.width) },
        bends:track.corners,reverseBends:opposite?.corners ?? [],lights:lights)
    try r.validate()
    return .init(id:event.layoutID,name:event.name,width:track.width,turns:[],ribbon:r,
                 infrastructure:event.checksInfrastructure ? event.infrastructure(track,opposite) : nil,
                 session:event.checksInfrastructure ? event.sessionRules(track,opposite) : nil)
}

private func replay(_ lap: Lap) -> (String,Int) {
    var drive = Drive(lap)
    drive.startClock()
    var trace = [Float]()
    for tick in 0..<960 {
        let steering: Float = tick < 170 ? 0 : tick < 400 ? 0.36 : -0.65
        drive.advance(1/120,Controls(steering:steering,gas:1,brake:0),digital:false)
        let p = drive.pose
        trace += [p.point.x,p.point.y,p.forward.x,p.forward.y,p.speed,p.station,drive.yawRate,
                  drive.impactSpeed,Float(drive.impactCount),drive.invalidNoticeRemaining]
    }
    return (signature(trace),drive.impactCount)
}

private func field(_ lap: Lap) -> (String,Int) {
    var race = SprintRace(lap,format:.laps(2),difficulty:.pro,seed:17,opponents:7)
    var inactive = Drive(lap), samples = [Float]()
    for _ in 0..<36000 {
        race.advance(1/120)
        race.resolveContacts(with:&inactive,playerActive:false)
        for r in race.entrants {
            samples += [r.pose.point.x,r.pose.point.y,r.distance,r.speed,r.finish ?? -1,Float(r.dynamics?.impactCount ?? 0)]
        }
        if race.entrants.allSatisfy({ $0.finish != nil }) { break }
    }
    return (signature(samples),race.entrants.compactMap(\.finish).count)
}

private func compare(_ doc: Document,_ e: CircuitID,_ reverse: Bool,_ root: URL) throws -> String {
    let key = e.layoutID+(reverse ? "-reverse" : "")
    let original = e.referenceCircuit(reverse)
    let started = CFAbsoluteTimeGetCurrent()
    let road = try doc.compileRoad(layout:e.layoutID,reverse:reverse)
    let compiled = CFAbsoluteTimeGetCurrent()
    guard let layout = doc.layouts.first(where: { $0.id == e.layoutID }), let ribbon = layout.ribbon,
          layout.width == original.width, original.step == ribbon.step, original.length == ribbon.length,
          original.grip == ribbon.grip, original.surface.rawValue == ribbon.surface,
          road.bends == original.corners, road.sections.count == original.count else { throw Document.Issue("Dimensions") }
    let candidate: Circuit
    if e.checksInfrastructure {
        candidate = try doc.comparisonCircuit(layout:e.layoutID,reverse:reverse)
    } else {
        // Older sampled components still require the controlled legacy fixture.
        var partial = original
        partial.road = road.sections
        partial.corners = road.bends
        partial.deckSamples = road.deck.map { DeckSample(z:$0.x,bank:$0.y,width:$0.z) }
        candidate = partial
    }
    for i in original.road.indices {
        let s = original.road[i], c = road.cross[i], t = original.station(i)
        guard s.point == road.sections[i].point, s.forward == road.sections[i].forward else {
            throw Document.Issue("\(key) centre \(i)")
        }
        guard original.barrierPoint(index:i,side:1) == s.across(c.z),
              original.barrierPoint(index:i,side:-1) == s.across(-c.w) else {
            throw Document.Issue("\(key) barrier \(i)")
        }
        if original.width(at:t) != c.x || original.height(at:s.point,station:t) != c.y {
            throw Document.Issue("\(key) cross \(i)")
        }
    }
    let a = CFAbsoluteTimeGetCurrent()
    let old = makeCourse(original,e)
    let b = CFAbsoluteTimeGetCurrent()
    let new = makeCourse(candidate,e)
    let end = CFAbsoluteTimeGetCurrent()
    if e.checksInfrastructure {
        try checkInfrastructure(old.lap,new.lap)
        let assets = root.appendingPathComponent("materials")
        let source = try TrackMaterials.manifest(old), actual = try TrackMaterials.manifest(new)
        try actual.write(to:assets.appendingPathComponent(key+".csv"),atomically:true,encoding:.utf8)
        guard source == actual else {
            try source.write(to:assets.appendingPathComponent(key+"-legacy.csv"),atomically:true,encoding:.utf8)
            throw Document.Issue("\(key) material or decal drift")
        }
        // Check generated placement before overriding emitters with the
        // document payload. A matching replacement can conceal a moved fixture.
        for ((name,a),(_,b)) in zip(batches(old),batches(new)) {
            guard signature(a.emitters) == signature(b.emitters) else {
                throw Document.Issue("\(key) emitter placement in "+name)
            }
        }
        guard old.ventilators == new.ventilators, old.acoustics?.walls == new.acoustics?.walls,
              old.acoustics?.feedback == new.acoustics?.feedback,
              old.acoustics?.decaySeconds == new.acoustics?.decaySeconds else {
            throw Document.Issue("\(key) acoustic inputs")
        }
    }
    let lights = Dictionary(grouping:road.lights,by: { $0.batch })
    let targets = batches(new)
    guard Set(lights.keys).isSubset(of:Set(targets.map { $0.0 })) else {
        throw Document.Issue("\(key) unresolved emitter batch")
    }
    for (name,batch) in targets {
        batch.emitters = (lights[name] ?? []).map {
            VenueEmitter(P($0.center.x,$0.center.y,$0.center.z),$0.center.w,P($0.axis.x,$0.axis.y,0),$0.axis.z)
        }
    }
    let reference = manifest(old), imported = manifest(new)
    try imported.write(to:root.appendingPathComponent(key+".csv"),atomically:true,encoding:.utf8)
    guard reference == imported else {
        try reference.write(to:root.appendingPathComponent(key+"-legacy.csv"),atomically:true,encoding:.utf8)
        let a = reference.components(separatedBy:"\n")
        let b = imported.components(separatedBy:"\n")
        let first = zip(a,b).first { $0 != $1 }
        throw Document.Issue("\(key) scene batch \(first?.0.split(separator:",").first ?? "count")")
    }
    var x = TrackBaseline(), y = TrackBaseline()
    x.record(old.lap,reverse:reverse)
    let kartFixture: Bool
    if case .kart = e { kartFixture = true } else { kartFixture = false }
    y.record(new.lap,reverse:reverse,kartFixture:kartFixture)
    guard x.csv == y.csv else { throw Document.Issue("\(key) physics") }
    let contact = replay(old.lap)
    guard contact == replay(new.lap) else { throw Document.Issue("\(key) contact trace") }
    var finishes = "-", frames = 0
    let featured = CommandLine.arguments[1] == "--focus" || (!reverse && [.kart(.hindmarsh),.world(.nuriootpa),.deck(.combined),.world(.portElliot)].contains(e))
        || (reverse && e == .layout(.monartoA))
    if featured {
        let ai = field(old.lap)
        guard ai == field(new.lap) else { throw Document.Issue("\(key) field trace") }
        finishes = String(ai.1)
        guard ai.1 == 7 else { throw Document.Issue("\(key) incomplete field") }
    }
    for camera in featured ? [Camera.driver,.chase,.map] : [.driver] {
        let s = camera == .driver ? original.corners[0].apex-6 : original.length*0.43
        func capture(_ course: Course,_ label: String) throws -> Data {
            let scene = Scene(course:course,pose:old.lap.pose(at:s),camera:camera,guide:false,
                              compare:false,motion:old.lap.motion(at:s))
            let data = NSBitmapImageRep(cgImage:scene.preview(featured ? 768 : 384,featured ? 432 : 216)).representation(using:.png,properties:[:])!
            try data.write(to:root.appendingPathComponent("\(key)-\(camera.rawValue)-\(label).png"))
            return data
        }
        guard try capture(old,"legacy") == capture(new,"candidate") else {
            throw Document.Issue("\(key) \(camera.rawValue) image")
        }
        frames += 1
    }
    let ms = [compiled-started,b-a,end-b].map { String(format:"%.3f",$0*1000) }.joined(separator:",")
    return "\(doc.id),\(key),\(e.environment),\(original.count),\(road.lights.count),\(contact.1),\(finishes),\(frames),\(ms)\n"
}

@main enum MigrateTracks {
    static func main() {
        do { try run() }
        catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }

    // Scene construction only. Build the two circuits before timing, warm
    // both paths and alternate first place to limit allocator/order bias.
    private static func measure(_ output: URL) throws {
        func time(_ track: Circuit,_ event: CircuitID) -> Double {
            autoreleasepool {
                let start = DispatchTime.now().uptimeNanoseconds
                let course = makeCourse(track,event)
                let end = DispatchTime.now().uptimeNanoseconds
                withExtendedLifetime(course) {}
                return Double(end-start)/1_000_000
            }
        }
        var rows = "route,iteration,legacy_ms,scene_ms\n"
        for event in CircuitID.migrationInventory where event.checksInfrastructure {
            let file = URL(fileURLWithPath:"Tracks/Venues/"+event.siteID+".json")
            let doc = try Document.load(Data(contentsOf:file))
            for reverse in event.directions {
                let a = event.referenceCircuit(reverse)
                let b = try doc.comparisonCircuit(layout:event.layoutID,reverse:reverse)
                let route = event.layoutID+(reverse ? "-reverse" : "")
                _ = time(a,event)
                _ = time(b,event)
                for i in 1...8 {
                    let first = time(i.isMultiple(of:2) ? a : b,event)
                    let last = time(i.isMultiple(of:2) ? b : a,event)
                    let (old,new) = i.isMultiple(of:2) ? (first,last) : (last,first)
                    rows += "\(route),\(i),\(old),\(new)\n"
                }
            }
        }
        try rows.write(to:output.appendingPathComponent("construction.csv"),atomically:true,encoding:.utf8)
    }

    private static func run() throws {
        let args = CommandLine.arguments
        guard args.count >= 3 else { throw Document.Issue("Expected --extract, --focus, --cost or --compare and a fresh output directory") }
        // Pin the original catalogue separately from editable JSON. Adding
        // another hardcoded CircuitID must fail even on a scoped extraction.
        let events = CircuitID.migrationInventory
        let routes = events.flatMap { event in event.directions.map { event.layoutID+($0 ? "-reverse" : "")+".csv" } }
        let reference = try String(contentsOfFile:"Validation/TrackStudio/reference.sha256",encoding:.utf8)
        let pinned = reference.split(separator:"\n").compactMap { $0.split(separator:" ").last }
            .filter { $0.hasSuffix(".csv") }.map(String.init)
        guard Set(routes) == Set(pinned), routes.count == pinned.count else {
            throw Document.Issue("Legacy inventory changed. Author new tracks in JSON.")
        }
        guard ["--cost","--compare","--focus","--extract"].contains(args[1]),
              args[1] != "--cost" || args.count == 3 else { throw Document.Issue("Unknown action or cost filter") }
        let output = URL(fileURLWithPath:args[2],isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:false)
        if args[1] == "--cost" { return try measure(output) }
        if args[1] != "--extract" {
            let assets = output.appendingPathComponent("materials")
            try FileManager.default.createDirectory(at:assets,withIntermediateDirectories:false)
            try TrackMaterials.atlasManifest().write(to:assets.appendingPathComponent("atlas.csv"),atomically:true,encoding:.utf8)
        }
        let groups = Dictionary(grouping:events,by: { $0.siteID })
        var report = "site,route,environment,samples,emitters,impacts,ai_finished,pairs,compile_ms,legacy_scene_ms,hybrid_scene_ms\n"
        guard Set(args.dropFirst(3)).isSubset(of:Set(groups.keys)) else { throw Document.Issue("Unknown site") }
        var failures = [String]()
        for site in groups.keys.sorted() {
            let events = groups[site]!
            if args.count > 3 && !args.dropFirst(3).contains(site) { continue }
            guard events.allSatisfy({ $0.checksInfrastructure == events[0].checksInfrastructure }) else {
                throw Document.Issue("Mixed compilation paths at "+site)
            }
            if args[1] == "--focus" && !events[0].checksInfrastructure {
                if args.count > 3 { throw Document.Issue("Site still requires legacy context: "+site) }
                continue
            }
            do {
                if args[1] == "--extract" {
                    let layouts = try events.map { e in try autoreleasepool { try extract(e) } }
                    let physical = events[0].checksInfrastructure
                    let version: Int
                    if !physical { version = 2 }
                    else if events[0].localGrounds || events[0].hasFitout { version = 11 }
                    else if events[0].openGrounds != nil || events[0].warehouse != nil { version = 10 }
                    else if events[0].isComplex { version = 9 }
                    else { version = layouts[0].infrastructure?.split == nil ? 7 : 8 }
                    let doc = Document(schemaVersion:version,contentVersion:physical ? version-1 : 1,id:site,
                                       profile:physical ? "scene.v\(version)" : "sampled.v2",
                                       units:"metres",provenance:"legacy-model",name:events[0].migrationSite,layouts:layouts,
                                       site:physical ? try events[0].extractSite() : nil)
                    let bytes = try doc.encoded()
                    let copy = try Document.load(bytes)
                    guard doc == copy else { throw Document.Issue("Round trip") }
                    try bytes.write(to:output.appendingPathComponent(site+".json"),options:.atomic)
                } else if ["--compare","--focus"].contains(args[1]) {
                    let bytes = try Data(contentsOf:URL(fileURLWithPath:"Tracks/Venues/"+site+".json"))
                    let before = CFAbsoluteTimeGetCurrent()
                    let doc = try Document.load(bytes)
                    print(site,bytes.count,(CFAbsoluteTimeGetCurrent()-before)*1000)
                    guard (doc.schemaVersion >= 5) == events[0].checksInfrastructure,
                          Set(doc.layouts.map(\.id)) == Set(events.map(\.layoutID)),
                          doc.id == site, try doc.encoded() == bytes else { throw Document.Issue("Round trip") }
                    for e in events {
                        for reverse in e.directions {
                            do { report += try autoreleasepool { try compare(doc,e,reverse,output) } }
                            catch { failures.append("\(e.name) \(reverse) \(error)") }
                        }
                    }
                } else { throw Document.Issue("Unknown action") }
            } catch { throw Document.Issue("\(site) · \(error)") }
        }
        if ["--compare","--focus"].contains(args[1]) {
            try report.write(to:output.appendingPathComponent("report.csv"),atomically:true,encoding:.utf8)
            if !failures.isEmpty { throw Document.Issue(failures.joined(separator:"\n")) }
        }
    }
}
