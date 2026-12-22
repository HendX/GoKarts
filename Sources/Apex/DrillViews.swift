import SwiftUI
import RacingCore

struct Stars: View {
    let count: Int
    var body: some View {
        HStack(spacing:4) {
            ForEach(0..<3,id:\.self) { i in
                Image(systemName:i < count ? "star.fill" : "star").foregroundStyle(i < count ? Color.acid : .muted)
            }
        }.accessibilityLabel("\(count) of 3 stars")
    }
}

struct DrillButton: View {
    let s: Session
    let turn: Corner
    var compact = false
    var body: some View {
        Button { s.startDrill(turn) } label: {
            Label(compact ? "Practise" : "Drive "+turn.code,systemImage:"steeringwheel")
                .font(.system(size:13,weight:.bold)).padding(.horizontal,14).frame(height:34)
                .foregroundStyle(Color.base).background(Color.acid,in:Capsule()).fixedSize()
        }.help("Start a rolling challenge at this corner")
    }
}

struct DrillBar: View {
    let s: Session
    let run: CornerRun
    var body: some View {
        HStack(spacing:12) {
            Button { s.startLesson(.line,turn:run.turn) } label: { Label("Review lesson",systemImage:"book") }
            Spacer()
            let total = s.book.total(s.course.lap,run.mode)
            Label("\(total) / \(s.track.corners.count*3)   ·   "+run.mode.rawValue,systemImage:"star.fill").foregroundStyle(Color.acid)
            Spacer()
            Button { s.endDrill() } label: { Text("Full lap").foregroundStyle(Color.muted).bold() }
            Button { s.nextDrill(1) } label: {
                Label("Next corner",systemImage:"arrow.right").bold()
                    .padding(.horizontal,13).frame(height:34)
                    .background(Color.acid,in:Capsule()).foregroundStyle(Color.base)
            }
        }.padding(.horizontal,22).frame(height:66).background(Color.panel)
    }
}

struct DrillReview: View {
    let s: Session
    let run: CornerRun
    @State private var fraction: Float = 1
    private var sample: CornerRun.Sample { run.samples[Int((Float(run.samples.count-1)*fraction).rounded())] }
    private var demo: Pose { run.lap.pose(at:run.start+sample.distance) }
    private var newBest: Bool { run.clean && run.time < (s.priorRecord.cleanTime ?? .infinity) }
    var body: some View {
        HStack(spacing:0) {
            VStack(spacing:18) {
                HStack {
                    Caption("Your line")
                    Spacer()
                    Label("You   \(sample.pose.kmh) km/h",systemImage:"circle.fill").foregroundStyle(Color.acid)
                    Label("Demo   \(demo.kmh) km/h",systemImage:"line.diagonal").foregroundStyle(Color.ice)
                }.monospacedDigit()
                map
                PedalComparison(run:run,sample:sample,demo:demo,fraction:$fraction)
                Slider(value:$fraction,in:0...1).accessibilityLabel("Review point")
                Text("Drag to compare both paths at the same point on track.").foregroundStyle(Color.muted)
            }.padding(25).frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(LinearGradient(colors:[.panel,.base],startPoint:.top,endPoint:.bottom))
            VStack(alignment:.leading,spacing:15) {
                HStack {
                    Caption(run.turn.code+"  /  "+run.turn.name)
                    Spacer()
                    Stars(count:run.stars)
                }
                Text(!run.completed ? "Time expired" : newBest ? "New clean best" : run.clean ? "Clean run" : "Wall contact")
                    .font(.system(size:28,weight:.heavy,design:.rounded).italic())
                HStack(spacing:25) {
                    stat("Your time",clockText(run.time),.acid)
                    stat("Replay",run.benchmarkClean ? clockText(run.benchmarkTime) : "—",.ice)
                    stat("Previous best",s.priorRecord.cleanTime.map(clockText) ?? "—",.white)
                }
                Divider()
                goal(0,"Clear the barriers",run.contact ? "Contact" : run.completed ? "Clean" : "Incomplete")
                goal(1,String(format:"Mean line gap ≤ %.2f m",run.lineLimit),String(format:"%.2f m",run.error))
                goal(2,"Exit at \(run.targetSpeed) km/h or more",run.completed ? "\(run.exitSpeed) km/h" : "—")
                VStack(alignment:.leading,spacing:8) {
                    Label("Next attempt",systemImage:"flag.checkered").foregroundStyle(Color.acid).bold()
                    Text(run.feedback).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                }.padding(15).frame(maxWidth:.infinity,alignment:.leading).background(Color.panel,in:RoundedRectangle(cornerRadius:12))
                Spacer(minLength:0)
                Text(run.benchmarkClean ? "Replay uses the demo pedals in Drive. Records are separate for each control mode." : "No clean reference time for this vehicle on this corner.")
                    .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                Button { s.retryDrive() } label: {
                    Label("Try again   ·   R",systemImage:"arrow.counterclockwise")
                        .font(.headline).foregroundStyle(Color.base).frame(maxWidth:.infinity).frame(height:40)
                        .background(Color.acid,in:RoundedRectangle(cornerRadius:10))
                }
            }.padding(24).frame(width:429)
        }
    }
    func stat(_ title:String,_ text:String,_ color:Color) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Caption(title)
            Text(text).foregroundStyle(color).font(.system(size:17,weight:.bold,design:.rounded)).monospacedDigit()
        }
    }
    func goal(_ index:Int,_ name:String,_ value:String) -> some View {
        HStack {
            Image(systemName:run.goals[index] ? "star.fill" : "star").foregroundStyle(run.goals[index] ? Color.acid : .muted)
            Text(name)
            Spacer()
            Text(value).bold().monospacedDigit()
        }
    }
    var map: some View {
        Canvas { ctx,size in
            let chart = CornerChart(run.lap.track,run.turn,start:run.start,end:run.start+run.length,size:size)
            chart.road(&ctx,size)
            var goal = Path(), actual = Path()
            goal.addLines(chart.positions.map { chart.xy(run.lap.pose(at:$0).point) })
            actual.addLines(run.samples.map { chart.xy($0.pose.point) })
            ctx.stroke(actual,with:.color(Color.acid.opacity(0.16)),lineWidth:10)
            ctx.stroke(actual,with:.color(.acid),lineWidth:3)
            ctx.stroke(goal,with:.color(.ice),style:StrokeStyle(lineWidth:3,dash:[6,6]))
            if let hit = run.samples.first(where:{ $0.contact }) { chart.cursor(&ctx,hit.pose.point,.stop,radius:8) }
            chart.cursor(&ctx,demo.point,.ice,radius:9)
            chart.cursor(&ctx,sample.pose.point,.acid,radius:5)
        }
    }
}

private struct PedalComparison: View {
    let run: CornerRun
    let sample: CornerRun.Sample
    let demo: Pose
    @Binding var fraction: Float
    private func color(_ input: Controls) -> Color {
        input.brake > 0.03 ? .stop : input.gas > 0.08 ? .acid : .orange
    }
    private func pedal(_ p: Pose) -> String {
        if p.input.brake > 0.03 { return "Brake \(Int((p.input.brake*100).rounded()))%" }
        if p.input.gas > 0.08 { return "Gas \(Int((p.input.gas*100).rounded()))%" }
        return "Lift"
    }
    var body: some View {
        VStack(spacing:9) {
            HStack {
                Text("You").foregroundStyle(Color.acid)
                Text(pedal(sample.pose))
                Spacer()
                Text(String(format:"%.1f m",sample.distance)).monospacedDigit()
                Spacer()
                Text("Demo").foregroundStyle(Color.ice)
                Text(pedal(demo))
            }.font(.callout.bold())
            Canvas { ctx,size in
                func x(_ s: Float) -> CGFloat { size.width*CGFloat(s/run.length) }
                func band(_ a: Float,_ b: Float,_ input: Controls,_ y: CGFloat) {
                    let rect = CGRect(x:x(a),y:y,width:max(0,x(b)-x(a))+0.3,height:11)
                    let intensity = 0.58+0.42*Double(max(input.gas,input.brake))
                    ctx.fill(Path(rect),with:.color(color(input).opacity(intensity)))
                }
                for i in 1..<run.samples.count {
                    let a = run.samples[i-1], b = run.samples[i]
                    band(a.distance,b.distance,a.pose.input,6)
                }
                for i in 0..<240 {
                    let d = run.length*Float(i)/240
                    band(d,d+run.length/240,run.lap.pose(at:run.start+d).input,23)
                }
                let cursor = Path(CGRect(x:x(sample.distance)-1,y:0,width:2,height:40))
                ctx.stroke(cursor,with:.color(.base),lineWidth:3)
                ctx.fill(cursor,with:.color(.white))
            }.frame(height:40)
                .overlay {
                    GeometryReader { g in
                        Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { drag in
                            let d = Float(drag.location.x/g.size.width)*run.length
                            let index = run.samples.firstIndex { $0.distance >= d } ?? run.samples.count-1
                            fraction = Float(index)/Float(max(1,run.samples.count-1))
                        })
                    }
                }
            HStack(spacing:12) {
                Caption("You ↑   Demo ↓")
                Spacer()
                ForEach(["Gas","Lift","Brake"],id:\.self) { name in
                    HStack(spacing:5) {
                        Circle().fill(name == "Gas" ? Color.acid : name == "Lift" ? .orange : .stop).frame(width:7,height:7)
                        Text(name)
                    }
                }
            }.font(.caption)
        }
    }
}
