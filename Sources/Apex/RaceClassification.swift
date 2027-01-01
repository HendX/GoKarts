import SwiftUI
import RacingCore

struct RaceClassification: View {
    let session: Session
    var viewer = 1

    var body: some View {
        if let race = session.raceEvent, let meeting = session.meeting, meeting.qualifying {
            let times = race.qualifyingTimes(playerBest:session.drive.best)
            let grid = RaceMeeting.qualifyingGrid(meeting.drivers,validTimes:times.mapValues { [$0] })
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Text("Qualifying").font(.title2.bold())
                    Spacer()
                    Text("Best valid lap").foregroundStyle(Color.muted)
                }
                ForEach(Array(grid.enumerated()),id:\.element) { index,id in
                    HStack {
                        Text(times[id] == nil ? "—" : "P"+String(index+1)).frame(width:32,alignment:.leading)
                        Text(race.entrants.first { $0.number == id }?.name ?? "You")
                        Spacer()
                        Text(times[id].map(clockText) ?? "No time")
                    }.foregroundStyle(id == 27 ? Color.acid : .white)
                }
            }.monospacedDigit().padding(18).frame(width:340).background(Color.glass,in:RoundedRectangle(cornerRadius:12))
        } else if let race = session.raceEvent {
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

extension RaceOrder {
    @MainActor init(_ session: Session, race: SprintRace, viewer: Int = 1) {
        length = race.lap.track.length
        let duel = session.second != nil
        let offline = Self.local(race,distance:session.playerDistance,retired:session.drive.retired,duel:duel)
            + (session.second.map { [Row(number:28,name:"Player 2",distance:$0.distance,finish:$0.finish,retired:$0.drive.retired,gridSlot:1)] } ?? [])
        let onlineRows = session.eventMode == .online ? session.onlineStandings.map {
            Row(number:27+$0.seat,name:$0.name,distance:$0.distance,finish:$0.finish,retired:$0.retired,gridSlot:$0.seat)
        } : []
        rows = onlineRows.isEmpty ? Self.sorted(offline,started:race.time > 0) : onlineRows
        viewerNumber = session.eventMode == .online ? 27+session.online.seat : viewer == 1 ? 27 : 28
    }
}
