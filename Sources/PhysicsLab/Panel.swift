import SwiftUI
import RacingCore
import simd

@MainActor final class Bench: ObservableObject {
    @Published var pair: PairedRun
    @Published var standard = false
    var run: Experiment { standard ? pair.standard : pair.contacts }
    @Published var running = false
    @Published var rate = 1.0
    @Published var manual = false
    @Published var input = Controls()
    @Published var error = ""
    private var last: TimeInterval?
    private var remainder = 0.0
    init() { pair = PairedRun(.slalom,lap:Lap(.provingGround(narrow:false),.electric)) }

    func reset(_ event: Manoeuvre, _ v: Vehicle, tape: Tape? = nil) {
        running = false
        last = nil
        remainder = 0
        error = ""
        pair = PairedRun(event,lap:Lap(.provingGround(narrow:event.narrow),v),recording:tape)
    }

    func pulse(_ now: TimeInterval) {
        defer { last = now }
        guard running, let last else { return }
        remainder += min(0.1,max(0,now-last))*rate*120
        while remainder >= 1 && !run.ended { advance(); remainder -= 1 }
        if run.ended { running = false }
    }

    func advance() { pair.step(manual ? input : nil) }

    func file(save: Bool) {
        running = false
        do {
            if save {
                let panel = NSSavePanel()
                panel.nameFieldStringValue = run.event.rawValue+".json"
                guard panel.runModal() == .OK, let url = panel.url else { return }
                try JSONEncoder().encode(run.tape).write(to:url,options:.atomic)
            } else {
                let panel = NSOpenPanel()
                guard panel.runModal() == .OK, let url = panel.url else { return }
                let tape = try JSONDecoder().decode(Tape.self,from:Data(contentsOf:url)).validated()
                reset(tape.event,tape.vehicle,tape:tape)
            }
        } catch { self.error = error.localizedDescription }
    }
}

private func fmt(_ x: Float, _ digits: Int = 1) -> String {
    let rounded = String(format:"%.*f",digits,x)
    if rounded.first == "-", Float(rounded) == 0 { return String(rounded.dropFirst()) }
    return rounded
}

struct Patch: View {
    let corner: String
    let wheel: TyreContact
    var body: some View {
        let w = wheel, degrees = Float(180)/Float.pi
        let tint: Color = w.usage > 0.97 ? .orange : .mint
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(corner).bold()
                Spacer()
                Text(w.normal < 1 ? "LIFT" : fmt(w.normal,0)+" N").foregroundStyle(.yellow)
            }
            HStack {
                Canvas { ctx,size in
                    let r = min(size.width,size.height)*0.43
                    ctx.translateBy(x:size.width/2,y:size.height/2)
                    ctx.rotate(by:.radians(-Double(w.steer)))
                    let circle = CGRect(x:-r,y:-r,width:2*r,height:2*r)
                    ctx.stroke(Path(ellipseIn:circle),with:.color(.gray.opacity(0.55)))
                    let depth = CGFloat(min(1,w.normal/1200))*r
                    let footprint = CGRect(x:-0.34*r,y:-depth,width:0.68*r,height:depth*2)
                    ctx.fill(Path(roundedRect:footprint,cornerRadius:6),with:.color(.white.opacity(0.24)))
                    let a = CGFloat(atan2(-w.fx,-w.fy))
                    ctx.rotate(by:.radians(a))
                    let d = CGFloat(hypot(w.fx,w.fy))*r/1200
                    var arrow = Path()
                    arrow.move(to:.zero); arrow.addLine(to:CGPoint(x:d,y:0))
                    if d > 6 {
                        arrow.addLine(to:CGPoint(x:d-5,y:4)); arrow.move(to:CGPoint(x:d,y:0))
                        arrow.addLine(to:CGPoint(x:d-5,y:-4))
                    }
                    ctx.stroke(arrow,with:.color(tint),lineWidth:3)
                }.frame(width:126,height:126)
                VStack(alignment:.leading,spacing:6) {
                    Text("Fx  "+fmt(w.fx,0)+" N")
                    Text("Fy  "+fmt(w.fy,0)+" N")
                    Text("α   "+fmt(w.slip*degrees,2)+"°")
                    Text("κ   "+(w.ratio.map { fmt($0*100)+"%" } ?? "n/a"))
                    Text("δ   "+fmt(w.steer*degrees)+"°")
                }
            }
            HStack {
                GeometryReader { bar in
                    Capsule().fill(.white.opacity(0.14))
                    Capsule().fill(tint).frame(width:bar.size.width*CGFloat(clamp(w.usage)))
                }.frame(height:6)
                Text(fmt(w.usage*100,0)+"%").foregroundStyle(tint)
            }
        }.padding(14).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
    }
}

struct LabPanel: View {
    @ObservedObject var bench: Bench
    @State private var forces = false
    @State private var braking = false
    var body: some View {
        if forces {
            ForcePanel { forces = false }
        } else if braking {
            BrakePanel { braking = false }
        } else {
            live
        }
    }

    @ViewBuilder private var live: some View {
        let run = bench.run, d = run.drive, v = d.lap.vehicle, tyres = d.tyreContacts
        let rear = tyres[2].normal+tyres[3].normal
        let inside = d.yawRate >= 0 ? tyres[2] : tyres[3]
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("PHYSICS LAB").font(.title2.bold())
                Button("Force feedback…") { bench.running = false; forces = true }
                Button("Brake response…") {
                    bench.running = false
                    braking = true
                }
                Spacer()
                Picker("Kart",selection:Binding(get:{v},set:{bench.reset(run.event,$0)})) {
                    ForEach(Vehicle.allCases.filter{$0 != .formula},id:\.self) { Text($0.rawValue).tag($0) }
                }.frame(width:202)
                Picker("Test",selection:Binding(get:{run.event},set:{bench.reset($0,v)})) {
                    ForEach(Manoeuvre.allCases,id:\.self) { Text($0.rawValue.capitalized).tag($0) }
                }.frame(width:200)
            }
            HStack(spacing:14) {
                Picker("Inspect",selection:$bench.standard) {
                    Text("Four contacts").tag(false)
                    Text("Standard").tag(true)
                }.pickerStyle(.menu).frame(width:200)
                Spacer()
                Text("Four contacts − standard").foregroundStyle(.secondary)
                Text("Δv "+fmt(bench.pair.speedDifference*3.6,2)+" km/h")
                Text("Δyaw "+fmt(bench.pair.yawDifference,3)+" rad/s")
                Text("Gap "+fmt(bench.pair.separation,2)+" m")
            }.font(.system(size:12,design:.monospaced))
            HStack(alignment:.top,spacing:16) {
                VStack {
                    HStack { Patch(corner:"Front left",wheel:tyres[0]); Patch(corner:"Front right",wheel:tyres[1]) }
                    HStack { Patch(corner:"Rear left",wheel:tyres[2]); Patch(corner:"Rear right",wheel:tyres[3]) }
                }
                VStack(alignment:.leading,spacing:10) {
                    Text(fmt(d.pose.speed*3.6)+" km/h").font(.largeTitle.monospacedDigit().bold())
                    Text("Yaw         "+fmt(d.yawRate,3)+" rad/s")
                    Text("Rack        "+fmt(d.motion.roadAngle*180 / .pi)+"° R+")
                    Text("Forward     "+fmt(run.acceleration.x,2)+" m/s²")
                    Text("Lateral     "+fmt(run.acceleration.y,2)+" m/s²")
                    Text("Rear inside "+fmt(100*inside.normal/max(1,rear))+"%")
                    Divider()
                    Text("Drive req.  "+fmt(d.requestedDriveForce,0)+" N")
                    if v == .electric {
                        // Power transmitted at the rear contact centres, including
                        // the solid axle's differing left and right road speeds.
                        let vx = dot(d.pose.forward,d.velocity)
                        let rearPower = d.fourContact
                            ? tyres[2].fx*(vx-0.57*d.yawRate)+tyres[3].fx*(vx+0.57*d.yawRate)
                            : (tyres[2].fx+tyres[3].fx)*vx
                        Text("Rear tyres  "+fmt(rearPower/1000,2)+" kW")
                    } else {
                        Text("Engine      "+fmt(d.motion.engineRPM,0)+" rpm")
                    }
                    Text("Gas / brake "+fmt(d.pose.input.gas*100,0)+" / "+fmt(d.pose.input.brake*100,0)+"%")
                    Text("Impact      "+String(d.impactCount))
                    Text("Kerb / dirt "+fmt(100*d.kerb,0)+" / "+fmt(100*d.verge,0)+"%")
                    Divider()
                    Text("Step        "+String(run.tick)+" · 120 Hz")
                    Text("Simulated   "+fmt(Float(run.tick)/120,3)+" s")
                    Text("Drive CPU   "+fmt(Float(run.microseconds),2)+" µs")
                    Text(run.playback ? "REPLAY" : "RECORDING").foregroundStyle(run.playback ? Color.mint : Color.orange)
                }.frame(width:260,alignment:.leading)
            }.font(.system(size:14,design:.monospaced))
            Text("Patch length shows load. Force ring = 1,200 N. Tyre axes are forward and left positive. " +
                 (tyres[0].inferred ? "Axle allocation · κ unavailable" : "Individual contacts")).foregroundStyle(.secondary)
            Divider()
            HStack {
                Button(bench.running ? "Pause" : "Run") { bench.running.toggle() }.keyboardShortcut(.space,modifiers:[]).disabled(run.ended)
                Button("Step") { bench.running = false; bench.advance() }.disabled(run.ended)
                Picker("",selection:$bench.rate) { ForEach([0.1,0.25,0.5,1],id:\.self) { Text("\($0.formatted())×").tag($0) } }.frame(width:85)
                Button("Reset") { bench.reset(run.event,v) }
                Spacer()
                Button("Replay") { bench.reset(run.event,v,tape:run.tape); bench.running = true }.disabled(run.tick == 0)
                Button("Save inputs") { bench.file(save:true) }.disabled(run.tick == 0)
                Button("Load…") { bench.file(save:false) }
            }
            HStack {
                Toggle("Manual",isOn:$bench.manual)
                Slider(value:$bench.input.steering,in:-1...1) { Text("Steer") }
                Slider(value:$bench.input.gas) { Text("Gas") }
                Slider(value:$bench.input.brake) { Text("Brake") }
                Button("Release") { bench.input = Controls() }
            }.disabled(run.playback)
            if !bench.error.isEmpty { Text(bench.error).foregroundStyle(.orange) }
        }.padding(24).frame(width:995).background(Color(red:0.065,green:0.08,blue:0.105))
         .preferredColorScheme(.dark).onReceive(Timer.publish(every:1/60,on:.main,in:.common).autoconnect()) { _ in
             bench.pulse(ProcessInfo.processInfo.systemUptime)
         }
    }
}

struct LabApp: App {
    @StateObject private var bench = Bench()
    var body: some Scene {
        Window("Physics Lab",id:"physics") { LabPanel(bench:bench) }.windowResizability(.contentSize)
    }
}
