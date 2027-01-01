import SwiftUI
import GameController
import AVFAudio
import MetalKit
import os
import RacingCore

@main struct KartMobile: App {
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var club = ClubStore.shared
    @StateObject private var session = MobileSession()
    @State private var showingTitle = true

    var body: some SwiftUI.Scene {
        WindowGroup {
            ZStack {
                Color.base.ignoresSafeArea()
                if session.settingsOpen && session.phase != .menu {
                    CircuitLivery().ignoresSafeArea()
                    RaceSettings(session:session)
                } else {
                    switch session.phase {
                    case .menu:
                        LaunchMenu(showingTitle:$showingTitle) {
                            // Keep the current setup, scroll offset and opener while
                            // Settings is presented from a controller shortcut.
                            GridMenu(session:session)
                                .disabled(session.settingsOpen)
                                .accessibilityHidden(session.settingsOpen)
                                .opacity(session.settingsOpen ? 0 : 1)
                            if session.settingsOpen {
                                CircuitLivery().ignoresSafeArea()
                                RaceSettings(session:session)
                            }
                        }
                    case .loading, .failed:
                        CircuitLivery().ignoresSafeArea()
                        SessionStageView(stage:session.phase == .loading ? .loading : .interrupted(session.message),
                                         track:session.loadingTrack,circuit:session.loadingCircuit,exit:{ session.exit() })
                            #if os(tvOS)
                            .onExitCommand { session.exit() }
                            #else
                            .modifier(PadMenu { if $0 == .back || $0 == .accept { session.exit() } })
                            #endif
                    default:
                        DriveView(session:session).ignoresSafeArea()
                        if let run = session.run {
                            if session.phase == .driving {
                                Instruments(session:session,run:run,clock:session.hud)
                                #if os(iOS)
                                    .defersSystemGestures(on:.bottom)
                                #endif
                            } else {
                                Color.black.opacity(0.58).ignoresSafeArea()
                                CircuitLivery().ignoresSafeArea().allowsHitTesting(false)
                                if session.classifying, let meeting = session.meeting {
                                    SessionStageView(stage:.classifying(meeting.rounds[meeting.index].title),
                                                     track:session.loadingTrack,circuit:run.course.lap.track,exit:{},returnProgress:session.returnProgress)
                                    #if os(tvOS)
                                    .focusable().focusEffectDisabled().onExitCommand { }
                                    #endif
                                } else {
                                    Intermission(session:session,run:run)
                                }
                            }
                        }
                    }
                }
            }
            #if os(tvOS)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            #endif
            .tint(.acid).preferredColorScheme(.dark)
            #if os(iOS)
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
            #endif
            .task {
                #if DEBUG
                print("[Launch] entitlement check started")
                #endif
                await club.activate()
                #if DEBUG
                print("[Launch] entitlement check finished")
                #endif
            }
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
            .onReceive(NotificationCenter.default.publisher(for:.GCControllerDidDisconnect)) { note in
                #if os(tvOS)
                if let device = note.object as? GCController, session.raceController === device { session.pause() }
                #else
                if (note.object as? GCController)?.extendedGamepad != nil { session.pause() }
                #endif
                session.objectWillChange.send()
            }
            .onReceive(NotificationCenter.default.publisher(for:.GCControllerDidConnect)) { _ in session.objectWillChange.send() }
        }
    }
}

struct MobileShowroom: View {
    let identity: DriverLook
    let frozen: Bool
    var track: EventTrack = .kart(.hindmarsh)
    var traffic: TrialTraffic? = nil
    var night = false
    @State private var assets: (Course,MetalRenderer)?
    private static let preparation = DispatchQueue(label:"Apex.showroom",qos:.utility)

    var body: some View {
        ZStack {
            if let (course,renderer) = assets {
                HomeRace(scene:scene(course),preview:false,frozen:frozen,traffic:traffic,renderer:renderer)
                LinearGradient(colors:[Color.base,Color.base.opacity(0.55),Color.base.opacity(0.06)],
                               startPoint:.leading,endPoint:.trailing)
            }
        }.task {
            guard assets == nil else { return }
            // Pipeline creation and asset reads are synchronous. Keep them off
            // the cooperative executor and serialize rapid menu re-entry.
            let cancelled = OSAllocatedUnfairLock(initialState:false)
            let result: (Course,MetalRenderer)? = await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    Self.preparation.async {
                        #if DEBUG
                        print("[Launch] showroom preparation started")
                        defer { print("[Launch] showroom preparation finished") }
                        #endif
                        guard !cancelled.withLock({ $0 }), let gpu = MTLCreateSystemDefaultDevice(),
                              let renderer = try? MetalRenderer(gpu), !cancelled.withLock({ $0 }) else {
                            continuation.resume(returning:nil)
                            return
                        }
                        let course = Course(track:track.circuit(reverse:false,terrain:nil),.electric,versus:.electric,previewOnly:true)
                        continuation.resume(returning:(course,renderer))
                    }
                }
            } onCancel: { cancelled.withLock { $0 = true } }
            if !Task.isCancelled { assets = result }
        }
    }

    private func scene(_ course: Course) -> Scene {
        var result = Scene(course:course,pose:course.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
        result.nightLighting = night
        result.hero = true
        result.showroomVehicle = .electric
        result.wear(identity)
        return result
    }
}

/// Same option artwork for touch and TV, with platform-specific focus owners.
struct RaceLengthLabel: View {
    let value: String
    let height: CGFloat
    var active = false
    var body: some View {
        HStack(spacing:height*0.24) {
            Text(RaceSetupField.length.rawValue).font(.raceHeading(height*0.35))
            Text(value).font(.raceHeading(height*0.37)).monospacedDigit()
                .foregroundStyle(active ? Color.paddockGreen : Color.ice)
        }.lineLimit(1).minimumScaleFactor(0.72)
            .padding(.horizontal,height*0.23)
            .frame(maxWidth:.infinity,minHeight:height)
            .raceTile(focused:active,checks:height*1.5)
            .accessibilityElement(children:.combine)
    }
}

struct RaceOptionLabel: View {
    let title, value: String
    var icon: String? = nil
    let height: CGFloat
    let active: Bool
    var padConfirm = false

    var body: some View {
        let size = min(32,height*0.38)
        HStack(spacing:height*0.2) {
            if let icon {
                Image(systemName:icon).frame(width:height*0.46)
                    .foregroundStyle(active ? Color.paddockGreen : .racingOrange)
            }
            Text(title).font(.raceHeading(size))
            Spacer(minLength:2)
            if !value.isEmpty { Text(value).font(.system(size:size*0.91,weight:.semibold)) }
            Image(systemName:active ? (padConfirm ? "a.circle.fill" : "chevron.right.2") : "chevron.right")
                .font(.system(size:size*0.85,weight:.heavy))
        }.lineLimit(1).minimumScaleFactor(0.7)
         .padding(.horizontal,height*0.42).frame(maxWidth:.infinity,minHeight:height)
         .raceTile(focused:active,checks:height*1.5)
    }
}

#if !os(tvOS)
private struct GridMenu: View {
    @State private var padActive = false
    @ObservedObject var session: MobileSession
    @AppStorage("mobile.course") private var name = EventTrack.kart(.hindmarsh).name
    @AppStorage("mobile.mode") private var saved = GameMode.trial.rawValue
    @AppStorage("mobile.timed") private var timed = false
    @AppStorage("mobile.laps") private var laps = 3
    @AppStorage("mobile.eventGrid") private var eventGrid = QuickGrid.four
    @AppStorage("mobile.grid") private var quickGrid = QuickGrid.four
    @AppStorage("mobile.traffic") private var traffic = TrialTraffic.solo
    @AppStorage("mobile.difficulty") private var difficulty = RaceDifficulty.club
    @State private var studio = false
    @State private var browser = OfflineCircuits.menu(.kart(.hindmarsh))
    private static let library = OfflineCircuits.library
    private var layouts: [EventTrack] { OfflineCircuits.layouts(for:track) }
    @AppStorage("mobile.preset") private var preset = RaceMeeting.Preset.initial
    private var editor = MeetingEditor()
    private var rules: RaceMeeting.Rules { editor.rules }

    private enum Page { case home, setup, circuits, rules }
    @State private var page = Page.home
    @State private var focus = 0
    @State private var editingCircuit = false
    @Environment(\.accessibilityReduceMotion) private var still

    private var track: EventTrack {
        Self.library.first { $0.name == name } ?? Self.library.first ?? .kart(.hindmarsh)
    }
    private var event: Bool { saved == "Race Event" }
    private var mode: GameMode { event || saved == GameMode.race.rawValue ? .race : .trial }
    private var title: String { event ? "Race Event" : mode == .race ? "Quick Race" : "Time Trial" }
    private var modeIndex: Int { event ? 2 : mode == .race ? 1 : 0 }

    private struct Item {
        let label: String
        let symbol: String
        let value: String
        let change: (Int) -> Void
        let stepper: Bool
        init(_ label: String,_ symbol: String,_ value: String = "", stepper: Bool = false, change: @escaping (Int) -> Void) {
            self.stepper = stepper
            self.label = label
            self.symbol = symbol
            self.value = value
            self.change = change
        }
    }

    private func cycle<T: CaseIterable & Equatable>(_ value: Binding<T>,_ delta: Int) {
        let options = Array(T.allCases)
        if let i = options.firstIndex(of:value.wrappedValue) {
            value.wrappedValue = options[(i+delta+options.count)%options.count]
        }
    }

    private func open(_ destination: Page, at index: Int = 0) {
        page = destination
        focus = index
    }

    private func selectMode(_ key: String) {
        if key == GameMode.trial.rawValue { session.restoreTrialLights() }
        saved = key
        browse(editing:false)
    }

    private func browse(editing: Bool) {
        editingCircuit = editing
        browser.restore(layout:track.name)
        open(.circuits)
    }

    private func choose(_ site: EventTrack) {
        name = site.name
        open(.setup,at:SetupFocus.landing(editing:editingCircuit) == .launch ? itemsForSetup.count : 0)
    }

    private func start() {
        session.start(track,mode:mode,laps:laps,difficulty:difficulty,event:event,
                      preset:preset,rules:rules,timed:timed,eventGrid:eventGrid)
    }

    private var home: [Item] {
        var list = [
            Item("Time Trial","stopwatch") { _ in selectMode(GameMode.trial.rawValue) },
            Item("Quick Race","flag.checkered") { _ in selectMode(GameMode.race.rawValue) },
            Item("Race Event","trophy.fill") { _ in selectMode("Race Event") }
        ]
        if let save = session.checkpoint, let site = save.resumeTrack(features:.mobile),
           let next = save.restore(for:site,features:.mobile) {
            list.append(Item("Resume","play.fill",next.rounds[next.index].title) { _ in session.continueMeeting(site) })
        }
        list.append(Item("Garage","paintbrush.fill") { _ in studio = true })
        list.append(Item("Settings","slider.horizontal.3") { _ in session.settingsOpen = true })
        return list
    }

    private var itemsForSetup: [Item] {
        var list = [Item("Circuit","map",track.venueTitle) { _ in
            browse(editing:true)
        }]
        let options = layouts
        if options.count > 1 {
            list.append(Item("Layout","point.topleft.down.to.point.bottomright.curvepath",OfflineCircuits.layoutName(track)) { delta in
                let index = options.firstIndex(of:track) ?? 0
                name = options[(index+delta+options.count)%options.count].name
            })
        }
        if mode == .race {
            let format = RaceFormat.local(timed:timed,amount:laps)
            for field in RaceSetupField.rows(event:event ? preset : nil) {
                switch field {
                case .preset:
                    list.append(Item(field.rawValue,"trophy",preset.rawValue) { cycle($preset,$0) })
                case .rules:
                    list.append(Item(field.rawValue,"list.number") { _ in open(.rules) })
                case .format:
                    list.append(Item(field.rawValue,"flag.checkered",RaceFormat.modeLabel(timed)) { _ in
                        let next = format.selecting(timed:!timed)
                        timed = next.timed
                        laps = next.amount
                    })
                case .length:
                    list.append(Item(field.rawValue,"timer",format.label,stepper:true) { delta in
                        laps = RaceFormat.local(timed:timed,amount:laps).adjusted(by:delta).amount
                    })
                case .skill:
                    list.append(Item(field.rawValue,"gauge.with.dots.needle.67percent",difficulty.rawValue) { cycle($difficulty,$0) })
                case .grid:
                    let grid = event ? $eventGrid : $quickGrid
                    list.append(Item(field.rawValue,"person.2.fill",grid.wrappedValue.label) { cycle(grid,$0) })
                }
            }
        } else {
            list.append(Item("Traffic","person.2.fill",traffic.label) { cycle($traffic,$0) })
        }
        list.append(Item("Lights",session.nightLighting ? "moon.stars.fill" : "sun.max.fill",
                         session.nightLighting ? "Night" : "Standard") { _ in session.toggleLights(trial:mode == .trial) })
        return list
    }

    private var items: [Item] {
        switch page {
        case .home: return home
        case .setup: return itemsForSetup
        case .rules:
            return RaceMeeting.Rules.Field.allCases.map { field in
                let row = rules.choices(field)
                let icon: String
                switch field {
                case .qualifier: icon = "stopwatch"
                case .second: icon = "arrow.up.arrow.down"
                case .scoring: icon = "list.number"
                case .finale: icon = "flag.checkered"
                }
                return Item(field.rawValue,icon,row.titles[row.selected]) { editor.adjust(field,by:$0) }
            }
        case .circuits: return []
        }
    }

    private func back() {
        switch page {
        case .home: break
        case .setup: browse(editing:false)
        case .circuits:
            if editingCircuit { open(.setup) }
            else { open(.home,at:modeIndex) }
        case .rules:
            open(.setup,at:itemsForSetup.firstIndex { $0.label == RaceSetupField.rules.rawValue } ?? 0)
        }
    }

    private func venueAction(_ action: VenueMenu.Action) {
        switch browser.send(action) {
        case .select(let key):
            if let site = Self.library.first(where:{ $0.name == key }) { choose(site) }
        case .exit: back()
        case .stay: break
        }
    }

    private func handle(_ key: PadMenu.Key) {
        guard !studio, !session.settingsOpen else { return }
        padActive = true
        if page == .circuits {
            switch key {
            case .previousMode: venueAction(.move(-1,0))
            case .mode: venueAction(.move(1,0))
            case .previous: venueAction(.move(0,-1))
            case .next: venueAction(.move(0,1))
            case .shorter, .longer: venueAction(.cycle(.state,key == .shorter ? -1 : 1))
            case .accept: venueAction(.confirm)
            case .back: venueAction(.back)
            default: break
            }
            return
        }
        if key == .back { back(); return }
        let list = items
        let last = page == .home ? list.count-1 : list.count
        switch key {
        case .previous, .next:
            let delta = key == .previous ? -1 : 1
            focus = page == .home ? max(0,min(last,focus+delta))
                : MenuFocus.move(focus,by:delta,count:last+1)
        case .accept:
            if list.indices.contains(focus) { list[focus].change(1) }
            else if page == .setup { start() }
            else { back() }
        case .mode, .previousMode:
            if page != .home && list.indices.contains(focus) && !list[focus].value.isEmpty {
                list[focus].change(key == .mode ? 1 : -1)
            }
        case .studio: studio = true
        case .scoring: session.settingsOpen = true
        case .shorter, .longer:
            if page == .setup && mode == .race { laps = RaceFormat.local(timed:timed,amount:laps).adjusted(by:key == .shorter ? -1 : 1).amount }
        case .difficulty: if page == .setup && mode == .race { cycle($difficulty,1) }
        case .resumeEvent:
            if let site = session.checkpoint?.resumeTrack(features:.mobile) { session.continueMeeting(site) }
        default: break
        }
    }

    private func tile(_ item: Item, index: Int, active: Bool, height: CGFloat, large: Bool) -> some View {
        func activate(_ step:Int) {
            focus = index
            padActive = false
            item.change(step)
        }
        return HStack(spacing:4) {
            if item.stepper {
                Button { activate(-1) } label: {
                    Image(systemName:"minus").frame(width:48,height:height).background(Color.black.opacity(0.65),in:RacePlate())
                }.disabled(laps <= RaceFormat.lengths.lowerBound).accessibilityLabel("Shorter race")
            }
            if item.stepper {
                RaceLengthLabel(value:item.value,height:height,active:active)
                    .accessibilityAdjustableAction { activate($0 == .increment ? 1 : -1) }
            } else {
                Button { activate(1) } label: {
                    if large {
                        GridAction(name:item.label,icon:item.symbol,height:height,detail:item.value,
                                   selected:active,padConfirm:padActive && session.gamepad != nil)
                    } else {
                        RaceOptionLabel(title:item.label,value:item.value,icon:item.symbol,height:height,
                                        active:active,padConfirm:padActive && session.gamepad != nil)
                    }
                }
            }
            if item.stepper {
                Button { activate(1) } label: {
                    Image(systemName:"plus").frame(width:48,height:height).background(Color.black.opacity(0.65),in:RacePlate())
                }.disabled(laps >= RaceFormat.lengths.upperBound).accessibilityLabel("Longer race")
            }
        }.buttonStyle(.plain)
    }

    private func header(_ tight: Bool) -> some View {
        MenuMasthead(title:page == .circuits ? title+" / Circuits" : page == .rules ? RaceSetupField.rules.rawValue : title,
                     height:tight ? 44 : 60,back:back)
    }

    private func choices(_ size: CGSize, tight: Bool) -> some View {
        let list = items
        let gap: CGFloat = tight ? (page == .home ? 6 : 4) : 12
        let head: CGFloat = page == .home ? min(92,size.height*0.15) : tight ? 44 : 60
        let height = max(44,min(page == .home ? 74 : 60,(size.height-head-6)/CGFloat(list.count)-gap))
        return VStack(alignment:.leading,spacing:gap) {
            if page == .home {
                Image("Wordmark").resizable().scaledToFit().frame(height:head)
                    .rotationEffect(.degrees(-6)).padding(.leading,10).accessibilityLabel("Emu Karts")
            } else { header(tight).frame(height:head) }
            MenuScroll(index:MenuFocus.scrollTarget(focus,count:list.count,directional:padActive),count:list.count) {
                    VStack(spacing:gap) {
                        ForEach(list.indices,id:\.self) { i in
                            tile(list[i],index:i,active:padActive && session.gamepad != nil && focus == i,height:height,large:page == .home).id(i)
                        }
                    }.padding(.bottom,5)
            }.id(page)
             .frame(maxHeight:page == .home ? CGFloat(list.count)*(height+gap)-gap+5 : .infinity)
        }
    }



    private func showcase(_ site: EventTrack, tight: Bool) -> some View {
        VStack(alignment:.leading,spacing:tight ? 6 : 14) {
            SetupBriefing(track:site,size:tight ? 30 : 50,
                          meeting:event ? RaceMeeting.make(preset,rules:rules,opponents:eventGrid.opponents) : nil,
                          preset:preset,format:mode == .race ? RaceFormat.local(timed:timed,amount:laps) : nil)
            let done = page == .rules
            let button = Item(done ? "Done" : RaceSetupField.launchTitle(title),done ? "checkmark" : "flag.checkered") { _ in
                if done { back() } else { start() }
            }
            tile(button,index:items.count,active:padActive && session.gamepad != nil && focus == items.count,height:tight ? 46 : 62,large:true)
        }
    }

    var body: some View {
        GeometryReader { box in
            let tight = box.size.height < 490
            let inset: CGFloat = tight ? 10 : 30
            let height = page == .circuits ? MenuViewport(size:box.size).browserHeight
                : min(710,box.size.height-2*inset-(tight && page != .home ? 24 : 0))
            Group {
                if page == .circuits { VenueScreen(menu:browser,mode:title,inset:inset,safe:box.safeAreaInsets,send:venueAction) }
                else {
                    HStack(spacing:box.size.width*0.055) {
                        choices(CGSize(width:box.size.width,height:height),tight:tight)
                            .frame(width:box.size.width*0.44)
                        if page == .home { Spacer(minLength:0) }
                        else { showcase(track,tight:tight) }
                    }.padding(.horizontal,inset)
                }
            }.frame(height:height)
             .frame(maxWidth:.infinity,maxHeight:.infinity)
             .animation(still ? nil : RaceMotion.focus,value:focus)
        }.frame(maxWidth:page == .circuits ? .infinity : 1240,maxHeight:880)
        .foregroundStyle(Color.racingCream)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background {
            ZStack {
                if page == .home {
                    MobileShowroom(identity:session.identity,frozen:still || studio)
                } else if page == .setup && mode == .trial {
                    MobileShowroom(identity:session.identity,frozen:still,track:track,traffic:traffic,night:session.nightLighting).id(track)
                }
                CircuitLivery(lowStripes:page == .circuits)
            }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
        }
        .simultaneousGesture(DragGesture(minimumDistance:0).onChanged { _ in padActive = false })
        .onChange(of:session.gamepad.map(ObjectIdentifier.init)) { _,_ in padActive = false }
        .modifier(PadMenu(horizontalNavigation:true,action:handle))
        .fullScreenCover(isPresented:$studio) { DriverStudio(store:ClubStore.shared,site:track) }
        .onAppear {
            laps = RaceFormat.local(timed:timed,amount:laps).amount
            if session.reopenQuickSetup {
                session.reopenQuickSetup = false
                saved = GameMode.race.rawValue
                open(.setup,at:0)
            } else if page == .home { focus = modeIndex }
        }
    }
}

#endif
extension MobileSession {
    var intermissionRows: [EventMenuAction] {
        phase == .paused ? EventMenuAction.pauseRows :
            EventMenuAction.finishRows(quick:meeting == nil && quickResult != nil,hasNext:result?.complete == false)
    }

    func intermissionTitle(_ action: EventMenuAction) -> String {
        phase == .finished && meeting == nil && quickResult != nil ? action.quickTitle : action.title(in:meeting)
    }

    func chooseIntermission(_ action: EventMenuAction, run: SoloRun) {
        guard intermissionRows.contains(action) else { return }
        intermissionSelection = action
        switch action {
        case .settings: settingsOpen = true
        case .resume: resume()
        case .garage: exit(toSetup:true)
        case .nextRound: nextRace()
        case .restart: reset(run.course)
        case .exit: exit()
        default: break
        }
    }
}

struct MeetingEditor: DynamicProperty {
    @AppStorage("mobile.qualifier") private var qualifier = RaceMeeting.Rules.Qualifier.two
    @AppStorage("mobile.secondGrid") private var second = RaceMeeting.Rules.SecondGrid.pair
    @AppStorage("mobile.finale") private var finale = RaceMeeting.Rules.Finale.standard
    @AppStorage("mobile.scoring") private var scoring = RaceMeeting.Rules.Scoring.classic
    var rules: RaceMeeting.Rules { .init(qualifier:qualifier,second:second,finale:finale,scoring:scoring) }

    func adjust(_ field: RaceMeeting.Rules.Field, by step: Int) {
        let change = rules.choices(field).step(step)
        switch field {
        case .qualifier: qualifier = change.qualifier
        case .second: second = change.second
        case .scoring: scoring = change.scoring
        case .finale: finale = change.finale
        }
    }
}

/// The route gets the available space unless the event schedule needs it.
struct SetupBriefing: View {
    let track: EventTrack
    let size: CGFloat
    let meeting: RaceMeeting?
    let preset: RaceMeeting.Preset
    let format: RaceFormat?

    var body: some View {
        VStack(alignment:.leading,spacing:size*0.22) {
            HStack {
                SetupVenueHeading(track:track,size:size)
                Spacer(minLength:0)
                if meeting != nil {
                    // Scale the labels together with the miniature map.
                    RouteOutline(track:track).id(track).frame(width:300,height:202.5)
                        .scaleEffect(size/150).frame(width:size*2,height:size*1.35)
                }
            }
            if let meeting, let format {
                EventSchedule(meeting:meeting,format:format,size:max(12,size*0.37))
                Text(meeting.customRules?.summary ?? preset.rule)
                    .font(.system(size:max(12,size*0.36),weight:.semibold)).lineLimit(2).minimumScaleFactor(0.7)
                if preset != .grandPrix {
                    Text(meeting.pointsSummary).font(.system(size:max(11,size*0.34),weight:.bold))
                        .lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color.ice)
                }
                Spacer(minLength:0)
            } else {
                RouteOutline(track:track).id(track).padding(size*0.3)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                if track.routeCount > 1 {
                    Text(track.directionName(reverse:false)).foregroundStyle(Color.ice)
                        .font(.raceHeading(size*0.42)).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            if format?.timed == true {
                Text(RaceFormat.timedHint).font(.system(size:max(12,size*0.36),weight:.semibold))
                    .foregroundStyle(Color.muted).lineLimit(2)
            }
        }
    }
}

struct RouteOutline: View {
    let track: EventTrack
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var circuit: Circuit?
    var body: some View {
        Group {
            if let circuit { CircuitShowcase(circuit:circuit,still:still) }
            else { Color.clear }
        }
        .task(id:track) {
            let site = track
            let value = await Task.detached { site.circuit(reverse:false,terrain:nil) }.value
            if !Task.isCancelled { circuit = value }
        }
        .accessibilityLabel(track.directionName(reverse:false))
    }
}

#if !os(tvOS)
private struct Intermission: View {
    @ObservedObject var session: MobileSession
    @State private var reviewLap: Int?
    private var reviewing: Bool {
        session.phase == .finished && session.meeting == nil && !run.timing.raceLaps.isEmpty
    }
    let run: SoloRun
    private var rows: [EventMenuAction] {
        session.intermissionRows
    }
    private var selected: EventMenuAction {
        if let saved = session.intermissionSelection, rows.contains(saved) { return saved }
        return rows[0]
    }
    private func perform(_ action: EventMenuAction) {
        session.chooseIntermission(action,run:run)
    }
    private func summary(_ width: CGFloat) -> some View {
        let type: CGFloat = width >= 1050 ? 20 : width >= 915 ? 16 : 14
        return ScrollView {
            VStack(alignment:.leading,spacing:8) {
                Color.clear.frame(height:1).id("top")
                if session.phase == .finished {
                    SoloClassification(run:run,quick:session.quickResult,meeting:session.meeting,
                                       result:session.result,size:type)
                } else {
                    Text(run.drive.outsideVenue ? "Off course" : EventTrack.publicLabel(run.course.lap.track.name))
                        .font(.raceHeading(type*1.55))
                    if run.drive.outsideVenue {
                        Text("Resume to drive back. This lap cannot set a best time.")
                    }
                }
                if reviewing {
                    SoloLapReader(trial:run.timing,selection:$reviewLap,size:type).id("lap")
                }
                if !reviewing {
                    Text(session.identity.badge).font(.raceHeading(type)).foregroundStyle(Color.ice)
                }
                if let colour = run.timing.reward {
                    Label(colour.rawValue.capitalized+" paint unlocked",systemImage:"lock.open.fill")
                        .foregroundStyle(Color.acid)
                }
                if run.field == nil {
                    LapHighlights(trial:run.timing,last:run.drive.lastTime,valid:run.drive.lastWasClean)
                } else if !reviewing, let best = run.timing.sessionBests.fastest.first { Text("Best lap  "+clockText(best.time)) }
                Color.clear.frame(height:1).id("bottom")
            }.padding(8)
        }.frame(maxWidth:760,maxHeight:720).foregroundStyle(Color.racingCream)
    }
    private var buttons: some View {
        VStack(alignment:.leading,spacing:8) {
            MenuMasthead(title:session.phase == .paused ? "Paused" : RaceOrder.screenTitle(qualifying:session.meeting?.qualifying == true),height:42)
            ForEach(rows,id:\.self) { row in
                let focused = session.gamepad != nil && row == selected
                Button { perform(row) } label: {
                    GridAction(name:session.intermissionTitle(row),icon:row.icon,height:48,
                               selected:focused,padConfirm:session.gamepad != nil)
                }.buttonStyle(.plain).accessibilityAddTraits(focused ? .isSelected : [])
            }
        }.frame(maxWidth:280)
    }
    var body: some View {
        ScrollViewReader { scroll in
            GeometryReader { box in
                let width = box.size.width
                if width >= 550 {
                    HStack(spacing:18) {
                        buttons.frame(width:min(280,width*0.34))
                        summary(width)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    VStack { summary(width); buttons }
                }
            }.padding(12)
            .modifier(PadMenu(horizontalNavigation:reviewing) { key in
                guard !session.settingsOpen else { return }
                switch key {
                case .previousMode, .mode, .shorter, .longer:
                    guard reviewing else { return }
                    let count = run.timing.raceLaps.count
                    reviewLap = LapSelection.moving(reviewLap ?? (count-1),
                        by:key == .previousMode || key == .shorter ? -1 : 1,count:count)
                    scroll.scrollTo("lap",anchor:.center)
                case .previous, .next:
                    session.intermissionSelection = selected.moving(key == .next ? 1 : -1,in:rows)
                case .accept: perform(selected)
                case .back: perform(session.phase == .paused ? .resume : .exit)
                case .difficulty: perform(session.phase == .finished ? .restart : .settings)
                case .qualifying: scroll.scrollTo("top",anchor:.top)
                case .finalPoints: scroll.scrollTo("bottom",anchor:.bottom)
                default: break
                }
            })
        }
    }
}

private struct Instruments: View {
    @ObservedObject var session: MobileSession
    let run: SoloRun
    @ObservedObject var clock: MobileSession.HUDClock
    private func traceInput(_ name: String, _ time: TimeInterval) {
        #if DEBUG
        session.traceTouch(name,timestamp:time)
        #endif
    }
    // UIKit keeps a drag with the surface where it began, even when the
    // thumb crosses the centre line or leaves a pedal.
    private var touchZones: some View {
        GeometryReader { bounds in
            let half = bounds.size.width/2
            HStack(alignment:.bottom,spacing:0) {
                if session.mirrored { pedalZones.frame(width:half,height:bounds.size.height*0.58) }
                DrivingTouch(control:.steering(session.response),firstMove:{ traceInput("STEER",$0) },
                             held:{ session.touchSteeringHeld = $0 }) {
                    session.steering = $0
                }
                .frame(width:half,height:bounds.size.height)
                .accessibilityLabel("Steering")
                .accessibilityHint("Drag horizontally from anywhere on this half. Lift to centre.")
                if !session.mirrored { pedalZones.frame(width:half,height:bounds.size.height*0.58) }
            }
        }.ignoresSafeArea()
    }

    private var pedalZones: some View {
        HStack(spacing:0) {
            if session.mirrored { accelerator }
            DrivingTouch(control:.brake,began:{ traceInput("BRAKE",$0) }) { session.brake = $0 }
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .accessibilityLabel("Brake")
                .accessibilityHint("Slide down to ease off.")
            if !session.mirrored { accelerator }
        }
    }

    private var accelerator: some View {
        DrivingTouch(control:.gas,began:{ traceInput("GAS",$0) }) { session.gas = $0 }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .accessibilityLabel("Accelerator")
            .accessibilityHint("Slide down to ease off. Slide up to accelerate.")
    }

    var body: some View {
        GeometryReader { box in
            let w = box.size.width, h = box.size.height
            let size = min(154,h*0.30,w*0.19)
            let compact = h < 480 || w < 850
            let scale = min(compact ? 0.84 : 1.15,w/810)
            let drive = run.drive
            let mirrored = session.mirrored
            ZStack(alignment:.topLeading) {
                if run.camera == .driver || run.camera == .balance {
                    SideWarnings(scene:run.scene,velocity:drive.velocity,scale:scale)
                        .padding(.bottom,size*0.52)
                }
                SoloHeader(clock:clock,run:run,roundTitle:compact ? "" : session.meeting.map { $0.rounds[$0.index].title } ?? "")
                    .scaledRaceHUD(scale).padding(10).allowsHitTesting(false)
                DrivingMap(course:run.course,pose:drive.pose,inPitLane:drive.inPitLane,cars:run.mapCars)
                    .frame(width:126*scale,height:84*scale)
                    .padding(.top,10+90*scale).padding(.trailing,12)
                    .frame(maxWidth:.infinity,alignment:.trailing)
                    .accessibilityLabel("Circuit map").allowsHitTesting(false)
                DrivingInstruments(pose:drive.pose,vehicle:drive.lap.vehicle,formula:drive.formula,
                                   showBattery:false,compact:compact,reverse:drive.inReverse,circuit:run.course.lap.track)
                    .scaledRaceHUD(scale).padding(.leading,10).padding(.bottom,size+12)
                    .frame(maxHeight:.infinity,alignment:.bottom).allowsHitTesting(false)
                ZStack {
                    TouchWheel(rim:session.identity.rim ?? .sport)
                        .frame(width:size,height:size)
                        .rotationEffect(.radians(Double(drive.lap.vehicle.handwheelAngle(input:session.steering))))
                        .position(x:mirrored ? w*0.84 : w*0.16,y:h-size*0.52-6)
                    PedalFace(gas:false,amount:session.brake)
                        .frame(width:size*0.66,height:size*0.69)
                        .position(x:mirrored ? w*0.34 : w*0.66,y:h-size*0.395-12)
                    PedalFace(gas:true,amount:session.gas)
                        .frame(width:size*0.60,height:size*0.89)
                        .position(x:mirrored ? w*0.13 : w*0.87,y:h-size*0.495-12)
                }.allowsHitTesting(false).accessibilityHidden(true)
                HStack(spacing:4) {
                    Button { session.pause() } label: { Image(systemName:"pause.fill").frame(width:44,height:44) }
                        .accessibilityLabel("Pause")
                    Button { session.camera() } label: { Image(systemName:"camera.rotate").frame(width:44,height:44) }
                        .accessibilityLabel("Change camera")
                }.font(.system(size:16,weight:.bold)).buttonStyle(.plain)
                 .background(Color.glass,in:RacePlate()).padding(.top,10+82*scale).padding(.leading,10)
            }.font(.system(size:16)).foregroundStyle(.white)
        }
        .background { touchZones }
    }
}

private struct TouchWheel: View {
    let rim: KartRim
    var body: some View {
        Canvas { ctx, size in
            let radius = size.width*0.425
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x:radius,y:radius)
            func point(_ i: Int) -> CGPoint {
                let v = rim.outline(i,segments:64)
                return CGPoint(x:CGFloat(v.x)/0.162,y:-CGFloat(v.z)/0.162)
            }
            var grip = Path()
            grip.move(to:point(0))
            for i in 0..<64 {
                if rim.openTop(i,segments:64) { grip.move(to:point(i+1)) }
                else { grip.addLine(to:point(i+1)) }
            }
            var spokes = Path()
            for i in [1,31,48] {
                spokes.move(to:.zero)
                spokes.addLine(to:point(i))
            }
            let rubber = Color(white:0.065)
            func stroke(_ path: Path,_ width: CGFloat,_ color: Color) {
                ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            }
            stroke(spokes,0.25,rubber)
            stroke(spokes,0.13,Color(white:0.43))
            stroke(grip,0.28,.white.opacity(0.68))
            stroke(grip,0.24,rubber)
            stroke(grip,0.12,Color(white:0.18))
            for i in rim == .yoke ? [7,24] : [15] {
                var band = Path()
                band.move(to:point(i))
                band.addLine(to:point(i+(rim == .yoke ? 1 : 2)))
                ctx.stroke(band,with:.color(.racingOrange),lineWidth:0.24)
            }
            let hub = Path(ellipseIn:CGRect(x:-0.34,y:-0.34,width:0.68,height:0.68))
            ctx.fill(hub,with:.color(rubber))
            stroke(hub,0.035,.racingCream)
            ctx.draw(Image("Wordmark"),in:CGRect(x:-0.265,y:-0.14,width:0.53,height:0.28))
        }.shadow(color:.black.opacity(0.6),radius:3,y:2)
    }
}

private struct PedalFace: View {
    let gas: Bool
    let amount: Float
    var body: some View {
        let tint: Color = gas ? .acid : .stop
        GeometryReader { box in
            let w = box.size.width
            let plate = RoundedRectangle(cornerRadius:w*0.19,style:.continuous)
            ZStack {
                plate.fill(.linearGradient(colors:[Color(white:0.29),Color(white:0.08),.black],
                                           startPoint:.topLeading,endPoint:.bottomTrailing))
                Rectangle().fill(tint.opacity(0.55)).scaleEffect(y:CGFloat(amount),anchor:.bottom).clipShape(plate)
                plate.strokeBorder(amount > 0 ? tint : .white.opacity(0.58),lineWidth:amount > 0 ? 2.5 : 1.2)
                VStack(spacing:w*0.065) {
                    Capsule().fill(tint).frame(width:w*0.54,height:w*0.07)
                    Spacer(minLength:0)
                    ForEach(0..<(gas ? 5 : 3),id:\.self) { _ in
                        Capsule().fill(.black.opacity(0.75)).frame(width:w*0.63,height:w*0.065)
                            .shadow(color:.white.opacity(0.42),radius:0,y:1)
                    }
                    Spacer(minLength:0)
                    Text(gas ? "GAS" : "BRAKE")
                        .font(.system(size:min(17,w*0.21),weight:.black).width(.condensed).italic())
                        .foregroundStyle(.white)
                }.padding(.vertical,w*0.12)
            }
        }.rotationEffect(.degrees(7)).shadow(color:.black.opacity(0.52),radius:3,y:2)
    }
}

private struct DrivingTouch: UIViewRepresentable {
    let control: DrivingFinger.Control
    var began: ((TimeInterval) -> Void)? = nil
    var firstMove: ((TimeInterval) -> Void)? = nil
    var held: ((Bool) -> Void)? = nil
    let input: (Float) -> Void
    final class Surface: UIView {
        var config: DrivingTouch?
        private var finger: DrivingFinger?
        private var moved = false
        private func sample(_ touch: UITouch) {
            let point = touch.location(in:self)
            finger?.sample(x:Float(point.x),y:Float(point.y),width:Float(bounds.width),height:Float(bounds.height))
            if let finger { config?.input(finger.value) }
        }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = touches.first, let config else { return }
            moved = false
            finger = DrivingFinger(config.control)
            config.held?(true)
            config.began?(touch.timestamp)
            sample(touch)
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = touches.first, finger != nil else { return }
            sample(touch)
            if !moved, finger?.value != 0 {
                moved = true
                config?.firstMove?(touch.timestamp)
            }
        }
        private func release() {
            guard var active = finger else { return }
            finger = nil
            active.release()
            config?.held?(false)
            config?.input(active.value)
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { release() }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { release() }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { release() }
        }
    }
    func makeUIView(context: Context) -> Surface { Surface() }
    func updateUIView(_ view: Surface, context: Context) { view.config = self }
}
#endif

/// Shared categories with touch and native TV focus presentations.
private struct RaceSettings: View {
    @ObservedObject var session: MobileSession
    @AppStorage(SpeedDisplay.key) private var units = SpeedDisplay.metric
    @State private var section: Section?
    @State private var index = 0
    @FocusState private var focused: String?
    private typealias Section = SettingsCategory
    @State private var padActive = false
    private struct Item {
        let title: String
        let value: String
        let action: () -> Void
        private let previous, next: (() -> Void)?
        func adjust(_ direction: Int) {
            guard !value.isEmpty else { return }
            if direction < 0 { (previous ?? action)() } else { (next ?? action)() }
        }
        init(_ title: String,_ value: String = "",previous: (() -> Void)? = nil,next: (() -> Void)? = nil,action: @escaping () -> Void) {
            self.title = title
            self.value = value
            self.action = action
            self.previous = previous
            self.next = next
        }
    }

    private func back() {
        if let section {
            index = Section.allCases.firstIndex(of:section) ?? 0
            self.section = nil
            focused = section.rawValue
        } else { session.settingsOpen = false }
    }
    private func cycle<T: CaseIterable & Equatable>(_ binding: Binding<T>,_ step: Int = 1) {
        let values = Array(T.allCases)
        if let i = values.firstIndex(of:binding.wrappedValue) { binding.wrappedValue = values[(i+values.count+step)%values.count] }
    }
    private func choice<T: CaseIterable & Equatable>(_ title: String,_ label: String,_ binding: Binding<T>) -> Item {
        Item(title,label,previous:{ cycle(binding,-1) }) { cycle(binding) }
    }
    private func channel(_ title: String,_ level: Binding<Float>) -> Item {
        return Item(title,level.wrappedValue == 0 ? "Off" : "\(Int(level.wrappedValue*100))%",
                    previous:{ level.wrappedValue = max(0,level.wrappedValue-0.25) },
                    next:{ level.wrappedValue = min(1,level.wrappedValue+0.25) }) {
            level.wrappedValue = level.wrappedValue >= 1 ? 0 : min(1,level.wrappedValue+0.25)
        }
    }
    private var items: [Item] {
        switch section {
        case nil:
            return Section.allCases.map { target in
                Item(target.rawValue) { section = target; index = 0; focused = self.items.first?.title }
            }
        case .controls:
            var rows = [choice("Gamepad steering",session.gamepadResponse.rawValue,$session.gamepadResponse)]
            #if os(tvOS)
            if session.hasTiltRemote {
                rows.append(Item("Remote steering",session.tiltEnabled ? "Tilt" : "Touch") { session.tiltEnabled.toggle() })
            }
            rows.insert(Item("Prefer",session.preferRemote ? "Siri Remote" : "Gamepad") { session.preferRemote.toggle() },at:0)
            #else
            rows.append(choice("Touch steering",session.response.rawValue,$session.response))
            rows.append(Item("Steering hand",session.mirrored ? "Right" : "Left") { session.mirrored.toggle() })
            #endif
            return rows
        case .audio:
            return [
                Item("Game audio",session.muted ? "Muted" : "On") { session.muted.toggle() },
                channel("Your kart",$session.mix.kart),
                channel("Opponents",$session.mix.opponents),
                channel("Race cues",$session.mix.raceCues),
                Item("Reset mix") {
                    session.mix = RaceMix()
                    UserDefaults.standard.removeObject(forKey:ImpactLevel.key)
                }
            ]
        case .assists:
            return [
                Item("Racing line",session.guide ? "On" : "Off") { session.guide.toggle() },
                choice("Auto lean",session.autoLean.label,$session.autoLean)
            ]
        case .display:
            return [
                choice("Graphics",session.graphics == .economy ? "Economy" : session.graphics.rawValue,$session.graphics),
                Item("Camera",session.preferredCamera.rawValue) { session.camera() },
                Item("Cockpit motion",session.steadyView ? "Reduced" : "Standard") { session.steadyView.toggle() },
                choice("Speed units",units.rawValue,$units)
            ]
        }
    }

    @ViewBuilder private func rowLabel(_ row: Item, height: CGFloat, active: Bool) -> some View {
        if section == nil, let category = SettingsCategory(rawValue:row.title) {
            GridAction(name:row.title,icon:category.icon,height:height,selected:active,
                       padConfirm:active && session.gamepad != nil)
        } else {
            RaceOptionLabel(title:row.title,value:row.value,height:height,active:active,
                            padConfirm:active && session.gamepad != nil)
        }
    }

    var body: some View {
        let rows = items
        GeometryReader { box in
            let large = box.size.width >= 1550 && box.size.height >= 800
            let height: CGFloat = large ? 78 : box.size.height < 460 ? 48 : 60
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    MenuMasthead(title:section?.rawValue ?? "Settings",height:large ? 78 : height)
                    Spacer()
                    #if !os(tvOS)
                    Button(action:back) { Label("Back",systemImage:"chevron.left").frame(minHeight:44) }
                    #endif
                }
                MenuScroll(index:MenuFocus.scrollTarget(index,count:rows.count,directional:padActive),count:rows.count) {
                        VStack(spacing:7) {
                            ForEach(rows.indices,id:\.self) { i in
                                let row = rows[i]
                                #if os(tvOS)
                                Button(action:row.action) {
                                    rowLabel(row,height:height,active:focused == row.title)
                                }.buttonStyle(.plain).focusEffectDisabled().focused($focused,equals:row.title)
                                .onMoveCommand { direction in
                                    if direction == .left { row.adjust(-1) }
                                    if direction == .right { row.adjust(1) }
                                }
                                #else
                                Button { index = i; padActive = false; row.action() } label: {
                                    rowLabel(row,height:height,active:padActive && session.gamepad != nil && index == i)
                                }.buttonStyle(.plain).id(i)
                                #endif
                            }
                        }
                }.id(section)
                 .frame(maxHeight:CGFloat(rows.count)*(height+7))
                #if os(tvOS)
                TVAction(title:"Back",action:back)
                #endif
                if section == .display && session.profile != session.graphics {
                    Text("Economy mode active to reduce heat or memory use.").font(.callout)
                }
            }.frame(maxWidth:large ? 760 : min(560,max(360,box.size.width*0.46)))
             .padding(.leading,max(0,min(box.size.width*0.05,box.size.width-560)))
             .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
        }
        #if os(tvOS)
        .onChange(of:section,initial:true) { _,_ in
            let rows = items
            if rows.indices.contains(index) { focused = rows[index].title }
        }
        .onExitCommand(perform:back)
        #else
        .simultaneousGesture(DragGesture(minimumDistance:0).onChanged { _ in padActive = false })
        .onChange(of:session.gamepad.map(ObjectIdentifier.init)) { _,_ in padActive = false }
        .modifier(PadMenu(horizontalNavigation:true) { key in
            padActive = true
            switch key {
            case .previous: index = MenuFocus.move(index,by:-1,count:rows.count)
            case .next: index = MenuFocus.move(index,by:1,count:rows.count)
            case .previousMode, .mode:
                if rows.indices.contains(index) { rows[index].adjust(key == .mode ? 1 : -1) }
            case .accept: if rows.indices.contains(index) { rows[index].action() }
            case .back: back()
            default: break
            }
        })
        #endif
        .padding(20).foregroundStyle(Color.racingCream)
    }
}
