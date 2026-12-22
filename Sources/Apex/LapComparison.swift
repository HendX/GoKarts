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
    var driver = "You"
    var body: some View {
        Grid(alignment:.leading,horizontalSpacing:12,verticalSpacing:3) {
            GridRow {
                HStack(spacing:6) {
                    Text(driver).bold()
                    if !trial.race && !drive.contactSectors.isEmpty { InvalidLapFlag() }
                }
                Text(clockText(drive.elapsed)).foregroundStyle(.white)
            }
            GridRow {
                Text("Best lap")
                Text(trial.records.fastest.first.map { clockText($0.time) } ?? "—")
            }.foregroundStyle(SplitColour.purple.tint)
            if !trial.race {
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
                if !trial.race { Caption("Lap \(drive.laps+1)") }
                Text(clockText(finished ? drive.lastTime ?? drive.elapsed : drive.elapsed))
                    .font(.system(size:20,weight:.bold,design:.rounded).monospacedDigit())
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

struct CleanLapTable: View {
    let records: LapRecords
    private func split(_ seconds: Float) -> String { String(format:"%.3f",seconds) }
    private func matches(_ a: Float,_ b: Float) -> Bool { (a*1000).rounded() == (b*1000).rounded() }
    var body: some View {
        if let ideal = records.theoreticalCleanLap {
            Grid(alignment:.trailing,horizontalSpacing:10,verticalSpacing:5) {
                GridRow {
                    Text("Rank").gridColumnAlignment(.leading)
                    ForEach(1...3,id:\.self) { Text("S\($0)").frame(maxWidth:.infinity,alignment:.trailing) }
                    Text("Lap").frame(maxWidth:.infinity,alignment:.trailing)
                }.foregroundStyle(Color.muted)
                ForEach(Array(records.fastest.enumerated()),id:\.offset) { rank,lap in
                    GridRow {
                        Text(String(rank+1)).foregroundStyle(Color.muted)
                        ForEach(0..<3,id:\.self) { i in
                            Text(split(lap.sectors[i])).foregroundStyle(matches(lap.sectors[i],ideal.sectors[i]) ? SplitColour.purple.tint : Color.white)
                        }
                        Text(clockText(lap.time)).bold()
                            .foregroundStyle(matches(lap.time,records.fastest[0].time) ? SplitColour.purple.tint : Color.white)
                    }
                }
                Divider().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    Text("Theoretical best").font(.caption.bold()).fixedSize()
                    ForEach(0..<3,id:\.self) { i in Text(split(ideal.sectors[i])) }
                    Text(clockText(ideal.time)).bold()
                }.foregroundStyle(SplitColour.purple.tint)
            }.font(.system(size:14,weight:.medium).monospacedDigit())
        }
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
