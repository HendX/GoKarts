import SwiftUI
import RacingCore

@Observable final class LeanPractice {
    var rate: Float = 0.5
    var attempt = LeanAttempt()
    var camera = Camera.balance
    // Digital controls aim at a stable, adjustable fraction of full travel.
    // Stick input remains proportional to the actual stick position.
    var amount = 25
    var fraction: Float { Float(amount)/100 }
    var pointer: Float = 0
    func adjustAmount(key: UInt16) -> Bool {
        switch key {
        case 13,126: amount = min(100,amount+5) // W, up
        case 1,125: amount = max(5,amount-5)    // S, down
        case 18...21: amount = (Int(key)-17)*25 // 1–4
        default: return false
        }
        return true
    }
    func demand(keys: Set<UInt16>,stick: Float) -> Float {
        let left = keys.contains(0) || keys.contains(123)
        let right = keys.contains(2) || keys.contains(124)
        if left || right { return left == right ? 0 : right ? fraction : -fraction }
        return pointer != 0 ? pointer*fraction : stick
    }
    var adjusting = false
    private(set) var shift: Float = 0

    // A short, interruptible comparison at one fixed point on the lap.
    private(set) var exampleTime: Float?
    private enum ExampleStep: String {
        case start = "Start centred", inward = "Lean inside", compare = "Compare neutral"
        case outward = "Lean outside", finish = "Return to centre"
        init(_ time: Float) {
            switch time {
            case ..<0.8: self = .start
            case ..<2.2: self = .inward
            case ..<3.1: self = .compare
            case ..<4.5: self = .outward
            default: self = .finish
            }
        }
    }
    var exampleStage: String? { exampleTime.map { "Frozen · "+ExampleStep($0).rawValue } }
    private var outside: Float = 1
    func reset() { attempt.reset(); pointer = 0; shift = 0; adjusting = false; exampleTime = nil }
    func demonstrate(leftTurn: Bool) {
        reset()
        outside = leftTurn ? 1 : -1
        exampleTime = 0
    }
    func stopExample() { exampleTime = nil; adjusting = true }
    func update(_ dt: Float, demand: Float, playing: Bool) {
        if playing || demand != 0 {
            if exampleTime != nil { stopExample() }
            if demand != 0 { adjusting = true }
        }
        if let exampleTime {
            let t = exampleTime+dt
            self.exampleTime = t
            let step = ExampleStep(t)
            if t >= 5.3 { stopExample() }
            let target: Float = step == .inward ? -outside : step == .outward ? outside : 0
            advance(dt,target*fraction)
        } else if playing || adjusting { advance(dt,demand) }
    }
    func nextCamera() {
        switch camera {
        case .balance: camera = .chase
        case .chase: camera = .driver
        default: camera = .balance
        }
    }
    func advance(_ dt: Float,_ demand: Float) {
        // Keep the controls responsive even during quarter-speed replay.
        let response: Float = demand == 0 || demand*shift < 0 ? 14 : 9
        let value = lerp(shift,clamp(demand,-1,1),1-exp(-dt*response))
        shift = abs(value) < 0.001 ? 0 : value
        if shift == 0 && demand == 0 { adjusting = false }
    }
    func motion(_ lap: Lap, at station: Float) -> Motion {
        var m = lap.motion(at:station)
        m.torsoShift = shift
        return m
    }
}

/// Measure both poses at the same point, including the same steering,
/// deceleration and corner load. In a chicane the actual acceleration
/// can change sides before the map switches to the next turn number.
struct LeanReading {
    var cue: LeanTiming.Cue = .explore
    let leftTurn: Bool
    let cornering: Bool
    let shift, rear, neutral, inside, baseline: Float
    let axle, reference: AxleEffect
    init(_ m: Motion,_ vehicle: Vehicle) {
        leftTurn = m.lateral > 0
        cornering = abs(m.lateral) > 1.5
        shift = m.torsoShift
        axle = m.axleEffect(vehicle)
        rear = axle.rightShare
        var centred = m
        centred.torsoShift = 0
        reference = centred.axleEffect(vehicle)
        neutral = reference.rightShare
        inside = leftTurn ? 1-rear : rear
        baseline = leftTurn ? 1-neutral : neutral
    }

    var outside: String { leftTurn ? "right" : "left" }
    var insideSide: String { leftTurn ? "left" : "right" }
    var turnChange: Float { 100*(axle.turnFactor/reference.turnFactor-1) }
    var lessDrag: Float { (reference.drag-axle.drag)*3.6 }
    var effect: Int {
        guard cornering, abs(lessDrag) >= 0.01 else { return 0 }
        return lessDrag > 0 ? 1 : -1
    }
    var tint: Color { effect == 0 ? .ice : effect > 0 ? .acid : .orange }
    var title: String {
        let offCentre = abs(shift) >= 0.02
        switch cue {
        case .centre: return offCentre ? "Release to centre" : "Stay centred"
        case .prepare: return offCentre ? "Centre before the turn" : "Get ready to lean"
        case .release: return offCentre ? "Release now" : "Stay centred on exit"
        case .shift:
            if offCentre && (shift > 0) == leftTurn { return "Gentle shift "+outside }
            return "Lean "+outside+(leftTurn ? "  ·  D" : "  ·  A")
        case .explore: break
        }
        if !cornering { return "Come back to centre" }
        if effect < 0 { return "More drag, slower to turn" }
        if effect > 0 { return "Less drag, easier to turn" }
        if baseline < 0.01 { return "Neutral is enough here" }
        return "Try leaning "+outside
    }
    var detail: String {
        switch cue {
        case .release:
            return "You’ve reached the apex. Release the key and let your torso settle as you unwind the steering."
        case .prepare:
            return "Stay centred until the turn builds. A short, gentle shift is enough for this exercise."
        case .centre:
            if cornering && baseline < 0.01 { return "The inside rear is already light. Stay centred and allow the kart to turn." }
            if cornering { return "The kart is still cornering. The load display keeps changing even when you’re centred. Wait for the next cue." }
        case .shift:
            if abs(shift) < 0.02 { return "Shift a little "+outside+" to lighten the "+insideSide+" rear. Release at the apex." }
        case .explore: break
        }
        guard cornering else { return "As the path straightens, both tyres travel similar distances. Leaning has little effect." }
        if effect < 0 {
            return "The \(insideSide) rear presses harder against the track. It resists the turn and costs speed. Try a small shift \(outside)."
        }
        if effect > 0 {
            if inside < 0.005 { return "The \(insideSide) rear is unloaded. Leaning further can’t reduce its drag any more." }
            return "The \(insideSide) rear carries less weight and rubs less. The kart turns more easily and loses less speed."
        }
        if baseline < 0.01 { return "Cornering alone has unloaded the \(insideSide) rear. There’s little left to gain from shifting out." }
        return "Try a slight shift \(outside) to lighten the \(insideSide) rear. This is a frozen comparison. On a moving lap, release at the apex."
    }
}

#if os(macOS)
struct LeanHUD: View {
    let s: Session
    let practice: LeanPractice
    private func instruction(_ r: LeanReading) -> String {
        switch r.cue {
        case .shift:
            let next = s.course.leanTiming.nextWindow(at:s.clock,repeating:s.repeatCorner?.number)
            let remaining = ceil(next.until*10/practice.rate)/10
            return r.insideSide+" turn · release in "+String(format:"%.1f s",remaining)
        case .prepare:
            let next = s.course.leanTiming.nextWindow(at:s.clock,repeating:s.repeatCorner?.number)
            return next.window.sign > 0 ? "Next · lean right  (D)" : "Next · lean left  (A)"
        case .release: return "Apex · return to centre"
        case .centre: return "Neutral posture"
        case .explore: return r.cornering ? r.insideSide+" turn  /  outside "+r.outside : "Straightening"
        }
    }
    var body: some View {
        let scene = s.scene
        let r = scene.lean ?? LeanReading(scene.motion,s.vehicle)
        VStack {
            HStack(alignment:.top) {
                VStack(alignment:.leading,spacing:7) {
                    Caption(practice.exampleStage ?? (s.playing ? "Auto drive · \(s.pose.kmh) km/h" : "Paused · Space to resume"))
                    HStack {
                        Text(s.corner.code).foregroundStyle(Color.acid)
                        Text(s.corner.name)
                    }.font(.system(size:16,weight:.heavy,design:.rounded).italic())
                    TrackMap(s:s).frame(width:140,height:79)
                    if !practice.attempt.result.isEmpty {
                        Text(practice.attempt.result).font(.caption.bold())
                            .foregroundStyle(practice.attempt.streak > 0 ? Color.acid : .orange)
                        if practice.attempt.streak > 1 {
                            Text("\(practice.attempt.streak) in a row").font(.caption)
                        }
                    }
                }.modifier(Plate())
                Spacer()
                HStack {
                    Button { practice.nextCamera() } label: {
                        Label(practice.camera.rawValue,systemImage:"video.fill")
                    }.help("Change view (C)")
                    ToolButton(icon:s.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                               tip:"Sound effects",active:s.soundEnabled) { s.toggleSound() }
                }.padding(.vertical,-6).modifier(Plate())
            }
            Spacer()
            HStack(spacing:12) {
                Image(systemName:r.cornering ? (r.leftTurn ? "arrow.turn.up.left" : "arrow.turn.up.right") : "arrow.up")
                    .font(.title2.bold()).foregroundStyle(r.tint)
                VStack(alignment:.leading,spacing:4) {
                    Caption(instruction(r)).monospacedDigit()
                    Text(r.title).font(.system(size:19,weight:.heavy,design:.rounded))
                        .foregroundStyle(r.cue == .release || r.cue == .centre ? Color.ice : r.tint)
                }
                Spacer(minLength:15)
                VStack(spacing:7) {
                    let percent = Int((abs(practice.shift)*100).rounded())
                    Text(percent == 0 ? "Centred" : "\(percent)% " + (practice.shift > 0 ? "right" : "left"))
                        .monospacedDigit().font(.system(size:12,weight:.bold))
                    GeometryReader { g in
                        let mid = g.size.width/2
                        Capsule().fill(Color.dim).frame(height:5)
                        Rectangle().fill(Color.muted).frame(width:1,height:13).offset(x:mid,y:-4)
                        Circle().fill(r.tint).frame(width:13,height:13)
                            .offset(x:mid-6.5+CGFloat(practice.shift)*(mid-7),y:-4)
                    }.frame(width:124,height:7)
                }
            }.frame(maxWidth:490).modifier(Plate())
        }.padding(18).background {
            if practice.camera != .driver { TyreCallouts(scene:scene,reading:r) }
        }
    }
}

struct LeanControls: View {
    let s: Session
    let practice: LeanPractice
    func hold(_ title: String, _ side: Float) -> some View {
        let active = practice.shift*side > 0.015
        return Text(title).font(.system(size:13,weight:.bold))
            .foregroundStyle(active ? Color.base : .white)
            .frame(width:82,height:37)
            .background(active ? Color.acid : .dim,in:RoundedRectangle(cornerRadius:8))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { _ in
                practice.pointer = side
            }.onEnded { _ in practice.pointer = 0 })
    }
    var body: some View {
        HStack(spacing:9) {
            ToolButton(icon:s.playing ? "pause.fill" : "play.fill",tip:"Play or pause (Space)",active:true) { s.playPause() }
            ToolButton(icon:"backward.end.fill",tip:"Previous corner") { s.jump(s.track.corners[s.track.indexForTurn(s.corner.number-2)]) }
            ChoiceMenu {
                ForEach(s.track.corners,id:\.number) { turn in
                    Button(turn.code+"   "+turn.name) { s.jump(turn) }
                }
            } label: { HStack { Text(s.corner.code); Image(systemName:"chevron.down") } }.fixedSize()
            ToolButton(icon:"forward.end.fill",tip:"Next corner") { s.jump(s.track.corners[s.track.indexForTurn(s.corner.number)]) }
            ToolButton(icon:"repeat.1",tip:"Repeat this corner",active:s.repeatCorner != nil) { s.loop() }
            Button { s.freezeApex() } label: {
                Label("Freeze at apex",systemImage:"scope").font(.callout.bold())
                    .padding(9).background(Color.dim,in:RoundedRectangle(cornerRadius:8))
            }.help("Pause at the demo line’s closest approach to the inside and compare both sides")
            Spacer()
            hold("A  ←  Left",-1)
            hold("Right  →  D",1)
            Spacer()
            VStack(alignment:.leading,spacing:3) {
                HStack {
                    Text("Lean amount").bold()
                    Spacer()
                    Text("\(practice.amount)%").monospacedDigit().bold().foregroundStyle(Color.acid)
                }
                Slider(value:Binding(get:{ Double(practice.amount) },set:{ practice.amount = Int($0.rounded()) }),
                       in:5...100,step:5)
                    .controlSize(.small).accessibilityLabel("Keyboard and button lean amount")
            }.frame(width:145).help("W or ↑ adds 5%. S or ↓ removes 5%. Keys 1–4 select 25%, 50%, 75% or 100%.")
            VStack(alignment:.leading,spacing:5) {
                Text("↑ ↓   Adjust by 5%").bold()
                Text("1–4   Presets").foregroundStyle(Color.muted)
            }.font(.system(size:12)).fixedSize().padding(.leading,5)
        }.padding(.horizontal,18).frame(height:70).background(Color.panel)
    }
}

#endif
