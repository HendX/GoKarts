import SwiftUI
import RacingCore
import simd

private enum Stage: String, CaseIterable {
    case entry = "Entry", turnIn = "Turn in", apex = "Apex", exit = "Exit"
}

private struct Trace {
    let lap: Lap
    let data: CornerStudy
    let name: String
    let tint: Color
    let dashed: Bool

    func mark(_ stage: Stage,_ turn: Corner) -> Float? {
        switch stage {
        case .entry: return data.slowingDistance.map { turn.apex-$0 }
        case .turnIn: return data.turnInDistance.map { turn.apex-$0 }
        case .apex: return turn.apex+data.apexOffset
        case .exit: return turn.end
        }
    }
}

struct LineLesson: View {
    let s: Session
    let run: GuidedRun
    private var turn: Corner { run.turn }
    private var next: Corner { s.track.corners[s.track.indexForTurn(turn.number)] }
    private var gap: Float { wrap(next.start-turn.end,s.track.length) }
    private var linked: Bool { gap < s.track.width*1.5 }
    private var kart: Vehicle { s.vehicle == .formula ? s.other : s.vehicle }
    private var traces: [Trace] {
        func trace(_ lap: Lap,_ data: CornerStudy,_ dashed: Bool) -> Trace {
            let name = s.sameKart ? lap.vehicle.rawValue+" line" : lap.vehicle.rawValue
            let tint: Color = dashed ? .ice : .acid
            if s.sameKart, lap.vehicle == .formula, let trial = run.trial, let path = s.course.kartOnFormulaLine {
                return Trace(lap:path,data:trial,name:name,tint:tint,dashed:dashed)
            }
            return Trace(lap:lap,data:data,name:name,tint:tint,dashed:dashed)
        }
        return [trace(s.course.lap,run.a,false),trace(s.course.reference,run.b,true)]
    }

    private var electricFirstLeft: Bool {
        !s.track.isReversed && s.track.venue == .hindmarsh && turn.number == 1 && (s.vehicle == .electric || s.other == .electric)
    }
    private var station: Float { turn.apex+s.track.delta(turn.apex,s.pose.station) }
    private var stage: Stage {
        if station < (run.start+turn.start)*0.5 { return .entry }
        if station < (turn.start+run.focus)*0.5 { return .turnIn }
        if station > (turn.end+run.focus)*0.5 { return .exit }
        return .apex
    }
    private func jump(_ target: Stage) {
        let point: Float
        switch target {
        case .entry: point = run.start
        case .turnIn: point = turn.start
        case .apex: point = run.focus
        case .exit: point = turn.end
        }
        s.scrubLesson((point-run.start)/(run.end-run.start))
    }

    var body: some View {
        GeometryReader { size in
            HStack(spacing:0) {
                VStack(spacing:8) {
                    HStack(spacing:18) {
                        ForEach(traces,id:\.dashed) { t in
                            HStack(spacing:7) {
                                Path { p in
                                    p.move(to:CGPoint(x:0,y:4))
                                    p.addLine(to:CGPoint(x:29,y:4))
                                }.stroke(t.tint,style:StrokeStyle(lineWidth:3,dash:t.dashed ? [6,4] : []))
                                    .frame(width:29,height:8)
                                Text(t.name).foregroundStyle(t.tint)
                                Text("\(t.lap.pose(at:station).kmh) km/h").monospacedDigit()
                            }.font(.system(size:14,weight:.bold))
                        }
                    }
                    diagram
                    Label(legend,systemImage:"circle").foregroundStyle(Color.muted)
                }.padding(22).frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(LinearGradient(colors:[Color.panel,Color.base],startPoint:.top,endPoint:.bottom))
                VStack(alignment:.leading,spacing:size.size.height < 560 ? 11 : 15) {
                    HStack(spacing:5) {
                        ForEach(Stage.allCases,id:\.self) { item in
                            Button { jump(item) } label: {
                                Text(item.rawValue).bold().frame(maxWidth:.infinity).frame(height:32)
                                    .foregroundStyle(stage == item ? Color.base : .muted)
                                    .background(stage == item ? Color.acid : .clear,in:RoundedRectangle(cornerRadius:7))
                                    .contentShape(Rectangle())
                            }
                        }
                    }.padding(4).background(Color.panel,in:RoundedRectangle(cornerRadius:10))
                    Text(headline).font(.system(size:21,weight:.bold)).fixedSize(horizontal:false,vertical:true)
                    Text(explanation).font(.system(size:15)).lineSpacing(3).foregroundStyle(.white.opacity(0.87))
                        .fixedSize(horizontal:false,vertical:true)
                    VStack(spacing:10) {
                        ForEach(traces,id:\.dashed) { trace in
                            HStack {
                                Text(trace.name).bold().foregroundStyle(trace.tint)
                                Spacer()
                                Text(reading(trace)).monospacedDigit()
                            }
                        }
                    }.padding(15).background(Color.panel,in:RoundedRectangle(cornerRadius:11))
                    if s.sameKart {
                        Text(result).font(.system(size:14,weight:.semibold)).lineSpacing(2)
                            .fixedSize(horizontal:false,vertical:true)
                    }
                    if !s.track.isReversed && s.track.venue == .hindmarsh && !s.sameKart {
                        HStack {
                            Link("P1 corner guide ↗",destination:Hindmarsh.guideURL).foregroundStyle(Color.ice)
                            Spacer()
                            Text("Simulated speeds and distances").foregroundStyle(Color.muted)
                        }.font(.system(size:12,weight:.semibold))
                        Text(Hindmarsh.cue(turn)).font(.system(size:14)).lineSpacing(2)
                            .fixedSize(horizontal:false,vertical:true)
                    } else {
                        Text(takeaway).font(.system(size:14)).lineSpacing(3).foregroundStyle(Color.muted)
                            .fixedSize(horizontal:false,vertical:true)
                    }
                    if size.size.height > 611 {
                        HStack(spacing:14) {
                            ForEach(traces,id:\.dashed) { t in
                                let pose = t.lap.pose(at:station)
                                VStack(alignment:.leading,spacing:7) {
                                    Text(t.name).bold().foregroundStyle(t.tint)
                                    Meter(title:"Throttle",value:pose.input.gas,color:.acid)
                                    Meter(title:"Brake",value:pose.input.brake,color:.stop)
                                }.padding(12).frame(maxWidth:.infinity).background(Color.panel,in:RoundedRectangle(cornerRadius:10))
                            }
                        }
                    }
                    Spacer(minLength:0)
                    if run.trial != nil {
                        Button { s.pause(); s.sameKart.toggle() } label: {
                            Label(s.sameKart ? "Compare the vehicles" : "Try both lines in the \(kart.rawValue) kart",
                                  systemImage:"arrow.triangle.2.circlepath")
                                .bold().frame(maxWidth:.infinity).frame(height:38).foregroundStyle(Color.ice)
                                .background(Color.ice.opacity(0.105),in:RoundedRectangle(cornerRadius:9))
                        }
                    }
                }.padding(24).frame(width:min(510,max(442,size.size.width*0.4)),height:size.size.height)
            }
        }
    }

    private var legend: String {
        switch stage {
        case .entry: return "Lift or brake onset · metres before the middle of the turn"
        case .turnIn: return "Rings mark 20% of peak steering on the way in"
        case .apex: return "Rings mark the closest point to the inside edge"
        case .exit: return "Rings mark the turn exit"
        }
    }
    private var headline: String {
        if s.sameKart { return "Same \(kart.rawValue) kart, two lines" }
        let d = run.b.apexOffset-run.a.apexOffset
        switch stage {
        case .entry: return electricFirstLeft ? "Why lift instead of braking?" : "Why slow down here?"
        case .turnIn: return "When do you steer \(turn.direction.lowercased())?"
        case .apex:
            if abs(d)<1 { return "Why are the lines so close?" }
            let name = d > 0 ? s.other : s.vehicle
            return name.rawValue+String(format:" reaches the inside %.1f m later",abs(d))
        case .exit: return linked ? "Set up for \(next.code)" : "Make room for acceleration"
        }
    }
    private var explanation: String {
        if s.sameKart {
            return "Both runs use the same motor, brakes and grip. Compare the distance, time through the turn and exit speed."
        }
        let formula = run.trial != nil
        switch stage {
        case .entry:
            if electricFirstLeft {
                return "Starting wide makes the turn gentler. In this model the electric kart can lose enough speed just by easing off. Watch the throttle drop while the brake stays at zero."
            }
            if run.a.brakingDistance == nil && run.b.brakingDistance == nil {
                return "Neither driver needs a fresh brake input here. The previous bend has already limited the approach speed. Look for a smooth change of direction."
            }
            if formula {
                return "Turning and slowing down share tyre grip. This kart brakes at the rear, so it releases pressure early to keep the rear planted. Formula can keep more brake pressure as it turns."
            }
            return "These karts brake at the rear. Ask the rear tyres to slow down and turn hard at once and they can slide. Watch how much speed each kart brings from the last bend."
        case .turnIn:
            let side = turn.sign > 0 ? "right" : "left"
            let previous = s.track.corners[s.track.indexForTurn(turn.number-2)]
            if wrap(turn.start-previous.end,s.track.length) < s.track.width {
                return "The line into this turn starts back at \(previous.code). The two bends are close enough that you may already be steering when the first one ends. Look through to the next inside edge."
            }
            if electricFirstLeft {
                return "Follow the electric kart from the right edge. The driver steers gradually into the left, giving the kart a larger turning radius so it can carry more speed."
            }
            if formula {
                let car = s.vehicle == .formula ? run.a : run.b
                let rental = s.vehicle == .formula ? run.b : run.a
                if let a = car.turnInDistance, let b = rental.turnInDistance,
                   a > b+1, car.apexOffset > rental.apexOffset+0.5 {
                    return "Formula starts steering earlier here but reaches the inside later. Watch the dashed line stay wide through the middle. That leaves less turning to do when the driver adds power."
                }
                return "Look from the \(side) edge towards the striped inside. Starting wide makes the turn gentler. A kart loses speed if you wind on extra steering halfway through. Formula has more grip to change direction in less space."
            }
            return "Start on the \(side) to make a wider arc. Look at the striped edge. Turn too early and you’ll need more steering to stay on the road at the exit."
        case .apex:
            if electricFirstLeft && formula {
                return "Follow the electric line from the right edge. One broad arc lets the kart carry speed with a lift. The Formula example brakes from a much higher speed and meets the inside later."
            }
            if abs(run.b.apexOffset-run.a.apexOffset)<1 {
                return linked ? "The next bend limits how wide either driver can go. Both need a position that works for two turns, so the biggest difference here can be speed or braking." :
                    "Both drivers use the width of the track to make the bend gentler. A similar apex can hide very different braking and throttle inputs. Select Entry to compare them."
            }
            if formula {
                let later = s.vehicle == .formula ? run.a.apexOffset > run.b.apexOffset : run.b.apexOffset > run.a.apexOffset
                if later {
                    return "The kart takes a rounder path to keep speed. A tight turn scrubs speed that takes time to win back. Formula can afford to turn more sharply, then use its extra power on a straighter exit."
                }
                return "A later apex can open up the exit, but the Formula car also needs more space. Here its wider body and the approach from the previous bend change where it can reach the inside."
            }
            return "A rounder path protects speed through the middle. Delaying the apex can leave a straighter run out. The benefit depends on how quickly the motor can replace the speed lost on entry."
        case .exit:
            if linked { return "Running all the way to the outside can cost you the next turn. Watch how much room each driver leaves to steer \(next.direction.lowercased()) again." }
            if formula { return "Straightening the wheel frees up grip for acceleration. Formula has more power to use that grip. The kart gains more from holding onto speed through the middle." }
            return kart.lesson
        }
    }
    private var result: String {
        let t = traces
        let a = t[0].data, b = t[1].data
        let delta = a.timeToNext-b.timeToNext
        let name = t[delta < 0 ? 0 : 1].name
        if abs(delta)<0.01 { return "The two paths are within 0.01 s of each other by \(next.code)." }
        let winner = delta < 0 ? a : b, other = delta < 0 ? b : a
        let lead = String(format:"%.2f s",abs(delta))
        let saved = other.cornerDistance-winner.cornerDistance
        if winner.exitSpeed < other.exitSpeed && saved > 0.1 {
            let metres = String(format:"%.1f m",saved)
            return "The \(name) is about \(metres) shorter through the turn. It exits \(other.exitSpeed-winner.exitSpeed) km/h slower but still leads by \(lead) at \(next.code)."
        }
        return "By \(next.code), the \(name) is ahead by \(lead). That includes the run out of this bend."
    }
    private var takeaway: String {
        if s.sameKart {
            return "These are simulated rolling splits. Entry speeds can differ because each run follows its line for the whole lap."
        }
        if stage == .turnIn { return "Distances are measured back from the middle of the bend. Small steering corrections on the straight don’t count as turning in." }
        if stage == .entry { return "Distances are measured back from the middle of the bend. Faster approaches can require earlier braking, even with stronger brakes." }
        if linked {
            let change = next.sign == turn.sign ? "Keep turning \(next.direction.lowercased())" : "Switch from \(turn.direction.lowercased()) to \(next.direction.lowercased())"
            return change+" for \(next.code). "+String(format:"Only %.1f m separates the bends.",gap)
        }
        return "There’s a \(Int(gap.rounded())) m straight before \(next.code). A quicker exit can save time until the kart reaches its speed limit."
    }
    private func reading(_ t: Trace) -> String {
        if s.sameKart {
            return String(format:"%.2f m  ·  %.2f s  ·  ",t.data.cornerDistance,t.data.cornerTime)+"\(t.data.exitSpeed) km/h"
        }
        switch stage {
        case .entry:
            guard let d = t.data.slowingDistance else { return "No fresh input" }
            let action = t.data.brakingDistance == nil ? "Lift" : "Brake"
            let speed = t.lap.pose(at:turn.apex-d).kmh
            return "\(action)   ·   \(Int(d.rounded())) m   ·   \(speed) km/h"
        case .turnIn:
            guard let d = t.data.turnInDistance else { return "Already turning" }
            return String(format:"%.1f m before centre",d)
        case .apex:
            return "\(t.lap.pose(at:turn.apex+t.data.apexOffset).kmh) km/h at apex"
        case .exit: return "\(t.data.exitSpeed) km/h at exit"
        }
    }

    private var diagram: some View {
        let track = s.track
        let start = run.start, end = linked ? next.apex : run.end
        let paths = traces, current = station, phase = stage
        return Canvas { ctx,size in
            let chart = CornerChart(track,turn,start:start,end:end,size:size)
            let xy = chart.xy, scale = chart.scale, samples = chart.positions
            chart.road(&ctx,size)
            for t in paths {
                func point(_ x: Float) -> CGPoint { xy(t.lap.pose(at:x).point) }
                var path = Path()
                path.addLines(samples.map(point))
                ctx.stroke(path,with:.color(t.tint.opacity(0.12)),lineWidth:9)
                ctx.stroke(path,with:.color(t.tint),style:StrokeStyle(lineWidth:3.2,lineCap:.round,dash:t.dashed ? [7,7] : []))
                if let mark = t.mark(phase,turn) {
                    let p = point(mark), radius: CGFloat = t.dashed ? 9 : 12
                    let ring = Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:radius*2,height:radius*2))
                    ctx.stroke(ring,with:.color(.base),lineWidth:5)
                    ctx.stroke(ring,with:.color(t.tint),lineWidth:2.5)
                }
                chart.cursor(&ctx,t.lap.pose(at:current).point,t.tint)
            }
            for (d,text,sign) in [(start,"IN",Float(-1)),(end,linked ? next.code : "OUT",Float(1))] {
                let section = track.section(d)
                let p = xy(section.point+section.forward*(sign*18/scale))
                ctx.draw(Text(text).font(.system(size:12,weight:.heavy)).foregroundColor(.white),at:p)
            }
        }
    }
}
