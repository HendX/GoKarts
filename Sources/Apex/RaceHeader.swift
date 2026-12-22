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
    var paused = false

    var body: some View {
        HStack(alignment:.top,spacing:6) {
            LapComparison(drive:drive,trial:trial,driver:"P\(position)/\(fieldSize)  \(driver)")
                .frame(maxWidth:.infinity,alignment:.leading)
            VStack(spacing:4) {
                if let lit = race.startLights { StartLights(lit:lit) }
                else { progress }
                if paused { Text("Paused").modifier(Plate()) }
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
        Text(value).font(.system(size:30,weight:.heavy,design:.rounded).monospacedDigit())
            .lineLimit(1).foregroundStyle(Color.acid)
    }
}

struct StartLights: View {
    let lit: Int
    var handover = false
    var body: some View {
        HStack(spacing:9) {
            ForEach(0..<SprintRace.lampCount,id:\.self) { index in
                let on = index < lit
                Circle().fill(RadialGradient(colors:on
                    ? [Color(red:1,green:0.31,blue:0.17),Color.red,Color(red:0.70,green:0.025,blue:0.02)]
                    : [Color(white:0.18),Color(white:0.13),Color(white:0.085)],
                    center:.center,startRadius:0,endRadius:17))
                    .frame(width:34,height:34)
                    .overlay(Circle().strokeBorder(.white.opacity(on ? 0.38 : 0.15),lineWidth:1))
                    .shadow(color:on ? .red.opacity(0.54) : .clear,radius:4)
            }
            if handover {
                Text(lit == 0 ? "You drive" : "Control in "+String(lit))
                    .font(.headline.monospacedDigit()).foregroundStyle(.white)
            }
        }.padding(.horizontal,12).padding(.vertical,10)
            .background(Color(white:0.05),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.white.opacity(0.18)))
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(handover ? (lit == 0 ? "You have control" : "Control in "+String(lit)) : lit == 0 ? "Lights out. Race started." : "\(lit) of \(SprintRace.lampCount) red start lights")
    }
}
