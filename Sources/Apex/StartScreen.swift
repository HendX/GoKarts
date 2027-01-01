#if os(iOS) || os(macOS) || os(tvOS)
import SwiftUI
import RacingCore

/// Transient screens keep the action stationary as the circuit becomes available.
/// A pending classification has no exit action until the result is committed.
enum SessionStage: Equatable {
    case loading
    case interrupted(String)
    case classifying(String)

    var heading: String {
        switch self {
        case .loading: "Loading"
        case .interrupted: "Session interrupted"
        case .classifying: "Results"
        }
    }

    var action: String? {
        switch self {
        case .loading: "Cancel"
        case .interrupted: "Main Menu"
        case .classifying: nil
        }
    }
}

struct SessionStageLayout {
    let inset, footer, column, logo, heading, body, action, gap: CGFloat
    let showsMap: Bool

    init(_ viewport: CGSize) {
        let unit = min(viewport.height,viewport.width*0.72)
        inset = min(100,max(16,unit*0.075))
        footer = max(inset,viewport.height*0.125)
        let available = viewport.width-2*inset
        showsMap = available >= 530 && viewport.width >= viewport.height*1.12
        column = showsMap ? min(840,max(270,available*0.45)) : min(available,680)
        logo = min(146,max(44,unit*0.105))
        heading = min(96,max(26,unit*0.066))
        body = min(46,max(15,unit*0.031))
        action = min(126,max(48,unit*0.095))
        gap = min(44,max(10,unit*0.028))
    }
}

struct SessionStageView: View {
    let stage: SessionStage
    let track: EventTrack?
    let circuit: Circuit?
    let exit: () -> Void
    var preview = false
    var grid: ProvisionalGrid?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var still: Bool { preview || reduceMotion }

    var body: some View {
        GeometryReader { box in
            let m = SessionStageLayout(box.size)
            // A timing table fits beside the venue at narrower widths
            // than the circuit map. Reserve its rows independently.
            let room = box.size.width-3*m.inset
            let column = min(m.column,room*0.49)
            let showGrid = grid != nil && room-column >= 225 && column >= 225 && box.size.height >= 310
            HStack(spacing:m.inset) {
                VStack(alignment:.leading,spacing:m.gap) {
                    MenuMasthead(title:showGrid ? "QUALIFYING RESULTS" : stage.heading,height:m.logo)
                    Spacer(minLength:0)
                    switch stage {
                    case .interrupted(let message):
                        if let track { SetupVenueHeading(track:track,size:m.heading) }
                        // A driver or storage error may contain several lines of system text.
                        ViewThatFits(in:.vertical) {
                            Text(message).fixedSize(horizontal:false,vertical:true)
                            ScrollView { Text(message).frame(maxWidth:.infinity,alignment:.leading) }
                        }.font(.system(size:m.body,weight:.medium))
                    case .loading, .classifying:
                        if let track { SetupVenueHeading(track:track,size:m.heading) }
                        if case let .classifying(round) = stage {
                            Text(round).font(.raceHeading(m.body)).foregroundStyle(Color.ice)
                        }
                        Label(stage == .loading ? "Preparing circuit" : (grid?.progress ?? "Waiting for the remaining drivers"),
                              systemImage:stage == .loading ? "timer" : "flag.checkered")
                            .font(.raceHeading(m.body)).lineLimit(2).minimumScaleFactor(0.8)
                            .foregroundStyle(Color.racingCream)
                        activity(m,width:showGrid ? column : m.column)
                    }
                    Spacer(minLength:0)
                    if let title = stage.action {
                        Button(action:exit) {
                            GridAction(name:title,icon:stage == .loading ? "xmark" : "house.fill",
                                       height:m.action,selected:true)
                        }.buttonStyle(.plain)
                    }
                }.frame(width:showGrid ? column : m.column)
                if let grid, showGrid {
                    EventTable(report:grid.report,size:min(m.body,(box.size.height-m.inset-m.footer)/19),
                               provisional:true,name:grid.name)
                        .foregroundStyle(Color.racingCream)
                } else if m.showsMap && (stage == .loading || circuit != nil) {
                    ZStack {
                        Color.clear
                        if let circuit {
                            CircuitShowcase(circuit:circuit,still:still)
                                .transition(.opacity)
                        }
                    }.frame(maxWidth:980,maxHeight:box.size.height*0.64)
                     .animation(still ? nil : RaceMotion.reveal,value:circuit != nil)
                     .accessibilityHidden(true)
                }
            }.padding([.horizontal,.top],m.inset).padding(.bottom,m.footer)
             .frame(maxWidth:.infinity,maxHeight:.infinity)
             .foregroundStyle(Color.racingCream)
        }
    }

    // An indeterminate sweep avoids displaying a fictional completion percentage.
    private func activity(_ m: SessionStageLayout,width: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval:1/24,paused:still)) { tick in
            let phase = tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:1.6)/1.6
            let x = still ? 0 : (1-cos(phase*2*Double.pi))*0.36
            ZStack(alignment:.leading) {
                Color.racingCream.opacity(0.18)
                Color.racingOrange.frame(width:width*0.28).offset(x:width*x)
            }.clipShape(RacePlate())
        }.frame(height:max(4,m.gap*0.25)).accessibilityHidden(true)
    }
}



/// Keep the menu stationary beneath the outgoing title. The angled edge
/// follows the same rake as the chequered finish line.
private struct TitleSweep: ViewModifier, Animatable {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { box in
                let stripe = min(box.size.width,box.size.height)*0.026
                HStack(spacing:0) {
                    Color.racingOrange.frame(width:stripe)
                    Color.racingCream.frame(width:stripe*0.36)
                }
                .frame(height:box.size.height*1.1)
                .rotationEffect(.radians(atan(0.2)))
                .position(x:Self.edge(box.size,progress)+stripe*0.60,y:box.size.height/2)
            }
        }.clipShape(Shutter(progress:progress))
    }

    private static func edge(_ size: CGSize, _ progress: CGFloat) -> CGFloat {
        progress*(size.width+size.height*0.4)-size.height*0.2
    }

    private struct Shutter: Shape {
        let progress: CGFloat
        func path(in rect: CGRect) -> Path {
            let x = TitleSweep.edge(rect.size,progress)
            var path = Path()
            path.addLines([CGPoint(x:min(rect.width,x+rect.height*0.1),y:0),CGPoint(x:rect.width,y:0),
                           CGPoint(x:rect.width,y:rect.height),CGPoint(x:min(rect.width,x-rect.height*0.1),y:rect.height)])
            path.closeSubpath()
            return path
        }
    }
}

/// Animate the live title before removing it. A removal transition can
/// otherwise reset its local state and briefly redraw the studio card.
struct LaunchMenu<Menu: View>: View {
    #if os(macOS)
    let session: Session
    #endif
    @Binding var showingTitle: Bool
    @ViewBuilder let menu: () -> Menu
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var entering = false
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack {
            if entering || !showingTitle {
                menu().allowsHitTesting(!showingTitle)
                    .accessibilityHidden(showingTitle)
            }
            if showingTitle {
                title
                    .modifier(TitleSweep(progress:still ? 0 : progress))
                    .opacity(still ? 1-Double(progress) : 1)
                    .ignoresSafeArea()
            }
        }
    }

    private var title: some View {
        #if os(macOS)
        StartScreen(session:session,begin:enter)
        #else
        StartScreen(begin:enter)
        #endif
    }

    private func enter() {
        entering = true
        withAnimation(still ? .linear(duration:0.16) : .easeInOut(duration:0.46)) {
            progress = 1
        } completion: {
            showingTitle = false
        }
    }
}

/// The studio card can be skipped immediately. The kart clock starts
/// with the dissolve so the first pass stays visible.
struct StartScreen: View {
    @State private var creditComplete = false
    @State private var leaving = false
    #if os(macOS)
    let session: Session
    #endif
    let begin: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.scenePhase) private var phase
    @State private var finished = false
    @State private var revealed = false
    @State private var epoch = Date()

    var body: some View {
        Button(action:advance) {
            GeometryReader { box in
                let w = box.size.width, h = box.size.height
                let unit = min(h, w * 0.78)
                ZStack {
                    if !creditComplete && !leaving { StudioCredit(unit: unit) }
                    TimelineView(.animation(minimumInterval: finished ? 1/24 : 1/60, paused: !revealed || leaving || still || phase != .active)) { tick in
                        let elapsed = max(0, tick.date.timeIntervalSince(epoch) - 0.20)
                        FinishTitle(time: still ? 3.2 : elapsed)
                    }
                    .compositingGroup()
                    .opacity(revealed ? 1 : 0)
                }.frame(width:w,height:h).clipped().contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .ignoresSafeArea()
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(finished ? "Emu Karts. \(FinishTitle.prompt)" : revealed ? "Emu Karts" : "The Half Bakery presents. Skip introduction")
        #if os(macOS)
        .focusable(false)
        // Window creation often precedes activation. Refresh the captured
        // scene phase so the controller and the visible button agree.
        .onChange(of:phase,initial:true) { _,_ in session.introAdvance = advance }
        .onDisappear {
            session.introAdvance = nil
            session.audio?.update(SoundState())
        }
        #elseif os(tvOS)
        .focusEffectDisabled()
        .onPlayPauseCommand { advance() }
        #else
        .keyboardShortcut(.defaultAction)
        .modifier(PadMenu { if $0 == .accept { advance() } })
        #endif
        .task(id: revealed && phase == .active) {
            guard revealed, phase == .active else { return }
            let wait = still ? 0.16 : FinishTitle.readyTime + 0.20 - Date().timeIntervalSince(epoch)
            do { try await Task.sleep(for: .seconds(max(0,wait))) } catch { return }
            finished = true
        }
        .task(id: playSound) {
            guard playSound, Date().timeIntervalSince(epoch) < 2.83 else { return }
            #if os(macOS)
            guard let audio = session.audio else { return }
            let gain = session.raceMix.menu
            defer { audio.update(SoundState()) }
            #else
            var mix = RaceMix.load(.standard)
            mix.kart *= mix.menu
            guard mix.kart > 0 else { return }
            let audio = MobileAudio()
            audio.start()
            defer { audio.stop() }
            #endif
            while !Task.isCancelled {
                let t = Date().timeIntervalSince(epoch) - 0.20
                guard t < 2.63 else { return }
                #if os(macOS)
                var state = FinishTitle.sound(t)
                state.level *= gain
                audio.update(state)
                #else
                audio.update(FinishTitle.sound(t),cue:nil,hit:nil,mix:mix)
                #endif
                do { try await Task.sleep(for:.milliseconds(16)) } catch { return }
            }
        }
        .task(id: phase) {
            guard phase == .active, !revealed else { return }
            do { try await Task.sleep(for: .seconds(1.85)) } catch { return }
            guard !revealed else { return }
            reveal(duration: 0.72)
        }
    }

    private var playSound: Bool { revealed && !leaving && !finished && !still && phase == .active }

    private func advance() {
        guard phase == .active, !leaving else { return }
        guard revealed else { reveal(duration: 0.16); return }
        // All button, keyboard, remote and pad activations go through this gate.
        guard finished else { return }
        leaving = true
        begin()
    }

    private func reveal(duration: Double) {
        epoch = Date()
        withAnimation(still ? nil : .easeInOut(duration: duration)) {
            revealed = true
        } completion: {
            creditComplete = true
        }
    }
}

/// A short studio credit in the style of a gilded cinema title.
private struct StudioCredit: View {
    let unit: CGFloat
    private let gold = Color(red: 0.93, green: 0.66, blue: 0.30)

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(red: 0.045, green: 0.23, blue: 0.18),
                                    Color(red: 0.005, green: 0.045, blue: 0.044)],
                           center: .center, startRadius: 0, endRadius: unit * 0.94)
            VStack(spacing: unit * 0.024) {
                Canvas { context, size in
                    context.translateBy(x: size.width/2, y: size.height*0.92)
                    context.scaleBy(x: size.height/110, y: size.height/110)
                    for i in -10...10 {
                        var ray = context
                        ray.scaleBy(x: 1.25, y: 1)
                        ray.rotate(by: .degrees(Double(i)*8))
                        let length: CGFloat = i.isMultiple(of:2) ? 100 : 84
                        var path = Path()
                        path.addLines([CGPoint(x:-2,y:-65),CGPoint(x:0,y:-length),CGPoint(x:2,y:-65)])
                        ray.fill(path,with:.color(gold))
                    }
                    // A scored half-loaf rising above the horizon.
                    var loaf = Path()
                    loaf.move(to:CGPoint(x:-71,y:0))
                    loaf.addCurve(to:CGPoint(x:71,y:0),control1:CGPoint(x:-80,y:-74),control2:CGPoint(x:80,y:-74))
                    loaf.closeSubpath()
                    context.fill(loaf,with:.color(gold))
                    context.fill(Path(CGRect(x:-71,y:5,width:142,height:4)),with:.color(gold))
                    context.blendMode = .destinationOut
                    for x: CGFloat in [-33,0,33] {
                        let y: CGFloat = x == 0 ? -61 : -53
                        var score = Path()
                        score.move(to:CGPoint(x:x+4,y:y))
                        score.addQuadCurve(to:CGPoint(x:x-11,y:-13),control:CGPoint(x:x-15,y:-43))
                        score.addQuadCurve(to:CGPoint(x:x+21,y:y),control:CGPoint(x:x-3,y:-36))
                        context.fill(score,with:.color(.black))
                    }
                }
                .frame(width:unit*0.38,height:unit*0.16)
                HStack(spacing: unit * 0.04) {
                    rule
                    Text("THE").tracking(unit * 0.014).padding(.leading, unit * 0.014)
                    rule
                }
                .font(.system(size: unit * 0.036, weight: .bold, design: .serif))
                Text("Half Bakery")
                    .font(.custom("Baskerville-BoldItalic", fixedSize: unit * 0.173))
                    .foregroundStyle(LinearGradient(colors: [.racingCream, Color(red: 1, green: 0.83, blue: 0.54)],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.6), radius: 0, x: unit * 0.004, y: unit * 0.008)
                    .fixedSize()
                Text("PRESENTS")
                    .font(.system(size: unit * 0.038, weight: .semibold, design: .serif))
                    .tracking(unit * 0.023).padding(.leading, unit * 0.023)
                    .padding(.top, unit * 0.038)
            }
            .foregroundStyle(gold)
        }
    }

    private var rule: some View {
        Rectangle().frame(width: unit * 0.21, height: max(1, unit * 0.003))
    }
}

/// The kart enters from deep left, turns across the lens, then accelerates
/// away. Smoke samples the rear axle at the time each puff was emitted.
struct FinishTitle: View {
    static let readyTime = 3.08
    static let prompt = "Continue"
    let time: Double
    private let green = Color.paddockGreen
    private let cream = Color.racingCream

    #if os(macOS)
    private var wordmark: Image { Image(nsImage:GridMark.wordmark) }
    private var emu: Image { Image(nsImage:GridMark.emu) }
    #else
    private var wordmark: Image { Image("Wordmark") }
    private var emu: Image { Image("Emu") }
    #endif

    private static func ease(_ t: Double) -> Double {
        let p = min(1, max(0,t))
        return p*p*(3-2*p)
    }

    static func sound(_ t: Double) -> SoundState {
        let slip = ease((t-0.72)/0.35) * (1-ease((t-1.42)/0.65))
        let level = ease((t-0.12)/0.86) * (1-ease((t-1.84)/0.68))
        let speed = 16 - 6*slip + 5*ease((t-1.5)/0.6)
        return SoundState(vehicle:.electric,speed:Float(speed),throttle:Float(0.92-0.77*slip),
                          slide:Float(slip),skid:Float(0.17*slip),level:Float(level*0.72))
    }

    var body: some View {
        GeometryReader { box in
            let w = box.size.width, h = box.size.height
            let unit = max(1,min(w/1.65,h))
            let idle = max(0,time-3.2)
            let breath = 0.5 - 0.5*cos(idle*2*Double.pi/3.4)
            let settle = 1 - pow(1-Self.ease((time-1.18)/1.63),2)
            ZStack {
                green
                Canvas { ctx, size in
                    let tile = unit*0.042
                    let travel = tile*2*(idle/4).truncatingRemainder(dividingBy:1)
                    for i in -2...Int(h/tile) {
                        let top = CGFloat(i)*tile + travel
                        let left = w*0.5 + unit*0.615 + (h*0.5-top)*0.20
                        for j in 0..<3 where (i+j).isMultiple(of:2) {
                            let x = left + CGFloat(j)*tile
                            var path = Path()
                            path.addLines([CGPoint(x:x,y:top), CGPoint(x:x+tile,y:top),
                                           CGPoint(x:x+tile*0.8,y:top+tile), CGPoint(x:x-tile*0.2,y:top+tile)])
                            ctx.fill(path, with:.color(cream.opacity(0.2)))
                        }
                    }
                }
                wordmark.resizable().scaledToFit()
                    .frame(width:unit*(0.70+0.38*settle))
                    .scaleEffect(1 + 0.009*sin(idle*2*Double.pi/7))
                    .rotationEffect(.degrees(-6-10*(1-settle)))
                    .position(x:w*0.5-(1-settle)*w*0.77,y:h*0.405 + unit*0.18*(1-settle))
                    .opacity(Self.ease((time-1.45)/0.58))
                if time < Self.readyTime {
                    Canvas { ctx, size in
                        ctx.translateBy(x:w/2,y:h*0.52)
                        ctx.scaleBy(x:unit/400,y:unit/400)
                        let span = 200*w/unit
                        drawSmoke(in:ctx,span:span)
                        if time < 2.4 { drawKart(in:ctx,pose:Pass(time,span)) }
                    }
                }
                HStack(spacing:12) {
                    Image(systemName:"play.fill")
                        .font(.system(size:min(28,max(14,unit*0.034)),weight:.black))
                        .overlay { Image(systemName:"play.fill").font(.system(size:min(28,max(14,unit*0.034)),weight:.black)).foregroundStyle(Color.racingOrange).opacity(breath) }
                        .offset(x:4*breath)
                    Text(FinishTitle.prompt.uppercased())
                        .font(.raceHeading(min(48,max(18,unit*0.046))))
                        .tracking(1.1)
                }
                .foregroundStyle(green)
                .padding(.horizontal,30).frame(height:min(92,max(44,unit*0.105)))
                .background(cream,in:RacePlate())
                .opacity(Self.ease((time-Self.readyTime)/0.12))
                .position(x:w/2,y:h*0.5+unit*0.32)
            }
        }
    }

    private struct Pass {
        let x, depth, yaw, steer, roll: CGFloat

        init(_ t: Double, _ span: CGFloat) {
            let approach = ease((t-0.08)/1.48)
            let exit = max(0,t-1.46)
            let swing = ease((t-0.74)/0.81)
            x = (span+158) * ((t-1.34)*0.82 + exit*exit*0.98)
            depth = -520 + 682*approach - 245*exit*exit
            yaw = 0.96 + 0.16*approach - 1.56*swing + 0.36*ease((t-1.55)/0.60)
            steer = -0.42*sin(swing * .pi) + 0.24*sin(exit*4)
            roll = (x + depth*0.38)/23
        }

        // Perspective projection about a camera 600 units behind the screen.
        func project(_ xLocal: CGFloat, _ height: CGFloat, _ side: CGFloat) -> CGPoint {
            let z = depth + xLocal*sin(yaw) + side*cos(yaw)
            let zoom = 600/(600-z)
            let horizontal = xLocal*cos(yaw) - side*sin(yaw)
            return CGPoint(x:x+horizontal*zoom, y:(190-height)*zoom-115)
        }
    }

    private func drawSmoke(in ctx: GraphicsContext, span: CGFloat) {
        for i in 0..<48 {
            let birth = 0.85 + Double(i)*0.026
            let age = time-birth
            guard age >= 0, age < 0.96 else { continue }
            let axle = Pass(birth,span).project(-84,12,i.isMultiple(of:2) ? 48 : -48)
            let phase = Double(i)*2.4
            let radius = (17+age*98)*(1+0.26*sin(phase))
            let x = axle.x + age*(45 + 46*cos(phase))
            let y = axle.y - age*(155+66*sin(phase))
            let fade = Self.ease(age/0.09)*(1-Self.ease((age-0.16)/0.80))
            let puff = Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
            let vapor = Gradient(colors:[cream.opacity(0.49*fade), cream.opacity(0.26*fade), cream.opacity(0)])
            ctx.fill(puff,with:.radialGradient(vapor,center:CGPoint(x:x,y:y),startRadius:0,endRadius:radius))
        }
    }

    private func drawKart(in ctx: GraphicsContext, pose: Pass) {
        let p = pose.project
        let shade = Color(red:0.73,green:0.75,blue:0.58)
        func face(_ color: Color, _ points: CGPoint...) {
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            ctx.fill(path,with:.color(color))
            ctx.stroke(path,with:.color(green),style:StrokeStyle(lineWidth:2,lineJoin:.round))
        }
        func wheel(_ x: CGFloat, _ side: CGFloat, _ radius: CGFloat) {
            let steer = x > 0 ? pose.steer : 0
            func rim(_ angle: CGFloat, _ width: CGFloat, _ r: CGFloat) -> CGPoint {
                let along = cos(angle)*r
                return p(x + along*cos(steer)-width*sin(steer),radius+sin(angle)*r,
                         side + width*cos(steer)+along*sin(steer))
            }
            let angles = (0..<28).map { CGFloat($0) * .pi / 14 }
            let near = angles.map { rim($0,14,radius) }
            let far = angles.map { rim($0,-14,radius) }
            var tread = Path()
            tread.addLines(far)
            tread.closeSubpath()
            for j in angles.indices {
                let k = (j+1)%angles.count
                tread.addLines([near[j],far[j],far[k],near[k]])
                tread.closeSubpath()
            }
            ctx.fill(tread,with:.color(green))
            for (fraction, color) in [(1.0,green),(0.86,cream),(0.54,green),(0.22,cream)] {
                var cap = Path()
                cap.addLines(angles.map { rim($0,14,radius*fraction) })
                ctx.fill(cap,with:.color(color))
            }
            var spoke = Path()
            spoke.addLines([rim(-pose.roll,14,0),rim(-pose.roll,14,radius*0.7)])
            ctx.stroke(spoke,with:.color(cream),lineWidth:3)
        }

        wheel(-79,-46,26)
        wheel(78,-46,22)
        face(shade,p(-112,19,-59),p(119,19,-59),p(119,19,59),p(-112,19,59))
        face(cream,p(-112,19,59),p(119,19,59),p(119,7,59),p(-112,7,59))
        face(cream,p(-92,23,20),p(-88,67,20),p(-73,67,20),p(-44,21,20))
        face(cream,p(-69,24,0),p(-52,78,0),p(-22,84,0),p(6,40,0),p(58,27,0))
        face(green,p(23,45,-22),p(37,67,-22),p(37,67,22),p(23,45,22))
        face(cream,p(-46,67,15),p(-35,76,15),p(-8,56,23),p(32,66,20),p(35,54,20),p(-10,41,22))
        let neck = p(-39,73,0)
        let scale = 600/(600-pose.depth+39*sin(pose.yaw))
        var driver = ctx
        driver.translateBy(x:neck.x,y:neck.y)
        driver.scaleBy(x:scale,y:scale)
        driver.rotate(by:.radians(pose.steer*0.22))
        driver.translateBy(x:39,y:73)
        drawMascot(in:driver)

        face(cream,p(-56,42,26),p(45,42,26),p(54,37,61),p(-55,37,61))
        face(cream,p(-55,37,61),p(54,37,61),p(60,15,61),p(-60,15,61))
        for x: CGFloat in [-31,-15] {
            face(green,p(x,32,62),p(x+7,32,62),p(x,20,62),p(x-7,20,62))
        }
        face(shade,p(43,58,16),p(116,26,30),p(116,18,30),p(52,18,16))
        face(cream,p(43,58,-16),p(116,26,-30),p(116,26,30),p(43,58,16))
        face(green,p(51,55,-4),p(108,30,-6),p(108,30,6),p(51,55,4))
        wheel(-79,46,26)
        wheel(78,46,22)
        face(cream,p(113,27,-61),p(128,25,-61),p(128,25,61),p(113,27,61))
        face(shade,p(128,25,-61),p(128,10,-61),p(128,10,61),p(128,25,61))
    }

    // Isolate the existing mascot from its square green backing and flag.
    // Coordinates refer to the brand image drawn in a 280-point square.
    private func drawMascot(in context: GraphicsContext) {
        var head = context
        head.translateBy(x:-92,y:-148)
        head.scaleBy(x:0.46,y:0.46)
        var outline = Path()
        outline.move(to: CGPoint(x:44,y:149))
        outline.addCurve(to:CGPoint(x:209,y:64),control1:CGPoint(x:2,y:43),control2:CGPoint(x:145,y:-36))
        outline.addCurve(to:CGPoint(x:225,y:116),control1:CGPoint(x:226,y:73),control2:CGPoint(x:233,y:97))
        outline.addCurve(to:CGPoint(x:254,y:141),control1:CGPoint(x:248,y:116),control2:CGPoint(x:255,y:124))
        [ CGPoint(x:209,y:141),CGPoint(x:220,y:162)].forEach { outline.addLine(to: $0) }
        outline.addCurve(to:CGPoint(x:171,y:161),control1:CGPoint(x:217,y:184),control2:CGPoint(x:186,y:165))
        outline.addQuadCurve(to:CGPoint(x:138,y:207),control:CGPoint(x:149,y:165))
        [ CGPoint(x:94,y:227),CGPoint(x:76,y:216),CGPoint(x:34,y:224),
                          CGPoint(x:56,y:198),CGPoint(x:33,y:190),CGPoint(x:69,y:176)].forEach { outline.addLine(to: $0) }
        outline.closeSubpath()
        head.clip(to: outline)
        // Retain the visor and feather shapes in two inks. The green
        // channel separates the light feathers from both orange and green.
        var ink = ColorMatrix()
        ink.r1 = 0
        ink.r2 = 1.39
        ink.r5 = -0.38
        ink.g2 = 1.06
        ink.g5 = -0.10
        ink.b2 = 1.01
        ink.b3 = 0
        ink.b5 = -0.15
        head.addFilter(.colorMatrix(ink))
        head.draw(emu, in:CGRect(x:0,y:0,width:280,height:280))
    }
}
#endif
