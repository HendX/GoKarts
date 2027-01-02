import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

// A snapshot for both the live compact panel and the full classification.
// While competitors cross the line, keep pending rows visibly provisional.
struct RaceOrder {
    struct Row {
        let number: Int, name: String, distance: Float, finish: Float?, retired: Bool, gridSlot: Int
        var pending: Bool { finish == nil && !retired }
    }
    let rows: [Row]
    let viewerNumber: Int
    let length: Float
    var expired = false
    var provisional: Bool { !expired && rows.contains(where: \.pending) }
    static func screenTitle(qualifying: Bool) -> String {
        qualifying ? "Qualifying results" : "Race results"
    }

    // Never award a win from a provisional running order or a retirement.
    func headline(qualifying: Bool, event: Bool, pending: Bool, eligible: Bool = true) -> (place:String,status:String,won:Bool) {
        let driver = rows.first { $0.number == viewerNumber }
        let place = qualifying ? "Q" : driver?.retired == true ? "DNF" : viewerRank.map { "P\($0)" } ?? "—"
        let won = eligible && !pending && place == "P1" && driver?.finish != nil
        return (place,pending ? "Provisional" : won ? "Race winner" : event ? "Classified" : "Final results",won)
    }

    var viewerRank: Int? { rows.firstIndex { $0.number == viewerNumber }.map { $0+1 } }

    init(race: SprintRace, drive: Drive) {
        viewerNumber = 27
        expired = race.playerFinish.map { race.time-$0 >= race.settlementLimit } ?? false
        length = race.lap.track.length
        let distance = Float(drive.laps)*length + (race.playerFinish == nil ? drive.distanceRun : 0)
        rows = Self.sorted(Self.local(race,distance:distance,retired:drive.retired),started:race.time > 0)
    }

    static func local(_ race: SprintRace,distance: Float,retired: Bool,duel: Bool = false) -> [Row] {
        let primary = Row(number:27,name:duel ? "Player 1" : "You",distance:distance,finish:race.playerFinish,
                          retired:retired,gridSlot:duel ? 0 : (race.startingOrder.firstIndex(of:27) ?? race.entrants.count))
        return race.entrants.map { car in
            Row(number:car.number,name:car.name,distance:car.distance,finish:car.finish,
                retired:car.dynamics?.retired == true,gridSlot:race.startingOrder.firstIndex(of:car.number) ?? 0)
        } + [primary]
    }

    static func sorted(_ entries: [Row],started: Bool) -> [Row] {
        entries.sorted { a,b in
            if !started { return a.gridSlot < b.gridSlot }
            if a.retired != b.retired { return b.retired }
            return SprintRace.ahead(distance:a.distance,finish:a.finish,of:b.distance,finish:b.finish)
        }
    }

    func laps(_ row: Row) -> Int {
        let progress = max(0,row.distance/length)
        return Int(row.finish == nil ? floor(progress) : progress.rounded())
    }

    func gap(_ row: Row) -> String {
        guard let leader = rows.first, let winningTime = leader.finish,
              let finish = row.finish, !row.retired else { return "—" }
        if row.number == leader.number { return "Leader" }
        let deficit = laps(leader)-laps(row)
        if deficit > 0 { return "+\(deficit) " + (deficit == 1 ? "lap" : "laps") }
        guard deficit == 0 else { return "—" }
        // Difference between displayed times, even beside a rounding boundary.
        let ms = max(0,(finish*1000).rounded()-(winningTime*1000).rounded())
        return String(format:"+%.3f",Double(ms)/1000)
    }
}

extension SprintRace {
    struct TowerRow: Identifiable {
        let id: Int, name: String, distance: Float, finish: Float?, passages: PassageTimes
        var rank = 0
        var interval = "—"
        var retired = false
    }

    func tower(playerDistance: Float, playerRetired: Bool = false) -> [TowerRow] {
        var rows = entrants.map {
            TowerRow(id:$0.number,name:$0.name,distance:$0.distance,finish:$0.finish,passages:$0.passages,retired:$0.dynamics?.retired == true)
        }
        rows.append(TowerRow(id:27,name:"You",distance:playerDistance,finish:playerFinish,passages:playerPassages,retired:playerRetired))
        rows.sort { a,b in
            if a.retired != b.retired { return b.retired }
            if time == 0 || (abs(a.distance-b.distance) <= 0.01 && a.finish == b.finish) {
                return (startingOrder.firstIndex(of:a.id) ?? 0) < (startingOrder.firstIndex(of:b.id) ?? 0)
            }
            return Self.ahead(distance:a.distance,finish:a.finish,of:b.distance,finish:b.finish)
        }
        let player = rows.firstIndex { $0.id == 27 } ?? 0
        let first = max(0,min(player-2,rows.count-5))
        let window = first..<min(rows.count,first+5)
        for i in window {
            rows[i].rank = i+1
            if rows[i].retired { rows[i].interval = "DNF"; continue }
            guard i > 0, time > 0 else { continue }
            let front = rows[i-1], current = rows[i]
            let deficit = Int((front.distance-current.distance)/lap.track.length)
            if deficit > 0 { rows[i].interval = "+\(deficit)L" }
            else if let a = front.finish, let b = current.finish {
                rows[i].interval = String(format:"+%.2f",max(0,b-a))
            } else if let gap = current.passages.interval(behind:front.passages) {
                rows[i].interval = String(format:"+%.2f",gap)
            }
        }
        return Array(rows[window])
    }
}
