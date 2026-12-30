import Foundation
/// Grid coordinates are relative to the direction selected for the race.
/// Station and lateral offset locate the vehicle centre inside the painted U.
public struct GridBox {
    public let station, lane, length, width: Float
    public let section: Section
}

extension Circuit {
    public func gridBox(_ position: Int) -> GridBox {
        precondition(position >= 0)
        let singleSeater = grandPrix != nil
        let length: Float = singleSeater ? 4.9 : 2.18
        let width: Float = singleSeater ? 2.4 : 1.64
        let right = !position.isMultiple(of:2)
        if worldCircuit == .ozEkarts {
            // Simulation grid only. Two kart boxes would overlap on this narrow trace.
            let station = -1.5-Float(position)*2.55
            return GridBox(station:station,lane:0,length:length,width:width,section:section(station))
        }
        let row = singleSeater ? position : position/2
        let frontGap: Float = venue == .hindmarsh ? 0.63 : 0.9
        let stagger: Float = right && !singleSeater && venue != .hindmarsh ? 0.65 : 0
        let station = -frontGap-length/2-Float(row)*(singleSeater ? 6.5 : 4.25)-stagger
        let halfRoad = self.width(at:station)/2
        let lane = min(venue == .hindmarsh ? 1.27 : halfRoad*0.48,halfRoad-width/2-0.08)*(right ? -1 : 1)
        let road = section(station)
        return GridBox(station:station,lane:lane,length:length,width:width,
                       section:Section(point:road.across(lane),forward:road.forward))
    }
}

/// Session administration is independent of vehicle physics and platform UI.
/// A round is committed only on advance. A retry discards the preview score.
public struct RaceMeeting: Equatable {
    public enum Preset: String, CaseIterable, Codable {
        case sprint = "Sprint", cup = "Cup", grandPrix = "GP", custom = "Custom"
        public var rule: String {
            switch self {
            case .sprint: return "Reverse the finish order for heat 2. Most points wins."
            case .cup: return "Reverse heat 2. Points set the final grid and overall winner."
            case .custom: return "Two heats. Choose the opening grid and final points."
            case .grandPrix: return "Two laps to qualify. Fastest clean lap takes pole."
            }
        }
    }
    public struct Rules: Codable, Equatable {
        public enum Qualifier: String, Codable, CaseIterable {
            case off = "Off", two = "2 laps", three = "3 laps"
            public var laps: Int { self == .off ? 0 : self == .two ? 2 : 3 }
        }
        public enum SecondGrid: String, Codable, CaseIterable {
            case previous = "Finish", pair = "Flip 2", reverse = "Flip all"
            var grid: Grid { self == .previous ? .previous : .reverse(self == .pair ? 2 : 4) }
        }
        public enum Finale: String, Codable, CaseIterable {
            case off = "Off", standard = "Normal", double = "Double"
        }
        /// Generic game scoring options, independent of venue regulations.
        public enum Scoring: String, Codable, CaseIterable {
            case classic = "Classic", close = "Close", wins = "Wins"
            public var awards: [Int] {
                switch self {
                case .classic: return [10,7,5,3]
                case .close: return [5,4,3,2]
                case .wins: return [12,6,3,1]
                }
            }
        }
        public var scoring: Scoring
        public var qualifier: Qualifier
        public var second: SecondGrid
        public var finale: Finale
        public init(qualifier: Qualifier = .two, second: SecondGrid = .pair, finale: Finale = .standard, scoring: Scoring = .classic) {
            self.scoring = scoring
            self.qualifier = qualifier
            self.second = second
            self.finale = finale
        }
        public init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy:CodingKeys.self)
            self.init(qualifier:try fields.decode(Qualifier.self,forKey:.qualifier),
                      second:try fields.decode(SecondGrid.self,forKey:.second),
                      finale:try fields.decode(Finale.self,forKey:.finale),
                      scoring:try fields.decodeIfPresent(Scoring.self,forKey:.scoring) ?? .classic)
        }
        public var summary: String {
            let grid = second == .previous ? "Keep heat 1 order" : second == .pair ? "Reverse the top two" : "Reverse all finishers"
            return grid+" for heat 2."+(finale == .off ? "" : " Points set the final grid.")
        }
    }
    public private(set) var customRules: Rules?
    public var qualifyingLaps: Int { qualifying ? customRules?.qualifier.laps ?? 2 : 0 }
    public static func make(_ preset: Preset, rules: Rules = Rules()) -> RaceMeeting {
        var rounds = [Round("Heat 1",grid:.previous,kind:.heat),Round("Heat 2",grid:.reverse(4),kind:.heat)]
        switch preset {
        case .custom:
            rounds[0] = Round("Heat 1",grid:.previous,kind:.heat,points:rules.scoring.awards)
            rounds[1] = Round("Heat 2",grid:rules.second.grid,kind:.heat,points:rules.scoring.awards)
            if rules.qualifier != .off {
                rounds.insert(Round("Qualifying",grid:.previous,kind:.qualifying),at:0)
            }
            if rules.finale != .off {
                let scale = rules.finale == .double ? 2 : 1
                rounds.append(Round("Final",grid:.points,kind:.final,points:rules.scoring.awards.map { $0*scale }))
            }
        case .sprint: break
        case .cup: rounds.append(Round("Final",grid:.points,kind:.final))
        case .grandPrix:
            rounds = [Round("Qualifying",grid:.previous,kind:.qualifying),Round("Final",grid:.previous,kind:.final)]
        }
        var meeting = RaceMeeting(drivers:[3,2,1,27],rounds:rounds)
        meeting.preset = preset
        if preset == .custom { meeting.customRules = rules }
        return meeting
    }
    public private(set) var preset: Preset?
    public enum Kind { case qualifying, heat, race, final }
    public enum Grid: Equatable { case previous, reverse(Int), points }
    public struct Round: Equatable {
        public let title: String
        public let grid: Grid
        public let points: [Int]
        public let kind: Kind
        public init(_ title: String, grid: Grid, kind: Kind = .race, points: [Int] = Rules.Scoring.classic.awards) {
            self.title = title
            self.grid = grid
            self.kind = kind
            self.points = kind == .qualifying ? [] : points
        }
    }
    public let rounds: [Round]
    public let drivers: [Int]
    public private(set) var results = [[Int]]()
    public private(set) var scores: [Int:Int]
    public var index: Int { results.count }
    public var complete: Bool { index == rounds.count }
    public init(drivers: [Int], rounds: [Round]) {
        precondition(!drivers.isEmpty && Set(drivers).count == drivers.count && !rounds.isEmpty)
        self.drivers = drivers
        self.rounds = rounds
        scores = Dictionary(uniqueKeysWithValues:drivers.map { ($0,0) })
    }
    /// Fastest valid lap, then original seed. Missing times start behind qualifiers.
    public static func qualifyingGrid(_ seed: [Int], validTimes: [Int:[Float]]) -> [Int] {
        let best = validTimes.mapValues { $0.filter { $0.isFinite && $0 > 0 }.min() ?? .infinity }
        return seed.sorted { best[$0,default:.infinity] < best[$1,default:.infinity] }
    }
    public var qualifying: Bool { !complete && rounds[index].kind == .qualifying }
    public private(set) var qualifyingTimes = [Int:Float]()
    @discardableResult public mutating func recordQualifying(round: Int, best: [Int:Float]) -> Bool {
        guard qualifying, round == index, best.keys.allSatisfy(drivers.contains) else { return false }
        qualifyingTimes = best.filter { $0.value.isFinite && $0.value > 0 }
        let order = Self.qualifyingGrid(drivers,validTimes:qualifyingTimes.mapValues { [$0] })
        results.append(order.filter { qualifyingTimes[$0] != nil })
        return true
    }
    public var pointsSummary: String {
        let scoring = rounds.filter { !$0.points.isEmpty }
        guard let first = scoring.first else { return "" }
        let base = first.points.map(String.init).joined(separator:" / ")
        if let last = scoring.last, last.points != first.points {
            return "Heats  "+base+"    Final  "+last.points.map(String.init).joined(separator:" / ")
        }
        return "Points  "+base
    }
    public var winner: Int? {
        guard complete, results.indices.contains(where: { rounds[$0].kind != .qualifying && !results[$0].isEmpty }) else { return nil }
        return standings.first
    }
    public var standings: [Int] {
        drivers.sorted { a,b in
            if scores[a] != scores[b] { return scores[a]! > scores[b]! }
            // Count back from the latest race, leaving equal DNFs in seed order.
            for i in results.indices.reversed() where rounds[i].kind != .qualifying {
                let result = results[i]
                let x = result.firstIndex(of:a) ?? drivers.count
                let y = result.firstIndex(of:b) ?? drivers.count
                if x != y { return x < y }
            }
            return false
        }
    }
    public var grid: [Int] {
        guard !complete, let previous = results.last else { return complete ? [] : drivers }
        let missing = drivers.filter { !previous.contains($0) }
        switch rounds[index].grid {
        case .points: return standings
        case .previous: return previous + missing
        case .reverse(let count):
            let n = min(max(0,count),previous.count)
            return Array(previous.prefix(n).reversed()) + previous.dropFirst(n) + missing
        }
    }
    /// Missing finishers receive no points. Reject stale or malformed submissions atomically.
    @discardableResult public mutating func record(round: Int, finishers: [Int]) -> Bool {
        guard !complete, !qualifying, round == index, Set(finishers).count == finishers.count,
              finishers.allSatisfy(drivers.contains) else { return false }
        for (id,award) in zip(finishers,rounds[index].points) { scores[id,default:0] += award }
        results.append(finishers)
        return true
    }
}
