import Foundation
/// Grid coordinates are relative to the direction selected for the race.
/// Station and lateral offset locate the vehicle centre inside the painted U.
public struct GridBox: Codable, Equatable, Sendable {
    public let station, lane, length, width: Float
    public let section: Section
}

extension Circuit {
    public func gridBox(_ position: Int) -> GridBox {
        precondition(position >= 0)
        if let installation {
            let grid = isReversed || anticlockwise ? installation.data.reverseGrid : installation.frame.grid
            if grid.indices.contains(position) { return grid[position] }
        }
        let singleSeater = isFormulaCircuit
        let length: Float = singleSeater ? 4.9 : 2.18
        let width: Float = singleSeater ? 2.4 : 1.64
        let right = !position.isMultiple(of:2)
        if worldCircuit == .ozEkarts {
            // Short staggered brackets in oz.onboard. Pitch is a game fit
            // allowing the inside file to clear the bend before the straight.
            let station = -1.75-Float(position)*1.98
            let lane: Float = right ? -0.96 : 0.96
            let road = section(station)
            return GridBox(station:station,lane:lane,length:length,width:width,
                           section:Section(point:road.across(lane),forward:road.forward))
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
        public static let initial: Self = .cup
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
            case five = "5 min", ten = "10 min", fifteen = "15 min"
            public var minutes: Int? {
                switch self {
                case .five: return 5
                case .ten: return 10
                case .fifteen: return 15
                default: return nil
                }
            }
            public var laps: Int { self == .two ? 2 : self == .three ? 3 : 0 }
        }
        public enum SecondGrid: String, Codable, CaseIterable {
            case previous = "Finish", pair = "Flip 2", reverse = "Flip all"
            func grid(_ count: Int) -> Grid { self == .previous ? .previous : .reverse(self == .pair ? 2 : count) }
        }
        public enum Finale: String, Codable, CaseIterable {
            case off = "Off", standard = "Normal", double = "Double"
        }
        /// Generic game scoring options, independent of venue regulations.
        public enum Scoring: String, Codable, CaseIterable {
            case classic = "Classic", close = "Close", wins = "Wins"
            // Keep existing four-kart saves intact. Larger fields award every finisher.
            func awards(for count: Int) -> [Int] {
                guard count > 4 else { return awards }
                switch self {
                case .classic: return Array([15,12,10,8,6,4,2,1].prefix(count))
                case .close: return Array((2...count+1).reversed())
                case .wins: return Array([24,12,8,6,4,3,2,1].prefix(count))
                }
            }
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
    public static func make(_ preset: Preset, rules: Rules = Rules(), opponents: Int = 3) -> RaceMeeting {
        precondition([3,5,7].contains(opponents))
        let count = opponents+1
        let points = (preset == .custom ? rules.scoring : Rules.Scoring.classic).awards(for:count)
        let second = preset == .custom ? rules.second.grid(count) : Grid.reverse(count)
        var rounds = [Round("Heat 1",grid:.previous,kind:.heat,points:points),
                      Round("Heat 2",grid:second,kind:.heat,points:points)]
        switch preset {
        case .custom:
            if rules.qualifier != .off {
                rounds.insert(Round("Qualifying",grid:.previous,kind:.qualifying),at:0)
            }
            if rules.finale != .off {
                let scale = rules.finale == .double ? 2 : 1
                rounds.append(Round("Final",grid:.points,kind:.final,points:points.map { $0*scale }))
            }
        case .sprint: break
        case .cup: rounds.append(Round("Final",grid:.points,kind:.final,points:points))
        case .grandPrix:
            rounds = [Round("Qualifying",grid:.previous,kind:.qualifying),Round("Final",grid:.previous,kind:.final,points:points)]
        }
        var meeting = RaceMeeting(drivers:Array((1...opponents).reversed())+[27],rounds:rounds)
        meeting.preset = preset
        if preset == .custom { meeting.customRules = rules }
        return meeting
    }
    /// Replay the recorded rounds through the same scoring path as live
    /// racing. Storage, content revision and entitlements stay with the host.
    public static func resume(_ preset: Preset, rules: Rules?, opponents: Int,
                              results: [[Int]], times: [Int:Float], pitDrop: Int = 0) -> RaceMeeting? {
        guard (0...7).contains(pitDrop), pitDrop == 0 || preset == .grandPrix || (preset == .custom && rules?.qualifier != .off), [3,5,7].contains(opponents), (preset == .custom) == (rules != nil) else { return nil }
        var event = make(preset,rules:rules ?? .init(),opponents:opponents)
        guard !results.isEmpty, results.count < event.rounds.count,
              times.values.allSatisfy({ $0.isFinite && $0 > 0 && $0 < 86400 }),
              event.qualifying || times.isEmpty else { return nil }
        for (n,ids) in results.enumerated() {
            if event.qualifying {
                guard event.recordQualifying(round:n,best:times,pitDrop:pitDrop), event.results[n] == ids else { return nil }
            } else if !event.record(round:n,finishers:ids) { return nil }
        }
        return event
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
    public private(set) var pitDrop = 0
    public private(set) var qualifyingTimes = [Int:Float]()
    @discardableResult public mutating func recordQualifying(round: Int, best: [Int:Float], pitDrop: Int = 0) -> Bool {
        guard qualifying, round == index, best.keys.allSatisfy(drivers.contains) else { return false }
        self.pitDrop = min(7,max(0,pitDrop))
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
            if drivers.count > 4 { return "Points  "+base+"   ·   2× final" }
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
        case .previous:
            var order = previous + missing
            if rounds[index-1].kind == .qualifying, pitDrop > 0, let slot = order.firstIndex(of:27) {
                order.remove(at:slot)
                order.insert(27,at:min(slot+pitDrop,order.count))
            }
            return order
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

extension RaceMeeting {
    /// A snapshot after a round. Rank in the event is distinct from the last
    /// finishing place and the next starting place, especially after a reversal.
    public struct Report: Equatable {
        public struct Row: Equatable {
            public let number, rank, total, earned: Int
            public let finish, next: Int?
            public let time: Float?
        }
        public let pitDrop: Int
        public let qualifying: Bool
        public let rows: [Row]
        public let winner: Int?
        public let nextTitle: String?
    }

    public var report: Report? {
        guard let finishers = results.last else { return nil }
        let round = rounds[index-1]
        let timed = round.kind == .qualifying
        let next = grid
        let order = timed ? next : standings
        let rows = order.enumerated().map { offset, id in
            let place = finishers.firstIndex(of:id)
            let award = place.flatMap { round.points.indices.contains($0) ? round.points[$0] : nil }
            return Report.Row(number:id,rank:offset+1,total:scores[id] ?? 0,earned:timed ? 0 : award ?? 0,
                              finish:place.map { $0+1 },next:next.firstIndex(of:id).map { $0+1 },
                              time:timed ? qualifyingTimes[id] : nil)
        }
        return Report(pitDrop:timed ? pitDrop : 0,qualifying:timed,rows:rows,winner:winner,nextTitle:complete ? nil : rounds[index].title)
    }
}

extension RaceMeeting.Rules {
    /// Each option carries a complete draft so switching one field preserves
    /// every other choice. Adapters may display a segmented row or a cycler.
    public enum Field: String, CaseIterable {
        case qualifier = "Qualify", second = "Heat 2", scoring = "Points", finale = "Final"
    }

    public struct Choices {
        public let titles: [String]
        public let drafts: [RaceMeeting.Rules]
        public let selected: Int
        public func step(_ delta: Int) -> RaceMeeting.Rules {
            drafts[(selected + delta.signum() + drafts.count) % drafts.count]
        }
    }

    public func choices(_ field: Field) -> Choices {
        func options<T: CaseIterable & RawRepresentable & Equatable>(_ path: WritableKeyPath<Self,T>) -> Choices where T.RawValue == String {
            let values = Array(T.allCases)
            let drafts = values.map { value in
                var draft = self
                draft[keyPath:path] = value
                return draft
            }
            return Choices(titles:values.map(\.rawValue),drafts:drafts,selected:values.firstIndex(of:self[keyPath:path])!)
        }
        switch field {
        case .qualifier: return options(\.qualifier)
        case .second: return options(\.second)
        case .scoring: return options(\.scoring)
        case .finale: return options(\.finale)
        }
    }
}
