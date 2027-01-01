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
    let trial: TimeTrial
    let last: Float?
    let valid: Bool

    private func time(_ label:String,_ value:Float,_ colour:Color) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(label).font(.raceHeading(15)).foregroundStyle(Color.racingCream)
            Text(clockText(value)).font(.raceTiming(23)).foregroundStyle(colour)
        }.lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth:.infinity,alignment:.leading)
            .accessibilityElement(children:.combine)
    }

    var body: some View {
        let records = trial.records
        let best = records.fastest.first?.time
        let session = trial.sessionBests.fastest.first?.time
        if best != nil || session != nil || last != nil || records.combinedSectors != nil {
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    if let best { time(session == best ? "Session & personal best" : "Personal best",best,.mint) }
                    if let session, session != best { time("Session best",session,.white) }
                }
                if let last {
                    HStack {
                        time(valid ? "Last lap" : "Invalid lap",last,valid ? .white : .racingOrange)
                        if valid, let best, last != best {
                            Text(String(format:"%+.3f vs PB",last-best)).font(.raceTiming(17))
                                .foregroundStyle(last <= best ? Color.mint : Color.racingCream)
                        }
                    }
                }
                if let ideal = records.combinedSectors {
                    Divider()
                    HStack {
                        time("Ideal lap",ideal,.acid)
                        ForEach(0..<3,id:\.self) { i in
                            if let split = records.sectorBests[i] {
                                VStack {
                                    Text("S"+String(i+1)).font(.raceHeading(13)).foregroundStyle(Color.muted)
                                    Text(String(format:"%.3f",split)).font(.raceTiming(16))
                                }.lineLimit(1).minimumScaleFactor(0.65)
                            }
                        }
                    }
                }
                if trial.recentLaps.count > 1 {
                    Divider()
                    HStack {
                        ForEach(trial.recentLaps.dropLast(),id:\.number) { lap in
                            VStack(alignment:.leading) {
                                Text("Lap "+String(lap.number)).font(.raceHeading(13))
                                Text(lap.clean ? clockText(lap.timing.time) : "Invalid")
                                    .font(.raceTiming(16)).foregroundStyle(lap.clean ? Color.white : Color.racingOrange)
                            }.frame(maxWidth:.infinity,alignment:.leading).lineLimit(1).minimumScaleFactor(0.65)
                        }
                    }
                }
            }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal,26).padding(.vertical,19).frame(maxWidth:460,alignment:.leading)
                // A taller personal-best table must not shear through S3 or the first label.
                .background(Color.glass,in:RacePlate(maximumCut:18))
        }
    }
}

struct LastLapReadout: View {
    let drive: Drive
    let trial: TimeTrial
    var body: some View {
        LapRibbon(drive:drive,trial:trial)
    }
}
