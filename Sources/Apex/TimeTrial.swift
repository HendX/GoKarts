import Foundation
import Observation
import RacingCore
import simd

extension TrackConditions {
    var recordLabel: String { [weather.title,tyres.rawValue,timeOfDay.rawValue].joined(separator:" · ") }
}

extension Circuit {
    // Ghost points and timed corner attempts belong to the layout they used.
    var timingLayout: String {
        let course = deckRoute == .malaga ? name+".deck2" : venue == .auscarts ? name+Self.melbourneRevision : worldCircuit == .ozEkarts ? name+".rails2" : venue == .driftCity ? name+".rental2" : grandPrix == .adelaideMoto || worldCircuit == .nuriootpa || worldCircuit == .pooraka ? name+".layout2" : name
        let geometry = venueTerrain != nil ? course+".layout2" : terrain != nil ? course+".terrain1" : venue == .hindmarsh ? name+".layout4" : course
        // Preserve old ghosts on disk, but never compare across rental grip revisions.
        let layout = deckRoute?.isPowerPlay == true ? geometry+".rental2" : geometry
        let surface = conditions.weather == .dry && conditions.tyres == .slick ? layout : layout+"."+conditions.weather.rawValue+"."+conditions.tyres.rawValue
        return conditions.timeOfDay == .day ? surface : surface+"."+conditions.timeOfDay.rawValue
    }
}

extension Lap {
    var timingCombo: String {
        let power = track.electricPower
        let suffix = vehicle == .electric && power != .full ? ".power."+power.rawValue : ""
        return track.timingLayout+"."+vehicle.rawValue+suffix
    }
}

enum Pace: String, CaseIterable {
    case club = "Club", pro = "Pro", personal = "Best lap", last = "Last clean lap", solo = "Solo"
}

struct CornerSplit: Identifiable {
    let turn: Corner
    let exitTime, delta: Float
    var id: Int { turn.number }
    var label: String { turn.name == "Turn "+String(id) ? turn.code : turn.code+" · "+turn.name }
}

@Observable final class TimeTrial {
    let lap: Lap
    let storage: UserDefaults?
    private let player: Int
    private let experimentalContacts: Bool
    // tvOS defaults are for compact records. A single high-frequency
    // replay can use most of the process-wide defaults allowance.
    private func replayURL(_ suffix: String) -> URL {
        let name = Data((key+suffix).utf8).base64EncodedString().replacingOccurrences(of:"/",with:"_")
        return FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("ghost-"+name)
    }
    private func replayData(_ suffix: String) -> Data? {
        #if os(tvOS)
        guard storage != nil else { return nil }
        return try? Data(contentsOf:replayURL(suffix))
        #else
        return storage?.data(forKey:key+suffix)
        #endif
    }
    private func saveReplay(_ data: Data, _ suffix: String) {
        #if os(tvOS)
        try? data.write(to:replayURL(suffix),options:.atomic)
        #else
        storage?.set(data,forKey:key+suffix)
        #endif
    }
    private var key: String {
        (experimentalContacts ? "apex.lab.contacts.v1." : "apex.trial.v2.")+lap.timingCombo+(player == 1 ? "" : ".p\(player)")
    }
    private(set) var records = LapRecords()
    struct RaceLap {
        let number: Int
        let timing: TimedLap
        let clean: Bool
        let affected: Set<Int>
        let corners: [CornerSplit]
    }
    // A complete, session-local record, including laps excluded from PBs.
    private(set) var recentLaps: [RaceLap] = []
    private(set) var raceLaps: [RaceLap] = []
    private(set) var sessionBests = LapRecords()
    private(set) var sectorColours = [SplitColour?](repeating:nil,count:3)
    private(set) var lastColours = [SplitColour?](repeating:nil,count:3)
    private(set) var lapColour: SplitColour?
    let race: Bool
    private(set) var best: Ghost?
    private var gridTiming: Ghost?
    private var previousBenchmark: TimedLap?
    private(set) var reward: ClubColour?
    private(set) var rewardLap: Int?
    private(set) var recordLap: Int?
    private(set) var improvement: Int?
    // Score against the pre-crossing PB, not the ghost, session leader or
    // a record already overwritten by this lap. Match the displayed precision.
    static func gainMS(_ time: Float, over prior: Float?, clean: Bool) -> Int? {
        guard clean, let prior, time.isFinite, prior.isFinite, time > 0, prior > time else { return nil }
        let ms = (prior*1000).rounded()-(time*1000).rounded()
        return ms > 0 ? Int(exactly:ms) : nil
    }
    var lapCue: SoundCue {
        improvement != nil ? .bestLap : .lap
    }
    var sectorCue: SoundCue? {
        guard let i = splits.indices.last, sectorColours.indices.contains(i),
              let mark = sectorColours[i] else { return nil }
        return mark == .purple && records.fastest.first != nil ? .splitGain : .sector
    }
    private(set) var latest: Ghost?
    private(set) var opponent: Ghost?
    private(set) var pace: Pace
    private(set) var splits: [Float] = []
    private(set) var previous: [Float] = []
    private(set) var result = ""
    private(set) var finishDelta: Float?
    private(set) var cornerSplits: [CornerSplit] = []
    private(set) var lastCornerSplits: [CornerSplit] = []
    private(set) var lastCornerLap: Int?
    @ObservationIgnored private var nextCorner = 0
    @ObservationIgnored private var recording: Ghost
    @ObservationIgnored private var awaitingBeam: Bool
    @ObservationIgnored private var flying = false
    @ObservationIgnored private var lastPose: Pose
    @ObservationIgnored private var lastDistance: Float
    @ObservationIgnored private var lastElapsed: Float

    init(_ drive: Drive, pace: Pace = .club, storage: UserDefaults? = nil, race: Bool = false, player: Int = 1) {
        experimentalContacts = drive.fourContact
        awaitingBeam = drive.awaitingTimingLine
        flying = drive.awaitingTimingLine
        self.player = player
        self.race = race
        self.lap = drive.lap
        self.storage = storage
        self.pace = pace
        recording = Ghost(start:drive.pose,station:race ? min(0,drive.distanceRun) : 0)
        lastPose = drive.pose
        lastDistance = drive.distanceRun
        lastElapsed = drive.elapsed
        func replay(_ suffix: String, fromGrid: Bool = false) -> Ghost? {
            guard let data = replayData(suffix),
                  let saved = try? PropertyListDecoder().decode(Ghost.self,from:data), saved.valid(for:lap,fromGrid:fromGrid) else { return nil }
            return saved
        }
        best = replay("")
        latest = replay(".last")
        if let data = storage?.data(forKey:key+".times"),
           let saved = try? PropertyListDecoder().decode(LapRecords.self,from:data), saved.sectorBests.count == 3 {
            records = saved
            records.fastest = saved.fastest.filter(\.valid)
        }
        if let best, records.fastest.first.map({ best.duration < $0.time-0.001 }) ?? true {
            let a = best.time(at:lap.track.length/3), b = best.time(at:2*lap.track.length/3)
            records.insert(TimedLap(time:best.duration,sectors:[a,b-a,best.duration-b]))
        }
        if let pb = records.fastest.first, best?.duration != pb.time {
            gridTiming = replay(".gridTiming",fromGrid:true)
        }
        choose(pace)
    }
    func choose(_ pace: Pace) {
        self.pace = pace
        switch pace {
        case .solo: opponent = nil
        case .personal: opponent = best
        case .last: opponent = latest
        case .club,.pro: opponent = Ghost(target:lap,pace:pace == .club ? 0.74 : 0.93,standing:!flying)
        }
    }
    func available(_ pace: Pace) -> Bool {
        switch pace {
        case .personal: return best != nil
        case .last: return latest != nil
        default: return true
        }
    }
    func ghostDetail(_ pace: Pace) -> String {
        switch pace {
        case .personal,.last:
            let replay = pace == .personal ? best : latest
            return replay.map { clockText($0.duration) } ?? "Complete a clean lap to record a ghost"
        case .solo: return "Drive alone"
        case .club,.pro: return "Reference ghost"
        }
    }
    func ghost(_ time: Float) -> Pose? {
        guard let opponent, time < opponent.duration else { return nil }
        return opponent.pose(at:time)
    }
    func delta(_ drive: Drive) -> Float? {
        opponent.map { drive.elapsed-$0.time(at:drive.distanceRun) }
    }
    var personalReference: Ghost? {
        guard let time = records.fastest.first?.time else { return nil }
        if best?.duration == time { return best }
        return gridTiming?.duration == time ? gridTiming : nil
    }
    func personalDelta(_ drive: Drive, finished: Bool = false) -> Float? {
        if finished {
            guard let last = drive.lastTime, let previousBenchmark else { return nil }
            return last-previousBenchmark.time
        }
        guard !drive.awaitingTimingLine, !drive.retired, drive.elapsed > 0, drive.distanceRun >= 0,
              let reference = personalReference else { return nil }
        return drive.elapsed-reference.time(at:drive.distanceRun)
    }
    private func scoreCorners() {
        let turns = lap.track.corners
        while nextCorner < turns.count, turns[nextCorner].end <= recording.progress {
            let turn = turns[nextCorner]
            nextCorner += 1
            guard let reference = personalReference else { continue }
            let exit = recording.time(at:turn.end)
            let duration = exit-recording.time(at:turn.start)
            let benchmark = reference.time(at:turn.end)-reference.time(at:turn.start)
            cornerSplits.append(CornerSplit(turn:turn,exitTime:exit,delta:duration-benchmark))
        }
    }
    func recentCorner(_ drive: Drive) -> CornerSplit? {
        guard !drive.awaitingTimingLine, !drive.retired, drive.contactSectors.isEmpty else { return nil }
        if let recent = cornerSplits.last {
            return drive.elapsed-recent.exitTime < Self.finishHold ? recent : nil
        }
        if lastCornerLap == drive.laps, let lapTime = drive.lastTime, let recent = lastCornerSplits.last,
           drive.elapsed+lapTime-recent.exitTime < Self.finishHold { return recent }
        return nil
    }
    static let finishHold: Float = 4
    func displayedSector(_ i: Int, elapsed: Float) -> (time: Float, colour: SplitColour?, personalDelta: Float?)? {
        guard (0..<3).contains(i) else { return nil }
        let current = splits.indices.contains(i)
        guard current || (elapsed < Self.finishHold && splits.isEmpty) else { return nil }
        let series = current ? splits : previous
        guard series.indices.contains(i), let colour = (current ? sectorColours : lastColours)[i] else { return nil }
        let mark = race && colour == .invalid ? nil : colour
        let time = series[i] - (i == 0 ? 0 : series[i-1])
        let benchmark = current ? records.fastest.first : previousBenchmark
        return (time,mark,benchmark.map { time-$0.sectors[i] })
    }
    func update(_ drive: Drive, finished: Bool, field: SprintRace? = nil, peer: LapRecords? = nil) {
        if drive.awaitingTimingLine {
            lastPose = drive.pose
            return
        }
        if awaitingBeam {
            var seam = drive.pose
            let distance = lap.track.delta(lastPose.station,drive.pose.station)
            if distance > 0 {
                seam.point -= (drive.pose.point-lastPose.point)*clamp(drive.pose.station/distance)
            }
            seam.station = 0
            recording = Ghost(start:seam)
            lastPose = seam
            lastElapsed = 0
            lastDistance = 0
            awaitingBeam = false
        }
        func overall(_ i: Int) -> Float? {
            let rivals = field?.sectorBests[i] ?? nil
            return [sessionBests.sectorBests[i],rivals,peer?.sectorBests[i] ?? nil,records.sectorBests[i]].compactMap { $0 }.min()
        }
        var changed = false
        func score(_ i: Int, time: Float, valid: Bool) -> SplitColour {
            let mark = SplitColour.compare(time,personal:sessionBests.sectorBests[i] ?? records.sectorBests[i],
                                           overall:overall(i),valid:valid)
            if valid {
                sessionBests.sectorBests[i] = min(sessionBests.sectorBests[i] ?? .infinity,time)
                if time < (records.sectorBests[i] ?? .infinity) {
                    records.sectorBests[i] = time
                    changed = true
                }
            }
            return mark
        }
        defer {
            lastPose = drive.pose
            lastDistance = drive.distanceRun
            lastElapsed = drive.elapsed
            if changed, let storage, let data = try? PropertyListEncoder().encode(records) {
                storage.set(data,forKey:key+".times")
            }
        }
        let length = lap.track.length
        if finished, let time = drive.lastTime {
            previousBenchmark = records.fastest.first
            // Interpolate the last display frame back to the timing beam.
            let t = clamp((length-lastPose.station)/max(0.0001,length-lastPose.station+drive.pose.station))
            var seam = drive.pose
            seam.point = lastPose.point+(drive.pose.point-lastPose.point)*t
            seam.station = 0
            recording.append(seam,time:time,station:length,finish:true)
            previous = splits.count == 2 ? splits+[time] : (1...3).map { recording.time(at:length*Float($0)/3) }
            let row = TimedLap(time:time,sectors:[previous[0],previous[1]-previous[0],time-previous[1]])
            let clean = drive.lastWasClean && row.valid
            improvement = Self.gainMS(time,over:previousBenchmark?.time,clean:clean)
            if improvement != nil { recordLap = drive.laps }
            if clean, player == 1, !experimentalContacts, let storage {
                let route = EventTrack.model(lap.track)
                if GameFeatures.shipping.admits(route,reverse:lap.track.isReversed || lap.track.anticlockwise) {
                    if let earned = Mastery.record(route.name,store:storage) { reward = earned; rewardLap = drive.laps }
                }
            }
            if clean {
                // Score the final gates before a new PB can replace the reference.
                scoreCorners()
                if !cornerSplits.isEmpty {
                    lastCornerLap = drive.laps
                    lastCornerSplits = cornerSplits
                }
            }
            // Keep chronological form separate from the clean, sorted record book.
            if !race, recentLaps.last?.number != drive.laps {
                recentLaps.append(RaceLap(number:drive.laps,timing:row,clean:clean,
                                          affected:Set(drive.lastContactSectors),corners:[]))
                if recentLaps.count > 3 { recentLaps.removeFirst() }
            }
            if race, raceLaps.last?.number != drive.laps {
                raceLaps.append(RaceLap(number:drive.laps,timing:row,clean:clean,
                                        affected:Set(drive.lastContactSectors),corners:clean ? cornerSplits : []))
            }
            cornerSplits = []
            nextCorner = 0
            lastColours = (0..<3).map { i in
                // Preserve the comparison visible when each sector was crossed.
                sectorColours[i] ?? score(i,time:row.sectors[i],valid:row.valid && !drive.lastContactSectors.contains(i))
            }
            sectorColours = Array(repeating:nil,count:3)
            let bestTime = [sessionBests.fastest.first?.time,field?.bestLap,peer?.fastest.first?.time,records.fastest.first?.time].compactMap { $0 }.min()
            lapColour = .compare(time,personal:sessionBests.fastest.first?.time ?? records.fastest.first?.time,overall:bestTime,valid:clean)
            if clean {
                sessionBests.insert(row)
                records.insert(row)
                changed = true
            }
            splits = []
            finishDelta = opponent.map { time-$0.duration }
            result = drive.lastWasClean ? (drive.lastWasContactFree ? "Clean lap" : "Light brush · lap counts") : "Invalid lap · no record"
            // The opening race lap includes the grid offset. Keep its timing
            // trace if it sets the PB, even though it isn't a playable ghost.
            if clean, race, !flying, records.fastest.first?.time == time, recording.valid(for:lap,fromGrid:true) {
                gridTiming = recording
                if storage != nil, let data = try? PropertyListEncoder().encode(recording) {
                    saveReplay(data,".gridTiming")
                }
            }
            // Flying race laps and time-trial laps have a replay aligned to the beam.
            if clean, !race || flying, recording.valid(for:lap) {
                latest = recording
                let improved = time < (best?.duration ?? .infinity)
                if improved {
                    best = recording
                    result = records.fastest.first?.time == time ? "Personal best" : "Best recorded ghost"
                }
                if storage != nil, let data = try? PropertyListEncoder().encode(recording) {
                    saveReplay(data,".last")
                    if improved { saveReplay(data,"") }
                }
            }
            recording = Ghost(start:seam)
            if !flying || pace == .personal || pace == .last {
                flying = true
                choose(pace)
            }
        }
        if !drive.contactSectors.isEmpty, !cornerSplits.isEmpty { cornerSplits = [] }
        let s = drive.distanceRun
        guard s > recording.progress, s < length else { return }
        while splits.count < 2 {
            let i = splits.count, gate = length*Float(i+1)/3
            if s < gate { break }
            let fraction = clamp((gate-lastDistance)/max(0.0001,s-lastDistance))
            let cross = lerp(lastElapsed,drive.elapsed,fraction)
            sectorColours[i] = score(i,time:cross-(splits.last ?? 0),valid:!drive.contactSectors.contains(i))
            splits.append(cross)
        }
        recording.append(drive.pose,time:drive.elapsed,station:s)
        if drive.contactSectors.isEmpty { scoreCorners() }
    }
}
