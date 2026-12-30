import RacingCore
import SwiftUI

/// Offline only. No HID imports, device opening or direction test.
enum ForceTest: String, CaseIterable {
    case stationary, straight, skidpad, understeer, slalom, braking, kerb, recovery
    typealias Sample = ColumnFeedback.Sample
    struct Frame {
        let sample: Sample
        let speed, classic, time: Float
    }

    func samples(contacts: Bool, lock: Float, enabled: ColumnFeedback.Sources = .all) -> [Frame] {
        let event: Manoeuvre
        switch self {
        case .stationary: event = .launch
        case .straight: event = .coast
        case .skidpad: event = .skidpad
        case .slalom: event = .slalom
        case .braking: event = .trail
        case .kerb: event = .kerb
        case .understeer,.recovery: event = .ramp
        }
        let lap = Lap(.provingGround(narrow:event.narrow),.two)
        var drive = event.start(lap,contacts:contacts)
        drive.directWheel = true
        drive.directPedals = true
        var column = ColumnFeedback(), legacy = SteeringFeedback(), frames = [Frame]()
        let duration = self == .recovery ? 16 : event.duration
        for tick in 0..<(duration*120) {
            let t = Float(tick)/120
            var c = event.command(drive,tick:tick)
            if self == .stationary { c = Controls(steering:0.25*sin(4*t)) }
            if self == .straight { c = Controls(steering:0.018*sin(4*t)) }
            if self == .recovery && tick >= 1440 { c = Manoeuvre.skidpad.command(drive,tick:tick-1440) }
            drive.advance(Experiment.dt,c,digital:false)
            let rim = c.steering*lock/900
            let sample = column.update(drive,wheel:rim,range:900,lock:lock,limit:0.4,dt:Experiment.dt,enabled:enabled)
            let old = legacy.update(drive:drive,wheel:rim,strength:0.4,dt:Experiment.dt)
            frames.append(Frame(sample:sample,speed:drive.pose.speed,classic:old,time:t+Experiment.dt))
        }
        return frames
    }

    static func run(_ url: URL) throws {
        var text = "event,contacts,lockDeg,time,speed,rimRad,radSec,ay,loadL,loadR,slipL,slipR,mechanicalM,trailL,trailR,casterNm,tyreNm,scrubNm,jackNm,frictionNm,surfaceNm,rawNm,filteredNm,output,classic,compressed,slew,guarded\n"
        for test in allCases {
            for contacts in [false,true] {
                for lock: Float in [270,900] {
                    for f in test.samples(contacts:contacts,lock:lock) {
                        let s = f.sample
                        let values: [Float] = [lock,f.time,f.speed,s.angle,s.velocity,s.lateral,s.loads.x,s.loads.y,
                          s.slips.x,s.slips.y,s.mechanicalTrail,s.pneumaticTrail.x,s.pneumaticTrail.y,s.mechanical,
                          s.pneumatic,s.scrub,s.jack,s.friction,s.surface,s.raw,s.filtered,s.output,f.classic]
                        guard values.allSatisfy(\.isFinite), abs(s.output) <= 0.4,
                              test != .stationary || s.output == 0 else { throw LabError.invalidState }
                        text += "\(test.rawValue),\(contacts)," + values.map {String($0)}.joined(separator:",")
                        text += ",\(s.compressed),\(s.slewLimited),\(s.unstable)\n"
                    }
                }
            }
        }
        try text.write(to:url,atomically:true,encoding:.utf8)
    }
}

struct ForcePanel: View {
    let close: () -> Void
    @State private var test = ForceTest.slalom
    @State private var lock: Float = 270
    @State private var contacts = true
    @State private var enabled = ColumnFeedback.Sources.all
    @State private var trace = ForceTest.slalom.samples(contacts:true,lock:270)
    @State private var position = 0.4
    private var index: Int { Int((position*Double(trace.count-1)).rounded()) }
    private var frame: ForceTest.Frame { trace[index] }
    private var sample: ForceTest.Sample { frame.sample }

    private func component(_ title: String,_ part: ColumnFeedback.Sources,_ torque: Float) -> some View {
        HStack {
            Toggle(title,isOn:Binding(get:{ enabled.contains(part) },set:{ _ in enabled.formSymmetricDifference(part) }))
                .frame(width:164,alignment:.leading)
            ZStack {
                Rectangle().fill(.white.opacity(0.09)).frame(width:200,height:10)
                Rectangle().fill(torque < 0 ? Color.orange : .mint)
                    .frame(width:CGFloat(min(1,abs(torque)/6))*100,height:10)
                    .offset(x:CGFloat(max(-1,min(1,torque/6)))*50)
                Rectangle().fill(.white).frame(width:1,height:16)
            }
            Text(String(format:"%+.2f N m",torque)).frame(width:95,alignment:.trailing)
        }
    }

    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("STEERING TORQUE").font(.title2.bold())
                Text("OFFLINE   /   120 Hz   /   SPRINT").foregroundStyle(.secondary)
                Spacer()
                Button("Back to live lab",action:close)
            }
            HStack {
                Picker("Test",selection:$test) { ForEach(ForceTest.allCases,id:\.self) { Text($0.rawValue.capitalized) } }
                Picker("Dynamics",selection:$contacts) {
                    Text("Four contacts").tag(true)
                    Text("Standard · inferred").tag(false)
                }
                Picker("Kart lock",selection:$lock) { ForEach([Float(270),540,900],id:\.self) { Text("\(Int($0))°") } }
            }
            HStack {
                Text("R3 column").foregroundStyle(.mint)
                Text("Classic").foregroundStyle(.orange)
                Text("±40% simulated output").foregroundStyle(.secondary)
                Spacer()
                Text(String(format:"%.3f s    %.1f km/h",frame.time,frame.speed*3.6))
            }
            Canvas { ctx,size in
                let h = size.height/2, step = size.width/CGFloat(trace.count-1)
                ctx.fill(Path(CGRect(x:0,y:h,width:size.width,height:1)),with:.color(.gray))
                for old in [true,false] {
                    var line = Path()
                    for (i,f) in trace.enumerated() {
                        let y = old ? f.classic : f.sample.output
                        let p = CGPoint(x:step*CGFloat(i),y:h*(1-CGFloat(y)/0.42))
                        if i == 0 { line.move(to:p) } else { line.addLine(to:p) }
                    }
                    ctx.stroke(line,with:.color(old ? .orange : .mint),lineWidth:2)
                }
                ctx.fill(Path(CGRect(x:step*CGFloat(index),y:0,width:1,height:size.height)),with:.color(.white))
            }.frame(height:136).background(.white.opacity(0.05))
            Slider(value:$position).accessibilityLabel("Time")
            HStack(alignment:.top,spacing:28) {
                VStack(alignment:.leading,spacing:12) {
                    component("Caster trail",.caster,sample.mechanical)
                    component("Pneumatic trail",.tyre,sample.pneumatic)
                    component("Scrub radius",.scrub,sample.scrub)
                    component("Jacking",.jack,sample.jack)
                    component("Friction",.friction,sample.friction)
                    component("Surface",.surface,sample.surface)
                    Divider()
                    Text(String(format:"Raw %+.2f N m    Filtered %+.2f N m    Output %+.1f%%",sample.raw,sample.filtered,100*sample.output))
                }.frame(width:494)
                VStack(alignment:.leading,spacing:12) {
                    Text(String(format:"Rim       %+.1f°   %+.2f rad/s",sample.angle*180 / .pi,sample.velocity))
                    Text(String(format:"Lateral   %+.2f m/s²",sample.lateral))
                    Text(String(format:"Load L/R  %.0f / %.0f N",sample.loads.x,sample.loads.y))
                    Text(String(format:"Slip L/R  %+.2f° / %+.2f°",sample.slips.x*180 / .pi,sample.slips.y*180 / .pi))
                    Text(String(format:"Tyre L/R  %.1f / %.1f mm",sample.pneumaticTrail.x*1000,sample.pneumaticTrail.y*1000))
                    Text(String(format:"Trail     %.1f mm mechanical",sample.mechanicalTrail*1000))
                    Divider()
                    Text(sample.unstable ? "Oscillation guard" : sample.slewLimited ? "Rate limited" : sample.compressed ? "Compressed" : "Within range").foregroundStyle(.mint)
                }
            }.font(.system(size:14,design:.monospaced))
            Text("Positive torque turns right. To inspect host write timing, launch Apex with --ffb-lab and copy diagnostics after driving.").foregroundStyle(.secondary)
        }.padding(26).frame(width:950).background(Color(red:0.065,green:0.08,blue:0.105)).preferredColorScheme(.dark)
        .onChange(of:test) { refresh() }.onChange(of:lock) { refresh() }
        .onChange(of:contacts) { refresh() }.onChange(of:enabled) { refresh() }
    }
    private func refresh() { trace = test.samples(contacts:contacts,lock:lock,enabled:enabled) }
}
