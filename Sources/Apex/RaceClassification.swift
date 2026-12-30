import SwiftUI
import RacingCore

struct RaceClassification: View {
    let session: Session
    var viewer = 1

    var body: some View {
        if let race = session.raceEvent {
            let order = RaceOrder(session,race:race,viewer:viewer)
            let standings = order.rows, viewerNumber = order.viewerNumber
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Text("Classification").font(.title2.bold())
                    Spacer()
                    Text(race.format.label).foregroundStyle(Color.muted)
                }
                ForEach(Array(standings.enumerated()),id:\.element.number) { index,row in
                    HStack {
                        Text("P"+String(index+1)).frame(width:32,alignment:.leading)
                        Text(row.name)
                        Spacer()
                        if let finish = row.finish {
                            if race.format.timed {
                                let laps = order.laps(row)
                                Text("\(laps) "+(laps == 1 ? "lap" : "laps")).font(.caption)
                            }
                            Text(clockText(finish))
                        } else {
                            Text(row.retired ? "DNF" : "Lap "+String(max(1,Int(floor(row.distance/race.lap.track.length))+1)))
                        }
                    }.foregroundStyle(row.number == viewerNumber ? Color.acid : .white)
                }
                if (viewer == 1 ? race.playerFinish : session.second?.finish) != nil {
                    Label("Cooldown lap · Autopilot",systemImage:"flag.checkered").font(.caption.bold()).foregroundStyle(Color.muted)
                }
            }.monospacedDigit().padding(18).frame(width:310).background(Color.glass,in:RoundedRectangle(cornerRadius:12))
        }
    }
}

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
    var provisional: Bool { rows.contains(where: \.pending) }
    var viewerRank: Int? { rows.firstIndex { $0.number == viewerNumber }.map { $0+1 } }

    @MainActor init(_ session: Session, race: SprintRace, viewer: Int = 1) {
        length = race.lap.track.length
        let duel = session.second != nil
        let primary = Row(number:27,name:duel ? "Player 1" : "You",distance:session.playerDistance,finish:race.playerFinish,retired:session.drive.retired,gridSlot:duel ? 0 : (race.startingOrder.firstIndex(of:27) ?? race.entrants.count))
        let offline = race.entrants.map { Row(number:$0.number,name:$0.name,distance:$0.distance,finish:$0.finish,retired:$0.dynamics?.retired == true,gridSlot:race.startingOrder.firstIndex(of:$0.number) ?? 0) }
            + [primary] + (session.second.map { [Row(number:28,name:"Player 2",distance:$0.distance,finish:$0.finish,retired:$0.drive.retired,gridSlot:1)] } ?? [])
        let onlineRows = session.eventMode == .online ? session.onlineStandings.map {
            Row(number:27+$0.seat,name:$0.name,distance:$0.distance,finish:$0.finish,retired:$0.retired,gridSlot:$0.seat)
        } : []
        rows = onlineRows.isEmpty ? offline.sorted { a,b in
            if race.time == 0 { return a.gridSlot < b.gridSlot }
            if a.retired != b.retired { return b.retired }
            return SprintRace.ahead(distance:a.distance,finish:a.finish,of:b.distance,finish:b.finish)
        } : onlineRows
        viewerNumber = session.eventMode == .online ? 27+session.online.seat : viewer == 1 ? 27 : 28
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
