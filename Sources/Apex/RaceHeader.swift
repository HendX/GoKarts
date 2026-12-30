import SwiftUI
import RacingCore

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

    var body: some View {
        HStack(alignment:.top,spacing:6) {
            LapComparison(drive:drive,trial:trial,driver:qualifying ? "Q  "+(drive.best.map(clockText) ?? "No time") : "P\(position) / \(fieldSize)"+(driver.isEmpty ? "" : "  "+driver))
                .frame(maxWidth:.infinity,alignment:.leading)
            VStack(spacing:4) {
                if let lit = race.startLights { StartLights(lit:lit) }
                else { progress }
                if paused { Text("Paused").modifier(Plate()) }
                else if drive.atReturnBay { GridTransferBadge(drive:drive).modifier(Plate()) }
                else if let zone = drive.pitSpeedZone { PitLimitBadge(zone:zone).modifier(Plate()) }
                else if drive.wrongWay { Label("Wrong way",systemImage:"arrow.uturn.backward").foregroundStyle(.orange).modifier(Plate()) }
                else if drive.damage > 0 && !drive.retired { Text("Damage \(Int(ceil(drive.damage*100)))%").modifier(Plate()) }
            }
            VStack(alignment:.trailing,spacing:4) {
                CurrentLapTiming(drive:drive,trial:trial,finished:finished)
                LastLapReadout(drive:drive,trial:trial)
            }.frame(maxWidth:.infinity,alignment:.trailing)
        }
    }

    private var progress: some View {
        let state = RaceProgress(format:race.format,elapsed:race.time,
                                 completed:drive.laps,finished:finished,retired:drive.retired)
        return VStack(spacing:1) {
            switch state {
            case .laps(let lap,let total):
                Caption(lap == total ? "Final lap" : "Lap")
                reading("\(lap) / \(total)")
            case .timed(let seconds,let lap):
                Caption("Time remaining")
                reading(String(format:"%d:%02d",seconds/60,seconds%60))
                Text("LAP \(lap)").font(.system(size:14,weight:.bold).monospacedDigit())
            case .finishThisLap(let lap):
                Caption("Lap \(lap)")
                reading("Final lap")
            case .finished: reading("Finished")
            case .retired: reading("DNF")
            }
        }.frame(minWidth:116).modifier(Plate()).accessibilityElement(children:.combine)
    }

    private func reading(_ value: String) -> some View {
        Text(value).font(.system(size:30,weight:.black).width(.condensed).italic().monospacedDigit())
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
