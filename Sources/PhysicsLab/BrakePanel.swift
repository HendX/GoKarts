import SwiftUI
import RacingCore

/// The charts and the CSV use the same stored branch, with tick 0 showing
/// the common departure state. A cursor move never runs the simulation.
struct BrakePanel: View {
    let close: () -> Void
    private let chartWidth: CGFloat = 548
    @State private var test: BrakeSweep
    @State private var trace: [Drive]
    @State private var tick = 42
    @State private var cap: Float = 0.8
    @State private var direct = false

    init(close: @escaping () -> Void) {
        self.close = close
        let sweep = BrakeSweep(approach:12)
        _test = State(initialValue:sweep)
        _trace = State(initialValue:sweep.branch(cap:0.8,direct:false))
    }

    private func choose(_ approach: Int, _ pressure: Float, _ pedals: Bool) {
        if approach != test.approach { test = BrakeSweep(approach:approach) }
        cap = pressure
        direct = pedals
        trace = test.branch(cap:pressure,direct:pedals)
    }

    private func firstLock(_ run: [Drive]) -> String {
        guard let i = run.firstIndex(where:{ $0.kartReadout?.rearTread == 0 }) else { return "No lock" }
        return String(format:"%.0f ms",Double(i)*1000/120)
    }

    private func chart(_ title: String, _ unit: String, _ range: ClosedRange<Float>,
                       decimals: Int = 0, _ read: @escaping (Drive) -> Float) -> some View {
        HStack(spacing:16) {
            Text(title).frame(width:126,alignment:.leading)
            Canvas { ctx,size in
                // Keep the axis fixed across pedal changes. Expand only if
                // a future tyre model takes a trace outside the usual range.
                let a = trace.map(read), b = test.reference.map(read)
                let low = min(a.min() ?? 0,b.min() ?? 0,range.lowerBound)
                let high = max(a.max() ?? 0,b.max() ?? 0,range.upperBound)
                let w = size.width, h = size.height-6
                func pt(_ i: Int, _ v: Float) -> CGPoint {
                    let t = (v-low)/(high-low)
                    return CGPoint(x:w*CGFloat(i)/120,y:3+h*(1-CGFloat(t)))
                }
                func line(_ from: CGPoint, _ to: CGPoint, _ color: Color) {
                    var p = Path()
                    p.move(to:from)
                    p.addLine(to:to)
                    ctx.stroke(p,with:.color(color),lineWidth:1)
                }
                for t in stride(from:0,through:120,by:30) {
                    line(pt(t,low),pt(t,high),.white.opacity(0.16))
                }
                line(pt(0,0),pt(120,0),.white.opacity(0.25))
                for (run,tint) in [(b,Color.orange),(a,Color.mint)] {
                    var curve = Path()
                    curve.move(to:pt(0,run[0]))
                    for t in 1...120 { curve.addLine(to:pt(t,run[t])) }
                    ctx.stroke(curve,with:.color(tint),lineWidth:2)
                }
                line(pt(tick,low),pt(tick,high),.white)
                for (run,tint) in [(b,Color.orange),(a,Color.mint)] {
                    let p = pt(tick,run[tick])
                    ctx.fill(Path(ellipseIn:CGRect(x:p.x-3,y:p.y-3,width:6,height:6)),with:.color(tint))
                }
            }.frame(height:54).contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0)
                .onChanged { event in
                    tick = max(0,min(120,Int((event.location.x*120/chartWidth).rounded())))
                }).frame(width:chartWidth)
            VStack(alignment:.trailing,spacing:3) {
                Text(String(format:"%.*f",decimals,read(trace[tick]))+" "+unit).foregroundStyle(.mint)
                Text(String(format:"%.*f",decimals,read(test.reference[tick]))+" "+unit).foregroundStyle(.orange)
            }.monospacedDigit().frame(width:105,alignment:.trailing)
        }.padding(.horizontal,15).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:8))
    }

    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("BRAKE RESPONSE").font(.title2.bold())
                Text("SPRINT   /   14 m SKIDPAD").foregroundStyle(.secondary)
                Spacer()
                Button("Back to live lab",action:close)
            }
            HStack(spacing:18) {
                Picker("Approach",selection:Binding(get:{test.approach},set:{choose($0,cap,direct)})) {
                    ForEach([8,10,12],id:\.self) { Text("\($0) s").tag($0) }
                }.frame(width:144)
                Picker("Pedals",selection:Binding(get:{direct},set:{choose(test.approach,cap,$0)})) {
                    Text("Filtered").tag(false)
                    Text("Direct").tag(true)
                }.frame(width:177)
                Slider(value:Binding(get:{cap},set:{choose(test.approach,$0,direct)}),in:0...1,step:0.01) {
                    Text("Brake cap")
                }
                Text(String(format:"%.0f%%",cap*100)).monospacedDigit().frame(width:43)
            }
            Text("Each run starts at the same speed and steering angle. The reference supplies the steering and throttle inputs for one second.")
                .foregroundStyle(.secondary)
            HStack {
                Text("First rear lock").bold()
                Text("Selected  ·  "+firstLock(trace)).foregroundStyle(.mint)
                Text("100% filtered reference  ·  "+firstLock(test.reference)).foregroundStyle(.orange)
                Spacer()
                Text(String(format:"Entry %.1f km/h",test.initial.pose.speed*3.6)).monospacedDigit()
            }
            if trace.allSatisfy({ $0.kartReadout != nil }) && test.reference.allSatisfy({ $0.kartReadout != nil }) {
                graphs
            } else {
                Text("Rear axle data unavailable for this run.").foregroundStyle(.orange)
            }
        }.font(.system(size:13)).padding(24).background(Color(red:0.065,green:0.08,blue:0.105)).preferredColorScheme(.dark)
    }

    @ViewBuilder private var graphs: some View {
        HStack(spacing:16) {
            Color.clear.frame(width:126,height:1)
            ZStack(alignment:.leading) {
                ForEach(0...4,id:\.self) { i in
                    Text("\(i*250) ms").frame(width:62).offset(x:chartWidth*CGFloat(i)/4-31)
                }
            }.frame(width:chartWidth,alignment:.leading)
            Color.clear.frame(width:105,height:1)
        }.font(.caption.monospacedDigit()).foregroundStyle(.secondary).padding(.horizontal,15)
        chart("Applied brake","%",0...100) { $0.pose.input.brake*100 }
        chart("Kart speed","m/s",0...20,decimals:2) { $0.pose.speed }
        chart("Rear tread","m/s",0...20,decimals:2) { $0.kartReadout!.rearTread }
        chart("Rear load","N",0...1500) { let r = $0.kartReadout!.rearLoad; return r.x+r.y }
        chart("Rear drive / brake","N",-1300...800) { let p = $0.tyreContacts; return p[2].fx+p[3].fx }
        chart("Rear side force","N",-1800...1800) { let p = $0.tyreContacts; return p[2].fy+p[3].fy }
        chart("Sideslip","°",-55...10,decimals:1) { $0.sideslip*180 / .pi }
        HStack(spacing:16) {
            Text("Sample").frame(width:126,alignment:.leading)
            Slider(value:Binding(get:{Double(tick)},set:{tick = Int($0.rounded())}),in:0...120,step:1).frame(width:chartWidth)
            Text(String(format:"%.1f ms",Double(tick)*1000/120)).monospacedDigit().frame(width:105,alignment:.trailing)
        }.padding(.horizontal,15)
    }
}
