import SwiftUI
import RacingCore
import simd

struct CameraView: View {
    let scene: Scene
    let preview: Bool
    var body: some View {
        if preview {
            GeometryReader { geo in
                let img = scene.preview(max(1,Int(geo.size.width*2)),max(1,Int(geo.size.height*2)))
                Image(decorative:img,scale:2).resizable().frame(width:geo.size.width,height:geo.size.height)
            }
        } else {
            Viewport(scene:scene)
        }
    }
}

struct Classroom: View {
    let s: Session
    let run: GuidedRun
    let preview: Bool
    private var c: Corner { run.turn }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                ToolButton(icon:"chevron.left",tip:"Previous corner") { turn(-1) }
                ChoiceMenu {
                    ForEach(s.track.corners,id:\.number) { item in
                        Button(item.code+"   "+item.name+"   "+String(repeating:"★",count:s.book.record(s.course.lap,item,s.drillMode).stars)) { s.startLesson(run.topic,turn:item) }
                    }
                } label: {
                    HStack {
                        Text(c.code).foregroundStyle(Color.acid).bold()
                        Text(c.name).bold()
                        Image(systemName:"chevron.down").font(.caption.bold())
                    }
                }
                ToolButton(icon:"chevron.right",tip:"Next corner") { turn(1) }
                Spacer()
                if run.topic == .line {
                    Button { s.lineCameras.toggle(); s.sameKart = false } label: {
                        Label(s.lineCameras ? "Explain" : "3D replay",systemImage:s.lineCameras ? "map" : "video")
                            .foregroundStyle(Color.ice).fixedSize()
                    }
                    Spacer()
                }
                ForEach(Topic.allCases,id:\.self) { topic in
                    let selected = topic == run.topic
                    Button { s.startLesson(topic) } label: {
                        Label(topic.rawValue,systemImage:topic.icon)
                            .padding(.horizontal,10).frame(height:32)
                            .foregroundStyle(selected ? Color.acid : .muted)
                            .background(selected ? Color.acid.opacity(0.09) : .clear,in:RoundedRectangle(cornerRadius:8))
                            .contentShape(Rectangle())
                    }
                }
            }.padding(.horizontal,18).frame(height:52).background(Color.panel)
            if run.topic == .line && !s.lineCameras {
                LineLesson(s:s,run:run)
                transport
            } else {
                cameras
            }
        }
    }
    @ViewBuilder var cameras: some View {
        HStack(spacing:2) {
            panel(false)
            panel(true)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        transport
        HStack(spacing:24) {
            VStack(alignment:.leading,spacing:9) {
                Caption(c.direction+" turn   /   "+run.topic.rawValue)
                Text(headline).font(.system(size:21,weight:.bold))
                Text(explanation).font(.system(size:14)).lineSpacing(3)
                    .foregroundStyle(.white.opacity(0.84)).fixedSize(horizontal:false,vertical:true)
            }.frame(maxWidth:.infinity,alignment:.leading)
            Rectangle().fill(Color.dim).frame(width:1,height:115)
            if run.topic == .body {
                VStack(alignment:.leading,spacing:12) {
                    Caption("Rear tyre load   ·   model estimate")
                    loadRow("Neutral",.neutral,.acid)
                    loadRow(s.example.rawValue,s.example,.ice)
                    Text("The lighter the inside rear, the less it resists the turn.")
                        .font(.callout).foregroundStyle(Color.muted)
                }.frame(width:410)
            } else {
                LineDiagram(s:s,run:run).frame(width:410,height:131)
            }
        }.padding(.horizontal,28).frame(height:164)
    }
    func turn(_ delta: Int) {
        let i = s.track.indexForTurn(c.number-1+delta)
        s.startLesson(run.topic,turn:s.track.corners[i])
    }
    func panel(_ right: Bool) -> some View {
        let scene = s.lessonScene(run,right:right), p = scene.pose
        let color: Color = right ? .ice : .acid
        let body = run.topic == .body
        let name = body ? (right ? s.example.rawValue+" lean" : "Neutral posture") : scene.model.rawValue
        let framed = scene.camera.framesHUD
        return ZStack {
            if !framed { CameraView(scene:scene,preview:preview) }
            VStack(spacing:framed ? 3 : 8) {
                HStack {
                    HStack(spacing:8) {
                        Circle().fill(color).frame(width:9,height:9)
                        Text(name).font(.system(size:15,weight:.bold))
                    }.modifier(Plate())
                    Spacer()
                    Text("\(p.kmh) km/h").monospacedDigit().bold().modifier(Plate())
                }
                if framed {
                    CameraView(scene:scene,preview:preview).frame(maxHeight:.infinity).clipped()
                } else { Spacer() }
                if !body {
                    HStack(spacing:12) {
                        Text(p.phase).font(.body.bold()).frame(width:65)
                            .foregroundStyle(p.phase == "Brake" ? Color.stop : p.phase == "Coast" ? .coast : .acid)
                        Meter(title:"Brake",value:p.input.brake,color:.stop).frame(width:105)
                        Meter(title:"Throttle",value:p.input.gas,color:.acid).frame(width:105)
                    }.modifier(Plate())
                }
            }.padding(framed ? 4 : 16)
        }.clipped()
    }

    var transport: some View {
        HStack(spacing:17) {
            Button { s.playPause() } label: {
                Label(s.playing ? "Pause" : s.rewindLesson ? "Replay" : "Play",systemImage:s.playing ? "pause.fill" : "play.fill")
                    .bold().foregroundStyle(Color.base).frame(width:96,height:35)
                    .background(Color.acid,in:Capsule())
            }.help("Space")
            Text(run.topic == .body ? "Same kart, line and speed" : "Synced by track position")
                .font(.callout).foregroundStyle(Color.muted)
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment:.leading) {
                    Capsule().fill(Color.dim).frame(height:4)
                    Capsule().fill(Color.acid).frame(width:w*CGFloat(s.lessonPosition),height:4)
                    Rectangle().fill(Color.white).frame(width:2,height:11)
                        .offset(x:w*CGFloat((c.apex-run.start)/(run.end-run.start)))
                    Circle().fill(Color.acid).frame(width:13,height:13).offset(x:w*CGFloat(s.lessonPosition)-6.5)
                }.frame(maxHeight:.infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { s.scrubLesson(Float($0.location.x/w)) })
            }.frame(height:34)
            ChoiceMenu {
                ForEach([Float(0.25),0.5,1],id:\.self) { r in
                    Button(String(format:"%g×",r)) { s.lessonRate = r }
                }
            } label: { HStack { Text(String(format:"%g×",s.lessonRate)); Image(systemName:"chevron.down").font(.caption.bold()) } }
            DrillButton(s:s,turn:c)
            Button {
                let topics = Topic.allCases
                s.startLesson(topics[(topics.firstIndex(of:run.topic)!+1)%topics.count])
            } label: { Label("Next lesson",systemImage:"arrow.right.circle.fill").foregroundStyle(Color.acid).bold() }
        }.padding(.horizontal,24).frame(height:58).background(Color.panel)
    }

    func loadRow(_ name: String,_ posture: Posture,_ tint: Color) -> some View {
        let motion = s.course.lap.motion(at:s.pose.station)
        let right = motion.rightRearShare(s.vehicle,posture)
        return HStack(spacing:10) {
            Text(name).foregroundStyle(tint).frame(width:62,alignment:.leading)
            ForEach([false,true],id:\.self) { r in
                let share = r ? right : 1-right
                let inside = r == (c.sign < 0)
                HStack(spacing:6) {
                    Text((r ? "R" : "L")+(inside ? " · inner" : " · outer")).font(.caption)
                        .frame(width:55,alignment:.leading)
                    GeometryReader { geo in
                        Capsule().fill(Color.dim).overlay(alignment:.leading) {
                            Capsule().fill(tint).frame(width:geo.size.width*CGFloat(share))
                        }
                    }.frame(height:8)
                    Text("\(Int((100*share).rounded()))%").monospacedDigit().frame(width:40,alignment:.trailing)
                }
            }
        }
    }

    var headline: String {
        switch run.topic {
        case .body: return "Look \(c.direction.lowercased()) through the turn"
        case .line:
            let gap = run.b.apexOffset-run.a.apexOffset
            if abs(gap)<1 { return "Both lines meet the inside near the same point" }
            return "\(gap > 0 ? s.other.rawValue : s.vehicle.rawValue) reaches the inside \(Int(abs(gap).rounded())) m later"
        case .brake:
            if let a = run.a.brakingDistance, let b = run.b.brakingDistance, abs(a-b)>1 {
                return "\(a>b ? s.vehicle.rawValue : s.other.rawValue) brakes \(Int(abs(a-b).rounded())) m earlier"
            }
            return "Compare how the drivers slow down"
        case .exit:
            return "Exit speed   \(run.a.exitSpeed) vs \(run.b.exitSpeed) km/h"
        }
    }
    var explanation: String {
        switch run.topic {
        case .body:
            let outside = c.sign > 0 ? "right" : "left"
            if s.example == .inside {
                return "Both drivers look ahead. Leaning into this turn puts more load on the inside rear. On a solid axle that can make the kart resist turning. Switch Lean to Outside and compare the bars."
            }
            return "Watch the helmet stripe and shoulders. Both drivers look into the bend. A small shift to the \(outside) can lighten the inside rear and help the kart rotate. Start neutral. More lean isn’t always faster."
        case .brake:
            if !s.track.isReversed && s.track.venue == .hindmarsh && c.number == 1 && (s.vehicle == .electric || s.other == .electric) {
                return "P1 recommends a wide entry and easing off the accelerator. Watch the electric kart’s throttle drop while its brake bar stays empty. All speeds and pedal inputs are estimates."
            }
            if let a = run.a.approachSpeed, let b = run.b.approachSpeed {
                return "First brake speeds are \(a) and \(b) km/h. A faster approach can require an earlier start, even with stronger brakes. Watch the red bars shrink as the drivers turn."
            }
            return "A driver can lift off the throttle and carry momentum through this bend. Watch for Coast between the green throttle bar and the next pedal input."
        case .line:
            return "The rings mark each line’s closest approach to the inside edge. A broad arc helps preserve momentum. A later apex can leave more room to straighten up and accelerate."
        case .exit:
            return "Follow each green bar as the steering opens. Applying power early helps only if the tyres can still hold the exit line. Compare where each vehicle runs wide."
        }
    }
}

struct LineDiagram: View {
    let s: Session
    let run: GuidedRun
    var body: some View {
        let track = s.track, turn = run.turn, station = s.pose.station
        let centre = track.section(turn.apex)
        let first = run.start
        let last = max(run.end,turn.end+10)
        func local(_ p: V) -> V {
            let delta = p-centre.point
            return V(dot(delta,centre.forward),-dot(delta,left(centre.forward)))
        }
        return VStack(spacing:6) {
            HStack {
                Text(s.vehicle.rawValue).foregroundStyle(Color.acid)
                Text(s.other.rawValue).foregroundStyle(Color.ice)
                Spacer()
                Caption(run.topic == .brake ? "Lift or brake" : run.topic == .line ? "Apex" : "Exit speed")
                Image(systemName:"circle").foregroundStyle(Color.muted)
            }
            Canvas { ctx,size in
                let steps = (0...96).map { lerp(first,last,Float($0)/96) }
                let points = steps.map { local(track.section($0).point) }
                let low = points.reduce(points[0],simd_min)-V(repeating:track.width*0.57)
                let high = points.reduce(points[0],simd_max)+V(repeating:track.width*0.57)
                let scale = min(Float(size.width)/(high.x-low.x),Float(size.height)/(high.y-low.y))
                func xy(_ world: V) -> CGPoint {
                    let v = (local(world)-(high+low)*0.5)*scale
                    return CGPoint(x:size.width/2+CGFloat(v.x),y:size.height/2+CGFloat(v.y))
                }
                var road = Path()
                road.addLines(steps.map { xy(track.section($0).point) })
                ctx.stroke(road,with:.color(.dim),lineWidth:CGFloat(track.width*scale))
                for second in [false,true] {
                    let data = second ? run.b : run.a
                    let lap = second ? s.course.reference : s.course.lap
                    let color: Color = second ? .ice : .acid
                    func point(_ d: Float) -> CGPoint { xy(lap.pose(at:d).point) }
                    var line = Path()
                    line.addLines(steps.map(point))
                    ctx.stroke(line,with:.color(color),style:StrokeStyle(lineWidth:2.3,dash:second ? [5,3] : []))
                    let marker: Float? = run.topic == .brake ? data.slowingDistance.map { turn.apex-$0 } :
                        (run.topic == .exit ? turn.end : turn.apex+data.apexOffset)
                    if let marker {
                        let p = point(marker)
                        let ring = Path(ellipseIn:CGRect(x:p.x-6,y:p.y-6,width:12,height:12))
                        ctx.fill(ring,with:.color(.base))
                        ctx.stroke(ring,with:.color(color),lineWidth:2)
                    }
                    let pos = point(station)
                    ctx.fill(Path(ellipseIn:CGRect(x:pos.x-3.5,y:pos.y-3.5,width:7,height:7)),with:.color(color))
                }
            }
        }
    }
}
