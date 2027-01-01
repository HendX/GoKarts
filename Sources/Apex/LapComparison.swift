import SwiftUI
import RacingCore

struct InvalidLapFlag: View {
    var body: some View {
        Canvas { ctx,size in
            let flag = CGRect(x:1,y:1,width:size.width-2,height:size.height-2)
            ctx.fill(Path(flag),with:.color(.white))
            var black = Path()
            black.move(to:CGPoint(x:flag.maxX,y:flag.minY))
            black.addLine(to:CGPoint(x:flag.maxX,y:flag.maxY))
            black.addLine(to:CGPoint(x:flag.minX,y:flag.maxY))
            black.closeSubpath()
            ctx.fill(black,with:.color(.black))
            ctx.stroke(Path(flag),with:.color(.white),lineWidth:1)
        }.frame(width:19,height:14).accessibilityLabel("Invalid lap")
    }
}

struct TimingPlate: ViewModifier {
    func body(content: Content) -> some View {
        content.foregroundStyle(Color.white).padding(.horizontal,16).padding(.vertical,9)
            .modifier(InstrumentSurface())
    }
}

struct InvalidationBanner: View {
    let remaining: Float
    var body: some View {
        HStack(spacing:8) {
            InvalidLapFlag()
            Text("Lap Invalidated").font(.headline.bold())
        }.modifier(TimingPlate()).opacity(max(0,min(1,Double(remaining)*4,Double(Drive.noticeDuration-remaining)/0.14)))
    }
}

private struct GhostMark: View {
    var body: some View {
        Path { path in
            path.move(to:CGPoint(x:1,y:17))
            path.addLine(to:CGPoint(x:1,y:8))
            path.addArc(center:CGPoint(x:9,y:8),radius:8,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
            for x in [17,13,9,5,1] {
                path.addLine(to:CGPoint(x:x,y:x % 8 == 1 ? 17 : 14))
            }
            path.closeSubpath()
            for x in [5,10] {
                path.addEllipse(in:CGRect(x:x,y:6,width:3,height:4))
            }
        }.fill(style:FillStyle(eoFill:true)).frame(width:18,height:17)
    }
}

struct LapComparison: View {
    let trial: TimeTrial
    var driver = ""
    var lap: Int?
    var body: some View {
        Grid(alignment:.leading,horizontalSpacing:12,verticalSpacing:3) {
            if let lap {
                GridRow {
                    Text("Lap \(lap)").font(.raceHeading(18))
                        .foregroundStyle(Color.acid).gridCellColumns(2)
                }
            }
            if !driver.isEmpty {
                GridRow {
                    Text(driver).font(.raceHeading(23))
                        .foregroundStyle(Color.acid).gridCellColumns(2)
                }
            }
            GridRow(alignment:.firstTextBaseline) {
                Text("Best").font(.raceHeading(15))
                    .foregroundStyle(SplitColour.purple.tint)
                Text(trial.records.fastest.first.map { clockText($0.time) } ?? "—")
                    .font(.raceTiming(20))
                    .foregroundStyle(.white)
            }
            if !trial.race && trial.pace != .solo {
                GridRow {
                    GhostMark().gridColumnAlignment(.center)
                        .accessibilityLabel("Ghost · "+trial.pace.rawValue)
                    Text(trial.opponent.map { clockText($0.duration) } ?? "—")
                        .font(.raceTiming(20))
                }.foregroundStyle(Color.ice)
            }
        }.font(.system(size:14,weight:.semibold).monospacedDigit()).modifier(TimingPlate())
    }
}

struct CurrentLapTiming: View {
    let drive: Drive
    let trial: TimeTrial
    var finished = false
    var body: some View {
        VStack(alignment:.trailing,spacing:4) {
            Sectors(trial:trial,elapsed:drive.elapsed)
            Rectangle().fill(.white.opacity(0.13)).frame(height:1)
            HStack(spacing:8) {
                if let delta = trial.personalDelta(drive,finished:finished) {
                    PersonalDeltaReadout(seconds:delta)
                        .font(.raceTiming(16,weight:.bold))
                        .help("Time gained or lost against your fastest clean lap at this point on track.")
                }
                if !trial.race && !drive.contactSectors.isEmpty { InvalidLapFlag() }
                Text(clockText(finished ? drive.lastTime ?? drive.elapsed : drive.elapsed))
                    .font(.raceTiming(24))
            }
        }.fixedSize(horizontal:true,vertical:false).modifier(TimingPlate())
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
                .font(.raceTiming(27)).foregroundStyle(colour)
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
        LapRibbon(drive:drive,trial:trial)
    }
}
