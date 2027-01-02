import Foundation
#if !BAKED_SCENE
import RacingCore
#endif

extension Circuit {
    static let melbourneRevision = ".layout3.rental2"
}

/// Restore only accepted session boundaries. Rebuild the rules and score
/// from validated results instead of trusting a persisted grid or points.
struct LocalMeetingSave: Codable {
    static let key = "apex.mobileMeeting.v1"
    let circuit: String
    let preset: RaceMeeting.Preset
    let rules: RaceMeeting.Rules?
    let timingLayout: String?
    let timed: Bool?
    let opponents: Int?
    let results: [[Int]]
    let pitDrop: Int?
    let times: [Int:Float]
    let difficulty: RaceDifficulty
    let laps: Int
    let night: Bool

    init?(_ meeting: RaceMeeting, track: CircuitID, difficulty: RaceDifficulty, laps: Int, night: Bool, timed: Bool = false) {
        guard let preset = meeting.preset, !meeting.complete, meeting.index > 0 else { return nil }
        self.circuit = track.name
        self.preset = preset
        self.timed = timed
        self.rules = meeting.customRules
        opponents = meeting.drivers.count-1
        timingLayout = track == .kart(.auscarts) ? Circuit.melbourneRevision : nil
        self.results = meeting.results
        self.times = meeting.qualifyingTimes
        pitDrop = meeting.pitDrop
        self.difficulty = difficulty
        self.laps = laps
        self.night = night
    }
    static func load(from storage: UserDefaults) -> Self? {
        storage.data(forKey:key).flatMap { try? PropertyListDecoder().decode(Self.self,from:$0) }
    }

    // A retry replaces the preceding result. Only the final of this event
    // may consume its saved grid. Never remove a save on encoding failure.
    static func commit(_ result: RaceMeeting, after previous: RaceMeeting, track: CircuitID,
                         difficulty: RaceDifficulty, laps: Int, night: Bool, timed: Bool,
                         storage: UserDefaults) throws -> Self? {
        guard result.index == previous.index + 1, result.rounds == previous.rounds, result.drivers == previous.drivers,
              result.results.dropLast().elementsEqual(previous.results) else {
            throw CocoaError(.fileWriteUnknown)
        }
        if result.complete {
            let saved = load(from:storage)
            guard let saved, saved.rebuild(for:track) == previous,
                  saved.laps == laps, (saved.timed ?? false) == timed,
                  saved.night == night, saved.difficulty == difficulty else { return saved }
            storage.removeObject(forKey:key)
            return nil
        }
        guard let next = Self(result,track:track,difficulty:difficulty,laps:laps,night:night,timed:timed),
              next.rebuild(for:track) == result else { throw CocoaError(.fileWriteUnknown) }
        let data = try PropertyListEncoder().encode(next)
        storage.set(data,forKey:key)
        return next
    }

    func rebuild(for track: CircuitID) -> RaceMeeting? {
        if track == .kart(.auscarts), timingLayout != Circuit.melbourneRevision { return nil }
        guard track.name == circuit,
              RaceFormat.lengths.contains(laps) else { return nil }
        return RaceMeeting.resume(preset,rules:rules,opponents:opponents ?? 3,results:results,times:times,pitDrop:pitDrop ?? 0)
    }
}
