#if os(tvOS)
import SwiftUI
import RacingCore

// Native focus handles both the remote and game controllers. Do not poll a
// second set of button edges while the focus engine is dispatching actions.
struct TVAction: View {
    let title: String
    var value: String = ""
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool

    var body: some View {
        Button(action:action) {
            HStack(spacing:16) {
                Text(title).bold().italic()
                Spacer()
                if !value.isEmpty { Text(value).fontWeight(.medium) }
                Image(systemName:focused ? "chevron.right.2" : "chevron.right")
            }
            .font(.system(size:32)).lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal,36).frame(maxWidth:.infinity,minHeight:78)
            .foregroundStyle(focused ? Color.paddockGreen : .racingCream)
            .background(focused ? Color.racingCream : .black.opacity(0.72),in:RacePlate())
            .background(RacePlate().fill(Color.racingOrange.opacity(focused ? 1 : 0)).offset(y:6))
        }.buttonStyle(.plain).focused($focused).opacity(enabled ? 1 : 0.55)
    }
}

private struct ConsoleSettings: View {
    @ObservedObject var session: MobileSession
    @AppStorage(SpeedDisplay.key) private var units = SpeedDisplay.metric
    @AppStorage(ImpactLevel.key) private var impacts = ImpactLevel.normal
    var body: some View {
        VStack(spacing:15) {
            TVAction(title:"Speed",value:units.rawValue) { units = units == .metric ? .imperial : .metric }
            TVAction(title:"Sound",value:session.muted ? "Off" : "On") {
                session.muted.toggle()
                UserDefaults.standard.set(session.muted,forKey:"muted")
            }
            TVAction(title:"Impacts",value:impacts.rawValue) { impacts = impacts.nextOption }
            TVAction(title:"Steady camera",value:session.steadyView ? "On" : "Off") { session.steadyView.toggle() }
            TVAction(title:"Graphics",value:session.graphics == .economy ? "Economy" : session.graphics.rawValue) {
                session.graphics = session.graphics.nextOption
            }
            if let run = session.run {
                TVAction(title:"Driving line",value:run.guide ? "On" : "Off") { run.guide.toggle(); session.objectWillChange.send() }
                TVAction(title:"Camera",value:run.camera.rawValue) { session.camera() }
            }
        }
    }
}

private extension CaseIterable where Self: Equatable {
    var nextOption: Self {
        let options = Array(Self.allCases)
        return options[((options.firstIndex(of:self) ?? 0)+1)%options.count]
    }
}

struct GridMenu: View {
    @ObservedObject var session: MobileSession
    @AppStorage("tv.course") private var saved = EventTrack.kart(.hindmarsh).name
    @AppStorage("mobile.laps") private var laps = 3
    @AppStorage("mobile.timed") private var timed = false
    @AppStorage("mobile.difficulty") private var difficulty = RaceDifficulty.club
    @AppStorage("mobile.preset") private var preset = RaceMeeting.Preset.cup
    @AppStorage("mobile.qualifier") private var qualifier = RaceMeeting.Rules.Qualifier.two
    @AppStorage("mobile.secondGrid") private var second = RaceMeeting.Rules.SecondGrid.pair
    @AppStorage("mobile.finale") private var finale = RaceMeeting.Rules.Finale.standard
    @AppStorage("mobile.scoring") private var scoring = RaceMeeting.Rules.Scoring.classic
    @State private var screen: Screen = .home
    @State private var studio = false
    @State private var selected: Mode = .trial
    @FocusState private var focus: Mode?
    private enum Screen { case home, setup, rules, settings }
    private enum Mode: String, CaseIterable { case trial = "Time Trial", race = "Quick Race", event = "Race Event" }
    private static let library = EventTrack.all.filter { GameFeatures.shipping.admitsOffline($0) }
    private var track: EventTrack { Self.library.first { $0.name == saved } ?? .kart(.hindmarsh) }
    private var rules: RaceMeeting.Rules { .init(qualifier:qualifier,second:second,finale:finale,scoring:scoring) }
    private var event: RaceMeeting { .make(preset,rules:rules) }

    private func back() {
        if screen == .rules { screen = .setup }
        else { screen = .home; focus = selected }
    }

    @ViewBuilder private var actions: some View {
        switch screen {
        case .home:
            ForEach(Mode.allCases,id:\.self) { mode in
                TVAction(title:mode.rawValue) { selected = mode; screen = .setup }.focused($focus,equals:mode)
            }
            if let save = session.checkpoint, let site = Self.library.first(where:{ $0.name == save.circuit }),
               save.restore(for:site) != nil {
                TVAction(title:"Resume event",value:site.consumerTitle) { session.continueMeeting(site) }
                    .disabled(session.gamepad == nil)
            }
            Divider().padding(.vertical,6)
            TVAction(title:"Driver studio",value:session.identity.badge) { studio = true }
            TVAction(title:"Settings") { screen = .settings }
        case .settings:
            ConsoleSettings(session:session)
            TVAction(title:"Back",action:back)
        case .rules:
            TVAction(title:"Qualifying",value:qualifier.rawValue) { qualifier = qualifier.nextOption }
            TVAction(title:"Heat 2 grid",value:second.rawValue) { second = second.nextOption }
            TVAction(title:"Points",value:scoring.rawValue) { scoring = scoring.nextOption }
            TVAction(title:"Final",value:finale.rawValue) { finale = finale.nextOption }
            TVAction(title:"Done",action:back)
        case .setup:
            TVAction(title:"Circuit",value:track.consumerTitle) {
                if let index = Self.library.firstIndex(of:track) { saved = Self.library[(index+1)%Self.library.count].name }
            }
            if selected == .event {
                TVAction(title:"Format",value:preset.rawValue) { preset = preset.nextOption }
                if preset == .custom { TVAction(title:"Event rules") { screen = .rules } }
            }
            if selected != .trial {
                HStack {
                    TVAction(title:timed ? "Minutes" : "Laps") { timed.toggle() }
                    TVAction(title:"−",value:String(laps)) { laps = max(1,laps-1) }
                    TVAction(title:"+") { laps = min(12,laps+1) }
                }
                TVAction(title:"Opponents",value:difficulty.rawValue) { difficulty = difficulty.nextOption }
            }
            TVAction(title:"Lights",value:session.nightLighting ? "Night" : "Standard") { session.nightLighting.toggle() }
            TVAction(title:"Start "+selected.rawValue.lowercased()) {
                session.start(track,mode:selected == .trial ? .trial : .race,laps:laps,difficulty:difficulty,
                              event:selected == .event,preset:preset,rules:rules,timed:timed)
            }.disabled(session.gamepad == nil)
        }
    }

    var body: some View {
        HStack(spacing:94) {
            VStack(alignment:.leading,spacing:15) {
                Image("Wordmark").resizable().scaledToFit().frame(height:114)
                actions
            }.frame(width:700).focusSection()
            VStack(alignment:.leading,spacing:22) {
                Text(screen == .home ? "AUSTRALIA" : screen == .settings ? "SETTINGS" : selected.rawValue.uppercased())
                    .font(.headline.italic()).tracking(4).foregroundStyle(Color.racingOrange)
                if screen != .settings {
                    Text(track.consumerTitle).font(.system(size:66,weight:.black,design:.rounded)).minimumScaleFactor(0.65).lineLimit(1)
                    RouteOutline(track:track).id(track).frame(height:290)
                    Text((track.australianState ?? "")+"   /   Electric").bold()
                    if selected == .event && screen != .home {
                        Text(event.rounds.map(\.title).joined(separator:"  ›  ")).bold()
                        Text(event.pointsSummary).font(.callout)
                    }
                }
                if session.gamepad == nil {
                    Label("Connect a game controller to race",systemImage:"gamecontroller").foregroundStyle(Color.ice)
                } else {
                    Text("LT  Brake      RT  Accelerate      Y  Camera").font(.callout)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(40).foregroundStyle(Color.racingCream)
        .fullScreenCover(isPresented:$studio) { DriverStudio(store:ClubStore.shared) }
        .onAppear { laps = min(12,max(1,laps)) }
        .onExitCommand(perform:screen == .home ? nil : back)
    }
}

struct Intermission: View {
    @ObservedObject var session: MobileSession
    let run: SoloRun
    @State private var editing = false
    var body: some View {
        HStack(spacing:90) {
            VStack(alignment:.leading,spacing:16) {
                if editing {
                    ConsoleSettings(session:session)
                    TVAction(title:"Done") { editing = false }
                } else {
                    Text(session.phase == .paused ? "Paused" : "Results").font(.largeTitle.bold().italic())
                    if session.gamepad == nil { Text("Reconnect your controller").foregroundStyle(Color.ice) }
                    if session.phase == .paused {
                        TVAction(title:"Resume") { session.resume() }.disabled(session.gamepad == nil)
                        TVAction(title:"Settings") { editing = true }
                    }
                    if let result = session.result, !result.complete {
                        TVAction(title:"Start "+result.rounds[result.index].title.lowercased()) { session.nextRace() }
                            .disabled(session.gamepad == nil)
                    }
                    TVAction(title:"Restart session") { session.reset(run.course) }.disabled(session.gamepad == nil)
                    TVAction(title:"Main menu") { session.exit() }
                }
            }.frame(width:650)
            VStack(alignment:.leading,spacing:18) {
                Text(EventTrack.publicLabel(run.course.lap.track.name)).font(.largeTitle.bold())
                if let m = session.meeting {
                    Text(m.rounds[m.index].title).bold().foregroundStyle(Color.racingOrange)
                    if let result = session.result {
                        if result.complete, let winner = result.winner {
                            let name = run.field?.entrants.first { $0.number == winner }?.name ?? "You"
                            Text("Winner  "+name).font(.title.bold()).foregroundStyle(Color.acid)
                        }
                        Text(m.qualifying ? "Starting grid" : result.complete ? "Final standings" : "Standings").bold()
                        let order = m.qualifying ? result.grid : result.standings
                        ForEach(order,id:\.self) { id in
                            HStack {
                                Text(run.field?.entrants.first { $0.number == id }?.name ?? "You")
                                Spacer()
                                Text(m.qualifying ? result.qualifyingTimes[id].map(clockText) ?? "No time" : String(result.scores[id] ?? 0)+" pts")
                            }.foregroundStyle(id == 27 ? Color.ice : .racingCream)
                        }
                    } else if session.phase == .finished { ProgressView("Finishing the field") }
                } else if let flag = run.field?.playerFinish {
                    Text("P\(run.position ?? 1)    "+clockText(flag)).font(.title.bold())
                }
                if let best = run.timing.sessionBests.fastest.first { Text("Best lap   "+clockText(best.time)) }
                if let last = run.drive.lastTime { Text("Last lap   "+clockText(last)) }
            }.monospacedDigit().padding(40).frame(maxWidth:.infinity).background(.black.opacity(0.68))
        }.foregroundStyle(Color.racingCream).padding(44)
        .onExitCommand { if editing { editing = false } else if session.phase == .paused { session.resume() } else { session.exit() } }
    }
}

struct Instruments: View {
    @ObservedObject var session: MobileSession
    let run: SoloRun
    var body: some View {
        VStack {
            HStack {
                if let field = run.field {
                    Text(session.meeting?.qualifying == true ? "QUALIFYING" : "P\(run.position ?? 1)").foregroundStyle(Color.acid)
                    switch RaceProgress(format:field.format,elapsed:field.time,completed:run.drive.laps,finished:field.playerFinish != nil,retired:run.drive.retired) {
                    case .laps(let n,let count): Text("LAP  \(n) / \(count)")
                    case .timed(let seconds,_): Text(String(format:"%d:%02d",seconds/60,seconds%60))
                    case .finishThisLap: Text("FINAL LAP")
                    case .finished: Text("FINISH")
                    case .retired: Text("DNF")
                    }
                } else if let best = run.timing.records.fastest.first { Text("PB  "+clockText(best.time)).foregroundStyle(Color.ice) }
                else { Text("TIME TRIAL") }
                Spacer()
                if let delta = run.timing.personalDelta(run.drive) {
                    Text(String(format:"vs PB  %+.3f",delta)).foregroundStyle(delta <= 0 ? Color.acid : .racingOrange)
                }
                Text(clockText(run.drive.elapsed))
            }.font(.title2.bold().monospacedDigit()).padding(20).background(.black.opacity(0.72),in:RacePlate())
            if run.field == nil || session.meeting?.qualifying == true {
                HStack(spacing:36) {
                    ForEach(0..<3,id:\.self) { i in
                        let split = run.timing.displayedSector(i,elapsed:run.drive.elapsed)
                        Text("S\(i+1)  "+(split.map { String(format:"%.3f",$0.time) } ?? "—"))
                    }
                }.font(.headline.monospacedDigit()).padding(14).background(.black.opacity(0.7),in:RacePlate())
            }
            if let n = run.lights { StartLights(lit:n,handover:run.field == nil,diameter:56) }
            else if run.drive.wrongWay || run.drive.invalidNoticeRemaining > 0 {
                Text(run.drive.wrongWay ? "Wrong way" : "Lap invalid").padding().background(.black.opacity(0.8))
            }
            Spacer()
            SpeedReadout(speed:run.drive.pose.speed,size:64).padding(26).background(.black.opacity(0.75),in:RacePlate())
                .frame(maxWidth:.infinity,alignment:.leading)
        }.padding(28).foregroundStyle(.white).allowsHitTesting(false)
    }
}
#endif
