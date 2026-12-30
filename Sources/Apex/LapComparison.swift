import SwiftUI
import RacingCore

struct InvalidLapFlag: View {
    var body: some View {
        Canvas { ctx,size in
            let flag = CGRect(x:2,y:1,width:size.width-3,height:size.height*0.71)
            ctx.fill(Path(flag),with:.color(.white))
            var black = Path()
            black.move(to:CGPoint(x:flag.maxX,y:flag.minY))
            black.addLine(to:CGPoint(x:flag.maxX,y:flag.maxY))
            black.addLine(to:CGPoint(x:flag.minX,y:flag.maxY))
            black.closeSubpath()
            ctx.fill(black,with:.color(.black))
            ctx.stroke(Path(flag),with:.color(.white),lineWidth:1)
            ctx.fill(Path(CGRect(x:1,y:1,width:1.5,height:size.height-1)),with:.color(.white))
        }.frame(width:19,height:16).accessibilityLabel("Invalid lap")
    }
}

struct InvalidationBanner: View {
    let remaining: Float
    var body: some View {
        HStack(spacing:8) {
            InvalidLapFlag()
            Text("Lap Invalidated").font(.headline.bold())
        }.modifier(Plate()).opacity(min(1,Double(remaining)*4))
    }
}

struct LapComparison: View {
    let drive: Drive
    let trial: TimeTrial
    var driver = ""
    var body: some View {
        Grid(alignment:.leading,horizontalSpacing:12,verticalSpacing:3) {
            GridRow {
                HStack(spacing:6) {
                    if !driver.isEmpty { Text(driver).font(.system(size:23,weight:.black).width(.condensed).italic()).foregroundStyle(Color.acid) }
                    if !trial.race && !drive.contactSectors.isEmpty { InvalidLapFlag() }
                }

            }
            GridRow {
                Text("BEST")
                Text(trial.records.fastest.first.map { clockText($0.time) } ?? "—")
            }.foregroundStyle(SplitColour.purple.tint)
            if !trial.race && trial.pace != .solo {
                GridRow {
                    Text(trial.pace == .solo ? "Ghost" : "Ghost · "+trial.pace.rawValue)
                    Text(trial.opponent.map { clockText($0.duration) } ?? (trial.pace == .solo ? "Off" : "Awaiting lap"))
                }.foregroundStyle(Color.ice)
            }
        }.font(.system(size:14,weight:.semibold).monospacedDigit()).modifier(Plate())
    }
}

struct CurrentLapTiming: View {
    let drive: Drive
    let trial: TimeTrial
    var finished = false
    var body: some View {
        VStack(alignment:.trailing,spacing:4) {
            Sectors(trial:trial,elapsed:drive.elapsed)
            HStack(alignment:.lastTextBaseline,spacing:8) {
                HStack(alignment:.lastTextBaseline,spacing:4) {
                    Caption("vs PB")
                    PersonalDeltaReadout(seconds:trial.personalDelta(drive,finished:finished))
                        .font(.system(size:16,weight:.bold).monospacedDigit())
                }
                .accessibilityElement(children:.combine)
                .help("Time gained or lost against your fastest clean lap at this point on track.")
                if !trial.race && trial.pace != .solo { Caption("Lap \(drive.laps+1)") }
                Text(clockText(finished ? drive.lastTime ?? drive.elapsed : drive.elapsed))
                    .font(.system(size:24,weight:.heavy).width(.condensed).italic().monospacedDigit())
            }
            if !finished, let split = trial.recentCorner(drive) {
                HStack(spacing:6) {
                    Text(split.turn.code+" exit · vs PB")
                    PersonalDeltaReadout(seconds:split.delta).bold()
                }.font(.subheadline.monospacedDigit()).accessibilityElement(children:.combine)
                    .help("Time gained or lost between this corner’s entry and exit.")
            }
        }.modifier(Plate())
    }
}

struct LapHighlights: View {
    let records: LapRecords
    let last: Float?
    let valid: Bool

    private func time(_ label:String,_ value:Float?,_ colour:Color) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(label).font(.subheadline.bold().italic()).foregroundStyle(Color.racingCream)
            Text(value.map(clockText) ?? "—")
                .font(.system(size:27,weight:.black,design:.rounded)).foregroundStyle(colour)
                .lineLimit(1).minimumScaleFactor(0.72)
        }.frame(maxWidth:.infinity,alignment:.leading).accessibilityElement(children:.combine)
    }

    var body: some View {
        let invalid = last != nil && !valid
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:14) {
                time("Personal best",records.fastest.first?.time,.mint)
                time(invalid ? "Last lap · Invalid" : "Last lap",last,invalid ? .racingOrange : .white)
            }
            if records.sectorBests.contains(where:{ $0 != nil }) {
                Divider()
                Text("Best sectors").font(.subheadline.bold().italic()).foregroundStyle(Color.racingCream)
                HStack(spacing:10) {
                    ForEach(0..<3,id:\.self) { i in
                        HStack(spacing:6) {
                            Text("S"+String(i+1)).font(.caption.bold()).foregroundStyle(Color.muted)
                            Text(records.sectorBests[i].map { String(format:"%.3f",$0) } ?? "—")
                                .font(.headline.bold())
                        }.frame(maxWidth:.infinity,alignment:.leading).accessibilityElement(children:.combine)
                    }
                }
            } else {
                Text("Finish a clean lap to set a personal best.").foregroundStyle(Color.muted)
            }
        }.monospacedDigit().padding(16).frame(minWidth:330,maxWidth:460,alignment:.leading)
            .background(Color.glass,in:RoundedRectangle(cornerRadius:12))
    }
}

struct LastLapReadout: View {
    let drive: Drive
    let trial: TimeTrial
    var body: some View {
        if let last = drive.lastTime, drive.elapsed < 4 {
            HStack(spacing:8) {
                Text("Last lap")
                Text(clockText(last)).bold().monospacedDigit()
                if !trial.race && !drive.lastWasClean { InvalidLapFlag() }
            }.modifier(Plate()).opacity(min(1,Double(4-drive.elapsed)*3))
        }
    }
}
