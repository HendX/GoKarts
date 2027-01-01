#if os(tvOS)
import SwiftUI
import RacingCore

// Native focus handles both the remote and game controllers. Do not poll a
// second set of button edges while the focus engine is dispatching actions.
extension View {
    // One native focus target routes Select and direction events to the
    // same reducer as touch and pad. Never poll a second set of edges.
    func remoteSurface(confirm:@escaping ()->Void,move:@escaping (Int,Int)->Void) -> some View {
        self.disabled(true).overlay {
            Button(action:confirm) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain).focusEffectDisabled()
                .onMoveCommand { direction in
                    switch direction {
                    case .left: move(-1,0)
                    case .right: move(1,0)
                    case .up: move(0,-1)
                    case .down: move(0,1)
                    default: break
                    }
                }
        }
    }
}

private struct TVPlateStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(RacePlate())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(RaceMotion.focus,value:configuration.isPressed)
    }
}

struct TVAction: View {
    let title: String
    var value: String = ""
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool

    var body: some View {
        Button(action:action) {
            RaceOptionLabel(title:title,value:value,height:78,active:focused)
        }
        .buttonStyle(TVPlateStyle())
        .focusEffectDisabled()
        .focused($focused)
        .opacity(enabled ? 1 : 0.55)
    }
}

private extension CaseIterable where Self: Equatable {
    var nextOption: Self {
        let options = Array(Self.allCases)
        return options[((options.firstIndex(of:self) ?? 0)+1)%options.count]
    }
}

private struct RemoteGuide: View {
    let tilt: Bool
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            Text("Siri Remote  ·  Auto throttle").foregroundStyle(Color.ice)
            Text(tilt ? "Tilt to steer  ·  Hold centre to coast" : "Slide to steer  ·  Hold centre to coast")
            Text("Hold Play/Pause to brake  ·  Back to pause")
        }.font(.system(size:26,weight:.medium))
    }
}

struct GridMenu: View {
    @ObservedObject var session: MobileSession
    @AppStorage("tv.course") private var saved = EventTrack.kart(.hindmarsh).name
    @AppStorage("mobile.laps") private var laps = 3
    @AppStorage("mobile.timed") private var timed = false
    @AppStorage("mobile.eventGrid") private var eventGrid = QuickGrid.four
    @AppStorage("mobile.grid") private var quickGrid = QuickGrid.four
    @AppStorage("mobile.traffic") private var traffic = TrialTraffic.solo
    @AppStorage("mobile.difficulty") private var difficulty = RaceDifficulty.club
    @AppStorage("mobile.preset") private var preset = RaceMeeting.Preset.cup
    private var editor = MeetingEditor()
    @State private var screen: Screen = .home
    @State private var studio = false
    @State private var selected: Mode = .trial
    @Environment(\.accessibilityReduceMotion) private var still
    @FocusState private var homeFocus: HomeItem?
    @FocusState private var circuitButton: Bool
    @FocusState private var rulesButton: Bool
    @FocusState private var startButton: Bool
    @State private var editingCircuit = false
    private enum Screen { case home, setup, rules, circuits }
    private enum HomeItem: Hashable { case mode(Mode), resume, studio, settings }
    private enum Mode: String, CaseIterable { case trial = "Time Trial", race = "Quick Race", event = "Race Event" }
    private static let library = OfflineCircuits.library
    @State private var browser = OfflineCircuits.menu(.kart(.hindmarsh))
    private var layouts: [EventTrack] { OfflineCircuits.layouts(for:track) }
    private var layoutName: String { OfflineCircuits.layoutName(track) }
    private var track: EventTrack { Self.library.first { $0.name == saved } ?? .kart(.hindmarsh) }
    private var rules: RaceMeeting.Rules { editor.rules }
    private var event: RaceMeeting { .make(preset,rules:rules,opponents:eventGrid.opponents) }

    private func venueAction(_ action: VenueMenu.Action) {
        if case .select(let name) = browser.send(action) {
            saved = name
            screen = .setup
            if session.canDrive { startButton = true }
            else { circuitButton = true }
        }
    }

    private func back() {
        if screen == .circuits && (browser.filter != nil || browser.choosingLayout) { venueAction(.back); return }
        switch screen {
        case .home: break
        case .circuits:
            if editingCircuit { screen = .setup; circuitButton = true }
            else { screen = .home }
        case .rules: screen = .setup; rulesButton = true
        case .setup: editingCircuit = false; browser = OfflineCircuits.menu(track); screen = .circuits
        }
    }



    private func tile(_ item: HomeItem,_ title: String,_ icon: String,detail: String = "",
                      action: @escaping () -> Void) -> some View {
        Button(action:action) {
            GridAction(name:title,icon:icon,height:item == .studio || item == .settings ? 90 : 104,
                       detail:detail,selected:homeFocus == item,padConfirm:session.gamepad != nil && !session.usingRemote)
        }.buttonStyle(TVPlateStyle()).focusEffectDisabled().focused($homeFocus,equals:item)
    }

    private var home: some View {
        VStack(alignment:.leading,spacing:12) {
            Image("Wordmark").resizable().scaledToFit().frame(height:158)
                .rotationEffect(.degrees(-6)).padding(.leading,24).padding(.bottom,24)
            ForEach(Mode.allCases,id:\.self) { mode in
                tile(.mode(mode),mode.rawValue,mode == .trial ? "stopwatch" : mode == .race ? "flag.checkered" : "trophy") {
                    if mode == .trial { session.restoreTrialLights() }
                    selected = mode
                    editingCircuit = false
                    browser = OfflineCircuits.menu(track); screen = .circuits
                }
            }
            if let save = session.checkpoint, let site = save.resumeTrack(features:.mobile),
               let next = save.restore(for:site,features:.mobile) {
                tile(.resume,"Resume "+next.rounds[next.index].title.lowercased(),"play.fill",detail:site.consumerTitle) {
                    session.continueMeeting(site)
                }.disabled(!session.canDrive).opacity(session.canDrive ? 1 : 0.55)
            }
            Divider().padding(.vertical,7)
            tile(.studio,"Garage","paintbrush.fill") { studio = true }
            tile(.settings,"Settings","slider.horizontal.3") { session.settingsOpen = true }
        }.frame(width:710).frame(maxWidth:.infinity,alignment:.leading)
         .onAppear { homeFocus = .mode(selected) }
    }

    @ViewBuilder private var actions: some View {
        switch screen {
        case .home, .circuits: EmptyView()
        case .rules:
            ForEach(RaceMeeting.Rules.Field.allCases,id:\.self) { field in
                let row = rules.choices(field)
                TVAction(title:field.rawValue,value:row.titles[row.selected]) { editor.adjust(field,by:1) }
            }
            TVAction(title:"Done",action:back)
        case .setup:
            TVAction(title:"Circuit",value:track.venueTitle) { editingCircuit = true; browser = OfflineCircuits.menu(track); screen = .circuits }
                .focused($circuitButton)
            if layouts.count > 1 {
                TVAction(title:"Layout",value:layoutName) {
                    let options = layouts
                    saved = options[((options.firstIndex(of:track) ?? 0)+1)%options.count].name
                }
            }
            if selected == .event {
                TVAction(title:"Format",value:preset.rawValue) { preset = preset.nextOption }
                if preset == .custom { TVAction(title:"Event rules") { screen = .rules }.focused($rulesButton) }
            }
            if selected != .trial {
                let format = RaceFormat.local(timed:timed,amount:laps)
                let fields = RaceSetupField.allCases
                ForEach(Array(stride(from:0,to:fields.count,by:2)),id:\.self) { start in
                    HStack {
                        ForEach(fields.dropFirst(start).prefix(2),id:\.self) { field in
                            switch field {
                            case .format:
                                TVAction(title:field.rawValue,value:RaceFormat.modeLabel(timed)) {
                                    let next = format.selecting(timed:!timed)
                                    timed = next.timed
                                    laps = next.amount
                                }
                            case .length:
                                TVAction(title:"−",value:format.label) { laps = format.adjusted(by:-1).amount }
                                    .disabled(laps <= RaceFormat.lengths.lowerBound)
                                TVAction(title:"+") { laps = format.adjusted(by:1).amount }
                                    .disabled(laps >= RaceFormat.lengths.upperBound)
                            case .skill:
                                TVAction(title:field.rawValue,value:difficulty.rawValue) { difficulty = difficulty.nextOption }
                            case .grid:
                                TVAction(title:field.rawValue,value:(selected == .event ? eventGrid : quickGrid).label) {
                                    if selected == .event { eventGrid = eventGrid.nextOption }
                                    else { quickGrid = quickGrid.nextOption }
                                }
                            }
                        }
                    }
                }
            } else {
                TVAction(title:"Traffic",value:traffic.label) { traffic = traffic.nextOption }
            }
            TVAction(title:"Lights",value:session.nightLighting ? "Night" : "Standard") { session.toggleLights(trial:selected == .trial) }
            TVAction(title:"Start "+selected.rawValue.lowercased()) {
                session.start(track,mode:selected == .trial ? .trial : .race,laps:laps,difficulty:difficulty,
                              event:selected == .event,preset:preset,rules:rules,timed:timed,eventGrid:eventGrid)
            }.disabled(!session.canDrive).focused($startButton)
        }
    }

    private var setup: some View {
        HStack(spacing:94) {
            VStack(alignment:.leading,spacing:15) {
                MenuMasthead(title:screen == .rules ? "Event rules" : selected.rawValue,height:114)
                actions
            }.frame(width:700).focusSection()
            VStack(alignment:.leading,spacing:22) {
                Group {
                    HStack {
                        Text(track.consumerTitle).font(.raceHeading(66)).minimumScaleFactor(0.65).lineLimit(1)
                        if selected == .event && screen != .home {
                            Spacer()
                            RouteOutline(track:track).id(track).frame(width:150,height:90)
                        }
                    }
                    if selected != .event || screen == .home {
                        RouteOutline(track:track).id(track).frame(height:290)
                    }
                    Text((track.australianState ?? "")+"   /   Electric").bold()
                    if track.routeCount > 1 {
                        Text(track.directionName(reverse:false)).foregroundStyle(Color.ice)
                    }
                    if selected == .event && (screen == .setup || screen == .rules) {
                        EventSchedule(meeting:event,format:timed ? .minutes(laps) : .laps(laps),size:29)
                        Text(event.customRules?.summary ?? preset.rule).font(.system(size:28,weight:.semibold))
                        if preset != .grandPrix {
                            Text(event.pointsSummary).font(.system(size:25,weight:.bold))
                                .lineLimit(1).minimumScaleFactor(0.72).foregroundStyle(Color.ice)
                        }
                    }
                }
                if !session.canDrive {
                    Label("Connect a remote or gamepad",systemImage:"gamecontroller").foregroundStyle(Color.ice)
                } else if session.usingRemote {
                    RemoteGuide(tilt:session.usingTilt)
                } else {
                    Text("Left trigger  Brake     Right trigger  Accelerate").font(.system(size:28,weight:.medium))
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }

    var body: some View {
        ZStack {
            if screen == .home {
                MobileShowroom(identity:session.identity,frozen:still || studio)
                    .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
            } else if screen == .setup && selected == .trial {
                MobileShowroom(identity:session.identity,frozen:still,track:track,traffic:traffic,night:session.nightLighting).id(track)
                    .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
            }
            CircuitLivery(lowStripes:screen == .circuits).ignoresSafeArea()
            switch screen {
            case .home: home
            case .circuits:
                VenueScreen(menu:browser,mode:selected.rawValue,inset:36,safe:EdgeInsets(),direct:false,send:venueAction)
                    .remoteSurface(confirm:{ venueAction(.confirm) },move:{ venueAction(.move($0,$1)) })
            case .setup, .rules: setup
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(Color.racingCream)
        .fullScreenCover(isPresented:$studio,onDismiss:{ homeFocus = .studio }) { DriverStudio(store:ClubStore.shared,site:track) }
        .onAppear {
            laps = RaceFormat.local(timed:timed,amount:laps).amount
            if session.reopenQuickSetup {
                session.reopenQuickSetup = false
                selected = .race
                screen = .setup
                circuitButton = true
            }
        }
        .onExitCommand(perform:screen == .home ? nil : back)
    }
}

struct Intermission: View {
    @ObservedObject var session: MobileSession
    @State private var reviewLap: Int?
    private var reviewing: Bool {
        session.phase == .finished && session.meeting == nil && !run.timing.raceLaps.isEmpty
    }
    let run: SoloRun
    var body: some View {
        HStack(spacing:90) {
            VStack(alignment:.leading,spacing:16) {
                Group {
                    MenuMasthead(title:session.phase == .paused ? "Paused" : RaceOrder.screenTitle(qualifying:session.meeting?.qualifying == true),height:84)
                    if !session.canDrive { Text("Reconnect your controller").foregroundStyle(Color.ice) }
                    if session.phase == .paused && session.usingRemote { RemoteGuide(tilt:session.usingTilt) }
                    ForEach(session.intermissionRows,id:\.self) { action in
                        Button { session.chooseIntermission(action,run:run) } label: {
                            GridAction(name:session.intermissionTitle(action),icon:action.icon,height:90,
                                       padConfirm:session.gamepad != nil && !session.usingRemote)
                        }.buttonStyle(TVPlateStyle()).focusEffectDisabled()
                            .disabled(!session.canDrive && [.resume,.restart,.nextRound].contains(action))
                    }
                }
            }.frame(width:650)
            VStack(alignment:.leading,spacing:18) {
                if session.phase == .finished {
                    // Keep two eight-driver tables within the TV safe area.
                    let crowded = session.meeting != nil && (run.field?.entrants.count ?? 0) > 3
                    SoloClassification(run:run,quick:session.quickResult,meeting:session.meeting,
                                       result:session.result,size:crowded ? 18 : 26)
                } else {
                    Text(EventTrack.publicLabel(run.course.lap.track.name)).font(.raceHeading(36))
                    if let m = session.meeting { Text(m.rounds[m.index].title).foregroundStyle(Color.ice) }
                }
                if run.field == nil {
                    LapHighlights(records:run.timing.records,last:run.drive.lastTime,valid:run.drive.lastWasClean)
                } else if reviewing {
                    SoloLapReader(trial:run.timing,selection:$reviewLap,size:22)
                } else {
                    if let best = run.timing.sessionBests.fastest.first { Text("Best lap   "+clockText(best.time)) }
                    if let last = run.drive.lastTime { Text("Last lap   "+clockText(last)) }
                }
            }.monospacedDigit().padding(40).frame(maxWidth:.infinity).background(.black.opacity(0.68))
        }.foregroundStyle(Color.racingCream).padding(44)
        .onExitCommand { if session.phase == .paused { session.resume() } else { session.exit() } }
    }
}

struct Instruments: View {
    @ObservedObject var session: MobileSession
    let run: SoloRun
    @ObservedObject var clock: MobileSession.HUDClock
    @FocusState private var drivingFocus: Bool

    var body: some View {
        GeometryReader { viewport in
            let scale = RaceHUDSize.large.scale(in:viewport.size)
            let drive = run.drive
            VStack(spacing:0) {
                SoloHeader(clock:clock,run:run,roundTitle:session.meeting.map { $0.rounds[$0.index].title } ?? "")
                    .scaledRaceHUD(scale)
                Spacer(minLength:0)
                HStack(alignment:.bottom) {
                    DrivingInstruments(pose:drive.pose,vehicle:drive.lap.vehicle,formula:drive.formula,
                                       showBattery:false,reverse:drive.inReverse,circuit:run.course.lap.track)
                    Spacer()
                    DrivingMap(course:run.course,pose:drive.pose,inPitLane:drive.inPitLane,cars:run.mapCars)
                        .frame(width:196,height:128).accessibilityLabel("Circuit map")
                }.scaledRaceHUD(scale)
            }
        }.font(.system(size:16)).foregroundStyle(.white)
        // The Metal view is noninteractive. Keep Back in the focus chain
        // during driving without adding a button or a second input poller.
        .focusable()
        .focusEffectDisabled()
        .focused($drivingFocus)
        .onAppear { drivingFocus = true }
        .onExitCommand {
            guard session.phase == .driving else { return }
            session.pause()
            #if DEBUG
            print("[Drive] Back → paused")
            #endif
        }
    }
}
#endif
