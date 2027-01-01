import SwiftUI
import RacingCore

struct LocalCaution: View {
    var body: some View {
        Label(RaceNotice.stopped.label,systemImage:"flag.fill")
            .font(.system(size:14,weight:.bold))
            .foregroundStyle(.yellow).modifier(Plate())
            .accessibilityLabel("Yellow flag, stranded kart ahead")
    }
}

/// Use identical race information on the main display and the second driver's monitor.
struct RaceHeader: View {
    let race: SprintRace
    let drive: Drive
    let trial: TimeTrial
    let driver: String
    let position, fieldSize: Int
    let finished: Bool
    var qualifying = false
    var paused = false
    var countdown = false

    var body: some View {
        HStack(alignment:.top,spacing:6) {
            Group {
                if !qualifying && !race.entrants.isEmpty && fieldSize == race.entrants.count+1 {
                    TimingTower(race:race,drive:drive,title:driver,trial:trial)
                } else {
                LapComparison(trial:trial,driver:qualifying ? "Q  "+(drive.best.map(clockText) ?? "No time") : "P\(position) / \(fieldSize)"+(driver.isEmpty ? "" : "  "+driver))
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
            VStack(spacing:4) {
                if let lit = race.startLights, !countdown || lit > 0 {
                    StartLights(lit:lit,handover:countdown)
                } else if race.returnBy == nil { progress }
                if let message = race.procedureMessage(drive) { Text(message).bold().foregroundStyle(.orange).modifier(Plate()) }
                if paused { Text("Paused").modifier(Plate()) }
                else if drive.atReturnBay { GridTransferBadge(drive:drive).modifier(Plate()) }
                else if let zone = drive.pitSpeedZone { PitLimitBadge(zone:zone).modifier(Plate()) }
                else if let notice = race.notice(for:drive,finished:finished) {
                    switch notice {
                    case .wrongWay: Label(notice.label,systemImage:"arrow.uturn.backward").foregroundStyle(.orange).modifier(Plate())
                    case .stopped: LocalCaution()
                    case .damage: Text(notice.label).modifier(Plate())
                    }
                }
            }
            VStack(alignment:.trailing,spacing:4) {
                if race.returnBy != nil {
                    Text("IN LAP").font(.raceHeading(19)).modifier(Plate())
                } else if race.pits != nil && drive.awaitingTimingLine {
                    Text("OUT LAP").font(.raceHeading(19)).modifier(Plate())
                } else {
                    CurrentLapTiming(drive:drive,trial:trial,finished:finished)
                    LastLapReadout(drive:drive,trial:trial)
                }
            }.frame(maxWidth:.infinity,alignment:.trailing)
        }
    }

    private var progress: some View {
        let state = RaceProgress(format:race.format,elapsed:race.time,
                                 completed:drive.laps,finished:finished,retired:drive.retired)
        let display = state.readout
        return VStack(spacing:1) {
            if let title = display.caption { Caption(title) }
            if display.finalLap { finalLap }
            if let value = display.value { reading(value) }
            if let detail = display.detail { Text(detail).font(.system(size:14,weight:.bold).monospacedDigit()) }
        }.frame(minWidth:116).modifier(Plate()).accessibilityElement(children:.combine)
    }

    private var finalLap: some View {
        Label(RaceProgress.Readout.finalTitle,systemImage:"flag.checkered").font(.raceHeading(13))
            .foregroundStyle(Color.base).padding(.horizontal,12).padding(.vertical,4)
            .background(Color.racingCream,in:RacePlate())
    }

    private func reading(_ value: String) -> some View {
        Text(value).font(.raceTiming(30))
            .lineLimit(1).foregroundStyle(Color.acid)
    }
}

struct GridTransferBadge: View {
    let drive: Drive
    var body: some View {
        VStack(spacing:4) {
            Label("Hold brake for out-grid",systemImage:"arrow.right.square")
                .font(.headline).foregroundStyle(Color.ice)
            ProgressView(value:Double(min(1,drive.transferHold/1.25)))
                .progressViewStyle(.linear).tint(Color.acid).frame(width:164)
        }
    }
}

struct PitLimitBadge: View {
    let zone: PitSpeedZone
    private var name: String {
        switch zone {
        case .lane: return "Pit lane"
        case .access: return "Pit access"
        case .grid: return "Grid area"
        }
    }
    var body: some View {
        Label("\(name) · \(SpeedDisplay.current.label(Float(zone.limitKmh)/3.6))",systemImage:"speedometer")
            .font(.headline.monospacedDigit()).foregroundStyle(Color.ice)
    }
}

/// Shared by handheld and TV sessions. Mac races use the same RaceHeader
/// with additional local or online positions supplied by Session.
struct SoloHeader<Clock: ObservableObject>: View {
    // SoloRun mutates in place. Observe HUD ticks here so SwiftUI cannot
    // reuse the first header just because the run identity hasn't changed.
    @ObservedObject var clock: Clock
    let run: SoloRun
    var roundTitle = ""
    @ViewBuilder var body: some View {
        let drive = run.drive
        if let field = run.field {
            RaceHeader(race:field,drive:drive,trial:run.timing,driver:roundTitle,
                       position:run.position ?? 1,fieldSize:field.entrants.count+1,
                       finished:field.playerFinish != nil,qualifying:run.qualifying,countdown:true)
        } else {
            ZStack(alignment:.top) {
                HStack(alignment:.top) {
                    LapComparison(trial:run.timing,lap:drive.laps+1)
                    Spacer()
                    CurrentLapTiming(drive:drive,trial:run.timing)
                }
                VStack(spacing:4) {
                    if let remaining = run.lights, remaining > 0 { StartLights(lit:remaining) }
                    else if !drive.inPitLane && !drive.wrongWay && run.mapCars.contains(where: { $0.obstructs(drive.pose,on:drive.lap.track) }) { LocalCaution() }
                    else if drive.invalidNoticeRemaining > 0 { InvalidationBanner(remaining:drive.invalidNoticeRemaining) }
                    else { LastLapReadout(drive:drive,trial:run.timing) }
                    if let zone = drive.pitSpeedZone { PitLimitBadge(zone:zone).modifier(Plate()) }
                    else if drive.wrongWay {
                        Label("Wrong way",systemImage:"arrow.uturn.backward").foregroundStyle(.orange).modifier(Plate())
                    }
                }
            }
        }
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

private struct TimingTower: View {
    let race: SprintRace
    let drive: Drive
    let title: String
    let trial: TimeTrial
    var body: some View {
        let metres = Float(drive.laps)*race.lap.track.length + (race.playerFinish == nil ? drive.distanceRun : 0)
        let rows = race.tower(playerDistance:metres,playerRetired:drive.retired)
        return VStack(spacing:2) {
            HStack {
                Text("P\(rows.first { $0.id == 27 }?.rank ?? 1) / \(race.entrants.count+1)").foregroundStyle(Color.acid)
                Spacer()
                Text(title.isEmpty ? "Interval" : title).lineLimit(1).foregroundStyle(Color.muted)
            }.font(.raceHeading(14))
            ForEach(rows) { row in
                HStack(spacing:6) {
                    Text(String(row.rank)).frame(width:24,height:21)
                        .background(row.id == 27 ? Color.black.opacity(0.12) : Color.white.opacity(0.10),in:RacePlate())
                    Text(row.name).font(.raceHeading(15)).truncationMode(.tail)
                    Spacer(minLength:2)
                    Text(row.interval).monospacedDigit().layoutPriority(1).padding(.trailing,7).foregroundStyle(row.id == 27 ? Color.base : row.retired ? Color.racingOrange : Color.white)
                }.font(.raceTiming(15)).frame(height:21)
                    .foregroundStyle(row.id == 27 ? Color.base : .white)
                    .background(row.id == 27 ? Color.acid : Color.white.opacity(0.05),in:RacePlate())
            }
            if let best = trial.records.fastest.first {
                HStack { Text("Best"); Spacer(); Text(clockText(best.time)) }
                    .foregroundStyle(SplitColour.purple.tint).font(.raceTiming(14))
            }
        }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth:184).modifier(TimingPlate())
    }
}
