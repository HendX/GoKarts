import SwiftUI
import RacingCore

struct DriveOptions: View {
    let s: Session
    let panel: DrivePanel
    var previewGroup: SetupGroup? = nil
    var previewTest = false
    private var lab: FormulaLab? { s.lab }
    @AppStorage(RenderQuality.preference) private var quality = RenderQuality.balanced.rawValue
    @State private var page: DrivePanel?
    private var current: DrivePanel { page ?? panel }
    var body: some View {
        ZStack {
            VStack(alignment:.leading,spacing:13) {
                HStack {
                    if page != nil {
                        ToolButton(icon:"chevron.left",tip:"Back") { page = nil }
                    }
                    Text(title).font(.title2.bold())
                    Spacer()
                    ToolButton(icon:"xmark",tip:"Close") { s.panel = nil }
                }
                switch current {
                case .options: options
                case .track: track
                case .bend: bends
                case .tools: tools
                case .lapTimes: lapTimes
                case .display: display
                case .car:
                    if let lab = lab ?? s.retainedLab {
                        LabSetup(lab:lab,keyboard:s.source == .keyboard,fullLap:s.lab == nil,group:previewGroup,compare:previewTest) {
                            if let race = s.track.grandPrix, s.lab == nil, lab.setup != s.drive.formula?.setup {
                                s.chooseRaceCircuit(race)
                            }
                            s.panel = nil
                        }
                    }
                }
            }.padding(22).frame(width:current == .car ? 790 : 416).background(Color.panel,in:RoundedRectangle(cornerRadius:19))
                .overlay(RoundedRectangle(cornerRadius:19).strokeBorder(Color.dim))
        }.padSurface(s.nav,active:s.panel == panel && !s.settings)
    }
    private var title: String {
        switch current {
        case .options: "Options"
        case .track: s.formulaSelected ? "Formula corners" : "Track & kart"
        case .bend: "Pick a corner"
        case .tools: "Practice tools"
        case .lapTimes: "Lap times"
        case .display: "Driving preferences"
        case .car: "Car & battery"
        }
    }
    func row(_ icon:String,_ title:String,_ value:String = "",action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:11) {
                Image(systemName:icon).foregroundStyle(Color.acid).frame(width:19)
                Text(title).font(.headline)
                Spacer()
                Text(value).font(.callout).foregroundStyle(Color.muted)
                Image(systemName:"chevron.right").font(.caption).foregroundStyle(Color.muted)
            }.padding(.horizontal,12).frame(height:43).background(Color.dim,in:RoundedRectangle(cornerRadius:8))
        }
    }
    var options: some View {
        Group {
            row("gamecontroller","Controls",s.source.rawValue) { s.panel = nil; s.settings = true }
            if s.features.practice && (lab != nil || s.track.grandPrix == nil) { row("flag.checkered","Practice tools") { page = .tools } }
            row("video","Driving preferences") { page = .display }
            if s.formulaSelected, let lab = lab ?? s.retainedLab {
                row("wrench.and.screwdriver","Car & battery","Setup "+lab.slot) { page = .car }
                if s.lab == nil { row("stopwatch","Lap times") { page = .lapTimes } }
                if s.features.network && s.lab != nil { row("antenna.radiowaves.left.and.right","Xbox laps",s.xbox.listening ? "Listening" : "") { s.panel = nil; lab.page = .xbox } }
            } else if s.drill == nil {
                if s.track.kartLayout != nil || (s.track.venue == .hindmarsh && s.vehicle == .electric) {
                    row("stopwatch","Lap times") { page = .lapTimes }
                }
                row("chart.xyaxis.line","Lap data") { s.panel = nil; s.viewDetails() }
            }
        }
    }
    var lapTimes: some View {
        VStack(spacing:12) {
            Text(EventTrack.model(s.track).consumerTitle).font(.headline)
            LabeledContent("Current lap",value:clockText(s.drive.elapsed))
            LabeledContent("Last lap",value:s.drive.lastTime.map(clockText) ?? "—")
            LabeledContent("Best clean lap",value:s.trial.records.fastest.first.map { clockText($0.time) } ?? "—")
            if !s.track.isReversed && s.track.venue == .hindmarsh && s.vehicle == .electric {
                Divider()
                LabeledContent("First onboard · lap 19",value:clockText(P1Benchmark.onboardBest))
                LabeledContent("Second onboard · session best",value:clockText(P1Benchmark.secondOnboardBest))
                LabeledContent("Adult all-time record",value:clockText(P1Benchmark.adultRecord))
                LabeledContent("Simulated guide lap",value:clockText(s.course.lap.duration))
                Link("Watch lap 19 ↗",destination:Hindmarsh.onboardURL)
                let length = s.course.lap.lineLength
                Text(String(format:"Matching %.3f s on this %.0f m line takes a %.1f \(SpeedDisplay.current.rawValue) average. The record kart’s controller setting and driven line are unknown.",
                            P1Benchmark.adultRecord,length,SpeedDisplay.current.factor*length/P1Benchmark.adultRecord)).font(.callout).fixedSize(horizontal:false,vertical:true).foregroundStyle(Color.muted)
            }
            if s.trial.previous.count == 3 {
                Divider()
                ForEach(0..<3,id:\.self) { i in
                    LabeledContent("Sector \(i+1)",value:clockText(s.trial.previous[i]-(i == 0 ? 0 : s.trial.previous[i-1])))
                }
            }
        }.monospacedDigit()
    }
    @ViewBuilder var track: some View {
        if s.formulaSelected {
            Caption("Single corners")
            ForEach(FormulaSection.allCases,id:\.self) { c in
                row(c == lab?.setup.shape ? "checkmark.circle.fill" : "flag",c.name,c.description) {
                    if lab == nil || c != lab?.setup.shape {
                        if lab == nil { s.openLab() }
                        s.lab?.configure { $0.shape = c }
                    }
                    s.panel = nil
                }
            }
        } else {
            if s.features.researchAccess && EventTrack.model(s.track).allowsReverse { row("arrow.left.arrow.right","Change direction",EventTrack.model(s.track).consumerTitle) { s.reversePracticeCircuit() } }
            ChoiceMenu {
                ForEach(WorldCircuit.allCases.filter { s.permitsTrack(.world($0)) },id:\.self) { world in
                    Button(world.rawValue) { s.chooseWorldCircuit(world) }
                }
            } label: { choice("More circuits",s.track.worldCircuit?.location ?? "") }
            ForEach(Venue.allCases.filter { s.permitsTrack(.venueChoice($0)) },id:\.self) { v in
                if v.deckRoutes.count > 1 {
                    ChoiceMenu {
                        ForEach(v.deckRoutes.filter { s.permitsTrack(.deck($0)) },id:\.self) { route in
                            Button(route.rawValue) { s.chooseKartTrack(v,deck:route) }
                        }
                    } label: { choice(v.rawValue,s.track.venue == v ? s.track.deckRoute?.rawValue ?? "" : "3 layouts") }
                } else if v.kartLayouts.isEmpty {
                    row(s.track.venue == v && s.track.worldCircuit == nil ? "checkmark.circle.fill" : "flag",v.rawValue,v.label) {
                        if v != s.track.venue || s.track.worldCircuit != nil || s.track.isReversed { s.chooseKartTrack(v) }
                        s.panel = nil
                    }
                } else {
                    ChoiceMenu {
                        KartLayoutChoices(venue:v,track:s.track,allowReverse:s.features.researchAccess) { layout,reverse in
                            s.chooseKartTrack(v,layout:layout,anticlockwise:reverse)
                        }
                    } label: {
                        choice(v.rawValue,s.track.venue == v ? s.track.kartLayout?.rawValue ?? "" : "\(v.kartLayouts.count) layouts")
                    }
                }
            }
            Divider()
            ChoiceMenu {
                ForEach(Vehicle.allCases.filter { $0 != .formula },id:\.self) { v in
                    Button(v.rawValue+"  ·  "+v.category) {
                        if v != s.vehicle { s.select(vehicle:v) }
                        s.panel = nil
                    }
                }
            } label: { choice("Kart",s.vehicle.rawValue) }
            row("arrow.turn.up.right","One corner",s.drill?.turn.code ?? "") { page = .bend }
            if s.drill != nil { row("flag.checkered","Return to full laps") { finishDrill() } }
        }
    }
    func finishDrill() { s.endDrill(); s.panel = nil }
    var bends: some View {
        ScrollView {
            VStack(spacing:5) {
                ForEach(s.track.corners,id:\.number) { c in
                    row(c.sign > 0 ? "arrow.turn.up.left" : "arrow.turn.up.right",c.code+"   "+c.name) {
                        s.startDrill(c,mode:.manual)
                        s.panel = nil
                    }
                }
            }
        }.frame(height:min(425,CGFloat(s.track.corners.count*48)))
    }
    @ViewBuilder var tools: some View {
        if let lab {
            Text("Choose what to work on. You always drive.").foregroundStyle(Color.muted)
            ChoiceMenu {
                ForEach(FormulaTask.allCases,id:\.self) { task in
                    Button(task.title) { lab.configure { $0.task = task } }
                }
            } label: { choice("Feedback",lab.setup.task.title) }
            if lab.setup.task == .brake {
                SetupValue(name:"Brake target",value:Binding(get:{ lab.offset },set:{ lab.offset = $0 }),
                           range:-25...20,step:5,unit:lab.offset == 0 ? " m" : lab.offset < 0 ? " m earlier" : " m later")
            }
            row("list.number","Training plan") { s.panel = nil; lab.page = .programme }
            row("chart.bar","Compare braking & energy") { s.panel = nil; lab.page = .comparison }
            row("eye","Watch a demo","View only") { s.panel = nil; lab.start(.reference) }
        } else {
            if s.drill != nil { row("flag.checkered","Full laps") { finishDrill() } }
            row("arrow.turn.up.left","Practise one corner") { page = .bend }
            row("book","Corner lessons","View only") { s.panel = nil; s.startLesson(.line) }
            row("eye","Watch a lap","View only") {
                s.panel = nil; s.setMode(false); s.seek(0); s.playing = true
            }
            row("figure.seated.side","Lean only","Auto driving") {
                s.panel = nil; s.startPractice()
            }
            if let run = s.drill {
                let manual = run.mode == .manual
                row("steeringwheel",manual ? "Pedals only" : "Drive this corner",manual ? "Auto steering" : "Full control") {
                    s.startDrill(run.turn,mode:manual ? .pedals : .manual); s.panel = nil
                }
            }
        }
    }
    func choice(_ label: String,_ value: String) -> some View {
        HStack { Text(label).bold(); Spacer(); Text(value).foregroundStyle(Color.acid); Image(systemName:"chevron.down") }
            .frame(height:34)
    }
    func toggle(_ name:String,_ on:Bool,_ change:@escaping ()->Void) -> some View {
        Button(action:change) {
            HStack {
                Text(name)
                Spacer()
                Text(on ? "On" : "Off").foregroundStyle(on ? Color.acid : .muted)
            }.padding(.horizontal,14).frame(height:35).background(Color.dim,in:RoundedRectangle(cornerRadius:8))
        }
    }
    var display: some View {
        Group {
            toggle("Racing line and pedal cues",lab?.guided ?? s.guide) {
                if let lab { lab.guided.toggle() } else { s.guide.toggle() }
            }
            toggle("Sound effects",s.soundEnabled) { s.toggleSound() }
            ChoiceMenu {
                ForEach(RenderQuality.allCases,id:\.self) { level in
                    Button(level.rawValue) { quality = level.rawValue }
                }
            } label: { choice("Graphics quality",quality) }
            ChoiceMenu {
                ForEach(lab != nil ? [Camera.driver,.chase] : s.drivingCameras,id:\.self) { cam in
                    Button(cam.rawValue) { if let lab { lab.camera = cam } else { s.chooseCamera(cam) } }
                }
            } label: { choice("Camera",(lab?.camera ?? s.camera).rawValue) }
            ChoiceMenu {
                ForEach(DriverLens.allCases,id:\.self) { lens in
                    Button(lens.label) { s.driverLens = lens }
                }
            } label: { choice("Driver field of view",s.driverLens.label) }
            HStack(spacing:6) {
                Text("HUD size")
                Spacer()
                ForEach(RaceHUDSize.allCases,id:\.self) { size in
                    Button { s.hudSize = size } label: {
                        MenuOption(label:size.rawValue,selected:s.hudSize == size)
                    }.accessibilityAddTraits(s.hudSize == size ? .isSelected : [])
                }
            }
            HStack(spacing:6) {
                Text("HUD height")
                Spacer()
                ForEach(RaceHUDHeight.allCases,id:\.self) { height in
                    Button { s.hudHeight = height } label: {
                        MenuOption(label:height.rawValue,selected:s.hudHeight == height)
                    }.accessibilityAddTraits(s.hudHeight == height ? .isSelected : [])
                }
            }
            if lab == nil {
                toggle("Minimap",s.showMinimap) { s.showMinimap.toggle() }
                toggle("Reduce cockpit movement",s.steadyView) { s.steadyView.toggle() }
            }
            if let lab {
                toggle("Half speed",lab.slow) { lab.slow.toggle(); lab.reset() }
                toggle("Repeat automatically",lab.continuous) { lab.continuous.toggle() }
                toggle("Show last clean run",lab.ghost) { lab.ghost.toggle() }
                toggle("Spoken feedback",lab.voice) { lab.voice.toggle() }
            } else {
                if s.drill == nil && s.raceEvent == nil {
                    ChoiceMenu {
                        ForEach(Pace.allCases,id:\.self) { pace in
                            Button(pace.rawValue) { s.selectGhost(pace) }.disabled(!s.trial.available(pace))
                        }
                    } label: { choice("Ghost",s.trial.pace.rawValue) }
                }
                if s.vehicle == .rt8 {
                    Picker("Seat position",selection:Binding(get:{ s.seatOffset },set:{ s.seatOffset = $0 })) {
                        Text("Back").tag(Float(-0.06))
                        Text("Centre").tag(Float(0))
                        Text("Forward").tag(Float(0.06))
                    }.pickerStyle(.segmented)
                }
                if s.vehicle != .formula {
                    ChoiceMenu {
                        ForEach([10,25,50,75,100],id:\.self) { amount in
                            Button("\(amount)%") { s.leanAmount = amount; s.posture = .neutral }
                        }
                    } label: { choice("Lean with Q / E","\(s.leanAmount)%") }
                }
            }
            Text("Space pauses. R retries. C changes camera. L toggles the line.").foregroundStyle(Color.muted).font(.callout)
        }
    }
}

struct KartLayoutChoices: View {
    let venue: Venue
    let track: Circuit
    let choose: (KartLayout,Bool)->Void
    @State private var reverse: Bool

    let allowReverse: Bool
    init(venue: Venue,track: Circuit,allowReverse: Bool,choose: @escaping (KartLayout,Bool)->Void) {
        self.venue = venue
        self.track = track
        self.choose = choose
        self.allowReverse = allowReverse
        _reverse = State(initialValue:allowReverse && venue == .monarto && track.anticlockwise)
    }
    var body: some View {
        if allowReverse && venue == .monarto {
            HStack(spacing:4) {
                direction("Clockwise",false)
                direction("Anticlockwise",true)
            }
            Divider()
        }
        ForEach(venue.kartLayouts,id:\.self) { layout in
            entry(layout,reverse,"\(layout.rawValue) · \(layout.metres) m")
        }
    }
    private func direction(_ label: String,_ value: Bool) -> some View {
        Button { reverse = value } label: {
            Text(label).padding(6).foregroundStyle(reverse == value ? Color.base : Color.muted)
                .background(reverse == value ? Color.acid : Color.clear,in:RoundedRectangle(cornerRadius:4))
        }.buttonStyle(.plain).accessibilityAddTraits(reverse == value ? .isSelected : [])
    }
    private func entry(_ layout: KartLayout,_ reverse: Bool,_ title: String) -> some View {
        Button { choose(layout,reverse) } label: {
            if track.kartLayout == layout && track.anticlockwise == reverse {
                Label(title,systemImage:"checkmark")
            } else { Text(title) }
        }
    }
}
