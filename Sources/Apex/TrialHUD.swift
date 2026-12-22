import SwiftUI
import RacingCore

struct TrialHUD: View {
    let s: Session
    private var finish: Bool { s.drive.laps > 0 && s.drive.elapsed < 3 }
    private var delta: Float? { finish ? s.trial.finishDelta : s.trial.delta(s.drive) }
    private var tint: Color {
        if finish && !s.drive.lastWasClean { return SplitColour.invalid.tint }
        guard let delta else { return .ice }
        return abs(delta) < 0.005 ? .ice : delta < 0 ? .acid : .stop
    }

    var body: some View {
        let trial = s.trial
        VStack(spacing:7) {
            if !s.playing {
                Label("Paused",systemImage:"pause.fill")
                Caption("Space to resume")
            } else if finish, let time = s.drive.lastTime {
                Text(trial.result.uppercased()).tracking(1).font(.system(size:11,weight:.heavy))
                    .foregroundStyle(trial.lapColour?.tint ?? Color.muted)
                HStack {
                    Text(clockText(time))
                    if let delta { Text(String(format:"%+.2f",delta)).foregroundStyle(tint) }
                }.font(.system(size:20,weight:.bold,design:.rounded))
            } else if s.drive.elapsed == 0 {
                Label(s.source == .keyboard ? "W  /  ↑   Launch" : "Accelerate to launch",systemImage:"flag.checkered")
                    .foregroundStyle(Color.acid)
                Text("Avoid the barriers to set a record").font(.caption)
            } else if let delta, let target = trial.opponent {
                HStack {
                    VStack(alignment:.leading,spacing:3) {
                        Caption(trial.pace.rawValue)
                        Text(clockText(target.duration)).foregroundStyle(Color.ice)
                    }
                    Spacer()
                    Text(String(format:"%+.2f",delta)).foregroundStyle(tint)
                        .font(.system(size:25,weight:.bold,design:.rounded).italic())
                }
                GeometryReader { g in
                    let half = g.size.width/2
                    let offset = half*CGFloat(clamp(delta,-1,1))
                    Capsule().fill(Color.dim)
                    Capsule().fill(tint).frame(width:abs(offset)).offset(x:half+min(0,offset))
                    Rectangle().fill(.white).frame(width:2,height:9).offset(x:half-1,y:-2)
                }.frame(height:5)
            } else {
                Caption("Time trial")
                Text(!s.drive.contactSectors.isEmpty ? "Invalid · try again next lap" : "Set a clean lap")
            }
        }
        .monospacedDigit().frame(width:200).modifier(Plate()).allowsHitTesting(false)
    }
}

struct CornerDisplay: View {
    let s: Session
    var body: some View {
        let turn = s.corner
        let metres = Int(s.track.delta(s.pose.station,s.course.apex(turn)).rounded())
        VStack(alignment:.leading,spacing:8) {
            HStack(spacing:9) {
                Image(systemName:turn.sign > 0 ? "arrow.turn.up.left" : "arrow.turn.up.right")
                    .font(.system(size:22,weight:.heavy)).foregroundStyle(Color.acid)
                VStack(alignment:.leading,spacing:3) {
                    Caption(turn.code+"  /  "+(metres > 0 ? "\(metres) m to apex" : "Exit"))
                    Text(turn.name).font(.system(size:16,weight:.bold))
                }
            }
            if s.drive.contact > 0 || s.drive.sliding {
                Label(s.drive.contact > 0 ? "Wall contact" : "Tyres sliding",systemImage:"exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
            } else if s.guide && s.drill == nil {
                HStack {
                    Caption("Pedal cue")
                    PedalCue(pedals:s.course.lap.pedalGuide.pedals(at:s.pose.station,speed:s.pose.speed))
                }
            }
        }.frame(minWidth:165,alignment:.leading).modifier(Plate())
    }
}

extension SplitColour {
    var tint: Color {
        switch self {
        case .purple: return Color(red:0.82,green:0.45,blue:1)
        case .green: return Color(red:0.30,green:0.91,blue:0.47)
        case .yellow: return Color(red:1,green:0.94,blue:0.12)
        case .invalid: return Color.muted
        }
    }
    var meaning: String {
        switch self {
        case .purple: return "Overall best"
        case .green: return "Personal session best"
        case .yellow: return "Matched or slower split"
        case .invalid: return "Contact in sector"
        }
    }
}

struct PersonalDeltaReadout: View {
    let seconds: Float?
    var body: some View {
        if let seconds {
            let ms = Int((seconds*1000).rounded())
            Text(ms == 0 ? "0.000" : String(format:"%+.3f",Double(ms)/1000))
                .foregroundStyle(ms == 0 ? Color.white : ms < 0 ? SplitColour.green.tint : Color.stop)
                .accessibilityLabel(ms == 0 ? "Level with personal best" :
                    String(format:"%.3f seconds %@",Double(abs(ms))/1000,ms < 0 ? "ahead" : "behind"))
        } else { Text("—").foregroundStyle(Color.muted).accessibilityLabel("No comparison yet") }
    }
}

struct Sectors: View {
    let trial: TimeTrial
    let elapsed: Float
    var body: some View {
        HStack(spacing:8) {
            ForEach(0..<3,id:\.self) { i in
                let split = trial.displayedSector(i,elapsed:elapsed)
                let value = split?.time, mark = split?.colour
                VStack(alignment:.leading,spacing:3) {
                    Text("S\(i+1)  "+(value.map { String(format:"%.3f",$0) } ?? "—"))
                        .strikethrough(mark == .invalid)
                    Capsule().fill(mark?.tint ?? Color.dim).frame(height:4)
                    if trial.records.fastest.first != nil {
                        PersonalDeltaReadout(seconds:split?.personalDelta)
                            .opacity(split?.personalDelta == nil ? 0 : 1)
                    }
                }.font(.system(size:12,weight:.semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.85)
                    .frame(width:trial.race ? 64 : 76)
                    .foregroundStyle(mark?.tint ?? Color.muted)
                    .accessibilityElement(children:.combine)
                    .accessibilityLabel("Sector \(i+1), \(value.map(clockText) ?? "untimed"), \(mark?.meaning ?? (value == nil ? "pending" : "timed"))"
                        + (split?.personalDelta.map { String(format:", %+.3f seconds versus personal best",$0) } ?? ""))
            }
        }.help(trial.race ? "Purple: outright best. Green: personal session best. Yellow: matched or slower." : "Purple: outright best. Green: personal session best. Yellow: matched or slower. Struck through: invalid sector. Empty: untimed.")
    }
}
