import SwiftUI
import RacingCore

extension FormulaLab {
    var refPoint: FormulaPoint {
        instructor.points.first { $0.pose.station >= run.position } ?? instructor.points.last!
    }
}

struct ExperimentTable: View {
    let lab: FormulaLab
    let player: Bool
    private func delta(_ a: FormulaGate?, _ b: FormulaGate?) -> String {
        guard let a, let b else { return "—" }
        return String(format:"%+.3f",a.time-b.time)
    }
    private func row(_ r: FormulaResult) -> some View {
        let ref = lab.instructor.result, base = r.strategy == .reference
        return HStack(spacing:4) {
            if r.strategy == .player {
                Text("Your run").frame(width:118,alignment:.leading)
            } else {
                Button { lab.start(r.strategy) } label: {
                    Label(r.strategy.rawValue,systemImage:"play.circle.fill")
                        .frame(width:118,alignment:.leading).contentShape(Rectangle())
                }
            }
            Group {
                Text(r.brake.map { "\(Int((lab.plan.turnIn-$0).rounded())) m" } ?? "—")
                Text(base ? r.exit.map { String(format:"%.3f",$0.time) } ?? "—" : delta(r.exit,ref.exit))
                Text(r.finish.map { "+\(Int($0.gained))" } ?? "—")
                Text(r.finish.map { "−\(Int($0.used))" } ?? "—")
                Text(r.finish.map { "\(Int($0.stored/40))%" } ?? "—")
                Text(!r.clean ? "Invalid" : base ? String(format:"%.3f",r.time) : delta(r.finish,ref.finish))
                    .foregroundStyle(!r.clean ? Color.stop : base ? Color.ice : r.time < ref.time ? Color.acid : .orange)
            }.frame(maxWidth:.infinity,alignment:.trailing)
        }.foregroundStyle(r.strategy == .player ? Color.acid : base ? Color.ice : .white).frame(height:21)
    }
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack(spacing:4) {
                Text("WATCH DEMO").frame(width:118,alignment:.leading)
                ForEach(["BRAKE","EXIT Δ","IN · kJ","OUT · kJ","LEFT","END Δ"],id:\.self) {
                    Text($0).frame(maxWidth:.infinity,alignment:.trailing)
                }
            }.font(.system(size:10,weight:.bold)).foregroundStyle(Color.muted)
            Divider()
            ForEach(lab.reference,id:\.strategy) { row($0) }
            if player && !lab.run.isDemo { row(lab.run.result) }
            Text("Simulated  ·  Brake distance to turn-in  ·  Δ seconds vs instructor  ·  Finish 250 m after exit")
                .font(.system(size:11)).foregroundStyle(Color.muted)
        }.monospacedDigit().font(.system(size:12,weight:.semibold)).padding(14).background(Color.panel,in:RoundedRectangle(cornerRadius:10))
    }
}

struct FormulaReview: View {
    let s: Session
    @Bindable var lab: FormulaLab
    @State private var cursor: Float = 0.46
    var body: some View {
        let r = lab.run.result
        VStack(spacing:15) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Caption(lab.setup.shape.name+"   /   "+lab.setup.task.title+"   /   Setup "+lab.slot)
                    Text(lab.run.isDemo ? r.strategy.rawValue : r.clean ? "Clean run" : "Invalid run").font(.title.bold().italic())
                }
                Spacer()
                stat("Minimum","\(r.minSpeed) km/h")
                stat("At exit",r.exit.map { "\($0.speed) km/h" } ?? "—")
                stat("Finish",r.finish.map { clockText($0.time) } ?? "—")
                stat("Best clean",lab.best(s.source == .keyboard).map(clockText) ?? "—")
            }
            HStack(alignment:.top,spacing:20) {
                VStack(spacing:12) {
                    FormulaGraph(lab:lab,cursor:$cursor)
                    ExperimentTable(lab:lab,player:true)
                }
                VStack(alignment:.leading,spacing:12) {
                    Label("Coach",systemImage:"waveform").bold().foregroundStyle(Color.acid)
                    Text(lab.feedback).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                    Divider()
                    if let z = lab.imported {
                        Caption("Xbox   /   similar bend")
                        Text("Minimum   \(z.low.speed) km/h")
                        Text("Brake to minimum   \(Int(z.low.distance-z.start.distance)) m")
                    }
                    Caption("Recent attempts")
                    if lab.trials.isEmpty { Text("Instructor runs are untimed for your record.").foregroundStyle(Color.muted) }
                    ForEach(Array(lab.trials.indices.suffix(lab.imported == nil ? 5 : 2).reversed()),id:\.self) { i in
                        let item = lab.trials[i]
                        HStack {
                            Text("#\(i+1)")
                            Spacer()
                            Text(item.brake.map { "\(Int((lab.plan.turnIn-$0).rounded())) m" } ?? "—")
                            Spacer()
                            Text(item.clean ? clockText(item.time) : "Invalid").foregroundStyle(item.clean ? Color.acid : Color.stop)
                        }.monospacedDigit()
                    }
                    Spacer()
                    if lab.countdown > 0 {
                        Button { s.pause() } label: { Label("Stop repeat   ·   \(Int(ceil(lab.countdown)))",systemImage:"pause.fill").labButton(false) }
                    }
                    Button { s.labKey(15) } label: { Label(lab.run.isDemo ? "Your turn   ·   R" : "Drive again   ·   R",systemImage:"arrow.clockwise").labButton() }
                }.padding(18).frame(width:259,alignment:.leading).background(Color.panel,in:RoundedRectangle(cornerRadius:12))
            }
        }.padding(22)
    }
    func stat(_ name: String,_ value: String) -> some View {
        VStack(alignment:.leading,spacing:5) { Caption(name); Text(value).font(.headline.monospacedDigit()) }.frame(width:118)
    }
}

private struct FormulaGraph: View {
    let lab: FormulaLab
    @Binding var cursor: Float
    var body: some View {
        let plan = lab.plan, s = lerp(plan.start,plan.finish,cursor)
        let a = lab.run.points, b = lab.instructor.points
        let p = a.first { $0.pose.station >= s }, q = b.first { $0.pose.station >= s }
        VStack(alignment:.leading,spacing:10) {
            HStack {
                HStack(spacing:2) {
                    ForEach([false,true],id:\.self) { tyres in
                        Button { lab.showTyres = tyres } label: {
                            Text(tyres ? "Tyres" : "Inputs").bold().padding(.horizontal,11).frame(height:25)
                                .background(tyres == lab.showTyres ? Color.dim : .clear,in:Capsule())
                                .foregroundStyle(tyres == lab.showTyres ? Color.white : Color.muted)
                        }
                    }
                }
                Spacer()
                Text("\(Int(s-plan.start)) m")
                Text(lab.run.isDemo ? lab.run.result.strategy.rawValue : "You").foregroundStyle(Color.acid)
                Text("Instructor").foregroundStyle(Color.ice)
            }
            if lab.showTyres {
                band("Front %",a,b,p,q,100) { $0.front.usage*100 }
                band("Rear %",a,b,p,q,100) { $0.rear.usage*100 }
                band("Load %",a,b,p,q,100) { $0.front.load*100 }
                band("Slip °",a,b,p,q,15) { min(15,abs($0.sideslip)*180 / .pi) }
                Text("100% uses all grip on that axle. Load is the front weight share. Body slip tops out at 15° on this chart.")
                    .font(.caption).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
            } else {
                band("Speed",a,b,p,q,350) { Float($0.pose.kmh) }
                band("Brake %",a,b,p,q,100) { $0.pose.input.brake*100 }
                band("Gas %",a,b,p,q,100) { $0.pose.input.gas*100 }
                band("Charge %",a,b,p,q,100) { $0.stored/40 }
            }
            Slider(value:$cursor,in:0...1).onChange(of:cursor) { _,_ in lab.countdown = 0 }.accessibilityLabel("Compare at track position")
        }.padding(14).background(Color.panel,in:RoundedRectangle(cornerRadius:10))
    }
    func band(_ title:String,_ a:[FormulaPoint],_ b:[FormulaPoint],_ p:FormulaPoint?,_ q:FormulaPoint?,_ scale:Float,
              _ value:@escaping (FormulaPoint)->Float) -> some View {
        let plan = lab.plan
        return HStack {
            VStack(alignment:.leading) {
                Text(title).foregroundStyle(Color.muted)
                HStack {
                    Text(p.map { String(Int(value($0))) } ?? "—").foregroundStyle(Color.acid)
                    Text(q.map { String(Int(value($0))) } ?? "—").foregroundStyle(Color.ice)
                }
            }.font(.caption.bold().monospacedDigit()).frame(width:64,alignment:.leading)
            Canvas { ctx,size in
                func x(_ s: Float) -> CGFloat { size.width*CGFloat((s-plan.start)/(plan.finish-plan.start)) }
                for d in [plan.brake,plan.turnIn,plan.exit] {
                    ctx.fill(Path(CGRect(x:x(d),y:0,width:1,height:size.height)),with:.color(.dim))
                }
                for (points,color) in [(a,Color.acid),(b,Color.ice)] {
                    var path = Path()
                    for (i,item) in points.enumerated() {
                        let point = CGPoint(x:x(item.pose.station),y:size.height*(1-CGFloat(value(item)/scale)))
                        if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
                    }
                    ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:1.7,dash:color == .ice ? [4,4] : []))
                }
                ctx.fill(Path(CGRect(x:size.width*CGFloat(cursor),y:0,width:1,height:size.height)),with:.color(.white))
            }.background(Color.base).overlay {
                GeometryReader { g in
                    Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { drag in
                        lab.countdown = 0
                        cursor = clamp(Float(drag.location.x/max(1,g.size.width)))
                    })
                }
            }
        }
    }
}
