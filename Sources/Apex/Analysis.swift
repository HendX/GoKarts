import SwiftUI
import RacingCore

struct Transport: View {
    let s: Session
    var body: some View {
        HStack(spacing:s.driving ? 10 : 14) {
            if !s.driving {
                ToolButton(icon:"backward.end.fill",tip:"Previous corner") {
                    s.jump(s.track.corners[s.track.indexForTurn(s.corner.number-2)])
                }
            }
            Button { s.playPause() } label: {
                Image(systemName:s.playing ? "pause.fill" : "play.fill")
                    .font(.system(size:16,weight:.bold)).foregroundStyle(Color.base)
                    .frame(width:40,height:40).background(Color.acid,in:Circle())
            }.help(s.playing ? "Pause (Space)" : "Play (Space)")
            if s.driving {
                ToolButton(icon:"arrow.counterclockwise",tip:"Restart session (R)") { s.reset() }
                if s.source == .keyboard { Text("W  Gas   S  Brake   A/D  Steer").font(.callout) }
                else { Caption(s.source.rawValue) }
                Spacer()
                DrillButton(s:s,turn:s.corner,compact:true)
                Sectors(trial:s.trial,elapsed:s.drive.elapsed)
                Spacer()
                Caption("Last lap")
                Text(s.drive.lastTime.map(clockText) ?? "–:––.–––").monospacedDigit()
                Caption("Best")
                Text(s.trial.best.map { clockText($0.duration) } ?? "–:––.–––")
                    .foregroundStyle(Color.acid).monospacedDigit()
                Button { s.showData.toggle() } label: {
                    Label("Data",systemImage:"chart.xyaxis.line").foregroundStyle(s.showData ? Color.acid : .white)
                        .padding(9).background(Color.dim,in:RoundedRectangle(cornerRadius:8))
                }.fixedSize().help("Track coach and telemetry")
            } else {
                ToolButton(icon:"forward.end.fill",tip:"Next corner") {
                    s.jump(s.track.corners[s.track.indexForTurn(s.corner.number)])
                }
                DrillButton(s:s,turn:s.corner,compact:true)
                Text(clockText(s.clock)).monospacedDigit()
                GeometryReader { geo in
                    let w = geo.size.width, t = s.track
                    let u = CGFloat(s.pose.station/t.length)
                    ZStack(alignment:.leading) {
                        Capsule().fill(Color.dim).frame(height:4)
                        Capsule().fill(Color.acid).frame(width:w*u,height:4)
                        ForEach(t.corners,id:\.number) { c in
                            Rectangle().fill(Color.white.opacity(0.65)).frame(width:2,height:10)
                                .offset(x:w*CGFloat(c.apex/t.length))
                        }
                        Circle().fill(Color.acid).frame(width:12,height:12).offset(x:w*u-6)
                    }.frame(maxHeight:.infinity).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { e in
                        s.seek(clamp(Float(e.location.x/w))*max(0,t.length-0.001))
                    })
                }.frame(height:32).help("Drag by distance or use ← / → to step one metre")
                Text(clockText(s.course.lap.duration)).foregroundStyle(Color.muted).monospacedDigit()
                ToolButton(icon:"repeat.1",tip:"Repeat this corner",active:s.repeatCorner != nil) { s.loop() }
                ChoiceMenu {
                    ForEach([Float(0.25),0.5,1,1.5,2],id:\.self) { r in
                        Button(String(format:"%g×",r)) { s.rate = r }
                    }
                } label: {
                    HStack { Text(String(format:"%g×",s.rate)); Image(systemName:"chevron.down").font(.caption2) }
                        .frame(width:66,height:31).background(Color.dim,in:RoundedRectangle(cornerRadius:8))
                }.fixedSize()
            }
        }.padding(.horizontal,24).frame(height:66).background(Color.panel)
    }
}

struct Coach: View {
    @Bindable var s: Session
    var body: some View {
        let c = s.corner
        VStack(alignment:.leading,spacing:11) {
            HStack(spacing:7) {
                Image(systemName:"waveform").foregroundStyle(Color.acid)
                Caption("Track coach")
                Spacer()
                Text(s.pose.phase.uppercased()).font(.system(size:10,weight:.bold)).tracking(1.1)
                    .foregroundStyle(s.pose.phase == "Brake" ? Color.stop : s.pose.phase == "Coast" ? .coast : .acid)
            }
            HStack(spacing:9) {
                Text(c.code).font(.system(size:18,weight:.heavy,design:.rounded).italic()).foregroundStyle(Color.acid)
                if s.driving { title(c) }
                else {
                    ChoiceMenu {
                        ForEach(s.track.corners,id:\.number) { turn in
                            Button("\(turn.code)   \(turn.name)  ·  \(turn.direction)") { s.jump(turn) }
                        }
                    } label: {
                        HStack(spacing:9) { title(c); Image(systemName:"chevron.down").font(.caption.bold()) }
                    }.fixedSize()
                }
                Spacer()
                Image(systemName:c.sign>0 ? "arrow.turn.up.left" : "arrow.turn.up.right")
                Text("\(Int(c.radius)) m").foregroundStyle(Color.muted)
            }
            Text(s.advice).font(.system(size:14)).lineSpacing(3).foregroundStyle(Color.white.opacity(0.84))
                .fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
            if s.compare {
                let a = s.course.lap.pose(at:c.apex), b = s.course.reference.pose(at:c.apex)
                HStack(spacing:7) {
                    Caption("Mid-corner")
                    Text("\(SpeedDisplay.current.reading(a.speed))").foregroundStyle(Color.acid)
                    Text("vs").foregroundStyle(Color.muted)
                    Text("\(SpeedDisplay.current.label(b.speed))").foregroundStyle(Color.ice)
                    Spacer()
                    Button { s.pause(); s.studying = true } label: {
                        Label("Study",systemImage:"book").font(.callout.bold()).foregroundStyle(Color.acid)
                    }.popover(isPresented:$s.studying) { Lesson(s:s) }
                }.monospacedDigit()
            } else { Caption(s.vehicle.category+"  ·  "+s.track.venue.label) }
        }
    }
    func title(_ c: Corner) -> some View {
        Text(c.name).font(.system(size:22,weight:.bold))
    }
}

struct Telemetry: View {
    let s: Session
    var body: some View {
        let lap = s.course.lap, ref = s.course.reference, track = s.track
        let pos = s.pose.station, ch = s.channel, compare = s.compare, manual = s.driving
        let focus = s.corner
        let span: Float = !track.venue.isIndoor ? 120 : 70
        let origin = pos-span*0.46
        let recorded = manual ? s.trace : []
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:13) {
                Caption("Telemetry")
                legend(manual ? "You" : s.vehicle.rawValue,s.pose,.acid)
                if manual { legend("Demo",lap.pose(at:pos),.white) }
                if compare { legend(s.other.rawValue,ref.pose(at:pos),.ice) }
                Spacer(minLength:0)
                HStack(spacing:1) {
                    ForEach(Channel.allCases,id:\.self) { option in
                        Button { s.channel = option } label: {
                            Text(option.rawValue).font(.system(size:12,weight:.semibold))
                                .foregroundStyle(ch == option ? .white : Color.muted)
                                .padding(.horizontal,9).frame(height:25)
                                .background(ch == option ? Color.dim : .clear,in:RoundedRectangle(cornerRadius:6))
                                .contentShape(Rectangle())
                        }
                    }
                }.padding(3).background(Color.panel,in:RoundedRectangle(cornerRadius:9))
            }
            Canvas { ctx, size in
                let w = size.width, h = size.height-21
                let maximum: Float = ch == .speed ? (compare && ref.vehicle == .formula || lap.vehicle == .formula ? 190 : 120)*SpeedDisplay.current.factor/3.6 : 100
                func y(_ v: Float) -> CGFloat { 2+(h-4)*CGFloat(1-v/maximum) }
                for row in 0...4 {
                    let y = CGFloat(row)*h/4
                    var path = Path()
                    path.move(to:.init(x:0,y:y))
                    path.addLine(to:.init(x:w,y:y))
                    ctx.stroke(path,with:.color(.dim),lineWidth:1)
                }
                for i in 0...4 {
                    let x = CGFloat(i)*w/4
                    let distance = wrap(origin+span*Float(i)/4,track.length)
                    let label = Text("\(Int(distance)) m").font(.system(size:10,design:.monospaced)).foregroundColor(.muted)
                    ctx.draw(label,at:.init(x:x,y:h+14),anchor:i == 0 ? .leading : i == 4 ? .trailing : .center)
                }
                let apex = CGFloat(track.delta(origin,focus.apex)/span)*w
                if apex > 0 && apex < w {
                    ctx.fill(Path(CGRect(x:apex-2,y:0,width:4,height:h)),with:.color(.dim))
                }
                func line(_ lap: Lap,_ color: Color, _ dash: [CGFloat]) {
                    var path = Path()
                    for i in 0...300 {
                        let p = lap.pose(at:origin+span*Float(i)/300)
                        let point = CGPoint(x:w*CGFloat(i)/300,y:y(ch.value(p)))
                        if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
                    }
                    ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:2,lineJoin:.round,dash:dash))
                }
                if compare { line(ref,.ice,[5,4]) }
                line(lap,manual ? .white.opacity(0.6) : .acid,[])
                if manual {
                    var trace = Path()
                    for p in recorded.reversed() {
                        let x = CGFloat(track.delta(origin,p.station)/span)*w
                        if x < 0 || x > w { break }
                        let point = CGPoint(x:x,y:y(ch.value(p)))
                        if trace.isEmpty { trace.move(to:point) } else { trace.addLine(to:point) }
                    }
                    ctx.stroke(trace,with:.color(.acid),lineWidth:2)
                }
                let x = w*0.46
                ctx.fill(Path(CGRect(x:x,y:0,width:1,height:h)),with:.color(.white.opacity(0.75)))
                ctx.fill(Path(ellipseIn:CGRect(x:x-4,y:y(ch.value(s.pose))-4,width:8,height:8)),with:.color(.acid))
            }
        }
    }
    func legend(_ title: String,_ p: Pose,_ color: Color) -> some View {
        HStack(spacing:5) {
            Circle().fill(color).frame(width:6,height:6)
            Text(title)
            Text("\(Int(s.channel.value(p).rounded()))").foregroundStyle(color).monospacedDigit()
            Text(s.channel.unit).foregroundStyle(Color.muted)
        }.font(.system(size:12,weight:.semibold)).fixedSize()
    }
}
