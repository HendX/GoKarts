import Foundation
#if os(Windows)
import ucrt
#endif

/// Compile alongside RacingCore. No dependency on the app, renderer or devices.
@main enum CoreSmoke {
    struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ message: String) { description = message }
    }

    static func checkAssets(_ root: URL) throws {
        let paths = ["Baked/HireKart","Paddock/BarrierTyre","Paddock/ElectricDrive","Paddock/Extinguisher",
                     "Paddock/RT8Guard","Paddock/RentalEngine","Paddock/ScissorLift","Paddock/SprintEngine"]
        var points = 0, elements = 0
        for path in paths {
            let url = root.appendingPathComponent(path+".mesh")
            let bytes = try Data(contentsOf:url)
            guard let mesh = IndexedMesh.decode(bytes),
                  mesh.indices.allSatisfy({ Int($0) < mesh.vertices.count }),
                  mesh.vertices.allSatisfy({ $0.position.w == 1 && $0.color.w == 0 }) else {
                throw Failure("Bad mesh at "+url.path)
            }
            points += mesh.vertices.count
            elements += mesh.indices.count
        }
        let atlas = try Data(contentsOf:root.appendingPathComponent("Baked/Surfaces.rgba"))
        guard atlas.count == 8*256*256*4 else { throw Failure("Invalid base surface atlas size") }
        report("Loaded \(paths.count) meshes, \(points) vertices, \(elements) indices and \(atlas.count) base atlas bytes")
    }

    static func report(_ message: String) {
        FileHandle.standardError.write(Data((message+"\n").utf8))
    }

    // Keep stdout machine-readable on both hosts. Reject missing columns,
    // truncated files, swapped controller modes and non-finite numbers.
    static func compare(_ lines: [String], to path: String) throws {
        let expected = try String(contentsOfFile:path,encoding:.utf8).split(whereSeparator:{ $0.isNewline })
        guard lines.count == expected.count else { throw Failure("Expected \(lines.count) telemetry rows, got \(expected.count)") }
        var gap = 0.0
        for (i,line) in lines.enumerated() {
            let ref = expected[i].split(separator:" "), actual = line.split(separator:" ")
            guard ref.count == 7,actual.count == 7,ref.prefix(2) == actual.prefix(2) else {
                throw Failure("Wrong scenario or column count on row \(i+1)")
            }
            for j in 2..<7 {
                guard let a = Double(ref[j]), let b = Double(actual[j]), abs(a-b) < 0.001 else {
                    throw Failure("Mismatch on row \(i+1), column \(j+1) — \(ref[j]) vs \(actual[j])")
                }
                gap = max(gap,abs(a-b))
            }
        }
        report("Max numeric difference across \(lines.count) runs \(gap)")
    }

    static func main() {
        do { try run() }
        catch {
            report("Smoke failed — \(error)")
            exit(1)
        }
    }

    static func checkMeetings() throws {
        var checks = 0
        for preset in RaceMeeting.Preset.allCases {
            for rivals in [3,5,7] {
                var race = RaceMeeting.make(preset,opponents:rivals)
                while !race.complete {
                    if race.qualifying {
                        let times = Dictionary(uniqueKeysWithValues:race.drivers.dropLast().map { ($0,Float(25+$0)) })
                        guard race.recordQualifying(round:race.index,best:times) else { throw Failure("Qualification rejected") }
                    } else {
                        guard race.record(round:race.index,finishers:Array(race.grid.reversed().dropLast())) else { throw Failure("Round rejected") }
                    }
                    if !race.complete {
                        let resumed = RaceMeeting.resume(preset,rules:race.customRules,opponents:rivals,
                                                         results:race.results,times:race.qualifyingTimes)
                        guard resumed == race else { throw Failure("Checkpoint mismatch") }
                        checks += 1
                    }
                }
            }
        }
        report("Recovered \(checks) race meeting checkpoints")
    }

    // Test document-backed circuits in both vector implementations. Never
    // install these partial venues in the consumer route catalogue.
    static func checkInfrastructure(_ paths: ArraySlice<String>) throws {
        var lines = [String]()
        for path in paths {
            let doc = try TrackDocument.load(Data(contentsOf:URL(fileURLWithPath:path)))
            for layout in doc.layouts {
                for reverse in layout.ribbon?.reversible == true ? [false,true] : [false] {
                    let track = try doc.comparisonCircuit(layout:layout.id,reverse:reverse)
                    guard let rules = track.sessionRules else { throw Failure("Missing session rules") }
                    let lap = Lap(track,rules.vehicle)
                    guard (lap.pitLane == nil) == (layout.infrastructure?.forward.pit == nil && track.splitAccess == nil) else { throw Failure("Pit access drift") }
                    let key = layout.id + (reverse ? "-reverse" : "")
                    if let pits = QualifyingPits(lap) {
                        lines.append("\(key) qualifying \(pits.entry) \(pits.exit) \(pits.interval) \(pits.grace) \(pits.missedReturnPlaces)")
                    } else {
                        lines.append("\(key) grid 0 0 0 0 0")
                    }
                    for (i,s) in track.road.enumerated() {
                        let t = track.station(i)
                        let p = track.barrierPoint(index:i,side:1)
                        let z = track.height(at:s.point,station:t)
                        lines.append("\(key) edge-\(i) \(p.x) \(p.y) \(z) \(track.width(at:t)) \(track.hasBarrier(index:i,side:1) ? 1 : 0)")
                    }
                    for (i,p) in (track.compactDeck?.apron.corners ?? []).enumerated() {
                        lines.append("\(key) apron-\(i) \(p.x) \(p.y) 0 0 0")
                    }
                    if let pit = lap.pitLane {
                        for (branch,path) in pit.branches.enumerated() {
                            let label = branch == 0 ? "pit" : "departure"
                            for (i,s) in path.enumerated() {
                                let station = pit.gridStation(s.point,track:track)
                                lines.append("\(key) \(label)-\(i) \(s.point.x) \(s.point.y) \(station) \(pit.halfWidth) \(pit.speedZone(at:s.point).limitKmh)")
                            }
                        }
                    }
                    var drive = Drive(lap)
                    drive.startClock()
                    for tick in 0..<240 {
                        drive.advance(1/120,Controls(steering:tick < 120 ? 0.05 : -0.05,gas:0.85,brake:0),digital:false)
                        let p = drive.pose
                        lines.append("\(key) drive-\(tick) \(p.point.x) \(p.point.y) \(p.speed) \(p.station) \(drive.impactCount)")
                    }
                }
            }
        }
        guard !lines.isEmpty else { throw Failure("No infrastructure comparisons") }
        if let reference = ProcessInfo.processInfo.environment["EMU_TRACK_REFERENCE"] {
            try compare(lines,to:reference)
        }
        for line in lines { print(line) }
    }

    static func run() throws {
        if CommandLine.arguments.dropFirst().first == "--infrastructure" {
            try checkInfrastructure(CommandLine.arguments.dropFirst(2))
            return
        }
        if CommandLine.arguments.count == 3, ["--save-events","--resume-events"].contains(CommandLine.arguments[1]) {
            try transfer(URL(fileURLWithPath:CommandLine.arguments[2]),write:CommandLine.arguments[1] == "--save-events")
            return
        }
        #if os(Windows) || TRIAL_ADAPTER
        if CommandLine.arguments.dropFirst().first == "--play" { try playTrial(); return }
        #endif
        try checkTrial()
        XboxSample.checkMapping()
        try checkMeetings()
        let args = CommandLine.arguments
        guard args.count >= 2 else { throw Failure("Expected asset root") }
        let catalogue = URL(fileURLWithPath:args[1],isDirectory:true).deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Validation/Portable/venues.json")
        let entries = try Routes.entries(catalogue)
        try journeys(entries)
        if ProcessInfo.processInfo.environment["EMU_LAYOUT_LAPS"] != nil {
            for key in entries.flatMap(\.layouts) {
                var drive = Drive(Lap(Routes.circuit(key)!, .electric))
                drive.startClock()
                for _ in 0..<10800 {
                    let controls = pilot(drive)
                    drive.advance(1/120,controls,digital:false)
                    drive.advance(1/120,controls,digital:false)
                    if drive.laps > 0 { break }
                }
                guard drive.laps == 1 else { throw Failure("Pilot did not finish "+key) }
                report("Pilot \(key) laps \(drive.laps) distance \(drive.distanceRun)")
            }
        }
        guard let first = entries.first?.layouts.first, entries.count >= 2 else { throw Failure("Incomplete catalogue") }
        let proof = try VenueProof(directory:catalogue.deletingLastPathComponent(),entries:entries)
        var browser = XboxBrowser(entries,layout:first)
        if let path = ProcessInfo.processInfo.environment["EMU_VENUE_PROOF"] {
            let root = URL(fileURLWithPath:path,isDirectory:true)
            try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
            for (w,h) in [(568,320),(1000,700),(1920,1080)] {
                let svg = proof.draw(browser.menu,width:Double(w),height:Double(h))
                try svg.write(to:root.appendingPathComponent("portable-\(w).svg"),atomically:true,encoding:.utf8)
            }
        }
        precondition(browser.read(XboxSample(4096),at:0) == .stay)
        browser.read(XboxSample(0),at:0.1)
        browser.read(XboxSample(8),at:0.2)
        browser.read(XboxSample(0),at:0.3)
        let second = entries[1].layouts[0]
        precondition(browser.menu.layout == second)
        browser.disconnected()
        precondition(browser.read(XboxSample(4096),at:0.4) == .stay)
        browser.read(XboxSample(0),at:0.5)
        precondition(browser.read(XboxSample(4096),at:0.6) == .select(second))
        guard let alternate = entries.first(where:{ $0.layouts.count > 1 }) else { throw Failure("Missing multi-layout venue") }
        var pad = XboxBrowser(entries,layout:alternate.layouts[0])
        pad.read(XboxSample(0),at:0)
        pad.read(XboxSample(1),at:0.1)
        precondition(pad.menu.choosingLayout)
        pad.read(XboxSample(0),at:0.2)
        pad.read(XboxSample(8),at:0.3)
        precondition(pad.menu.layout == alternate.layouts[1])
        pad.read(XboxSample(0),at:0.4)
        pad.read(XboxSample(1),at:0.5)
        precondition(pad.menu.filter == nil && pad.menu.choosingLayout)
        precondition(pad.read(XboxSample(8192),at:0.6) == .stay)
        pad.read(XboxSample(0),at:0.7)
        precondition(pad.read(XboxSample(4096),at:0.8) == .select(alternate.layouts[1]))
        for entry in entries {
            browser.menu.send(.preview(entry.key))
            for key in entry.layouts {
                browser.menu.send(.layout(key))
                precondition(browser.menu.send(.confirm) == .select(key))
            }
        }
        report("Venue menu: \(entries.count) venues, \(entries.flatMap(\.layouts).count) layouts, disconnect and confirmation passed")

        var flow = XboxEventFlow(entries,layout:second)
        var now = 0.0
        func tap(_ mask: UInt16) -> VenueMenu.Result {
            now += 1
            flow.read(XboxSample(0),at:now)
            return flow.read(XboxSample(mask),at:now+0.1)
        }
        precondition(tap(4096) == .stay && flow.editing)
        flow.read(XboxSample(4096),at:now+0.2)
        precondition(flow.rules.qualifier == .two)
        precondition(tap(8) == .stay && flow.rules.qualifier == .three)
        precondition(tap(2) == .stay && flow.focus == 1)
        flow.disconnected()
        flow.read(XboxSample(8192),at:now+0.3)
        precondition(flow.editing && flow.focus == 1)
        precondition(tap(8192) == .stay && !flow.editing)
        precondition(tap(4096) == .stay && flow.caption.contains("3 laps"))
        for _ in 0..<3 { precondition(tap(2) == .stay) }
        precondition(tap(4096) == .select(second))
        report("Controller venue, rules, reconnect, Back and Done passed")

        #if os(Windows)
        if args.count == 3 && args[2] == "--controller" {
            guard XboxSample.probe() else { throw Failure("Xbox input incomplete") }
            var live = XboxEventFlow(entries,layout:first)
            guard live.browse() else { throw Failure("Venue selection incomplete") }
            return
        }
        #endif
        guard (2...3).contains(args.count) else { throw Failure("Usage: Smoke <asset-root> [reference.txt]") }
        guard Overlay.scale(0xff1400ff,0) == 0,
              Overlay.scale(0xff1400ff,128) == 0x7f0a007f,
              Overlay.scale(0xff1400ff,256) == 0xff1400ff else {
            throw Failure("Premultiplied warning fade mismatch")
        }
        try checkAssets(URL(fileURLWithPath:args[1],isDirectory:true))
        var lines = [String]()
        var event = RaceMeeting(drivers:[3,2,1,27],rounds:[.init("Heat",grid:.previous),.init("Final",grid:.reverse(4))])
        precondition(event.record(round:0,finishers:[1,27,2,3]))
        precondition(event.grid == [3,2,27,1])
        precondition(event.record(round:1,finishers:[27,3,2,1]) && event.standings.first == 27)
        var gp = RaceMeeting.make(.grandPrix)
        precondition(gp.recordQualifying(round:0,best:[1:22,3:.nan,27:21]))
        precondition(gp.grid == [27,1,3,2])
        precondition(gp.record(round:1,finishers:[1,27]) && gp.standings == [1,27,3,2])
        var custom = RaceMeeting.make(.custom,rules:.init(qualifier:.off,second:.pair,finale:.double,scoring:.wins))
        precondition(custom.record(round:0,finishers:[27,1,2,3]) && custom.grid == [1,27,2,3])
        precondition(custom.record(round:1,finishers:[2,1,27,3]) && custom.grid == [2,27,1,3])
        precondition(custom.record(round:2,finishers:[1,3,2,27]) && custom.scores[1] == 36 && custom.winner == 1)
        let routes: [Circuit] = [Circuit(.hindmarsh), Circuit(world:.powerKart),
                                Circuit(.auscarts), Circuit(world:.ozEkarts), Circuit(world:.kingston),
                                Circuit(deckRoute:.driftCity), Circuit(kartLayout:.monartoA), Circuit(world:.nuriootpa),
                                Circuit(world:.oxley), Circuit(deckRoute:.bibraLake), Circuit(deckRoute:.joondalup),
                                Circuit(deckRoute:.malaga), Circuit(deckRoute:.braybrook), Circuit(deckRoute:.campbellfield),
                                Circuit(deckRoute:.moorabbin), Circuit(world:.moorePark), Circuit(world:.mooreInfield),
                                Circuit(world:.mooreSprint), Circuit(world:.thomastown), Circuit(world:.bayswater)]
        for (index,track) in routes.enumerated() {
            let lap = Lap(track,track.venue.isIndoor ? .electric : .two)
            precondition(track.length > (index >= 8 ? 100 : index == 5 ? 170 : index == 3 ? 180 : 200) && track.length < 1200)
            let gap = track.section(0).point - track.section(track.length).point
            precondition(gap.x*gap.x + gap.y*gap.y < 0.05*0.05)
            for stick in [true,false] {
                var drive = Drive(lap)
                drive.thumbstickSteering = stick
                drive.directWheel = !stick
                var peak: Float = 0
                for tick in 0..<240 {
                    let input = Controls(steering:tick < 120 ? 0.05 : -0.05,
                                         gas:tick < 180 ? 0.85 : 0,brake:tick < 180 ? 0 : 0.5)
                    drive.advance(1/120,input,digital:false)
                    let pose = drive.pose
                    precondition(pose.point.x.isFinite && pose.point.y.isFinite && pose.speed.isFinite)
                    peak = max(peak,pose.speed)
                }
                precondition(peak > 1 && drive.pose.speed < peak)
                lines.append("\(index) \(stick) \(track.length) \(peak) \(drive.pose.speed) \(drive.pose.point.x) \(drive.pose.point.y)")
            }
        }
        if args.count == 3 { try compare(lines,to:args[2]) }
        for line in lines { print(line) }
    }
}

/// Cross-process interchange probe. Persist inputs only, never trust saved
/// points, ranks or next-grid positions. No dependency on UserDefaults.
private struct MeetingTransfer: Codable {
    let version: Int
    let preset: RaceMeeting.Preset
    let rules: RaceMeeting.Rules?
    let opponents: Int
    let results: [[Int]]
    let pitDrop: Int?
    let times: [Int:Float]

    init(_ meeting: RaceMeeting, preset: RaceMeeting.Preset) {
        version = 1
        self.preset = preset
        rules = meeting.customRules
        opponents = meeting.drivers.count-1
        results = meeting.results
        times = meeting.qualifyingTimes
        pitDrop = meeting.pitDrop
    }

    func restore() throws -> RaceMeeting {
        guard version == 1, let race = RaceMeeting.resume(preset,rules:rules,opponents:opponents,
                                                          results:results,times:times,pitDrop:pitDrop ?? 0)
        else { throw CoreSmoke.Failure("Unsupported or invalid event snapshot") }
        return race
    }
}

extension CoreSmoke {
    private static func transfer(_ url: URL, write: Bool) throws {
        var saved = [MeetingTransfer]()
        if !write {
            let bytes = try Data(contentsOf:url)
            saved = try JSONDecoder().decode([MeetingTransfer].self,from:bytes)
            guard (try? JSONDecoder().decode([MeetingTransfer].self,from:bytes.dropLast())) == nil else {
                throw Failure("Truncated event accepted")
            }
        }
        var count = 0
        for preset in RaceMeeting.Preset.allCases {
            for rivals in [3,5,7] {
                let rules = RaceMeeting.Rules(qualifier:.three,second:.pair,finale:.double,scoring:.wins)
                var race = RaceMeeting.make(preset,rules:rules,opponents:rivals)
                // Re-run a scripted event from every saved checkpoint.
                func advance(_ event: inout RaceMeeting) throws {
                    let old = event.scores
                    if event.qualifying {
                        let times = Dictionary(uniqueKeysWithValues:event.drivers.dropLast().map { ($0,Float(25+$0)) })
                        guard event.recordQualifying(round:event.index,best:times) else { throw Failure("Qualifying failed") }
                    } else {
                        let finish = Array(event.grid.reversed().dropLast())
                        guard event.record(round:event.index,finishers:finish) else { throw Failure("Race failed") }
                    }
                    guard let board = event.report, board.rows.count == event.drivers.count,
                          board.rows.map(\.number) == (board.qualifying ? event.grid : event.standings),
                          board.rows.allSatisfy({ row in
                              row.total == old[row.number,default:0]+row.earned &&
                              row.next == event.grid.firstIndex(of:row.number).map { $0+1 }
                          }) else { throw Failure("Classification mismatch") }
                }
                var resumed = [RaceMeeting]()
                while !race.complete {
                    try advance(&race)
                    for i in resumed.indices {
                        try advance(&resumed[i])
                        guard resumed[i] == race else { throw Failure("Restored event diverged") }
                    }
                    if race.complete { break }
                    if write { saved.append(MeetingTransfer(race,preset:preset)) }
                    else {
                        guard saved.indices.contains(count) else { throw Failure("Missing checkpoint") }
                        let restored = try saved[count].restore()
                        guard restored == race else { throw Failure("Wrong next grid or score") }
                        resumed.append(restored)
                    }
                    count += 1
                }
            }
        }
        guard count == saved.count else { throw Failure("Unexpected checkpoint count") }
        if write {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(saved).write(to:url,options:.atomic)
        }
        report("\(write ? "Saved" : "Restored and completed") \(count) event checkpoints across 12 fields")
    }
}
