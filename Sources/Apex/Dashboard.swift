import SwiftUI
import simd
import RacingCore

extension Font {
    static func raceHeading(_ size: CGFloat) -> Font {
        .system(size:size,weight:.black).italic()
    }

    static func raceTiming(_ size: CGFloat, weight: Weight = .heavy) -> Font {
        .system(size:size,weight:weight).italic().monospacedDigit()
    }
}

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

#if os(macOS)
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
                Color.base.ignoresSafeArea()
                CircuitLivery().ignoresSafeArea()
                ConsoleLayer { _ in
                    Settings(s:session)
                        .background(Color.black.opacity(0.56))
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
                    Text("EMU KARTS").font(.raceHeading(25)).tracking(-1).fixedSize()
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
                Text(clockText(s.driving ? s.drive.elapsed : s.clock)).font(.raceTiming(23)).monospacedDigit()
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
                    Text("\(SpeedDisplay.current.reading(s.pose.speed))").lineLimit(1).fixedSize().font(.raceHeading(43)).monospacedDigit()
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
struct DeckPreview: View {
    let track: Circuit
    let still: Bool
    var legend = true
    @State private var start = Date()
    var body: some View {
        let samples = (0..<256).map { i -> SIMD3<Float> in
            let station = track.length*Float(i)/256
            let point = track.section(station).point
            return SIMD3(point,track.height(at:point,station:station))
        }
        let center = samples.reduce(.zero,+)/Float(samples.count)
        let radius = samples.map { distance(V($0.x,$0.y),V(center.x,center.y)) }.max() ?? 1
        TimelineView(.animation(minimumInterval:1/24,paused:still)) { tick in
            let angle: Float = still ? 0.48 : 0.48+Float(tick.date.timeIntervalSince(start))*0.16
            Canvas { ctx,size in
                let fixedScale = Float(min(size.width*0.45,size.height*0.52))/max(radius,1)
                let right = SIMD3<Float>(cos(angle),sin(angle),0)
                let up = SIMD3<Float>(-sin(angle),cos(angle),0)
                // Orthographic cutaway. Exaggerate vertical separation for readability.
                func plane(_ p: SIMD3<Float>) -> V {
                    V(dot(p-center,right),-dot(p-center,up)*0.58-(p.z-center.z)*2.6)
                }
                let road = samples.map(plane)
                let width = max(legend ? 6 : 2.6,min(size.width,size.height)*0.027)
                // A compact landscape slot has little vertical room. Fit the
                // projected racing surface at each angle.
                var scale = fixedScale
                var offset = V.zero
                if !legend {
                    let extent = road
                    let low = extent.reduce(extent[0],simd_min)
                    let high = extent.reduce(extent[0],simd_max)
                    offset = (low+high)*0.5
                    let inset = max(10,width*2.4)
                    scale = max(0,min(Float(size.width-inset)/max(1,high.x-low.x),
                                      Float(size.height-inset)/max(1,high.y-low.y)))
                }
                func project(_ p: V) -> CGPoint {
                    let xy = (p-offset)*scale
                    return CGPoint(x:size.width/2+CGFloat(xy.x),y:size.height/2+CGFloat(xy.y))
                }
                let points = road.map(project)
                // Stroke continuous decks bottom-up so internal joins have no shadow seams.
                for upper in [false,true] {
                    var path = Path()
                    var open = false
                    for i in samples.indices {
                        guard (samples[i].z > center.z) == upper else { open = false; continue }
                        if !open { path.move(to:points[i]); open = true }
                        path.addLine(to:points[(i+1)%points.count])
                    }
                    ctx.stroke(path.applying(.init(translationX:0,y:width*0.45)),with:.color(.paddockGreen),
                               style:.init(lineWidth:width*1.2,lineCap:.round,lineJoin:.round))
                    ctx.stroke(path,with:.color(upper ? .racingOrange : .racingCream),
                               style:.init(lineWidth:width,lineCap:.round,lineJoin:.round))
                }
                let p = points[0]
                let marker = CGRect(x:p.x-width*0.65,y:p.y-width*0.65,width:width*1.3,height:width*1.3)
                ctx.fill(Path(ellipseIn:marker),with:.color(.cyan))
                ctx.stroke(Path(ellipseIn:marker),with:.color(.paddockGreen),lineWidth:1.5)
            }.shadow(color:.black,radius:3)
        }.overlay(alignment:.bottomTrailing) {
            if legend {
                Self.legendView
            }
        }
    }

    static var legendView: some View {
        HStack {
            Label("Lower",systemImage:"minus").foregroundStyle(Color.racingCream)
            Label("Upper",systemImage:"minus").foregroundStyle(Color.racingOrange)
            Label("Start",systemImage:"circle.fill").foregroundStyle(.cyan)
        }.font(.headline.italic()).padding(12).background(.black.opacity(0.68),in:RacePlate())
    }
}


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
    func transform(_ size: CGSize,margin: CGFloat = 21) -> CGAffineTransform {
        let k = min((size.width-margin)/CGFloat(span.x),(size.height-margin)/CGFloat(span.y))
        return CGAffineTransform(a:k,b:0,c:0,d:k,tx:size.width/2-CGFloat(center.x)*k,ty:size.height/2-CGFloat(center.y)*k)
    }
}

struct RacePlate: Shape {
    var maximumCut: CGFloat = .infinity
    func path(in rect: CGRect) -> Path {
        let cut = min(maximumCut,rect.height*0.24,rect.width*0.1)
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
    var large = false
    private static let maps = Dictionary(uniqueKeysWithValues:OfflineCircuits.library
        .map { site in
            let track = site.circuit(reverse:false,terrain:nil)
            return (site,(CircuitMapPlan(track),CGFloat(track.width(at:0))))
        })

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private func badge(_ text: String,_ icon: String,_ tint: Color) -> some View {
        Label(text,systemImage:icon)
            .font(.system(size:large ? 20 : compact ? 11 : 12,weight:.bold))
            .foregroundStyle(focused ? Color.paddockGreen : tint).padding(.trailing,4)
    }
    var body: some View {
        let indoor = site.environment == "Indoor"
        let electric = kart == .electric
        let shape = RacePlate()
        let layout = compact ? AnyLayout(HStackLayout(spacing:5)) : AnyLayout(VStackLayout(spacing:6))
        layout {
            // Reserve a column for the large state code, clear of the slanted
            // edge and the track outline, even for wide circuits.
            let preview = large ? AnyLayout(HStackLayout(spacing:14)) : AnyLayout(ZStackLayout(alignment:.topLeading))
            preview {
                if !compact, let state = site.australianState {
                    if large {
                        Text(state).tracking(1).font(.system(size:21,weight:.heavy))
                            .frame(width:76).padding(.vertical,5)
                            .background((focused ? Color.paddockGreen : .racingCream).opacity(0.12),in:RacePlate())
                    } else {
                        Text(state).tracking(1).font(.caption.bold()).opacity(0.8).padding(.leading,4)
                    }
                }
                Canvas { context,size in
                    guard let (plan,lane) = Self.maps[site] else { return }
                    // Use the long side of the tile for tall layouts. Keep the ink
                    // narrower than a scaled lane so adjacent straights stay distinct.
                    let sideways = plan.span.y > plan.span.x * 1.15 && !compact
                    let box = sideways ? CGSize(width:size.height,height:size.width) : size
                    if sideways {
                        context.translateBy(x:size.width,y:0)
                        context.rotate(by:.degrees(90))
                    }
                    let transform = plan.transform(box,margin:6)
                    let ink = min(compact ? 2.4 : 3.5,max(1.3,lane * transform.a * 0.46))
                    context.stroke(plan.outline.applying(transform),with:.color(focused ? .paddockGreen : .racingCream),
                                   style:StrokeStyle(lineWidth:ink,lineJoin:.round))
                }.frame(width:large ? 144 : compact ? 66 : 85,height:large ? 100 : compact ? 62 : 59)
                    .frame(maxWidth:compact || large ? nil : .infinity)
            }
                .accessibilityHidden(true)
            VStack(alignment:compact ? .leading : .center,spacing:4) {
                if compact, let region = site.australianState {
                    Text(region).tracking(2).font(.caption.bold()).opacity(0.78)
                }
                Text(site.venueTitle).font(.raceHeading(large ? 30 : compact ? 16 : 19))
                HStack(spacing:6) {
                    badge(site.environment,indoor ? "building.2.fill" : "sun.max.fill",indoor ? .cyan : .yellow)
                    badge(electric ? "Electric" : "Petrol",electric ? "bolt.fill" : "fuelpump.fill",electric ? .mint : .orange)
                }
            }.lineLimit(1).minimumScaleFactor(0.78)
        }.padding(.horizontal,compact ? 14 : 21).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:compact ? .leading : .center)
            .foregroundStyle(focused ? Color.paddockGreen : .racingCream)
            .background {
                ZStack(alignment:.trailing) {
                    focused ? Color.racingCream : Color.black.opacity(0.52)
                    Chequer().frame(width:compact ? 30 : 72)
                        .foregroundStyle(focused ? Color.paddockGreen : .racingCream)
                        .opacity(focused ? 0.16 : 0.045)
                }.clipShape(shape)
                .background(shape.fill(focused ? Color.racingOrange : .clear).offset(y:4))
            }.contentShape(shape)
            .animation(reduceMotion ? nil : .easeOut(duration:0.14),value:focused)
    }
}

#if os(macOS)
struct TrackMap: View {
    let s: Session
    var playerTwo = false
    var body: some View {
        let pose = playerTwo ? s.second?.visiblePose ?? s.pose : s.pose
        let active = playerTwo ? s.second?.drive.inPitLane == true : s.drive.inPitLane
        let cars = playerTwo ? [s.humanEntry(s.drive,number:27,pose:s.pose)] : s.racingField
        let ghost = s.driving && s.raceEvent == nil && s.drill == nil ? s.trial.ghost(s.drive.elapsed) : nil
        let paint = rgb(OnlineRace.paints[s.online.seat])
        let onlineTint = Color(red:Double(paint.x),green:Double(paint.y),blue:Double(paint.z))
        return DrivingMap(course:s.course,pose:pose,inPitLane:active,cars:cars,ghostPoint:ghost?.point,
                          playerTint:s.eventMode == .online ? onlineTint : playerTwo ? .ice : .acid)
    }
}
#endif

struct DrivingMap: View {
    let course: Course
    let pose: Pose
    let inPitLane: Bool
    let cars: [RaceEntry]
    var ghostPoint: V?
    var playerTint: Color = .acid

    var body: some View {
        let track = course.lap.track
        let corner = track.corner(at:pose.station), plan = course.mapPlan
        Canvas { ctx,size in
            let transform = plan.transform(size)
            func xy(_ p: V) -> CGPoint { plan.project(p).applying(transform) }
            if let lane = course.lap.pitLane {
                var pit = Path()
                if track.venue == .hindmarsh { pit.addLines(Hindmarsh.pitMap.map(xy)) }
                else {
                    for branch in lane.branches {
                        pit.move(to:xy(branch[0].point))
                        for section in branch.dropFirst() { pit.addLine(to:xy(section.point)) }
                    }
                }
                ctx.stroke(pit,with:.color(.black.opacity(0.75)),lineWidth:4)
                ctx.stroke(pit,with:.color(inPitLane ? .ice : .muted),lineWidth:2)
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
            func drawDot(at point: V, radius: CGFloat, tint: Color, outline: CGFloat) {
                let p = xy(point)
                let dot = Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius))
                ctx.fill(dot,with:.color(tint))
                ctx.stroke(dot,with:.color(.base),lineWidth:outline)
            }
            if let ghostPoint { drawDot(at:ghostPoint,radius:5,tint:.ice,outline:1.5) }
            for car in cars {
                let paint = rgb(car.paint)
                let color = Color(red:Double(paint.x),green:Double(paint.y),blue:Double(paint.z))
                drawDot(at:car.pose.point,radius:5,tint:color,outline:1.5)
            }
            drawDot(at:pose.point,radius:6,tint:playerTint,outline:2)
        }
    }
}

#if os(macOS)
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
    var lowStripes = false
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
                LiveryRibbon(lowStripes:lowStripes)
                    .frame(width:w,height:h*0.16)
                    .position(x:w/2,y:h*0.92)
            }.frame(width:w,height:h).clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Only redraw the lower edge. All three colours follow one moving curve.
private struct LiveryRibbon: View {
    let lowStripes: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let still = reduceMotion || phase != .active
        TimelineView(.animation(minimumInterval:1.0/30,paused:still)) { tick in
            // A shared phase keeps the ribbon continuous through menu changes.
            let seconds = tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:24)
            Self.stripes(phase:still ? nil : seconds * .pi / 12,low:lowStripes)
        }
    }

    static func stripes(phase: Double?, low: Bool) -> some View {
        Canvas { ctx,size in
            let h = size.height/0.16
            var path = Path()
            // Continue the curve past the clip edge so the angled stroke
            // ends stay offscreen throughout the wave.
            for i in 0...66 {
                let t = Double(i)/64, u = 1-t
                // Sample the original cubic, relative to the bottom strip.
                let x = 3*u*u*t*0.42 + 3*u*t*t*0.64 + t*t*t
                var y = 0.20*u*u*u - 0.36*u*u*t + 0.84*u*t*t + 0.10*t*t*t
                if let phase {
                    let wave = sin(2 * .pi * x - 2*phase)
                    let ripple = sin(4 * .pi * x - 3*phase)
                    y += (low ? 0.55 : 1) * (0.019*wave + 0.006*ripple)
                }
                let point = CGPoint(x:size.width*x,y:h*(y + (low ? 0.069 : 0)))
                if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
            }
            for (i,tint) in [Color.racingOrange,.racingCream,.mint].enumerated() {
                let style = StrokeStyle(lineWidth:h*(i == 0 ? 0.018 : 0.008),lineJoin:.round)
                ctx.stroke(path,with:.color(tint),style:style)
                ctx.translateBy(x:0,y:h*0.014)
            }
        }
    }
}

struct CircuitShowcase: View {
    let circuit: Circuit
    let still: Bool
    var body: some View {
        if circuit.deckRoute != nil {
            DeckPreview(track:circuit,still:still,legend:false).padding(14)
        } else if circuit.venue.isIndoor && !still {
            SpinningCircuit(track:circuit)
        } else {
            CircuitDiagram(track:circuit).shadow(color:.black,radius:3)
        }
    }
}

struct SpinningCircuit: View {
    let track: Circuit
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/24)) { tick in
            CircuitDiagram(track:track,angle:Float(tick.date.timeIntervalSince(start))*0.16)
                .shadow(color:.black,radius:3)
        }
    }
}

struct CircuitDiagram: View {
    let track: Circuit
    var angle: Float? = nil
    private static let plans: [Venue:[[V]]] = [
        .monarto: KartLayout.monartoA.siteRoads,
        .theBend: KartLayout.bendGP.siteRoads
    ]
    private static let historicOutline: [V] = {
        let historic = Circuit(grandPrix:.adelaide)
        return historic.road.compactMap { historic.adelaideDiagramPoint($0.point) }
    }()
    var body: some View {
        Canvas { ctx,size in
            guard size.width > 0, size.height > 0 else { return }
            // Scale the route markers, text and line weight together while
            // preserving detail on a large display.
            let inkScale = max(1,sqrt(min(size.width/235,size.height/150)))
            ctx.scaleBy(x:inkScale,y:inkScale)
            let w = Float(size.width/inkScale), h = Float(size.height/inkScale)
            let up = track.siteFrame?.mapUp ?? V(0,1), right = -left(up)
            let compare = track.grandPrix == .adelaideMoto
            let points = track.road.map { section in
                if compare, let p = track.adelaideDiagramPoint(section.point) { return p }
                return V(dot(section.point,right),-dot(section.point,up))
            }
            let outline = compare ? Self.historicOutline : []
            // Hold the whole facility in frame while browsing its layouts.
            // Each variant is calibrated about its own timing stripe.
            let roads: [[V]]
            if let layout = track.kartLayout, let site = track.siteFrame {
                roads = Self.plans[layout.venue,default:[]].map { route in
                    route.map { pixel in
                        let p = site.point(pixel)
                        return V(dot(p,right),-dot(p,up))
                    }
                }
            } else { roads = [] }
            let bounds = roads.isEmpty ? points + outline : roads.flatMap { $0 }
            let low = bounds.reduce(points[0],simd_min), high = bounds.reduce(points[0],simd_max)
            let scale = min((w-min(55,w*0.14))/max(1,high.x-low.x),(h-min(48,h*0.29))/max(1,high.y-low.y))
            let center = (low+high)/2
            let axis = V(cos(angle ?? 0),sin(angle ?? 0))
            let radius = angle == nil ? 1 : sqrt(bounds.reduce(Float(1)) { max($0,length_squared($1-center)) })
            let spinScale = min(w-min(54,w*0.24),(h-min(50,h*0.28))/0.74)/(2*radius)
            func project(_ point: V) -> CGPoint {
                let offset = point-center
                let p: V
                if angle != nil {
                    p = V(dot(offset,axis),dot(offset,left(axis))*0.74)*spinScale+V(w,h)/2
                } else {
                    p = offset*scale+V(w,h)/2
                }
                return CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))
            }
            func xy(_ i: Int) -> CGPoint { project(points[i%points.count]) }
            if !roads.isEmpty {
                var base = Path()
                for road in roads where !road.isEmpty {
                    base.move(to:project(road[0]))
                    for p in road.dropFirst() { base.addLine(to:project(p)) }
                }
                ctx.stroke(base,with:.color(.black.opacity(0.60)),style:StrokeStyle(lineWidth:6,lineJoin:.round))
                ctx.stroke(base,with:.color(Color(white:0.54)),style:StrokeStyle(lineWidth:2.7,lineJoin:.round))
                var course = Path()
                course.move(to:xy(0))
                for i in points.indices { course.addLine(to:xy(i)) }
                course.closeSubpath()
                ctx.stroke(course,with:.color(.black.opacity(0.82)),style:StrokeStyle(lineWidth:7,lineJoin:.round))
            }
            if let first = outline.first {
                var historic = Path()
                historic.move(to:project(first))
                for i in stride(from:2,to:outline.count,by:2) { historic.addLine(to:project(outline[i])) }
                historic.closeSubpath()
                let style = StrokeStyle(lineWidth:2,lineCap:.round,dash:[4,4])
                ctx.stroke(historic,with:.color(.gray),style:style)
                var key = Path()
                key.move(to:CGPoint(x:14,y:15)); key.addLine(to:CGPoint(x:34,y:15))
                ctx.stroke(key,with:.color(.gray),style:style)
                ctx.draw(Text("1985–95 F1").font(.caption2.bold()).foregroundColor(Color.muted),at:CGPoint(x:40,y:15),anchor:.leading)
            }
            let colours = track.venue.isIndoor ? [Color.mint,.racingOrange,.racingCream] : CircuitMapPlan.sectorColours
            for sector in 0..<3 {
                let a = points.count*sector/3, b = points.count*(sector+1)/3
                var line = Path(); line.move(to:xy(a))
                for i in stride(from:a+1,through:b,by:2) { line.addLine(to:xy(i)) }
                line.addLine(to:xy(b))
                if angle != nil {
                    ctx.stroke(line.applying(.init(translationX:0,y:3)),with:.color(.paddockGreen),
                               style:StrokeStyle(lineWidth:7,lineCap:.round,lineJoin:.round))
                }
                ctx.stroke(line,with:.color(colours[sector]),style:StrokeStyle(lineWidth:track.venue.isIndoor ? 6 : 4,lineCap:.round,lineJoin:.round))
            }
            for s in track.overpasses {
                let k = track.index(Int((s/track.step).rounded()))
                let path = CircuitMapPlan.bridge(xy(k),xy(track.index(k-2)),xy(track.index(k+2)),half:8)
                ctx.stroke(path,with:.color(.panel),lineWidth:10)
                ctx.stroke(path,with:.color(colours[min(2,Int(s/track.length*3))]),lineWidth:4)
            }
            let arrowIndex = points.count/15
            let tip = xy(arrowIndex+2), tail = xy(arrowIndex-2)
            let dx = tip.x-tail.x, dy = tip.y-tail.y, length = max(0.01,hypot(dx,dy))
            let u = CGPoint(x:dx/length,y:dy/length)
            var arrow = Path()
            arrow.move(to:CGPoint(x:tip.x+u.x*4,y:tip.y+u.y*4))
            for side: CGFloat in [-1,1] {
                arrow.addLine(to:CGPoint(x:tip.x-u.x*6-u.y*side*5,y:tip.y-u.y*6+u.x*side*5))
            }
            arrow.closeSubpath(); ctx.fill(arrow,with:.color(.white))
            let p = xy(0)
            ctx.fill(Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8)),with:.color(.white))
            // Paint labels last. On rotating plans the cream sector can
            // pass under any upright label, so give each its own dark key.
            func mark(_ name:String,_ anchor:CGPoint,_ offset:CGFloat) {
                let pos = CGPoint(x:anchor.x,y:anchor.y+offset)
                if angle != nil {
                    let width: CGFloat = name == "START" ? 44 : 21
                    let box = CGRect(x:pos.x-width/2,y:pos.y-7,width:width,height:14)
                    ctx.fill(Path(roundedRect:box,cornerRadius:4),with:.color(.black.opacity(0.87)))
                }
                ctx.draw(Text(name).font(.system(size:11,weight:.bold)).foregroundColor(.white),at:pos)
            }
            for i in 0..<3 {
                mark("S"+String(i+1),xy(points.count*(2*i+1)/6),angle == nil ? -11 : 0)
            }
            mark("START",p,13)
        }.accessibilityLabel(EventTrack.publicLabel(track.name)+", three sectors"+(track.kartLayout == nil ? "" : ", other routes in grey"))
    }
}


/// Focus shows where confirm will act. The marker stays on the current
/// value even as the player navigates away from it.
extension View {
    func raceTile(focused: Bool, selected: Bool = false, checks: CGFloat = 0) -> some View {
        foregroundStyle(focused ? Color.paddockGreen : .racingCream)
            .background {
                ZStack(alignment:.trailing) {
                    focused ? Color.racingCream : selected ? Color.paddockGreen : Color.black.opacity(0.65)
                    if checks > 0 {
                        Chequer().frame(width:checks)
                            .foregroundStyle(focused ? Color.paddockGreen : .racingCream)
                            .opacity(focused ? 0.14 : 0.05)
                    }
                }.clipShape(RacePlate())
                 .background(RacePlate().fill(focused ? Color.racingOrange : .clear).offset(y:4))
            }
            .overlay(alignment:.bottom) {
                if selected { Color.racingOrange.frame(height:3).padding(.horizontal,6) }
            }
            .contentShape(RacePlate())
    }
}

struct SettingChoice: View {
    let text: String
    let selected: Bool
    var compact = false
    #if os(macOS)
    @Environment(\.racingFocus) private var focused
    #else
    @Environment(\.isFocused) private var focused
    #endif
    var body: some View {
        HStack(spacing:3) {
            if selected {
                Image(systemName:"checkmark").font(.system(size:compact ? 10 : 12,weight:.black))
                    .accessibilityHidden(true)
            }
            Text(text).font(.system(size:compact ? 15 : 17,weight:.bold).italic())
                .lineLimit(1).minimumScaleFactor(0.72)
        }.padding(.horizontal,7)
            .frame(maxWidth:.infinity,minHeight:compact ? 37 : 43)
            .raceTile(focused:focused,selected:selected)
    }
}

struct GridAction: View {
    let name: String
    let icon: String
    let height: CGFloat
    var detail = ""
    var selected = false
    var padConfirm = false
    #if os(macOS)
    @Environment(\.racingFocus) private var focused
    #else
    @Environment(\.isFocused) private var focused
    #endif
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let on = focused || selected
        let small = height < 56
        HStack(spacing:small ? 7 : 14) {
            Image(systemName:icon).frame(width:small ? 20 : 26).foregroundStyle(on ? Color.paddockGreen : .racingOrange)
            VStack(alignment:.leading,spacing:3) {
                Text(name).font(.raceHeading(height >= 90 ? 36 : height >= 65 ? 24 : 18))
                if !detail.isEmpty { Text(detail).font(.system(size:height >= 90 ? 22 : 13,weight:.medium)).opacity(0.85) }
            }.lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength:0)
            Image(systemName:padConfirm ? "a.circle.fill" : "chevron.right.2").bold().opacity(on ? 1 : 0)
                .accessibilityHidden(true)
                .offset(x:on || still ? 0 : -9)
                .animation(still ? nil : RaceMotion.focus,value:on)
        }.padding(.horizontal,small ? 16 : 28).frame(height:height)
            .raceTile(focused:on,checks:75).padding(.trailing,on ? 0 : small ? 6 : 16)
    }
}
