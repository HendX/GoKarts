import SwiftUI
import RacingCore

/// One driving surface for a kart lap, a corner or a Formula section.
/// No setup or comparison panels share the road while driving.
struct DriveScreen: View {
    let s: Session
    let preview: Bool
    private var lab: FormulaLab? { s.lab }
    private var watching: Bool { lab?.run.isDemo == true }
    private var pedalsOnly: Bool { lab == nil && s.drill?.mode == .pedals }
    private var tint: Color { s.formulaSelected ? .ice : .acid }
    private var title: String {
        if let lab { return lab.setup.shape.name }
        if let drill = s.drill { return drill.turn.code+"  "+drill.turn.name }
        return EventTrack.model(s.track).consumerTitle
    }
    private var subtitle: String {
        if let lab {
            let c = lab.setup
            return "Formula \(c.year)    /    Setup \(lab.slot)    /    \(c.shape.description)    /    \(c.entry) km/h start"+(lab.slow ? "    /    ½ speed" : "")
        }
        return (s.vehicle == .formula ? "Formula" : s.vehicle.rawValue+" kart")+"    /    "+(s.drill == nil ? "Full lap" : EventTrack.model(s.track).consumerTitle)
    }
    var body: some View {
        GeometryReader { geometry in
            content(scale:s.hudSize.scale(in:geometry.size))
        }
    }
    private func content(scale: CGFloat) -> some View {
        let scene = s.drivingScene
        let framed = s.running && !scene.lookingBack && scene.camera.framesHUD
        let hud = RacingOverlay(s:s,framed:framed)
        return ZStack {
            VStack(spacing:0) {
                if framed { hud.header.padding(.horizontal,16).padding(.vertical,6).scaledRaceHUD(scale) }
                CameraView(scene:scene,preview:preview)
                    .frame(maxWidth:.infinity,maxHeight:.infinity).clipped()
                    .overlay {
                        if s.running && s.menu.isEmpty && !s.settings {
                            SideWarnings(scene:scene,velocity:s.drive.velocity,scale:scale)
                        }
                    }
                    .overlay {
                        if framed && s.hudHeight != .low {
                            hud.instruments.padding(.horizontal,16).scaledRaceHUD(scale).positionedRaceInstruments(s.hudHeight)
                        }
                    }
                if framed && s.hudHeight == .low { hud.instruments.padding(.horizontal,16).padding(.vertical,6).scaledRaceHUD(scale) }
            }
            if s.running {
                if s.second != nil && s.raceEvent?.playerFinish != nil { RaceClassification(session:s).padding(24).frame(maxWidth:.infinity,alignment:.leading) }
                else if !framed { hud.scaledRaceHUD(scale) }
            } else {
                LinearGradient(stops:[
                    .init(color:.black.opacity(0.78),location:0),
                    .init(color:.black.opacity(0.54),location:0.31),
                    .init(color:.black.opacity(0.03),location:0.76)
                ],startPoint:.leading,endPoint:.trailing)
                LinearGradient(stops:[
                    .init(color:.black.opacity(0.67),location:0),
                    .init(color:.clear,location:0.33),
                    .init(color:.black.opacity(0.09),location:0.55),
                    .init(color:.black.opacity(0.88),location:1)
                ],startPoint:.top,endPoint:.bottom)
                VStack(alignment:.leading,spacing:0) {
                    topBar
                    Spacer()
                    if s.finished { result } else { ready }
                }.padding(.horizontal,40).padding(.top,26).padding(.bottom,46)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Color.base)
         .padSurface(s.nav,active:s.menu.isEmpty && !s.running && s.panel == nil && !s.settings)
    }
    var topBar: some View {
        ZStack {
            HStack(spacing:8) {
                HStack(spacing:3) {
                    ForEach(0..<3,id:\.self) { i in
                        Rectangle().fill(tint.opacity(i == 0 ? 0.5 : 1)).frame(width:7,height:23)
                    }
                }.transformEffect(.init(a:1,b:0,c:-0.4,d:1,tx:5,ty:0))
                Text("EMU KARTS").font(.system(size:25,weight:.black).italic()).tracking(-1)
                Spacer()
                Button { s.openPanel(.options) } label: {
                    Label("Options",systemImage:"slider.horizontal.3").font(.headline)
                        .padding(.horizontal,17).frame(height:40).background(Color.glass,in:Capsule())
                }
            }
            HStack(spacing:2) {
                ForEach([false,true],id:\.self) { formula in
                    let active = formula == s.formulaSelected
                    Button { if !active { s.changeDiscipline(formula:formula) } } label: {
                        Text(formula ? "Formula" : "Karting").font(.system(size:14,weight:.bold))
                            .frame(width:111,height:36)
                            .foregroundStyle(active ? Color.base : .white)
                            .background(active ? tint : .clear,in:Capsule())
                            .contentShape(Capsule())
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }.padding(4).background(Color.glass,in:Capsule())
        }
    }
    var ready: some View {
        VStack(alignment:.leading,spacing:19) {
            VStack(alignment:.leading,spacing:8) {
                Text((s.inProgress ? "Paused    /    " : "")+subtitle)
                    .textCase(.uppercase).tracking(1.55).font(.system(size:12,weight:.heavy)).foregroundStyle(tint)
                Text(title).font(.system(size:53,weight:.heavy,design:.rounded).italic()).tracking(-1.5).lineLimit(1).minimumScaleFactor(0.68)
            }
            if watching {
                Text("Watching a demo. Press R to drive it yourself.").font(.headline)
            } else {
                if pedalsOnly { Text("Auto steering").font(.headline) }
                DriveKeys(s:s,pedalsOnly:pedalsOnly)
                if pedalsOnly && s.source == .keyboard {
                    Text("You choose when to press. The game helps with pressure.").font(.callout)
                }
                if let c = lab?.setup ?? s.drive.formula?.setup {
                    HStack(spacing:16) {
                        if !c.autoShift { Text(s.source == .gamepad ? "X / Y  Shift down / up" : "Q / E  Shift down / up") }
                        if !c.autoAero { Text(c.modern ? "F  Low drag" : "F  DRS") }
                        if c.task == .energy { Text("B  Boost") }
                    }.font(.callout.bold())
                }
            }
            HStack(spacing:18) {
                action(s.inProgress ? "Resume" : "Drive") { s.toggleDrive() }
                if s.inProgress {
                    Button { s.retryDrive() } label: { Label(watching ? "Drive it" : "Restart",systemImage:"arrow.counterclockwise").labButton(false) }
                }
                if !watching {
                    Button { s.openPanel(.track) } label: {
                        Label(s.formulaSelected ? "Change track or corner" : "Change track or kart",systemImage:"chevron.down")
                            .padding(.vertical,12).contentShape(Rectangle())
                    }
                }
            }.padding(.top,8)
        }.frame(maxWidth:650,alignment:.leading)
    }
    func action(_ title: String, perform: @escaping ()->Void) -> some View {
        Button(action:perform) {
            HStack(spacing:16) {
                Image(systemName:"play.fill").font(.system(size:14))
                Text(title).font(.system(size:17,weight:.heavy))
                Text(s.source == .gamepad ? "A" : "SPACE").font(.system(size:10,weight:.bold)).tracking(0.7)
                    .padding(.horizontal,7).padding(.vertical,4)
                    .overlay(RoundedRectangle(cornerRadius:5).stroke(Color.black.opacity(0.36)))
            }.padding(.horizontal,23).frame(height:54).foregroundStyle(Color.base).background(tint,in:Capsule())
        }.padPreferred()
    }
    var result: some View {
        let r = lab?.run.result
        let good = r?.clean ?? s.drill?.clean ?? false
        let time = r?.finish?.time ?? (lab == nil && s.drill?.completed == true ? s.drill?.time : nil)
        let tip = lab?.shortFeedback ?? s.drill?.feedback ?? ""
        return VStack(alignment:.leading,spacing:17) {
            Text(title.uppercased()+"    /    "+(watching ? "DEMO" : good ? "CLEAN RUN" : "TRY AGAIN"))
                .tracking(1.4).font(.headline).foregroundStyle(tint)
            Text(time.map(clockText) ?? "Run ended").font(.system(size:54,weight:.heavy,design:.rounded).monospacedDigit())
            Text(tip).font(.system(size:17,weight:.medium)).lineSpacing(4).frame(maxWidth:440,alignment:.leading).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:18) {
                if let lab, lab.countdown > 0 {
                    action("Pause retry · \(Int(ceil(lab.countdown)))") { s.pause() }
                } else {
                    action(watching ? "Drive it" : "Try again") { s.retryDrive() }
                }
                Button("Details") { s.viewDetails() }.labButton(false)
                Button("Done") { s.back() }.padding(.vertical,12)
            }.padding(.top,8)
        }
    }
}

struct DriveKeys: View {
    let s: Session
    let pedalsOnly: Bool
    var body: some View {
        HStack(spacing:20) {
            if !pedalsOnly { key(s.source == .keyboard ? "A  D" : s.source == .gamepad ? "Stick" : "Wheel","Steer") }
            key(s.source == .keyboard ? "S" : s.source == .gamepad ? "LT" : "Left pedal",
                s.source == .keyboard && !pedalsOnly ? "Brake (eases as you turn)" : "Brake")
            key(s.source == .keyboard ? "W" : s.source == .gamepad ? "RT" : "Right pedal","Accelerate")
            if s.source == .gamepad && !s.formulaSelected { key("LB / RB","Lean") }
            if s.source == .usb { key("D-pad ↑","Camera") }
        }
    }
    func key(_ input: String,_ label: String) -> some View {
        HStack(spacing:8) {
            Text(input).font(.system(size:13,weight:.bold,design:.rounded)).padding(.horizontal,9).frame(height:28)
                .background(Color.white.opacity(0.15),in:RoundedRectangle(cornerRadius:6))
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(Color.white.opacity(0.28)))
            Text(label)
        }
    }
}

private struct RacingOverlay: View {
    let s: Session
    let framed: Bool
    private var lab: FormulaLab? { s.lab }
    private var watching: Bool { lab?.run.isDemo == true }
    private var pedalsOnly: Bool { lab == nil && s.drill?.mode == .pedals }
    var body: some View {
        VStack {
            header
            instruments.positionedRaceInstruments(s.hudHeight)
        }.padding(25)
    }
    @ViewBuilder var header: some View {
        if let race = s.raceEvent {
            RaceHeader(race:race,drive:s.drive,trial:s.trial,driver:s.meeting.map { $0.rounds[$0.index].title } ?? (s.second == nil ? "" : "Player 1"),
                       position:s.eventMode == .online ? s.onlinePosition : s.second == nil ? race.position(playerDistance:s.playerDistance) : s.duelPosition,
                       fieldSize:s.eventMode == .online ? s.online.seats.count : s.second == nil ? race.entrants.count+1 : 2,finished:race.playerFinish != nil,qualifying:s.meeting?.qualifying == true)
        } else {
            practiceHeader
        }
    }
    private var practiceHeader: some View {
        ZStack(alignment:.top) {
            HStack(alignment:.top,spacing:12) {
                if lab == nil && s.drill == nil { LapComparison(drive:s.drive,trial:s.trial) }
                Spacer(minLength:4)
                timing
            }
            VStack(spacing:4) {
                if lab == nil, let lights = s.runInLights {
                    StartLights(lit:lights,handover:true)
                } else if lab == nil && s.drill == nil && s.drive.invalidNoticeRemaining > 0 {
                    InvalidationBanner(remaining:s.drive.invalidNoticeRemaining)
                } else if lab == nil && s.drill == nil { LastLapReadout(drive:s.drive,trial:s.trial) }
                status
            }
        }
    }
    @ViewBuilder var status: some View {
        if lab == nil, s.drive.atReturnBay {
            GridTransferBadge(drive:s.drive).modifier(Plate())
        } else if lab == nil, let zone = s.drive.pitSpeedZone {
            PitLimitBadge(zone:zone).modifier(Plate())
        } else if lab == nil && s.drive.wrongWay {
            Label("Wrong way",systemImage:"arrow.uturn.backward").foregroundStyle(.orange).modifier(Plate())
        } else if watching {
            Label("Watching demo",systemImage:"eye.fill").foregroundStyle(Color.ice).modifier(Plate())
        } else if pedalsOnly {
            Text("Pedals only   ·   Auto steering").foregroundStyle(Color.ice).modifier(Plate())
        } else if let lab, lab.guided, let landmark = lab.nextLandmark {
            Group {
                switch landmark {
                case .brakeMarker(let metres): Text("Test marker in \(metres) m")
                case .turnIn(let metres): Text("\(lab.setup.shape.sign > 0 ? "Left" : "Right") in \(metres) m")
                case .turn: Text("Turn \(lab.setup.shape.sign > 0 ? "left" : "right")")
                }
            }.monospacedDigit().modifier(Plate())
        }
        if lab == nil && s.drill == nil {
            if s.drive.retired { Text("Retired · DNF").modifier(Plate()) }
            else if s.drive.damage > 0 { Text("Damage \(Int(ceil(s.drive.damage*100)))%").modifier(Plate()) }
        }
    }
    var instruments: some View {
        let p = lab?.run.drive.pose ?? s.pose
        return ZStack(alignment:.bottom) {
            HStack(alignment:.bottom) {
                Spacer()
                if s.showMinimap && s.camera != .map && lab == nil && s.drill == nil {
                    TrackMap(s:s).frame(width:framed ? 154 : 196,height:framed ? 80 : 128)
                        .accessibilityLabel("Circuit map")
                }
            }
            DrivingInstruments(pose:p,vehicle:lab == nil ? s.vehicle : .formula,
                               formula:lab?.run.system ?? s.drive.formula,showBattery:lab?.setup.task == .energy || s.track.grandPrix != nil,
                               compact:framed,reverse:lab?.run.drive.inReverse ?? s.drive.inReverse,circuit:s.track)
                .frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    @ViewBuilder var timing: some View {
        if lab == nil && s.drill == nil {
            CurrentLapTiming(drive:s.drive,trial:s.trial)
        } else {
            VStack(alignment:.trailing) {
                if lab?.slow == true { Text("½ speed").foregroundStyle(Color.ice) }
                Text(clockText(lab?.run.time ?? s.drill?.time ?? s.drive.elapsed))
                    .font(.system(size:20,weight:.bold,design:.rounded).monospacedDigit())
            }.modifier(Plate())
        }
    }
}

struct PedalCue: View {
    let pedals: Controls
    var body: some View {
        let action = PedalAction(pedals)
        let tint: Color = action == .brake ? .stop : action == .coast ? .coast : .acid
        let pressure = max(pedals.brake,pedals.gas)
        let percent = max(5,Int((pressure*20).rounded())*5)
        let title = action == .coast ? "Coast" : action.rawValue+" \(percent)%"
        Text(title).font(.headline.bold().monospacedDigit()).foregroundStyle(tint)
            .accessibilityLabel("Suggested pedal, \(title)")
    }
}

struct PitLimitBadge: View {
    let zone: PitSpeedZone
    private var name: String {
        switch zone {
        case .lane: return "Pit lane"
        case .access: return "Pit access"
        case .grid: return "Grid area"
        }
    }
    var body: some View {
        Label("\(name) · \(SpeedDisplay.current.label(Float(zone.limitKmh)/3.6))",systemImage:"speedometer")
            .font(.headline.monospacedDigit()).foregroundStyle(Color.ice)
    }
}
