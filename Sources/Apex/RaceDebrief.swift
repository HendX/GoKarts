import SwiftUI
import RacingCore

/// The running classification can still change after the local kart takes the flag.
/// Keep the lap browser and action focus independent of row arrival order.
struct RaceDebrief: View {
    let s: Session
    let layout: MenuLayout

    private var compact: Bool { layout.compact }
    private var type: CGFloat { compact ? 16 : 19 }
    private var inset: CGFloat { compact ? 14 : 20 }

    var body: some View {
        if let race = s.raceEvent {
            let order = RaceOrder(s,race:race)
            VStack(alignment:.leading,spacing:compact ? 15 : 22) {
                heading(order,race)
                HStack(alignment:.top,spacing:compact ? 18 : 28) {
                    VStack(spacing:12) {
                        if let m = s.meeting, m.qualifying {
                            let times = race.qualifyingTimes(playerBest:s.drive.best)
                            let grid = RaceMeeting.qualifyingGrid(m.drivers,validTimes:times.mapValues { [$0] })
                            VStack(spacing:4) {
                                ForEach(grid,id:\.self) { id in
                                    HStack {
                                        Text("P"+String((grid.firstIndex(of:id) ?? 0)+1)).italic()
                                        Text(race.entrants.first { $0.number == id }?.name ?? "You")
                                        Spacer()
                                        Text(times[id].map(clockText) ?? "No time").monospacedDigit()
                                    }.font(.system(size:type,weight:.bold)).padding(inset)
                                        .foregroundStyle(id == 27 ? Color.paddockGreen : Color.racingCream)
                                        .background(id == 27 ? Color.racingCream : Color.paddockGreen,in:RacePlate())
                                }
                            }
                        } else { standings(order) }
                        if s.meeting == nil && order.rows.count <= 4 {
                            cornerNotes
                        }
                    }
                    VStack(spacing:compact ? 12 : 18) {
                        if let meeting = s.meeting { scorecard(meeting,race) } else { lapReader }
                        actions
                    }.frame(width:max(338,(layout.width-2*layout.inset)*0.355))
                }
                if order.rows.count > 4 { cornerNotes }
            }.frame(maxWidth:1290,alignment:.leading)
        } else {
            VStack(alignment:.leading,spacing:22) {
                Text("Session ended").font(.system(size:44,weight:.heavy).italic())
                Text(EventTrack.model(s.track).consumerTitle).font(.title2.bold())
                if s.drive.retired { Text("Retired with crash damage").foregroundStyle(Color.orange) }
                actions
            }.frame(maxWidth:480,alignment:.leading)
        }
    }

    private func heading(_ order: RaceOrder,_ race: SprintRace) -> some View {
        let retired = order.rows.first { $0.number == order.viewerNumber }?.retired == true
        let place = s.meeting?.qualifying == true ? "Q" : retired ? "DNF" : order.viewerRank.map { "P\($0)" } ?? "—"
        return HStack(spacing:compact ? 18 : 26) {
            Text(place).font(.system(size:compact ? 66 : 86,weight:.black).italic())
                .foregroundStyle(Color.racingCream).padding(.trailing,6)
                .accessibilityLabel(s.meeting?.qualifying == true ? "Qualifying" : retired ? "Did not finish" : "Position \(order.viewerRank ?? 0)")
            VStack(alignment:.leading,spacing:4) {
                Text([s.meeting.map { $0.rounds[$0.index].title } ?? s.modeTitle,race.format.label,s.vehicle.rawValue].joined(separator:"   /   ").uppercased())
                    .font(.system(size:compact ? 13 : 16,weight:.bold)).tracking(1.2).foregroundStyle(Color.muted)
                Text(EventTrack.model(s.track).consumerTitle).font(.system(size:compact ? 32 : 44,weight:.heavy).italic())
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            Spacer(minLength:4)
            Label(s.meeting != nil ? (s.classifiedMeeting == nil ? "Finishing" : "Classified") : order.provisional ? "Provisional" : "Final results",
                  systemImage:order.provisional && s.classifiedMeeting == nil ? "stopwatch" : "flag.checkered")
                .font(.system(size:type,weight:.bold)).fixedSize()
                .foregroundStyle(order.provisional ? Color.ice : .white)
        }.lineLimit(1)
    }

    private func columns(_ rank: String,_ name: String,_ laps: String,_ time: String,_ gap: String) -> some View {
        HStack(spacing:compact ? 10 : 16) {
            Text(rank).frame(width:compact ? 42 : 55,alignment:.leading)
            Text(name).frame(maxWidth:.infinity,alignment:.leading)
            Text(laps).frame(width:compact ? 46 : 62,alignment:.trailing)
            Text(time).frame(width:compact ? 110 : 137,alignment:.trailing)
            Text(gap).frame(width:compact ? 88 : 110,alignment:.trailing)
        }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.82)
            .padding(.horizontal,inset)
    }

    private func standings(_ order: RaceOrder) -> some View {
        let dense = order.rows.count > 4
        return VStack(spacing:0) {
            columns("POS","DRIVER","LAPS","TIME","GAP")
                .font(.system(size:compact ? 13 : 15,weight:.bold))
                .foregroundStyle(Color.muted).frame(height:compact ? 36 : 44)
            ForEach(Array(order.rows.enumerated()),id:\.element.number) { index,row in
                let mine = row.number == order.viewerNumber
                let time = row.retired || (row.pending && s.classifiedMeeting != nil) ? "DNF" : row.finish.map(clockText) ?? "On track"
                columns("P\(index+1)",row.name,String(order.laps(row)),time,order.gap(row))
                    .font(.system(size:type,weight:mine ? .bold : .semibold))
                    .foregroundStyle(mine ? Color.paddockGreen : Color.racingCream)
                    .frame(height:dense ? (compact ? 34 : 43) : (compact ? 47 : 56))
                    .background(mine ? Color.racingCream : Color.paddockGreen.opacity(index.isMultiple(of:2) ? 0.69 : 0.42),in:RacePlate())
                    .padding(.bottom,3)
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel("Position \(index+1), \(row.name), \(order.laps(row)) laps, \(time), \(order.gap(row))")
            }
        }.background(Color.black.opacity(0.65))
    }

    @ViewBuilder private var cornerNotes: some View {
        let t = s.trial
        if t.raceLaps.indices.contains(s.reviewedLap) {
            let lap = t.raceLaps[s.reviewedLap]
            let worst = lap.corners.filter { $0.delta >= 0.0005 }
                .sorted { $0.delta == $1.delta ? $0.id < $1.id : $0.delta > $1.delta }
            let longField = s.eventMode == .online && s.online.seats.count > 4
            HStack(spacing:18) {
                if let first = worst.first {
                    LossMap(trial:t,plan:s.course.mapPlan,turn:first.turn)
                }
                VStack(alignment:.leading,spacing:7) {
                    Text("Lap \(lap.number)   /   "+(lap.clean ? "Corners vs previous personal best" : "Excluded from best laps"))
                        .font(.system(size:compact ? 14 : 16,weight:.bold)).foregroundStyle(Color.muted)
                    if !lap.clean {
                        Text(lap.affected.isEmpty ? "No valid timing reference for this lap." : "Contact in the marked sectors invalidated this lap.")
                    } else if lap.corners.isEmpty {
                        Text("No comparable personal best at the start of this lap.")
                    } else if worst.isEmpty {
                        Text("Matched or gained time in every measured corner.")
                    } else {
                        ForEach(worst.prefix(longField ? 1 : 3)) { row in
                            HStack {
                                Text(row.label).lineLimit(1)
                                Spacer()
                                PersonalDeltaReadout(seconds:row.delta)
                            }.accessibilityElement(children:.combine)
                        }
                    }
                }
            }.font(.system(size:type,weight:.medium)).padding(.horizontal,inset)
                .padding(.vertical,longField ? 8 : inset)
                .frame(maxWidth:.infinity,alignment:.leading).background(Color.base.opacity(0.88))
        }
    }

    private func stepButton(_ step: Int) -> some View {
        Button { s.changeReviewLap(step) } label: {
            Image(systemName:step < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:16,weight:.bold)).frame(width:36,height:34)
                .background(Color.white.opacity(0.12))
        }.buttonStyle(.plain).accessibilityLabel(step < 0 ? "Previous lap" : "Next lap")
    }

    private var lapReader: some View {
        let laps = s.trial.raceLaps
        let best = laps.filter(\.clean).min { $0.timing.time < $1.timing.time }
        return VStack(alignment:.leading,spacing:compact ? 9 : 13) {
            if laps.indices.contains(s.reviewedLap) {
                let lap = laps[s.reviewedLap]
                let difference = best.map { (lap.timing.time*1000).rounded()-($0.timing.time*1000).rounded() }
                let fastest = lap.clean && difference == 0
                let bestLabel = best?.number == lap.number ? "Best lap" : "Joint best"
                HStack(spacing:8) {
                    Text("Lap \(lap.number) / \(laps.count)").font(.system(size:type,weight:.bold))
                    Spacer()
                    if laps.count > 1 {
                        stepButton(-1)
                        stepButton(1)
                    }
                }
                HStack(alignment:.firstTextBaseline) {
                    Text(clockText(lap.timing.time)).font(.system(size:compact ? 31 : 40,weight:.heavy).italic())
                    Spacer()
                    Text(!lap.clean ? "Invalid" : fastest ? bestLabel : "Clean")
                        .foregroundStyle(!lap.clean ? Color.orange : fastest ? Color.acid : Color.ice)
                        .font(.system(size:type,weight:.bold))
                }
                HStack(spacing:6) {
                    ForEach(0..<3,id:\.self) { i in
                        let fault = lap.affected.contains(i)
                        VStack(alignment:.leading,spacing:3) {
                            Text("S\(i+1)"+(fault ? " ×" : "")).font(.system(size:14,weight:.bold))
                                .foregroundStyle(fault ? Color.orange : Color.muted)
                            Text(lap.timing.valid ? String(format:"%.3f",lap.timing.sectors[i]) : "—")
                                .font(.system(size:type,weight:.semibold))
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }.padding(.vertical,7).overlay(alignment:.top) { Divider() }
                if let best {
                    HStack {
                        Text("Best   L\(best.number)    "+clockText(best.timing.time))
                        Spacer()
                        if lap.clean, let difference, difference > 0 {
                            PersonalDeltaReadout(seconds:difference/1000)
                        }
                    }
                } else {
                    Text("No clean lap recorded")
                }
            } else {
                Label("No completed lap",systemImage:"stopwatch")
            }
        }.font(.system(size:compact ? 14 : 16,weight:.medium)).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.8).padding(inset)
            .frame(maxWidth:.infinity,alignment:.leading).background(Color.base.opacity(0.94))
    }

    private func scorecard(_ meeting: RaceMeeting,_ race: SprintRace) -> some View {
        let result = s.classifiedMeeting
        let table = result ?? meeting
        let next = meeting.rounds.dropFirst(meeting.index+1).first?.title ?? "Race"
        return VStack(alignment:.leading,spacing:compact ? 8 : 13) {
            if meeting.qualifying {
                Text(result == nil ? "Provisional grid" : next+" grid").font(.title2.bold().italic()).foregroundStyle(Color.racingCream)
                if result != nil, let slot = table.grid.firstIndex(of:27) {
                    Text("You start P"+String(slot+1)).font(.largeTitle.bold().italic()).foregroundStyle(Color.ice)
                }
                Text("Fastest clean lap sets the grid. Drivers without a time start at the back.")
                Text(next+"  /  "+s.raceFormat.label).bold()
            } else {
                if let winner = table.winner {
                    HStack {
                        Image(systemName:"trophy.fill").foregroundStyle(Color.racingOrange)
                        Text("EVENT WINNER").font(.caption.bold()).tracking(1)
                        Spacer()
                        Text(race.entrants.first { $0.number == winner }?.name ?? "You")
                            .font(.title.bold().italic())
                    }.lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal,18).padding(.vertical,6)
                        .foregroundStyle(Color.paddockGreen).background(Color.racingCream,in:RacePlate())
                } else {
                    Text(result == nil ? "Finishing" : table.complete ? "No classified finishers" : "Event standings")
                        .font(.title3.bold().italic())
                }
                ForEach(Array(table.standings.enumerated()),id:\.element) { rank,id in
                    HStack(spacing:8) {
                        Text("P"+String(rank+1)).italic()
                        Text(race.entrants.first { $0.number == id }?.name ?? "You").lineLimit(1)
                        Spacer()
                        if result != nil {
                            Text("+"+String((table.scores[id] ?? 0)-(meeting.scores[id] ?? 0))).font(.caption.bold())
                        }
                        Text(String(table.scores[id] ?? 0)+" pts").bold()
                        if result != nil, let slot = table.grid.firstIndex(of:id) {
                            Text("→ P"+String(slot+1))
                        }
                    }.padding(.horizontal,12).frame(height:compact ? 32 : 40)
                        .foregroundStyle(id == 27 ? Color.paddockGreen : Color.racingCream)
                        .background(id == 27 ? Color.racingCream : Color.black.opacity(0.55),in:RacePlate())
                }
                Text(result == nil ? "25 s to finish after your race. DNF scores zero." :
                     table.complete ? "Ties use the latest race result." : "Next grid   /   "+table.rounds[table.index].title)
                    .font(.caption.bold())
            }
        }.font(.system(size:type,weight:.semibold).monospacedDigit()).padding(inset).background(Color.paddockGreen.opacity(0.86))
    }

    private func actionTitle(_ action: EventMenuAction) -> String {
        if action == .nextRound, let meeting = s.meeting,
           let next = meeting.rounds.dropFirst(meeting.index+1).first {
            return "Start "+next.title.lowercased()
        }
        if action == .restart, s.raceEvent != nil {
            return s.meeting.map { "Retry "+$0.rounds[$0.index].title.lowercased() } ?? "Race again"
        }
        return action.rawValue
    }

    private var actions: some View {
        VStack(spacing:7) {
            ForEach(s.eventMenuActions,id:\.self) { action in
                let focused = s.selectedEventAction == action
                Button { s.performEventAction(action) } label: {
                    let title = actionTitle(action)
                    GridAction(name:title,icon:action.icon,height:compact ? 48 : 56,selected:focused)
                }.buttonStyle(.plain).disabled(action == .nextRound && s.classifiedMeeting == nil).accessibilityAddTraits(focused ? .isSelected : [])
                    .onHover { if $0 { s.selectedEventAction = action } }
            }
        }
    }
}
