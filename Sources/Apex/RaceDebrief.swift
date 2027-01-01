import SwiftUI
import RacingCore

/// The running classification can still change after the local kart takes the flag.
/// Keep the lap browser and action focus independent of row arrival order.
struct RaceDebrief: View {
    let s: Session
    let layout: MenuLayout

    @Environment(\.accessibilityReduceMotion) private var still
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
                            var provisional = m
                            let _ = provisional.recordQualifying(round:m.index,best:race.qualifyingTimes(playerBest:s.drive.best))
                            if let report = (s.classifiedMeeting ?? provisional).report {
                                EventTable(report:report,size:type) { id in
                                    race.entrants.first { $0.number == id }?.name ?? "You"
                                }
                            }
                        } else { RaceResultsTable(order:order,closed:s.classifiedMeeting != nil,type:type) }
                        if s.meeting == nil && order.rows.count <= 4 {
                            cornerNotes
                        }
                    }
                    VStack(spacing:compact ? 12 : 18) {
                        if let meeting = s.meeting { scorecard(meeting,race) } else { lapReader }
                        actions
                    }.frame(width:max(338,(layout.width-2*layout.inset)*0.355))
                }
                if s.meeting == nil && order.rows.count > 4 { cornerNotes }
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
        let pending = s.meeting != nil ? s.classifiedMeeting == nil : order.provisional
        let won = !pending && place == "P1" && race.playerFinish != nil && s.eventMode == .race
        let title = pending ? "Provisional" : won ? "Race winner" : s.meeting != nil ? "Classified" : "Final results"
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
            VStack(alignment:.trailing,spacing:5) {
                Label(title.uppercased(),systemImage:pending ? "stopwatch" : won ? "trophy.fill" : "flag.checkered")
                    .font(.system(size:type,weight:.black).italic()).tracking(0.6)
                    .padding(.horizontal,22).padding(.vertical,9)
                    .foregroundStyle(won ? Color.base : Color.racingCream)
                    .background(won ? Color.acid : Color.paddockGreen,in:RacePlate())
                    .animation(still ? nil : RaceMotion.reveal,value:pending)
                if race.format.timed, let finish = race.playerFinish {
                    Text("\(s.drive.laps) laps  ·  "+clockText(finish))
                        .font(.raceTiming(compact ? 15 : 19)).foregroundStyle(Color.racingCream)
                }
                if let colour = s.trial.reward {
                    Text(colour.rawValue.capitalized+" paint unlocked").font(.headline.bold()).foregroundStyle(Color.racingCream)
                }
            }
        }.lineLimit(1)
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
                let bestLabel = s.trial.recordLap == lap.number ? "New PB" : best?.number == lap.number ? "Best lap" : "Joint best"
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
        let dense = table.drivers.count > 4
        let seconds = max(0,Int(ceil(25 - (race.time - (s.flagTime ?? race.time)))))
        let pendingText = "Waiting for finishers · \(seconds)s left"
        return VStack(alignment:.leading,spacing:dense ? 4 : compact ? 8 : 13) {
            if meeting.qualifying {
                Text(result == nil ? "Provisional grid" : next+" grid").font(.title2.bold().italic()).foregroundStyle(Color.racingCream)
                if result != nil, let slot = table.grid.firstIndex(of:27) {
                    Text("You start P"+String(slot+1)).font(.largeTitle.bold().italic()).foregroundStyle(Color.ice)
                }
                Text("Fastest clean lap sets the grid. Drivers without a time start at the back.")
                Text(result == nil ? pendingText : next+"  /  "+s.raceFormat.label).bold()
            } else {
                if let report = result?.report {
                    EventTable(report:report,size:dense ? type-2 : type) { id in
                        race.entrants.first { $0.number == id }?.name ?? "You"
                    }
                } else {
                    Text("Finishing").font(.raceHeading(type))
                    ProgressView().tint(Color.racingOrange)
                }
                Text(result == nil ? pendingText :
                     table.complete ? "Ties use the latest race result." : "Next grid   /   "+table.rounds[table.index].title)
                    .font(.caption.bold())
            }
        }.font(.system(size:type,weight:.semibold).monospacedDigit()).padding(inset).background(Color.paddockGreen.opacity(0.86))
    }

    private func actionTitle(_ action: EventMenuAction) -> String {
        if action == .nextRound && s.nextRoundQueued { return "Cancel auto-start" }
        if action == .restart, s.raceEvent != nil, s.meeting == nil { return "Race again" }
        return action.title(in:s.meeting)
    }

    private var actions: some View {
        VStack(spacing:7) {
            ForEach(s.eventMenuActions,id:\.self) { action in
                let focused = s.selectedEventAction == action
                Button { s.performEventAction(action) } label: {
                    let title = actionTitle(action)
                    let pending = action == .nextRound && s.classifiedMeeting == nil
                    GridAction(name:title,icon:s.nextRoundQueued && pending ? "clock.fill" : action.icon,
                               height:compact ? 48 : 56,
                               detail:pending ? (s.nextRoundQueued ? "Starting when results are final" : "Auto-start after classification") : "",
                               selected:focused,padConfirm:s.nav.showPadHints && !s.nav.wheelHints)
                }.buttonStyle(.plain).accessibilityAddTraits(focused ? .isSelected : [])
                    .onHover { if $0 { s.selectedEventAction = action } }
            }
        }
    }
}
