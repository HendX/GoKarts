import SwiftUI
import simd
import RacingCore

extension Color {
    static let paddockGreen = Color(red:0.012,green:0.19,blue:0.132)
    static let racingCream = Color(red:1,green:0.946,blue:0.846)
    static let racingOrange = Color(red:1,green:0.365,blue:0.065)
    static let coast = Color(red:Double(coastTint.x),green:Double(coastTint.y),blue:Double(coastTint.z))
    static let acid = Color(red:0.77,green:1,blue:0.24)
    static let ice = Color(red:0.34,green:0.87,blue:1)
    static let muted = Color(red:0.63,green:0.66,blue:0.71)
    static let dim = Color(white:1,opacity:0.105)
    static let panel = Color(red:0.082,green:0.09,blue:0.11)
    static let base = Color(red:0.048,green:0.055,blue:0.067)
    static let glass = Color.base.opacity(0.83)
    static let stop = Color(red:1,green:0.31,blue:0.26)
}

#if os(macOS)
struct Caption: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title.uppercased()).font(.system(size:12,weight:.semibold)).tracking(0.65).foregroundStyle(Color.muted)
    }
}

struct Plate: ViewModifier {
    var bg: Color = .glass
    func body(content: Content) -> some View {
        content.padding(.horizontal,14).padding(.vertical,11)
            .background(bg,in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Color.dim))
    }
}

struct ToolButton: View {
    let icon: String
    let tip: String
    var active = false
    let action: ()->Void
    @State private var hovering = false
    var body: some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:15,weight:.semibold))
                .foregroundStyle(active ? Color.acid : Color.white)
                .frame(width:34,height:34)
                .background(hovering ? Color.dim : .clear,in:RoundedRectangle(cornerRadius:7))
                .contentShape(Rectangle())
        }.help(tip).accessibilityLabel(tip).onHover { hovering = $0 }
    }
}

struct Dashboard: View {
    @Bindable var session: Session
    var preview = false
    var previewGroup: SetupGroup? = nil
    var previewTest = false
    var body: some View {
        VStack(spacing:0) {
            if let page = session.menu.last {
                GameMenu(s:session,page:page,preview:preview)
            } else if session.onTrack {
                DriveScreen(s:session,preview:preview)
            } else if let lab = session.lab {
                FormulaScreen(s:session,lab:lab,preview:preview)
            } else {
                Header(s:session)
                if let run = session.study {
                    Classroom(s:session,run:run,preview:preview)
                } else if let run = session.drill, run.ended {
                    DrillReview(s:session,run:run)
                    DrillBar(s:session,run:run)
                } else {
                    HStack(spacing:0) {
                        ZStack {
                            if let practice = session.practice {
                                CameraView(scene:session.scene,preview:preview)
                                LeanHUD(s:session,practice:practice)
                            } else { HUD(s:session,preview:preview) }
                        }.frame(maxWidth:.infinity,maxHeight:.infinity).clipped()
                        if let practice = session.practice {
                            LeanLesson(s:session,practice:practice).frame(width:332)
                        }
                    }
                    if let practice = session.practice {
                        LeanControls(s:session,practice:practice)
                    } else {
                        Transport(s:session)
                        if !session.driving || session.showData {
                            Rectangle().fill(Color.dim).frame(height:1)
                            GeometryReader { size in
                                HStack(spacing:24) {
                                    Coach(s:session).frame(width:size.size.width*0.35,alignment:.leading)
                                    Rectangle().fill(Color.dim).frame(width:1)
                                    Telemetry(s:session)
                                }
                            }.padding(.horizontal,26).padding(.vertical,20).frame(height:202)
                        }
                    }
                }
            }
        }
        .overlay(alignment:.bottom) {
            if session.menu.isEmpty && session.prototypeOnDisplay {
                GeometryReader { proxy in
                    CircuitLabBadge()
                        .scaleEffect(MenuLayout(proxy.size).scale,anchor:.bottom)
                        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
                }.allowsHitTesting(false)
            }
        }
        .overlay {
            if let panel = session.panel {
                Color.black.opacity(0.64).contentShape(Rectangle()).onTapGesture { session.panel = nil }
                ConsoleLayer { _ in DriveOptions(s:session,panel:panel,previewGroup:previewGroup,previewTest:previewTest) }
            }
        }
        .font(.system(size:13,weight:.medium))
        .foregroundStyle(.white).background(Color.base)
        .buttonStyle(.plain).tint(.acid).menuStyle(.borderlessButton).menuIndicator(.hidden)
        .overlay(alignment:.topLeading) {
            if CommandLine.arguments.contains("--ffb-lab"), session.menu.isEmpty, session.source == .usb {
                TimelineView(.periodic(from:.now,by:0.12)) { _ in
                    let f = session.usb.feedback
                    Text(f.diagnosticSummary+"\n"+f.transportSummary)
                        .font(.system(size:14,design:.monospaced)).foregroundStyle(.white)
                        .padding(12).background(Color.black.opacity(0.8)).padding(20)
                        .allowsHitTesting(false)
                }
            }
        }
        .allowsHitTesting(!session.settings)
        .accessibilityHidden(session.settings)
        .overlay {
            if session.settings {
                Color.black.opacity(0.78)
                ConsoleLayer { _ in
                    Settings(s:session)
                        .background(Color.panel,in:RoundedRectangle(cornerRadius:8))
                        .overlay(alignment:.top) { Rectangle().fill(Color.acid).frame(height:3) }
                        .foregroundStyle(Color.white).tint(Color.acid)
                        .font(.system(size:13,weight:.medium))
                }
            }
        }
    }
}

struct Header: View {
    let s: Session
    func selector(_ icon: String,_ title: String, _ subtitle: String, _ color: Color = .white) -> some View {
        HStack(spacing:10) {
            Image(systemName:icon).font(.system(size:17)).foregroundStyle(color)
            VStack(alignment:.leading,spacing:3) {
                Caption(subtitle)
                HStack(spacing:7) {
                    Text(title).font(.system(size:14,weight:.semibold))
                    Image(systemName:"chevron.down").font(.system(size:9,weight:.bold)).foregroundStyle(Color.muted)
                }
            }
        }.contentShape(Rectangle()).fixedSize()
    }
    var body: some View {
        HStack(spacing:9) {
            HStack(spacing:8) {
                HStack(spacing:3) {
                    ForEach(0..<3,id:\.self) { i in
                        Rectangle().fill(Color.acid.opacity(i == 0 ? 0.45 : 1)).frame(width:7,height:23)
                    }
                }.transformEffect(.init(a:1,b:0,c:-0.4,d:1,tx:5,ty:0))
                ViewThatFits(in:.horizontal) {
                    Text("EMU KARTS").font(.system(size:25,weight:.black).italic()).tracking(-1).fixedSize()
                    Color.clear.frame(width:0,height:1)
                }
            }.padding(.trailing,4)
            Rectangle().fill(Color.dim).frame(width:1,height:32)
            ChoiceMenu {
                KartVenueChoices(s:s)
            } label: {
                selector("flag.checkered",EventTrack.model(s.track).consumerTitle,
                         s.track.kartLayout == nil ? s.track.venue.label : s.track.venue.rawValue)
            }.fixedSize()
            ChoiceMenu {
                ForEach(Vehicle.allCases.filter { s.practice == nil || $0 != .formula },id:\.self) { v in
                    Button("\(v.rawValue)  ·  \(v.category)") { s.select(vehicle:v) }
                }
            } label: { selector("steeringwheel",s.vehicle.rawValue,s.vehicle.category,.acid) }.fixedSize()
            if let practice = s.practice {
                ChoiceMenu {
                    ForEach([Float(0.25),0.5,0.75,1],id:\.self) { value in
                        Button(String(format:"%g×",value)) { practice.rate = value }
                    }
                } label: { selector("speedometer",String(format:"%g×",practice.rate),"Pace",.ice) }.fixedSize()
            } else if let run = s.drill {
                ChoiceMenu {
                    ForEach(s.track.corners,id:\.number) { turn in
                        let stars = s.book.record(s.course.lap,turn,s.drillMode).stars
                        Button(turn.code+"   "+turn.name+"   "+String(repeating:"★",count:stars)) { s.startDrill(turn) }
                    }
                    Divider()
                    Button("Return to full laps") { s.endDrill() }
                } label: { selector("flag.fill",run.turn.code,"Practice",.ice) }.fixedSize()
            } else if s.driving {
                ChoiceMenu {
                    ForEach(Pace.allCases,id:\.self) { option in
                        Button(option.rawValue + (!s.trial.available(option) ? " · set a clean lap" : "")) {
                            s.selectGhost(option)
                        }.disabled(!s.trial.available(option))
                    }
                } label: { selector("stopwatch.fill",s.trial.pace.rawValue,"Ghost",.ice) }.fixedSize()
            } else if s.study?.topic == .body {
                ChoiceMenu {
                    Button("Outside lean") { s.example = .outside }
                    Button("Inside lean") { s.example = .inside }
                } label: { selector("arrow.left.arrow.right",s.example.rawValue,"Lean",.ice) }.fixedSize()
            } else {
                ChoiceMenu {
                    if s.study == nil {
                        Button(s.compare ? "Hide comparison" : "Show comparison") { s.compare.toggle() }
                        Divider()
                    }
                    ForEach(Vehicle.allCases.filter { $0 != s.vehicle },id:\.self) { v in
                        Button(v.rawValue) { s.select(versus:v) }
                    }
                } label: { selector("arrow.left.arrow.right",s.compare ? s.other.rawValue : "Off","Compare",.ice) }.fixedSize()
            }
            Spacer(minLength:0)
            Button { s.back() } label: {
                Label("Back to driving",systemImage:"arrow.uturn.backward").labButton()
            }
            ToolButton(icon:"slider.horizontal.3",tip:"Controls and input devices") { s.pause(); s.settings = true }
        }.padding(.horizontal,18).frame(height:70).background(Color.base)
    }
}

struct HUD: View {
    let s: Session
    let preview: Bool
    var body: some View {
        let scene = s.scene
        let framed = scene.camera.framesHUD
        ZStack {
            if !framed { CameraView(scene:scene,preview:preview) }
            VStack(spacing:0) {
                header
                if framed {
                    CameraView(scene:scene,preview:preview).frame(maxHeight:.infinity).clipped()
                } else { Spacer() }
                footer
            }.padding(framed ? 5 : 22)
        }
    }
    var header: some View {
        HStack(alignment:.top) {
            VStack(alignment:.leading,spacing:8) {
                HStack(spacing:8) {
                    Circle().fill(s.playing ? Color.acid : Color.orange).frame(width:7,height:7)
                    Caption(s.driving ? "Lap \(s.drive.laps+1)" : (s.playing ? "Watching demo" : "Demo paused"))
                }
                Text(clockText(s.driving ? s.drive.elapsed : s.clock)).font(.system(size:23,weight:.semibold,design:.rounded)).monospacedDigit()
                if s.camera != .map { TrackMap(s:s).frame(width:140,height:79).padding(.vertical,3) }
                if s.driving && !s.trial.race {
                    Text(!s.drive.contactSectors.isEmpty ? "Invalid lap · no record" : s.drill == nil ? "Clean lap" : "No contact")
                        .foregroundStyle(!s.drive.contactSectors.isEmpty ? Color.orange : .acid).font(.caption.bold())
                }
            }.modifier(Plate())
            Spacer()
            if s.driving && !s.trial.race { TrialHUD(s:s); Spacer() }
            HStack(spacing:10) {
                if s.vehicle != .formula {
                    ChoiceMenu {
                        ForEach(Posture.allCases,id:\.self) { style in
                            Button(style.rawValue) { s.posture = style }
                        }
                        if s.driving && s.source == .keyboard {
                            Divider()
                            ForEach([10,25,50,75,100],id:\.self) { value in
                                Button("Q / E   ·   \(value)% lean") {
                                    s.leanAmount = value
                                    s.posture = .neutral
                                }
                            }
                        }
                    } label: {
                        Label(s.driving && s.posture == .neutral && s.source == .keyboard ?
                            (abs(s.liveLean) > 0 ? (s.liveLean > 0 ? "Right " : "Left ") : "Q/E  ")+String(s.leanAmount)+"%" : s.posture.rawValue,
                              systemImage:"figure.seated.side").fixedSize()
                    }
                    .help("Choose posture. Hold Q or E while driving to lean left or right.")
                    Rectangle().fill(Color.dim).frame(width:1,height:18)
                }
                ChoiceMenu {
                    ForEach(s.drivingCameras,id:\.self) { cam in Button(cam.rawValue) { s.chooseCamera(cam) } }
                } label: {
                    HStack {
                        Image(systemName:"video.fill")
                        Text(s.camera.rawValue)
                        Image(systemName:"chevron.down").font(.caption.bold())
                    }.fixedSize()
                }.fixedSize().help("Change view (C)")
                Rectangle().fill(Color.dim).frame(width:1,height:18)
                ToolButton(icon:s.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",tip:"Sound effects",active:s.soundEnabled) { s.toggleSound() }
                ToolButton(icon:"point.topleft.down.to.point.bottomright.curvepath",tip:"Racing line (L)",active:s.guide) { s.guide.toggle() }
            }.padding(.vertical,-5).padding(.trailing,-7).modifier(Plate())
        }
    }
    var footer: some View {
        HStack(alignment:.bottom) {
            HStack(spacing:15) {
                VStack(alignment:.trailing,spacing:-2) {
                    Text("\(SpeedDisplay.current.reading(s.pose.speed))").lineLimit(1).fixedSize().font(.system(size:43,weight:.heavy,design:.rounded).italic()).monospacedDigit()
                    Caption(SpeedDisplay.current.rawValue).fixedSize()
                }.frame(minWidth:62)
                Rectangle().fill(Color.dim).frame(width:1,height:46)
                VStack(spacing:9) {
                    if s.driving {
                        GeometryReader { g in
                            let center = g.size.width/2
                            Capsule().fill(Color.dim).frame(height:4)
                            Rectangle().fill(Color.muted).frame(width:1,height:10).offset(x:center,y:-3)
                            Circle().fill(s.drive.sliding ? Color.stop : Color.white).frame(width:9,height:9)
                                .offset(x:center-4.5+CGFloat(s.pose.input.steering)*(center-5),y:-2.5)
                        }.frame(height:5).help("Steering input")
                    }
                    Meter(title:"Throttle",value:s.pose.input.gas,color:.acid)
                    Meter(title:"Brake",value:s.pose.input.brake,color:.stop)
                }.frame(width:130)
            }.modifier(Plate())
            Spacer()
            if s.driving { CornerDisplay(s:s) }
            else if s.guide || s.compare {
                HStack(spacing:14) {
                    if s.guide {
                        key(.acid,"Throttle")
                        key(.coast,"Coast")
                        key(.stop,"Brake")
                    }
                    if s.compare { key(.ice,s.other.rawValue,dash:true) }
                }.modifier(Plate())
            }
        }
    }
    func key(_ color: Color,_ text: String,dash: Bool = false) -> some View {
        HStack(spacing:6) {
            HStack(spacing:3) {
                Capsule().fill(color).frame(width:dash ? 7 : 14,height:3)
                if dash { Capsule().fill(color).frame(width:7,height:3) }
            }
            Text(text).font(.system(size:11,weight:.semibold))
        }
    }
}

struct Meter: View {
    let title: String
    let value: Float
    let color: Color
    var body: some View {
        VStack(spacing:4) {
            HStack { Text(title); Spacer(); Text("\(Int((value*100).rounded()))%").monospacedDigit() }
                .font(.system(size:11,weight:.semibold))
            GeometryReader { g in
                Capsule().fill(Color.dim).overlay(alignment:.leading) {
                    Capsule().fill(color).frame(width:g.size.width*CGFloat(value))
                }
            }.frame(height:4)
        }
    }
}


#endif
/// The silhouette and bounds stay fixed while the markers move in world coordinates.
struct CircuitMapPlan {
    let north, center, span: V
    let outline: Path
    static let sectorColours: [Color] = [.ice,.acid,.white]
    let sectorPaths: [Path]
    struct TimingGate {
        let position: V
        let forward: V
    }
    let timingGates: [TimingGate]
    init(_ track: Circuit,pit: CircuitPitLane? = nil) {
        let axis = track.siteFrame?.mapUp ?? (track.venue == .hindmarsh ? Hindmarsh.mapUp : V(0,1))
        north = axis
        func orient(_ p: V) -> V { V(dot(p,-left(axis)),-dot(p,axis)) }
        let gates = (0..<3).map { index in
            let section = track.section(track.length*Float(index)/3)
            return TimingGate(position:section.point,forward:section.forward)
        }
        timingGates = gates
        let points = track.road.map { orient($0.point) }
        let service = track.venue == .hindmarsh ? Hindmarsh.pitMap : pit?.branches.flatMap { $0.map(\.point) } ?? []
        let visible = points+service.map(orient)
        let low = visible.reduce(V(repeating:.infinity),simd_min)
        let high = visible.reduce(V(repeating:-.infinity),simd_max)
        center = (low+high)/2
        span = high-low
        func cg(_ p: V) -> CGPoint { CGPoint(x:CGFloat(p.x),y:CGFloat(p.y)) }
        let mapPoints = points.map(cg)
        var path = Path()
        path.addLines(mapPoints)
        path.closeSubpath()
        outline = path
        sectorPaths = gates.indices.map { index in
            let start = track.length*Float(index)/3
            let end = track.length*Float(index+1)/3
            var sector = Path()
            sector.move(to:cg(orient(gates[index].position)))
            for i in mapPoints.indices where track.station(i) > start && track.station(i) < end {
                sector.addLine(to:mapPoints[i])
            }
            sector.addLine(to:cg(orient(gates[(index+1)%gates.count].position)))
            return sector
        }
    }
    /// Knock out the lower stroke on each side of the elevated route.
    static func bridge(_ center: CGPoint,_ near: CGPoint,_ far: CGPoint, half: CGFloat) -> Path {
        let dx = far.x-near.x, dy = far.y-near.y, scale = half/max(0.001,hypot(dx,dy))
        var p = Path()
        p.move(to:CGPoint(x:center.x-dx*scale,y:center.y-dy*scale))
        p.addLine(to:CGPoint(x:center.x+dx*scale,y:center.y+dy*scale))
        return p
    }
    func project(_ p: V) -> CGPoint {
        CGPoint(x:CGFloat(dot(p,-left(north))),y:CGFloat(-dot(p,north)))
    }
    func transform(_ size: CGSize) -> CGAffineTransform {
        let k = min((size.width-21)/CGFloat(span.x),(size.height-21)/CGFloat(span.y))
        return CGAffineTransform(a:k,b:0,c:0,d:k,tx:size.width/2-CGFloat(center.x)*k,ty:size.height/2-CGFloat(center.y)*k)
    }
}

struct RacePlate: Shape {
    func path(in rect: CGRect) -> Path {
        let cut = min(rect.height*0.24,rect.width*0.1)
        var p = Path()
        p.addLines([CGPoint(x:rect.minX+cut,y:rect.minY),CGPoint(x:rect.maxX,y:rect.minY),
                    CGPoint(x:rect.maxX-cut,y:rect.maxY),CGPoint(x:rect.minX,y:rect.maxY)])
        p.closeSubpath()
        return p
    }
}

struct Chequer: View {
    var body: some View {
        Canvas { ctx,size in
            let unit = size.height/4
            guard unit > 0 else { return }
            for j in 0..<4 {
                for i in 0..<Int(ceil(size.width/unit))+2 where (i+j)%2 == 0 {
                    let x = CGFloat(i)*unit, y = CGFloat(j)*unit
                    let rect = CGRect(x:x,y:y,width:unit,height:unit)
                    ctx.fill(Path(rect).applying(CGAffineTransform(a:1,b:0,c:-0.24,d:1,tx:0,ty:0)),with:.foreground)
                }
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

enum CircuitViewport {
    // Leave enough of the following map and name showing to invite a scroll.
    static func height(_ available: CGFloat, stride: CGFloat, count: Int) -> CGFloat {
        guard CGFloat(count)*stride > available else { return CGFloat(count)*stride }
        let whole = max(0,floor(available/stride-0.48))
        return whole < 1 ? available : (whole+0.48)*stride
    }
}

/// Compact previews share the same projection as the full circuit diagram.
struct CircuitTile: View {
    let site: EventTrack
    let kart: Vehicle
    let focused: Bool
    var compact = false
    private static let maps = Dictionary(uniqueKeysWithValues:EventTrack.all
        .filter { GameFeatures(edition:.circuitPreview).admitsOffline($0) }
        .map { ($0,CircuitMapPlan($0.circuit(reverse:false,terrain:nil))) })

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private func badge(_ text: String,_ icon: String,_ tint: Color) -> some View {
        Label(text,systemImage:icon)
            .font(.system(size:compact ? 11 : 13,weight:.bold))
            .foregroundStyle(focused ? Color.paddockGreen : tint).padding(.trailing,4)
    }
    var body: some View {
        let indoor = site.environment == "Indoor"
        let electric = kart == .electric
        let shape = RacePlate()
        HStack(spacing:compact ? 5 : 14) {
            Canvas { context,size in
                guard let plan = Self.maps[site] else { return }
                context.stroke(plan.outline.applying(plan.transform(size)),with:.color(focused ? .paddockGreen : .racingCream),
                               style:StrokeStyle(lineWidth:compact ? 2.4 : 3.5,lineJoin:.round))
            }.frame(width:compact ? 66 : 108,height:compact ? 62 : 86)
                .accessibilityHidden(true)
            VStack(alignment:.leading,spacing:compact ? 4 : 8) {
                if let region = site.australianState {
                    Text(region).tracking(2).font(.caption.bold()).opacity(0.78)
                }
                Text(site == .world(.oxley) ? "Oxley" : site.consumerTitle).font(.system(size:compact ? 16 : 23,weight:.black).italic())
                HStack(spacing:6) {
                    badge(site.environment,indoor ? "building.2.fill" : "sun.max.fill",indoor ? .cyan : .yellow)
                    badge(electric ? "Electric" : "Petrol",electric ? "bolt.fill" : "fuelpump.fill",electric ? .mint : .orange)
                }
            }.lineLimit(1).minimumScaleFactor(0.78)
        }.padding(.horizontal,compact ? 14 : 24).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
            .foregroundStyle(focused ? Color.paddockGreen : .racingCream)
            .background {
                ZStack(alignment:.trailing) {
                    focused ? Color.racingCream : Color.black.opacity(0.52)
                    Chequer().frame(width:compact ? 30 : 72)
                        .foregroundStyle(focused ? Color.paddockGreen : .racingCream)
                        .opacity(focused ? 0.16 : 0.045)
                    if focused && !compact {
                        Image(systemName:"chevron.right.2").font(.title2.bold())
                            .foregroundStyle(Color.paddockGreen).padding(.trailing,30)
                    }
                }.clipShape(shape)
                .background(shape.fill(focused ? Color.racingOrange : .clear).offset(y:4))
            }.contentShape(shape)
            .padding(.trailing,focused || compact ? 0 : 20)
            .animation(reduceMotion ? nil : .easeOut(duration:0.14),value:focused)
    }
}

#if os(macOS)
struct TrackMap: View {
    let s: Session
    var playerTwo = false
    var body: some View {
        let track = s.track, pose = playerTwo ? s.second?.visiblePose ?? s.pose : s.pose
        let corner = track.corner(at:pose.station), plan = s.course.mapPlan
        Canvas { ctx,size in
            let transform = plan.transform(size)
            func xy(_ p: V) -> CGPoint { plan.project(p).applying(transform) }
            if let lane = s.course.lap.pitLane {
                var pit = Path()
                if track.venue == .hindmarsh { pit.addLines(Hindmarsh.pitMap.map(xy)) }
                else {
                    for branch in lane.branches {
                        pit.move(to:xy(branch[0].point))
                        for section in branch.dropFirst() { pit.addLine(to:xy(section.point)) }
                    }
                }
                let active = playerTwo ? s.second?.drive.inPitLane == true : s.drive.inPitLane
                ctx.stroke(pit,with:.color(.black.opacity(0.75)),lineWidth:4)
                ctx.stroke(pit,with:.color(active ? .ice : .muted),lineWidth:2)
            }
            var bend = Path()
            for i in Int(corner.start/track.step)...min(track.count-1,Int(corner.end/track.step)) {
                let point = xy(track.road[i].point)
                if bend.isEmpty { bend.move(to:point) } else { bend.addLine(to:point) }
            }
            let outline = plan.outline.applying(transform)
            ctx.stroke(outline,with:.color(.black.opacity(0.84)),lineWidth:7)
            ctx.stroke(bend,with:.color(.white.opacity(0.83)),lineWidth:5)
            let colours = CircuitMapPlan.sectorColours
            for (index,path) in plan.sectorPaths.enumerated() {
                ctx.stroke(path.applying(transform),with:.color(colours[index]),style:StrokeStyle(lineWidth:3,lineJoin:.round))
            }
            for station in track.overpasses {
                let path = CircuitMapPlan.bridge(xy(track.section(station).point),xy(track.section(station-1).point),xy(track.section(station+1).point),half:5)
                ctx.stroke(path,with:.color(.black),lineWidth:7)
                let index = min(2,Int(station/track.length*3))
                ctx.stroke(path,with:.color(colours[index]),lineWidth:3)
            }
            for (gate,road) in plan.timingGates.enumerated() {
                let p = xy(road.position)
                let dir = xy(road.position+road.forward)
                var pen = ctx
                pen.translateBy(x:p.x,y:p.y)
                pen.rotate(by:.radians(atan2(dir.y-p.y,dir.x-p.x)))
                if gate == 0 {
                    pen.fill(Path(CGRect(x:-4.25,y:-7.75,width:8.5,height:15.5)),with:.color(.black))
                    for row in 0..<4 {
                        pen.fill(Path(CGRect(x:row.isMultiple(of:2) ? -3.5 : 0,y:-7+CGFloat(row)*3.5,width:3.5,height:3.5)),with:.color(.white))
                    }
                } else {
                    pen.fill(Path(roundedRect:CGRect(x:-2,y:-5,width:4,height:10),cornerRadius:1),with:.color(.black))
                    pen.fill(Path(CGRect(x:-1,y:-4,width:2,height:8)),with:.color(.white))
                }
            }
            let cars = playerTwo ? [s.humanEntry(s.drive,number:27,pose:s.pose)] : s.racingField
            let ghost = s.driving && s.raceEvent == nil && s.drill == nil ? s.trial.ghost(s.drive.elapsed) : nil
            func drawDot(at point: V, radius: CGFloat, tint: Color, outline: CGFloat) {
                let p = xy(point)
                let dot = Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius))
                ctx.fill(dot,with:.color(tint))
                ctx.stroke(dot,with:.color(.base),lineWidth:outline)
            }
            if let ghost { drawDot(at:ghost.point,radius:5,tint:.ice,outline:1.5) }
            for car in cars {
                let paint = rgb(car.paint)
                let color = Color(red:Double(paint.x),green:Double(paint.y),blue:Double(paint.z))
                drawDot(at:car.pose.point,radius:5,tint:color,outline:1.5)
            }
            let paint = rgb(OnlineRace.paints[s.online.seat])
            let onlineTint = Color(red:Double(paint.x),green:Double(paint.y),blue:Double(paint.z))
            drawDot(at:pose.point,radius:6,tint:s.eventMode == .online ? onlineTint : playerTwo ? .ice : .acid,outline:2)
        }
    }
}

// Native menu content uses AppKit. Keep a SwiftUI label so that controls
// also have the right size and typography in an offscreen replay.
private struct KartVenueChoices: View {
    let s: Session
    @State private var venue: Venue?
    @State private var international = false
    var body: some View {
        if international {
            Button("Back to venues") { international = false }
            Divider()
            ForEach(WorldCircuit.allCases.filter { s.permitsTrack(.world($0)) },id:\.self) { world in
                Button(world.rawValue) { s.chooseWorldCircuit(world) }
            }
        } else if let venue {
            Button { self.venue = nil } label: {
                Label(venue.rawValue,systemImage:"chevron.left").padding(7)
            }.buttonStyle(.plain)
            Divider()
            ForEach(venue.deckRoutes.filter { s.permitsTrack(.deck($0)) },id:\.self) { route in
                Button(route.rawValue) { s.select(deck:route) }
            }
            KartLayoutChoices(venue:venue,track:s.track,allowReverse:s.features.researchAccess) { layout,reverse in
                s.select(layout:layout,anticlockwise:reverse)
            }
        } else {
            if s.features.researchAccess && EventTrack.model(s.track).allowsReverse { Button("Change driving direction") { s.reversePracticeCircuit() } }
            Button("More circuits") { international = true }
            Divider()
            ForEach(Venue.allCases.filter { s.permitsTrack(.venueChoice($0)) },id:\.self) { v in
                if v.kartLayouts.isEmpty && v.deckRoutes.count <= 1 {
                    Button(v.rawValue+"  ·  "+v.label+(v == .hindmarsh ? "  ·  300 m × 5.5 m  ·  13 turns" : "")) { s.select(v) }
                } else {
                    Button { venue = v } label: {
                        HStack { Text(v.rawValue); Spacer(); Image(systemName:"chevron.right") }
                            .padding(.horizontal,11).frame(height:31).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

struct ChoiceMenu<Items: View, Label: View>: View {
    @ViewBuilder var items: () -> Items
    @ViewBuilder var label: () -> Label
    @State private var open = false
    @State private var hover = false
    var body: some View {
        Button { open.toggle() } label: { label().contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .opacity(hover ? 0.78 : 1)
            .onHover { hover = $0 }
            .popover(isPresented:$open) {
                VStack(alignment:.leading,spacing:2) { items() }
                    .buttonStyle(ChoiceRow(open:$open))
                    .frame(minWidth:120).fixedSize().padding(7)
                    .preferredColorScheme(.dark)
            }
    }
}

struct ChoiceRow: PrimitiveButtonStyle {
    @Binding var open: Bool
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration:configuration,open:$open)
    }
    struct Row: View {
        let configuration: Configuration
        @Binding var open: Bool
        @State private var hover = false
        var body: some View {
            Button { open = false; configuration.trigger() } label: {
                configuration.label.font(.system(size:13,weight:.medium)).padding(.horizontal,11)
                    .frame(maxWidth:.infinity,minHeight:31,alignment:.leading)
                    .background(hover ? Color.dim : .clear,in:RoundedRectangle(cornerRadius:5))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).onHover { hover = $0 }
        }
    }
}

#endif

/// Put the painted team livery behind the live venue and the course graphic.
struct CircuitLivery: View {
    private var mascot: Image {
#if os(macOS)
        Image(nsImage:GridMark.emu)
#else
        Image("Emu")
#endif
    }
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack {
                LinearGradient(stops:[.init(color:.paddockGreen,location:0),
                    .init(color:.paddockGreen.opacity(0.95),location:0.27),
                    .init(color:.paddockGreen.opacity(0.1),location:0.68),
                    .init(color:.paddockGreen.opacity(0.3),location:1)],
                    startPoint:.topLeading,endPoint:.bottomTrailing)
                mascot.resizable().scaledToFit()
                    .frame(width:h*0.82,height:h*0.82)
                    .mask(RadialGradient(colors:[.black,.black,.clear],center:.center,startRadius:0,endRadius:h*0.42))
                    .blendMode(.screen).opacity(0.26)
                    .position(x:w*0.40,y:h*0.27)
                LinearGradient(colors:[.clear,.black.opacity(0.84)],startPoint:.center,endPoint:.bottom)
                Chequer().frame(width:w,height:h*0.19)
                    .foregroundStyle(Color.racingCream.opacity(0.12))
                    .mask(LinearGradient(colors:[.black,.clear],startPoint:.leading,endPoint:.trailing))
                    .rotationEffect(.degrees(-6)).position(x:w*0.48,y:h*0.94)
                Canvas { ctx,size in
                    for (i,tint) in [Color.racingOrange,.racingCream,.mint].enumerated() {
                        let offset = CGFloat(i)*size.height*0.014
                        var p = Path()
                        p.move(to:CGPoint(x:0,y:size.height*1.04+offset))
                        p.addCurve(to:CGPoint(x:size.width,y:size.height*0.94+offset),
                            control1:CGPoint(x:size.width*0.42,y:size.height*0.72+offset),
                            control2:CGPoint(x:size.width*0.64,y:size.height*1.12+offset))
                        ctx.stroke(p,with:.color(tint),lineWidth:size.height*(i == 0 ? 0.018 : 0.008))
                    }
                }
            }.frame(width:w,height:h).clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
