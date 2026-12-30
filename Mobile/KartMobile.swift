import SwiftUI
import GameController
import AVFAudio
import RacingCore

@main struct KartMobile: App {
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var club = ClubStore.shared
    @StateObject private var session = MobileSession()

    var body: some SwiftUI.Scene {
        WindowGroup {
            ZStack {
                Color.base.ignoresSafeArea()
                switch session.phase {
                case .menu: GridMenu(session:session).background { CircuitLivery().ignoresSafeArea() }
                case .loading:
                    VStack(spacing:20) {
                        ProgressView("Preparing circuit")
                        Button("Cancel") { session.exit() }
                    }
                case .failed:
                    VStack {
                        Text(session.message)
                        Button("Return to grid") { session.exit() }
                    }
                default:
                    DriveView(session:session).ignoresSafeArea()
                    if let run = session.run {
                        if session.phase == .driving {
                            Instruments(session:session,run:run)
                        } else {
                            Color.black.opacity(0.58).ignoresSafeArea()
                            CircuitLivery().ignoresSafeArea().allowsHitTesting(false)
                            Intermission(session:session,run:run)
                        }
                    }
                }
            }
            .tint(.acid).preferredColorScheme(.dark).statusBarHidden()
            .persistentSystemOverlays(.hidden)
            .task { await club.activate() }
            .onChange(of:club.equipped,initial:true) { _,value in session.identity = value }
            .onChange(of:phase,initial:true) { _,value in session.focus(value == .active) }
            .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.interruptionNotification)) { notification in
                if notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                    session.pause()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.didReceiveMemoryWarningNotification)) { _ in session.memoryWarning() }
            .onReceive(NotificationCenter.default.publisher(for:ProcessInfo.thermalStateDidChangeNotification)) { _ in session.thermalChanged() }
            .onReceive(NotificationCenter.default.publisher(for:AVAudioSession.mediaServicesWereResetNotification)) { _ in session.resetAudio() }
            .onReceive(NotificationCenter.default.publisher(for:.GCControllerDidDisconnect)) { _ in session.pause() }
        }
    }
}

private struct GridMenu: View {
    @ObservedObject var session: MobileSession
    @AppStorage("mobile.course") private var name = EventTrack.kart(.hindmarsh).name
    @AppStorage("mobile.mode") private var saved = GameMode.trial.rawValue
    @AppStorage("mobile.laps") private var laps = 3
    @AppStorage("mobile.difficulty") private var difficulty = RaceDifficulty.club
    @State private var studio = false
    @State private var choosingKart = false
    @State private var region = "All"
    private static let library = EventTrack.all.filter {
        GameFeatures.shipping.admitsOffline($0)
    }
    private var entries: [EventTrack] {
        Self.library.filter { region == "All" || $0.australianState == region }
    }
    @AppStorage("mobile.preset") private var preset = RaceMeeting.Preset.cup
    private var event: Bool { saved == "Race Event" }
    private var mode: GameMode { event || saved == GameMode.race.rawValue ? .race : .trial }
    private var title: String { event ? "Race Event" : mode == .race ? "Quick Race" : "Time Trial" }

    var body: some View {
        GeometryReader { box in
            let tight = box.size.height < 425
            let current = entries.first { $0.name == name } ?? entries[0]
            HStack(spacing:tight ? 14 : 30) {
                VStack(spacing:6) {
                    HStack {
                        HStack(spacing:4) {
                            Image("Wordmark").resizable().scaledToFit()
                        }.frame(height:tight ? 32 : 52).accessibilityLabel("Emu Karts")
                        Spacer()
                        Menu {
                            ForEach(["All"]+Set(Self.library.compactMap(\.australianState)).sorted(),id:\.self) { state in
                                Button(state) {
                                    region = state
                                    if !entries.contains(where:{ $0.name == name }), let first = entries.first { name = first.name }
                                }
                            }
                        } label: {
                            Label(region,systemImage:"mappin.and.ellipse").frame(minHeight:44)
                        }
                    }
                    ScrollViewReader { reader in
                        GeometryReader { viewport in
                            let stride: CGFloat = tight ? 87 : 105
                            let height = CircuitViewport.height(viewport.size.height,stride:stride,count:entries.count)
                            ScrollView {
                                VStack(spacing:5) {
                                    ForEach(entries,id:\.self) { site in
                                        let selected = current == site
                                        Button { name = site.name } label: {
                                            CircuitTile(site:site,kart:.electric,focused:selected,compact:true)
                                                .frame(height:tight ? 82 : 100)
                                        }.id(site).buttonStyle(.plain)
                                    }
                                }
                            }.frame(height:height)
                            .onAppear { reader.scrollTo(current,anchor:.center) }
                            .onChange(of:current) { _,choice in reader.scrollTo(choice,anchor:.center) }
                            .modifier(PadMenu { key in
                                guard !studio, !choosingKart, let i = entries.firstIndex(of:current) else { return }
                                switch key {
                                case .preset:
                                    if event {
                                        let options = RaceMeeting.Preset.allCases
                                        preset = options[((options.firstIndex(of:preset) ?? 0)+1)%options.count]
                                    }
                                case .resumeEvent:
                                    if event { session.continueMeeting(current) }
                                case .studio: studio = true
                                case .colourLeft, .colourRight: break
                                case .previous: name = entries[(i+entries.count-1)%entries.count].name
                                case .next: name = entries[(i+1)%entries.count].name
                                case .mode: saved = event ? GameMode.trial.rawValue : mode == .race ? "Race Event" : GameMode.race.rawValue
                                case .accept: session.start(current,mode:mode,laps:laps,difficulty:difficulty,event:event,preset:preset)
                                case .back: region = "All"
                                case .shorter: laps = max(1,laps-1)
                                case .longer: laps = min(12,laps+1)
                                case .difficulty:
                                    let levels = RaceDifficulty.allCases
                                    difficulty = levels[((levels.firstIndex(of:difficulty) ?? 0)+1)%levels.count]
                                }
                            })
                        }
                    }
                }.frame(width:box.size.width*0.4)
                VStack(alignment:.leading,spacing:10) {
                    Picker("Event",selection:Binding(get:{ event ? saved : mode.rawValue },set:{ saved = $0 })) {
                        ForEach(GameMode.allCases.filter(GameFeatures.shipping.allows),id:\.self) { Text($0 == .race ? "Quick Race" : $0.rawValue).tag($0.rawValue) }
                        Text("Event").tag("Race Event")
                    }.pickerStyle(.segmented)
                    ScrollView {
                        VStack(alignment:.leading,spacing:tight ? 5 : 12) {
                            Text(current.consumerTitle).font(tight ? .headline : .title.bold())
                            if event {
                                HStack {
                                    ForEach(RaceMeeting.Preset.allCases,id:\.self) { option in
                                        Button { preset = option } label: {
                                            Text(option.rawValue).bold().italic().frame(maxWidth:.infinity,minHeight:44)
                                                .foregroundStyle(option == preset ? Color.paddockGreen : Color.racingCream)
                                                .background(option == preset ? Color.racingCream : Color.paddockGreen,in:RacePlate())
                                        }.buttonStyle(.plain)
                                    }
                                }
                                Text(preset.rule).font(.caption.bold())
                            }
                            RouteOutline(track:current).id(current).frame(height:tight ? 76 : min(280,box.size.height*0.32))
                            Button { choosingKart = true } label: {
                                HStack {
                                    Text("Kart type")
                                    Spacer()
                                    Label("Electric",systemImage:"bolt.fill")
                                    Image(systemName:"chevron.right")
                                }.frame(minHeight:44)
                            }.buttonStyle(.bordered)
                            Toggle("Night lighting",isOn:$session.nightLighting)
                            if mode == .race {
                                Stepper("\(laps) laps",value:$laps,in:1...12)
                                Picker("Rivals",selection:$difficulty) {
                                    ForEach(RaceDifficulty.allCases,id:\.self) { Text($0.rawValue) }
                                }.pickerStyle(.segmented)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                    HStack {
                        Button { studio = true } label: {
                            Image(systemName:"person.crop.circle").font(.title2).frame(width:44,height:44)
                        }.accessibilityLabel("Driver studio")
                        if event, let save = session.checkpoint, let next = save.restore(for:current) {
                            Button { session.continueMeeting(current) } label: {
                                Text("Resume "+save.preset.rawValue+" · "+next.rounds[next.index].title)
                                    .bold().frame(minHeight:44)
                            }.foregroundStyle(Color.racingCream)
                        }
                        Button { session.start(current,mode:mode,laps:laps,difficulty:difficulty,event:event,preset:preset) } label: {
                        Label("Start "+title,systemImage:"flag.checkered")
                            .font(.headline).frame(maxWidth:.infinity,minHeight:44)
                    }.buttonStyle(.borderedProminent).foregroundStyle(.black)
                    }
                }
            }
            .padding(tight ? 10 : 24)
        }.frame(maxWidth:1200,maxHeight:880)
        .fullScreenCover(isPresented:$studio) { DriverStudio(store:ClubStore.shared) }
        .sheet(isPresented:$choosingKart) {
            VStack(spacing:18) {
                Text("Choose kart").font(.title.bold())
                Button { choosingKart = false } label: {
                    Label("Electric",systemImage:"checkmark.circle.fill").font(.headline)
                        .frame(maxWidth:300,minHeight:44)
                }.buttonStyle(.borderedProminent).foregroundStyle(.black)
            }.modifier(PadMenu { key in
                if key == .accept || key == .back { choosingKart = false }
            })
        }
        .onAppear { laps = min(12,max(1,laps)) }
    }
}

private struct RouteOutline: View {
    let track: EventTrack
    @State private var plan: CircuitMapPlan?
    var body: some View {
        Canvas { ctx,size in
            guard let plan else { return }
            let route = plan.outline.applying(plan.transform(size))
            ctx.stroke(route,with:.color(.white.opacity(0.14)),lineWidth:9)
            ctx.stroke(route,with:.linearGradient(Gradient(colors:[.mint,.racingCream,.racingOrange]),
                startPoint:.zero,endPoint:CGPoint(x:size.width,y:size.height)),lineWidth:4)
        }
        .task { plan = CircuitMapPlan(track.circuit(reverse:false,terrain:nil)) }
    }
}

private struct Intermission: View {
    @State private var showingSettings = false
    @State private var pauseIndex = 0
    @AppStorage(ImpactLevel.key) private var impacts = ImpactLevel.normal
    @AppStorage(SpeedDisplay.key) private var units = SpeedDisplay.metric
    @ObservedObject var session: MobileSession
    let run: SoloRun
    var body: some View {
        ScrollView {
            VStack(spacing:14) {
                Text(session.identity.badge).font(.headline)
                if let time = run.field?.playerFinish {
                    Text(session.meeting?.qualifying == true ? "Q  "+(run.drive.best.map(clockText) ?? "No time") : "P\(run.position ?? 1)  ·  "+clockText(time)).font(.largeTitle.bold().monospacedDigit())
                } else {
                    Text(run.drive.outsideVenue ? "OFF COURSE" : "PAUSED").font(.title.bold())
                    if run.drive.outsideVenue {
                        Text("Resume to drive back. This lap cannot set a best time.")
                    }
                    Button("Resume") { session.resume() }.buttonStyle(.borderedProminent).tint(pauseIndex == 0 ? Color.racingCream : .gray).foregroundStyle(.black)
                }
                if let meeting = session.meeting, session.phase == .finished {
                    Text(meeting.rounds[meeting.index].title).font(.headline)
                    if let result = session.result {
                        Text(meeting.qualifying ? "Final grid" : result.complete ? "Overall results" : "Event standings").bold()
                        ForEach(meeting.qualifying ? result.grid : result.standings,id:\.self) { id in
                            HStack {
                                Text(run.field?.entrants.first(where:{ $0.number == id })?.name ?? "You")
                                Spacer()
                                Text(meeting.qualifying ? result.qualifyingTimes[id].map(clockText) ?? "No time" : String(result.scores[id] ?? 0)+" pts")
                                if let slot = result.grid.firstIndex(of:id) { Text("Next P"+String(slot+1)) }
                            }.foregroundStyle(id == 27 ? Color.acid : .white)
                        }
                        if !result.complete {
                            Button("Next race") { session.nextRace() }.buttonStyle(.borderedProminent).foregroundStyle(.black)
                        }
                    } else { ProgressView("Finishing the field") }
                }
                if let best = run.timing.sessionBests.fastest.first { Text("Best lap  "+clockText(best.time)) }
                DisclosureGroup("Settings",isExpanded:$showingSettings) {
                Toggle("Driving line",isOn:Binding(get:{run.guide},set:{run.guide = $0; session.objectWillChange.send()}))
                Toggle("Sound",isOn:Binding(get:{!session.muted},set:{
                    session.muted = !$0
                    UserDefaults.standard.set(!$0,forKey:"muted")
                }))
                if !session.muted {
                    Text("Impact sound").font(.caption.bold())
                    Picker("Impact sound",selection:$impacts) {
                        ForEach(ImpactLevel.allCases,id:\.self) { Text($0.rawValue) }
                    }.pickerStyle(.segmented)
                }
                Picker("Speed",selection:$units) {
                    ForEach(SpeedDisplay.allCases,id:\.self) { Text($0.rawValue) }
                }.pickerStyle(.segmented)
                Toggle("Reduce cockpit movement",isOn:$session.steadyView)
                Button("Camera · "+run.camera.rawValue) { session.camera() }
                Picker("Steering",selection:$session.response) {
                    ForEach(TouchSteering.allCases,id:\.self) { Text($0.rawValue) }
                }.pickerStyle(.segmented)
                Toggle("Steer with right hand",isOn:$session.mirrored)
                Picker("Graphics",selection:$session.graphics) {
                    ForEach(MobileGraphics.allCases,id:\.self) { Text($0.rawValue) }
                }.pickerStyle(.segmented)
                if session.profile != session.graphics {
                    Text("Battery mode active to reduce heat or memory use.").font(.footnote)
                }
                }.tint(pauseIndex == 1 ? Color.racingOrange : .racingCream)
                if session.phase == .finished { Button("Restart") { session.reset(run.course) } }
                Button("Main Menu") { session.exit() }.tint(pauseIndex == 2 ? Color.racingOrange : .racingCream)
            }.buttonStyle(.bordered).controlSize(.large).padding()
        }.frame(maxWidth:410,maxHeight:350)
        .modifier(PadMenu { key in
            switch key {
            case .previous, .next:
                if session.phase == .paused {
                    showingSettings = false
                    pauseIndex = min(2,max(0,pauseIndex + (key == .next ? 1 : -1)))
                }
            case .accept:
                if session.phase == .paused {
                    if pauseIndex == 2 { session.exit() }
                    else if pauseIndex == 1 { showingSettings.toggle() }
                    else { session.resume() }
                }
                else if session.meeting == nil { session.reset(run.course) }
                else if session.result?.complete == true { session.exit() }
                else { session.nextRace() }
            case .back:
                if showingSettings { showingSettings = false }
                else if session.phase == .paused { session.resume() }
                else { session.exit() }
            case .difficulty:
                if session.phase == .finished { session.reset(run.course) }
                else { showingSettings.toggle() }
            case .mode: run.guide.toggle(); session.objectWillChange.send()
            default: break
            }
        })
    }
}

private struct Instruments: View {
    @ObservedObject var session: MobileSession
    let run: SoloRun
    @GestureState private var steeringActive = false
    @ViewBuilder private var pedals: some View {
        Pedal(text:"BRAKE",tint:.stop,amount:session.brake) { session.brake = $0 }
        Pedal(text:"GAS",tint:.acid,amount:session.gas) { session.gas = $0 }
    }
    var body: some View {
        GeometryReader { box in
            let width = min(240,box.size.width*0.32)
            let height = min(135,max(78,box.size.height*0.23))
            VStack {
                HStack(spacing:12) {
                    Button { session.pause() } label: { Image(systemName:"pause.fill").frame(width:44,height:44) }
                    if let field = run.field {
                        Text((session.meeting?.qualifying == true ? "Q" : "P\(run.position ?? 1)")+"  ·  \(run.drive.laps+1)/\(field.format.amount)")
                    } else if let best = run.timing.records.fastest.first {
                        Text("PB "+clockText(best.time)).font(.caption.bold())
                    }
                    Spacer()
                    Text(clockText(run.drive.elapsed))
                    SpeedReadout(speed:run.drive.pose.speed,size:box.size.height < 425 ? 26 : 36)
                    Button { session.camera() } label: { Image(systemName:"camera.rotate").frame(width:44,height:44) }
                }.font(.system(size:box.size.height < 425 ? 15 : 20,weight:.heavy).width(.condensed).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal,6).background(.black.opacity(0.7),in:Capsule())
                if let n = run.lights {
                    StartLights(lit:n,handover:run.field == nil,diameter:box.size.height < 425 ? 24 : 34)
                } else if run.drive.wrongWay || run.drive.invalidNoticeRemaining > 0 || run.drive.awaitingTimingLine {
                    Text(run.drive.wrongWay ? "Wrong way" : run.drive.awaitingTimingLine ? "Cross the timing line" : "Lap invalid")
                        .bold().padding(6).background(.black.opacity(0.7),in:Capsule())
                }
                Spacer()
                HStack {
                    if session.mirrored { pedals; Spacer() }
                    ZStack {
                        Capsule().fill(.black.opacity(0.55))
                        HStack { Image(systemName:"chevron.left"); Spacer(); Image(systemName:"chevron.right") }.padding()
                        Circle().fill(Color.acid).frame(width:40,height:40)
                            .offset(x:CGFloat(session.steering)*(width-48)/2)
                    }.frame(width:width,height:height).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).updating($steeringActive) { _,active,_ in active = true }.onChanged { value in
                        session.steering = session.response.value(translation:Float(value.translation.width),width:Float(width))
                    }.onEnded { _ in session.steering = 0 })
                    .onChange(of:steeringActive) { _,active in if !active { session.steering = 0 } }
                    .accessibilityLabel("Steering")
                    if !session.mirrored { Spacer(); pedals }
                }.frame(height:height)
            }.padding(10)
        }
    }
}

private struct Pedal: View {
    let text: String
    let tint: Color
    let amount: Float
    let change: (Float) -> Void
    @GestureState private var pressed = false
    var body: some View {
        GeometryReader { area in
            ZStack(alignment:.bottom) {
                Color.black.opacity(0.6)
                tint.frame(height:area.size.height*CGFloat(amount))
                Text(text).font(.subheadline.bold()).foregroundStyle(amount > 0.5 ? .black : tint)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            }.clipShape(RoundedRectangle(cornerRadius:18)).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($pressed) { _,active,_ in active = true }.onChanged { value in
                change(Float(max(0,min(1,1-value.translation.height/area.size.height))))
            }.onEnded { _ in change(0) })
            .onChange(of:pressed) { _,active in if !active { change(0) } }
        }.frame(width:90).accessibilityLabel(text)
    }
}
