@testable import struct Apex.Scene
// Developer host only. The document is a value, never the active game session.
import SwiftUI
@testable import RacingCore
@testable import Apex

private func readDraft(_ url: URL) throws -> TrackDocument {
    let file = try FileHandle(forReadingFrom:url)
    defer { try? file.close() }
    return try TrackDocument.load(file.read(upToCount:TrackDocument.maximumBytes+1) ?? Data())
}

private extension TrackDocument {
    func studioCircuit(_ id: String, reverse: Bool) throws -> Circuit {
        if schemaVersion == 1 { return try compile(layout:id) }
        return try comparisonCircuit(layout:id,reverse:reverse)
    }
}

private func studioCourse(_ track: Circuit, previewOnly: Bool = true) -> Course {
    let vehicle = track.sessionRules?.vehicle ?? .electric
    return Course(track:track,vehicle,versus:vehicle,previewOnly:previewOnly)
}

private enum Inspection: String, CaseIterable, Sendable {
    case circuit = "Circuit", arrival = "Return", departure = "Exit"

    func sample(_ lane: CircuitPitLane, at stop: Int) -> RacingCore.Section? {
        let sections = branch(lane)
        guard !sections.isEmpty else { return nil }
        return sections[(sections.count-1)*stop/2]
    }

    func branch(_ lane: CircuitPitLane) -> [RacingCore.Section] {
        switch self {
        case .circuit: []
        case .arrival: lane.path
        case .departure: lane.departure
        }
    }
}

private func preview(_ course: Course, turn: Int, inspection: Inspection = .circuit, stop: Int = 0) -> CGImage {
    let lap = course.lap
    let station = lap.track.corners[turn].apex-8
    var pose = lap.pose(at:station), motion = lap.motion(at:station)
    if let lane = lap.pitLane, let start = inspection.sample(lane,at:stop) {
        pose = lap.pose(at:lane.gridStation(start.point,track:lap.track))
        pose.point = start.point
        pose.forward = start.forward
        pose.speed = 0
        pose.input = Controls()
        motion = Motion()
    }
    let scene = Scene(course:course,pose:pose,camera:.driver,
                      guide:false,compare:false,motion:motion)
    return scene.preview(960,540)
}

private struct Trial: Equatable {
    let finishes: [Float]
    let impacts: Int
    let solo: [Float]
    let clean: Bool

    init(_ lap: Lap) {
        let runs = P1Benchmark(lap).drivenLaps(count:2)
        solo = runs.map(\.time)
        clean = runs.count == 2 && runs.allSatisfy { $0.clean && $0.stayedOnRoad }
        var race = SprintRace(lap,format:.laps(2),difficulty:.pro,seed:17,opponents:7)
        var inactive = Drive(lap)
        for _ in 0..<(lap.track.installation == nil ? 20000 : 36000) {
            race.advance(1/120)
            race.resolveContacts(with:&inactive,playerActive:false)
            if race.entrants.allSatisfy({ $0.finish != nil }) { break }
        }
        finishes = race.entrants.compactMap(\.finish)
        impacts = race.entrants.reduce(0) { $0+($1.dynamics?.impactCount ?? 0) }
    }

    var summary: String {
        let time = solo.last.map { String(format:"%.3f s",$0) } ?? "timeout"
        return "Solo  \(time)  ·  \(clean ? "Clean" : "Review")     /     AI  \(finishes.count)/7 finished  ·  \(impacts) impacts"
    }
}

@MainActor private final class Draft: ObservableObject {
    @Published var document: TrackDocument
    @Published var stop = 0
    @Published var inspection = Inspection.circuit
    @Published var reverse = false
    @Published var layout = 0
    @Published var turn = 0
    @Published var image: CGImage?
    @Published var run: TestRun?
    @Published var status = ""
    @Published var busy = false
    @Published private(set) var circuit: Circuit?
    private(set) var planGeometry: PlanGeometry?
    private var undo: [TrackDocument] = [], redo: [TrackDocument] = []
    var canUndo: Bool { !undo.isEmpty }
    var canRedo: Bool { !redo.isEmpty }
    var plan: TrackDocument.Layout { document.layouts[layout] }

    init(_ document: TrackDocument) {
        self.document = document
        refresh()
    }

    func refresh() {
        image = nil
        planGeometry = nil
        if let r = plan.ribbon, document.schemaVersion < 5 {
            circuit = nil
            status = "\(r.environment)    /    \(r.centre.count) road samples    /    \(r.bends.count) bends    /    \(r.lights.count) emitters"
            return
        }
        do {
            let course = try document.studioCircuit(plan.id,reverse:reverse)
            if document.schemaVersion >= 5 { planGeometry = PlanGeometry(course,inspection:inspection) }
            circuit = course
            status = String(format:"%.2f m    /    %d bends    /    %d road samples",course.length,course.corners.count,course.count)
        } catch {
            circuit = nil
            status = String(describing:error)
        }
    }

    func adjust(_ change: (inout TrackDocument.Layout) -> Void) {
        let index = layout
        edit { change(&$0.layouts[index]) }
    }

    func edit(_ change: (inout TrackDocument) -> Void) {
        undo.append(document)
        if undo.count > 80 { undo.removeFirst() }
        redo.removeAll()
        change(&document)
        if document.schemaVersion >= 5 { document.contentVersion += 1 }
        refresh()
    }

    func restore(redoing: Bool) {
        if redoing, let value = redo.popLast() { undo.append(document); document = value }
        else if !redoing, let value = undo.popLast() { redo.append(document); document = value }
        refresh()
    }

    func save() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = document.id+"-draft.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            for item in document.layouts {
                if item.ribbon != nil { _ = try document.compileRoad(layout:item.id) }
                else { _ = try document.compile(layout:item.id) }
            }
            try document.encoded().write(to:url,options:.atomic)
            status = "Saved "+url.lastPathComponent
        } catch { status = String(describing:error) }
    }

    func inspect(simulate: Bool) {
        guard circuit != nil, !busy else { return }
        busy = true
        status = simulate ? "Simulating…" : "Building preview…"
        let snapshot = document, id = plan.id
        // Adjacent tangents with the same label share one runtime apex.
        let backwards = reverse, view = inspection, stop = self.stop
        let selected = plan.ribbon != nil ? turn : (0..<turn).filter { plan.turns[$0].name != plan.turns[$0+1].name }.count
        DispatchQueue.global(qos:.userInitiated).async {
            // Rebuild on the worker from a Sendable value, never move live
            // renderer or simulation objects between actors.
            let track: Circuit
            do { track = try snapshot.studioCircuit(id,reverse:backwards) }
            catch {
                DispatchQueue.main.async {
                    self.status = String(describing:error)
                    self.busy = false
                }
                return
            }
            let index = min(selected,track.corners.count-1)
            let course = studioCourse(track)
            let image = preview(course,turn:index,inspection:view,stop:stop)
            let summary = simulate ? Trial(course.lap).summary : (view == .circuit ? "Driver view · 8 m before apex" : "Driver view · Pit "+view.rawValue.lowercased())
            DispatchQueue.main.async {
                self.image = image
                self.status = summary
                self.busy = false
            }
        }
    }
}

// Only the input surface and display clock are local. The simulation, kart
// contacts, camera, geometry and viewport belong to the running game.
@MainActor private final class TestRun: ObservableObject {
    let course: Course
    @Published var drive: Drive
    var held = Set<KeyEquivalent>()
    private var last: TimeInterval?

    init(track: Circuit) {
        let course = studioCourse(track,previewOnly:false)
        self.course = course
        drive = Drive(course.lap)
        drive.startClock()
    }

    var scene: Scene {
        Scene(course:course,pose:drive.pose,camera:.driver,guide:false,compare:false,
              motion:drive.motion,running:true)
    }

    func resetInput() {
        held.removeAll()
        last = nil
    }

    func tick(_ now: TimeInterval) {
        defer { last = now }
        guard let last, now > last else { return }
        let input = Controls(steering:(held.contains(.rightArrow) ? 1 : 0) - (held.contains(.leftArrow) ? 1 : 0),
                             gas:held.contains(.upArrow) ? 1 : 0,brake:held.contains(.downArrow) ? 1 : 0)
        drive.advance(Float(min(now-last,0.08)),input,digital:true)
    }
}

private struct DrivingView: View {
    @ObservedObject var run: TestRun
    let close: () -> Void
    @FocusState private var focused: Bool
    var body: some View {
        ZStack(alignment:.topLeading) {
            Viewport(scene:run.scene)
            HStack {
                Button("Return to studio",action:close)
                Text("↑ Accelerate    ↓ Brake    ← → Steer")
                Spacer()
                Text("\(run.drive.pose.kmh) km/h").monospacedDigit()
            }.padding().background(.black.opacity(0.8)).foregroundStyle(Color.racingCream)
        }
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true }
        .onKeyPress(keys:[.upArrow,.downArrow,.leftArrow,.rightArrow,.escape],phases:[.down,.up,.repeat]) { press in
            if press.key == .escape { close() }
            else if press.phase == .up { run.held.remove(press.key) }
            else { run.held.insert(press.key) }
            return .handled
        }
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.didResignKeyNotification)) { _ in run.resetInput() }
        .onReceive(Timer.publish(every:1/60,on:.main,in:.common).autoconnect()) { _ in
            if focused && NSApp.isActive { run.tick(ProcessInfo.processInfo.systemUptime) }
            else { run.resetInput() }
        }
    }
}

private struct StudioView: View {
    @ObservedObject var draft: Draft

    private func plan(_ track: Circuit) -> some View {
        Canvas { context,size in
            let scale = Float(min(size.width/CGFloat(track.mapSpan.x+20),size.height/CGFloat(track.mapSpan.y+20)))
            func point(_ p: V) -> CGPoint {
                let offset = (p-track.mapCenter)*scale
                return CGPoint(x:size.width/2+CGFloat(offset.x),y:size.height/2-CGFloat(offset.y))
            }
            var road = Path()
            road.addLines(track.road.map { point($0.point) })
            road.closeSubpath()
            context.stroke(road,with:.color(.white.opacity(0.15)),lineWidth:CGFloat(track.width*scale))
            for side: Float in [-1,1] {
                var edge = Path()
                edge.addLines(track.road.indices.map { point(track.barrierPoint(index:$0,side:side)) })
                edge.closeSubpath()
                context.stroke(edge,with:.color(.mint),lineWidth:2)
            }
            let gate = track.road[0]
            var line = Path()
            line.move(to:point(gate.across(track.width/2)))
            line.addLine(to:point(gate.across(-track.width/2)))
            context.stroke(line,with:.color(.white),lineWidth:4)
            for (i,turn) in draft.plan.turns.enumerated() {
                let p = point(V(turn.x,turn.y))
                let dot = Path(ellipseIn:CGRect(x:p.x-6,y:p.y-6,width:12,height:12))
                context.fill(dot,with:.color(i == draft.turn ? .orange : .white.opacity(0.6)))
            }
        }
    }

    private var turnList: some View {
        VStack(spacing:4) {
            ForEach(draft.plan.turns.indices,id:\.self) { i in
                Button {
                    draft.turn = i
                    draft.refresh()
                } label: {
                    Text(draft.plan.turns[i].name).font(.raceHeading(16))
                        .frame(maxWidth:.infinity,alignment:.leading).padding(10)
                        .foregroundStyle(i == draft.turn ? Color.paddockGreen : Color.racingCream)
                        .background(i == draft.turn ? Color.racingCream : Color.black.opacity(0.4))
                }
            }
        }
    }

    private func measurement(_ name:String,_ value:Float,change:@escaping (Float)->Void) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(name).font(.headline)
            HStack {
                Button { change(-0.25) } label: { Text("−").frame(width:30,height:30).background(.black.opacity(0.4)) }
                    .accessibilityLabel("Decrease "+name)
                Text(String(format:"%.2f m",value)).monospacedDigit().frame(maxWidth:.infinity)
                Button { change(0.25) } label: { Text("+").frame(width:30,height:30).background(.black.opacity(0.4)) }
                    .accessibilityLabel("Increase "+name)
            }
        }
    }

    // A sampled component has no tangent controls. Never convert it to
    // fillets or present a different circuit as a playable fallback.
    var body: some View {
        if draft.document.schemaVersion >= 5 {
            sceneEditor
        } else if let r = draft.plan.ribbon {
            VStack(alignment:.leading,spacing:20) {
                HStack {
                    Text(draft.document.name).font(.raceHeading(22))
                    Spacer()
                    Button("Save copy…") { draft.save() }
                }
                Picker("Layout",selection:$draft.layout) {
                    ForEach(draft.document.layouts.indices,id:\.self) { i in
                        Text(draft.document.layouts[i].name).tag(i)
                    }
                }.onChange(of:draft.layout) { draft.refresh() }
                Canvas { context,size in
                    let xs = r.centre.map(\.x), ys = r.centre.map(\.y)
                    let cx = (xs.min()!+xs.max()!)/2, cy = (ys.min()!+ys.max()!)/2
                    let scale = min(Float(size.width)/(xs.max()!-xs.min()!+40),
                                    Float(size.height)/(ys.max()!-ys.min()!+40))
                    var path = Path()
                    path.addLines(r.centre.map { CGPoint(x:size.width/2+CGFloat(($0.x-cx)*scale),
                                                          y:size.height/2-CGFloat(($0.y-cy)*scale)) })
                    path.closeSubpath()
                    context.stroke(path,with:.color(.mint),lineWidth:max(1,CGFloat(scale*draft.plan.width)))
                }
                Text("Sampled centreline · Inspection only")
                Text(draft.status)
            }.padding(24).foregroundStyle(Color.racingCream).background(Color.paddockGreen)
        } else {
            editor
        }
    }

    private var toolbar: some View {
        HStack(spacing:20) {
            Text("TRACK STUDIO").font(.raceHeading(25)).foregroundStyle(Color.racingCream)
            Spacer()
            Button("Save copy…") { draft.save() }.disabled(draft.circuit == nil)
            Button("Undo") { draft.restore(redoing:false) }.disabled(!draft.canUndo)
            Button("Redo") { draft.restore(redoing:true) }.disabled(!draft.canRedo)
            Button("Plan") { draft.refresh() }
            Button("Driver view") { draft.inspect(simulate:false) }.disabled(draft.circuit == nil)
            Button("Test drive") {
                if let track = draft.circuit { draft.run = TestRun(track:track) }
            }.disabled(draft.circuit == nil)
            Button("Run trial") { draft.inspect(simulate:true) }.disabled(draft.circuit == nil)
                .foregroundStyle(.orange).bold()
        }
    }

    private var editor: some View {
        let selected = draft.plan.turns[draft.turn]
        return VStack(spacing:16) {
            toolbar
            HStack(spacing:18) {
                VStack(alignment:.leading) {
                    Text(draft.document.name).font(.raceHeading(22))
                    Button {
                        draft.turn = 0
                        draft.layout = (draft.layout+1) % draft.document.layouts.count
                        draft.refresh()
                    } label: {
                        HStack { Text(draft.plan.name); Spacer(); Text("›") }
                            .padding(10).background(Color.mint.opacity(0.18))
                    }.disabled(draft.document.layouts.count == 1)
                    ViewThatFits(in:.vertical) {
                        turnList.fixedSize(horizontal:false,vertical:true)
                        ScrollView { turnList }
                    }
                    Spacer(minLength:0)
                }.frame(width:178)
                ZStack {
                    Color.black.opacity(0.45)
                    if let image = draft.image {
                        Image(decorative:image,scale:1).resizable().aspectRatio(contentMode:.fit)
                    } else if let track = draft.circuit { plan(track) }
                    else { Text("Invalid geometry").foregroundStyle(.orange) }
                }
                VStack(alignment:.leading,spacing:18) {
                    Text("GEOMETRY").font(.raceHeading(17)).foregroundStyle(.mint)
                    Text(selected.name).font(.headline)
                    measurement("Radius",selected.radius) { delta in
                        draft.adjust { $0.turns[draft.turn].radius += delta }
                    }
                    measurement("Width",draft.plan.width) { delta in
                        draft.adjust { $0.width += delta }
                    }
                    measurement("X",selected.x) { delta in
                        draft.adjust { $0.turns[draft.turn].x += delta }
                    }
                    if draft.turn > 0 && draft.turn < draft.plan.turns.count-1 {
                        measurement("Y",selected.y) { delta in
                            draft.adjust { $0.turns[draft.turn].y += delta }
                        }
                    }
                    Spacer()
                }.frame(width:170)
            }
            statusLine
        }.modifier(Workspace(draft:draft))
    }

    private var statusLine: some View {
        Text(draft.status).monospacedDigit().frame(maxWidth:.infinity,alignment:.leading)
    }

    private struct Workspace: ViewModifier {
        @ObservedObject var draft: Draft
        func body(content: Content) -> some View {
            content.padding(22).background(Color.paddockGreen.gradient).disabled(draft.busy)
                .buttonStyle(.plain).foregroundStyle(Color.racingCream)
                .environment(\.colorScheme,.dark)
                .preferredColorScheme(.dark).frame(minWidth:1080,minHeight:640)
                .disabled(draft.run != nil)
                .overlay {
                    if let run = draft.run {
                        DrivingView(run:run) { draft.run = nil }
                    }
                }
        }
    }
}

private extension StudioView {
    private func option(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Text(title).font(.headline).frame(maxWidth:.infinity).padding(.vertical,8)
                .background(selected ? Color.mint : .black.opacity(0.4))
                .foregroundStyle(selected ? .black : Color.racingCream)
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }

    var sceneEditor: some View {
        VStack(spacing:16) {
            toolbar
            HStack(spacing:20) {
                VStack(alignment:.leading,spacing:14) {
                    Text(draft.document.name).font(.raceHeading(23))
                    if draft.document.layouts.count > 1 {
                        Button {
                            draft.turn = 0
                            draft.layout = (draft.layout+1) % draft.document.layouts.count
                            if draft.plan.ribbon?.reversible != true { draft.reverse = false }
                            draft.refresh()
                        } label: {
                            HStack { Text(draft.plan.name); Spacer(); Text("›") }
                                .padding(10).background(.mint.opacity(0.14))
                        }.accessibilityLabel("Layout, "+draft.plan.name)
                    }
                    if draft.plan.ribbon?.reversible == true {
                        Button {
                            draft.reverse.toggle()
                            draft.turn = 0
                            draft.refresh()
                        } label: {
                            HStack { Text("Direction"); Spacer(); Text(draft.reverse ? "Reverse" : "Forward"); Text("›") }
                                .padding(10).background(.mint.opacity(0.14))
                        }
                    }
                    if draft.plan.infrastructure?.split != nil {
                        HStack(spacing:4) {
                            ForEach(Inspection.allCases,id:\.self) { item in
                                option(item.rawValue,selected:draft.inspection == item) {
                                    draft.stop = 0
                                    draft.inspection = item
                                    draft.refresh()
                                }
                            }
                        }
                    }
                    if draft.inspection != .circuit {
                        HStack(spacing:4) {
                            ForEach(0..<3) { stop in
                                option(["Start","Middle","End"][stop],selected:draft.stop == stop) {
                                    draft.stop = stop
                                    draft.image = nil
                                    draft.status = "White marker · Driver view along pit "+draft.inspection.rawValue.lowercased()
                                }
                            }
                        }
                    } else if let track = draft.circuit, track.corners.indices.contains(draft.turn) {
                        let bend = track.corners[draft.turn]
                        HStack {
                            Button("‹") { cycle(-1,track) }.accessibilityLabel("Previous turn")
                            Spacer()
                            Text(bend.code+"  /  "+bend.direction).font(.raceHeading(17))
                            Spacer()
                            Button("›") { cycle(1,track) }.accessibilityLabel("Next turn")
                        }.font(.title).padding(10).background(.mint.opacity(0.14))
                    }
                    Text("LAYOUT").font(.raceHeading(16)).foregroundStyle(.mint)
                    fixtureControls
                    Spacer(minLength:0)
                }.frame(width:240)
                ZStack {
                    Color.black.opacity(0.45)
                    if let image = draft.image {
                        Image(decorative:image,scale:1).resizable().aspectRatio(contentMode:.fit)
                    } else if let geometry = draft.planGeometry {
                        VenuePlan(geometry:geometry,stop:draft.stop,turn:$draft.turn).clipped()
                    } else { Text("Check measurements or undo").foregroundStyle(.orange) }
                }
            }
            statusLine
        }.modifier(Workspace(draft:draft))
    }

    func cycle(_ delta: Int,_ track: Circuit) {
        let count = track.corners.count
        draft.turn = (draft.turn+count+delta)%count
        draft.refresh()
    }

    @ViewBuilder var fixtureControls: some View {
        let data = draft.plan.infrastructure
        let site = draft.document.site?.scenery
        if let split = data?.split {
            measurement("Pit half-width",split.halfWidth) { step in
                draft.adjust { $0.infrastructure?.split?.halfWidth += step }
            }
            measurement("Return stop offset",split.stopOffset) { step in
                draft.adjust { $0.infrastructure?.split?.stopOffset += step }
            }
            if let yard = site?.yard {
                measurement("Fence height",yard.fenceHeight) { step in
                    draft.edit { $0.site?.scenery?.yard?.fenceHeight += step }
                }
            }
            if let park = site?.park {
                measurement("Pole height",park.poleHeight) { step in
                    draft.edit { $0.site?.scenery?.park?.poleHeight += step }
                }
            }
        }
        if let apron = data?.compact?.apron {
            measurement("Apron half-width",apron.halfWidth) { step in
                draft.adjust { $0.infrastructure?.compact?.apron.halfWidth += step }
            }
            Text("Paint only  /  No pit access").foregroundStyle(.orange)
        }
        if let hall = data?.fixtures {
            measurement("Timing board station",hall.displayStation) { step in
                draft.adjust { $0.infrastructure?.fixtures?.displayStation += step }
            }
            if site?.charging == nil {
                measurement("Board clearance",hall.displayClearance) { step in
                    draft.adjust { $0.infrastructure?.fixtures?.displayClearance += step }
                }
            }
            measurement("Lamp height",hall.lights.z) { step in
                draft.adjust { $0.infrastructure?.fixtures?.lights.z += step }
            }
        }
        if let blocks = site?.blocks {
            measurement("Grid block end",blocks.gridEnd) { step in
                draft.edit { $0.site?.scenery?.blocks?.gridEnd += step }
            }
        }
        if let tower = site?.tower {
            Text("All layouts  /  Control tower")
            measurement("Left support X",tower.supportX.x) { step in
                draft.edit { $0.site?.scenery?.tower?.supportX.x += step }
            }
            measurement("Shelter belt X radius",tower.shelterSpread.x) { step in
                draft.edit { $0.site?.scenery?.tower?.shelterSpread.x += step }
            }
        }
        if let front = site?.frontage {
            measurement("Roof ridge",front.ridge) { step in
                draft.edit { $0.site?.scenery?.frontage?.ridge += step }
            }
            measurement("Eaves",front.eaves) { step in
                draft.edit { $0.site?.scenery?.frontage?.eaves += step }
            }
            measurement("Pole height",front.poleHeight) { step in
                draft.edit { $0.site?.scenery?.frontage?.poleHeight += step }
            }
        }
    }
}

// Project the compiled features in travelling order. This keeps the inspector
// aligned with the active grid, including surveys rotated for reverse travel.
private struct PlanGeometry {
    let track: Circuit
    let lane: CircuitPitLane?
    let center, span: V
    let marker: V?

    let inspection: Inspection
    let buildings, fence: [V]
    let tyreWalls: [[V]]

    init(_ track: Circuit, inspection: Inspection) {
        self.track = track
        self.inspection = inspection
        tyreWalls = track.tyreChains
        let scene = track.scenery
        let anchors = scene?.yard?.workshops.map(\.point) ?? ((scene?.park?.sheds ?? []) + (scene?.park?.bays ?? []))
        let posts = scene?.park?.posts.map { V($0.x,$0.y) } ?? []
        buildings = track.siteFrame.map { (anchors+posts).map($0.point) } ?? []
        fence = track.siteFrame.map { (scene?.yard?.fence ?? []).map($0.point) } ?? []
        // Use the same access decision as collision and race administration.
        lane = Lap(track,track.sessionRules?.vehicle ?? .electric).pitLane
        if let frame = track.siteFrame, let scene = track.scenery,
           let location = scene.paddock?.control ?? scene.frontage?.frame {
            marker = frame.point(location)
        } else { marker = TrackTimingScreen(track:track)?.point }

        // The runtime minimap bounds can exclude pit rails and service buildings.
        var low = track.road[0].point, high = low
        func include(_ v: V) {
            low = V(min(low.x,v.x),min(low.y,v.y))
            high = V(max(high.x,v.x),max(high.y,v.y))
        }
        for i in track.road.indices {
            include(track.barrierPoint(index:i,side:1))
            include(track.barrierPoint(index:i,side:-1))
        }
        for rail in lane?.rails ?? [] { rail.forEach(include) }
        track.compactDeck?.apron.corners.forEach(include)
        if let f = track.hallFixtures {
            let g = f.lightGrid
            include(V(g.x,g.y))
            include(V(g.x+g.z*f.lights.x,g.y+g.w*f.lights.y))
        }
        if let marker { include(marker) }
        for wall in tyreWalls { wall.forEach(include) }
        buildings.forEach(include)
        fence.forEach(include)
        if let lane, !lane.departure.isEmpty {
            for branch in lane.branches { for sample in branch { include(sample.point) } }
            // Zoom to the selected travelling branch, including its stop rail.
            let focus = inspection.branch(lane)
            if let first = focus.first {
                low = first.point
                high = low
                for section in focus { include(section.point) }
                if inspection == .arrival { for rail in lane.rails { rail.forEach(include) } }
                low -= lane.halfWidth
                high += lane.halfWidth
            }
        }
        center = (high+low)/2
        span = high-low+V(repeating:track.width)
    }
}

private struct VenuePlan: View {
    let geometry: PlanGeometry
    let stop: Int
    var track: Circuit { geometry.track }
    @Binding var turn: Int

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let scale = min(Float(size.width-36)/geometry.span.x,Float(size.height-36)/geometry.span.y)
            let project: (V) -> CGPoint = { v in
                let d = (v-geometry.center)*scale
                return CGPoint(x:size.width/2+CGFloat(d.x),y:size.height/2-CGFloat(d.y))
            }
            let bends = track.corners.map { project(track.section($0.apex).point) }
            Canvas { context,_ in
                draw(&context,project,scale)
                guard geometry.inspection == .circuit else { return }
                for (i,p) in bends.enumerated() {
                    let dot = Path(ellipseIn:CGRect(x:p.x-6,y:p.y-6,width:12,height:12))
                    context.fill(dot,with:.color(i == turn ? .orange : .white.opacity(0.6)))
                    if i == turn { context.stroke(dot,with:.color(.white),lineWidth:2) }
                }
            }.contentShape(Rectangle()).onTapGesture { p in
                guard geometry.inspection == .circuit else { return }
                func distance(_ q: CGPoint) -> CGFloat { hypot(q.x-p.x,q.y-p.y) }
                if let i = bends.indices.min(by:{ distance(bends[$0]) < distance(bends[$1]) }) {
                    turn = i
                }
            }
        }
        .padding(.bottom,40)
        .overlay(alignment:.bottom) {
            HStack(spacing:18) {
                if track.splitAccess != nil {
                    Text("Return").foregroundStyle(.yellow)
                    Text("Exit").foregroundStyle(.pink)
                    Text("Stop").foregroundStyle(.orange)
                    Text("Buildings").foregroundStyle(.cyan)
                    if !geometry.fence.isEmpty { Text("Fence").foregroundStyle(.gray) }
                } else {
                    Text(track.hasCompactDeck ? "Apron" : "Pit rails").foregroundStyle(.orange)
                    Text(track.hallFixtures == nil ? "Landmark" : "Timing board").foregroundStyle(.cyan)
                }
                Text("Barrier").foregroundStyle(.mint)
                if track.hasChargingHall { Text("Blocks").foregroundStyle(.pink) }
            }.font(.headline).padding(10).background(.black.opacity(0.8)).allowsHitTesting(false)
        }
    }

    private func draw(_ c: inout GraphicsContext,_ point:(V)->CGPoint,_ scale:Float) {
        func line(_ v: [V],_ color: Color,_ width: CGFloat,closed: Bool = false) {
            var path = Path()
            path.addLines(v.map(point))
            if closed { path.closeSubpath() }
            c.stroke(path,with:.color(color),lineWidth:width)
        }
        func mark(_ v: V,_ radius: CGFloat,_ color: Color) {
            let p = point(v)
            c.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),with:.color(color))
        }
        if let f = track.hallFixtures {
            let g = f.lightGrid
            for x in 0...Int(f.lights.x) {
                for y in 0...Int(f.lights.y) {
                    mark(V(g.x+Float(x)*g.z,g.y+Float(y)*g.w),2,.yellow.opacity(0.45))
                }
            }
        }
        line(track.road.map(\.point),.white.opacity(0.14),CGFloat(track.width*scale),closed:true)
        let lane = geometry.lane
        for side: Float in [-1,1] {
            for i in track.road.indices where track.hasBarrier(index:i,side:side) {
                let a = track.barrierPoint(index:i,side:side), b = track.barrierPoint(index:i+1,side:side)
                if lane?.opensFace(a,b,track:track,station:track.station(i)) == true { continue }
                let block = track.hasChargingHall && track.usesBlock(track.road[i].point,side:side)
                line([a,b],block ? .pink : .mint,2)
            }
        }
        for wall in geometry.tyreWalls { line(wall,.mint,2) }
        for p in geometry.buildings { mark(p,5,.cyan) }
        if !geometry.fence.isEmpty { line(geometry.fence,.gray,2) }
        if let lane, !lane.departure.isEmpty {
            func branch(_ samples: [RacingCore.Section],_ color: Color) {
                let points = samples.map(\.point)
                line(points,color.opacity(0.22),CGFloat(2*lane.halfWidth*scale))
                line(points,color,2)
                let mid = samples[samples.count/2]
                let unit = mid.forward*(8/scale)
                line([mid.point-unit+left(unit),mid.point+unit,mid.point-unit-left(unit)],color,3)
            }
            branch(lane.path,.yellow)
            branch(lane.departure,.pink)
            if let camera = geometry.inspection.sample(lane,at:stop) {
                mark(camera.point,7,.black)
                mark(camera.point,5,.white)
            }
        }
        for rail in lane?.rails ?? [] { line(rail,.orange,2) }
        if let apron = track.compactDeck?.apron { line(apron.corners,.orange,3,closed:true) }
        for i in 0..<10 {
            let box = track.gridBox(i)
            line([box.section.across(-box.width/2),box.section.across(box.width/2)],.white,2)
        }
        if track.splitAccess == nil, let marker = geometry.marker { mark(marker,8,.cyan) }
    }
}

@main enum TrackStudio {
    @MainActor static func main() throws {
        let arguments = CommandLine.arguments
        let file = URL(fileURLWithPath:arguments.dropFirst().first ?? "Tracks/dock-12.json")
        let model = Draft(try readDraft(file))
        if let flag = arguments.firstIndex(of:"--review"), arguments.indices.contains(flag+1) {
            try review(model,at:URL(fileURLWithPath:arguments[flag+1]))
            return
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1280,height:720),
                              styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
        window.title = "Emu Karts — Track Studio"
        window.contentView = NSHostingView(rootView:StudioView(draft:model))
        window.center()
        window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps:true)
        let token = NotificationCenter.default.addObserver(forName:NSWindow.willCloseNotification,
                                                            object:window,queue:.main) { _ in NSApp.terminate(nil) }
        withExtendedLifetime((token,window)) { app.run() }
    }

    // Fixed scene and Dock 12 acceptance fixtures. Never writes back to its input.
    @MainActor private static func review(_ draft: Draft, at output: URL) throws {
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        func save(_ image: CGImage, _ name: String) throws -> Data {
            let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
            try data.write(to:output.appendingPathComponent(name+".png"))
            return data
        }
        func inspect(_ track: Circuit,_ name: String) throws -> (Data,Trial) {
            let course = studioCourse(track)
            let image = try save(preview(course,turn:1),name)
            let trial = Trial(course.lap)
            print(name,track.length,trial.summary,trial.finishes)
            return (image,trial)
        }
        func capture(_ name: String) throws {
            let view = StudioView(draft:draft).frame(width:1280,height:720)
            let renderer = ImageRenderer(content:view)
            _ = try save(renderer.cgImage!,name)
        }
        let initial = draft.document
        if draft.plan.ribbon != nil {
            for i in draft.document.layouts.indices {
                draft.layout = i
                draft.refresh()
                try capture(draft.plan.id)
                guard draft.document.schemaVersion >= 5 else { continue }
                for reverse in draft.plan.ribbon?.reversible == true ? [false,true] : [false] {
                    draft.reverse = reverse
                    draft.refresh()
                    guard let track = draft.circuit else { throw TrackDocument.Issue(draft.status) }
                    let run = TestRun(track:track)
                    precondition(run.course.lap.vehicle == track.sessionRules?.vehicle)
                    run.held.insert(.upArrow)
                    for tick in 0...120 { run.tick(Double(tick)/120) }
                    precondition(run.drive.distanceRun > 0)
                    if CommandLine.arguments.contains("--trials") {
                        let result = Trial(run.course.lap)
                        print("Trial",draft.plan.id,reverse,result.summary)
                        guard result.finishes.count == 7 else {
                            throw TrackDocument.Issue("Incomplete trial field at "+draft.plan.id)
                        }
                    }
                    draft.image = preview(run.course,turn:0)
                    try capture(draft.plan.id+(reverse ? "-reverse" : "-driver"))
                    if draft.plan.infrastructure?.split != nil {
                        // A legacy lookup is strictly opt-in for regression runs.
                        // Edited copies always preview and drive their own geometry.
                        var reference: Course?
                        if CommandLine.arguments.contains("--compare-pits") {
                            guard let event = CircuitID.migrationInventory.first(where: {
                                $0.siteID == draft.document.id && $0.layoutID == draft.plan.id
                            }) else { throw TrackDocument.Issue("Unrecognised comparison layout") }
                            let original = event.referenceCircuit(reverse)
                            reference = Course(track:original,run.course.lap.vehicle,versus:run.course.lap.vehicle)
                            guard let lane = run.course.lap.pitLane, let old = reference?.lap.pitLane,
                                  lane.branches.count == 2, lane.branches == old.branches, lane.rails == old.rails
                            else { throw TrackDocument.Issue("Pit path or return stop differs") }
                            let name = draft.plan.id+(reverse ? "-reverse" : "")
                            try JSONEncoder().encode(lane.rails).write(to:output.appendingPathComponent(name+"-rails.json"))
                        }
                        for selection in [Inspection.arrival,.departure] {
                            draft.inspection = selection
                            draft.refresh()
                            let stem = draft.plan.id+(reverse ? "-reverse-" : "-")+selection.rawValue
                            try capture(stem)
                            for stop in 0..<(reference == nil ? 1 : 3) {
                                let image = preview(run.course,turn:0,inspection:selection,stop:stop)
                                if let reference {
                                    let label = stem+"-\(stop)"
                                    let old = preview(reference,turn:0,inspection:selection,stop:stop)
                                    guard try save(old,label+"-legacy") == save(image,label+"-candidate") else {
                                        throw TrackDocument.Issue("Cockpit drift at "+label)
                                    }
                                    print("Matched cockpit",label)
                                }
                                if stop == 0 {
                                    draft.image = image
                                    try capture(stem+"-driver")
                                }
                            }
                        }
                        draft.inspection = .circuit
                    }
                }
                draft.reverse = false
                if draft.plan.infrastructure?.split != nil {
                    draft.adjust { $0.infrastructure?.split?.halfWidth = 0 }
                    precondition(draft.circuit == nil && draft.canUndo)
                    draft.restore(redoing:false)
                    precondition(draft.circuit != nil && draft.document == initial)
                    draft.edit { doc in
                        doc.layouts[i].infrastructure?.split?.stopOffset += 0.25
                        doc.site?.scenery?.yard?.fenceHeight += 0.25
                        doc.site?.scenery?.park?.poleHeight += 0.25
                    }
                } else if draft.plan.infrastructure?.compact != nil {
                    draft.adjust { $0.infrastructure?.compact?.apron.halfWidth = 0 }
                    precondition(draft.circuit == nil && draft.canUndo)
                    draft.restore(redoing:false)
                    precondition(draft.circuit != nil && draft.document == initial)
                    draft.adjust { $0.infrastructure?.compact?.apron.halfWidth += 0.25 }
                } else if draft.plan.infrastructure?.fixtures != nil {
                    draft.adjust { $0.infrastructure?.fixtures?.displayStation += 1 }
                } else if draft.document.site?.scenery?.tower != nil {
                    draft.edit { $0.site?.scenery?.tower?.shelterSpread.x += 1 }
                } else if draft.document.site?.scenery?.frontage != nil {
                    draft.edit { $0.site?.scenery?.frontage?.poleHeight += 1 }
                } else { draft.refresh(); continue }
                let edited = output.appendingPathComponent(draft.plan.id+"-edited.json")
                try draft.document.encoded().write(to:edited,options:.atomic)
                let reopened = try readDraft(edited)
                precondition(reopened == draft.document && draft.circuit != nil)
                try capture(draft.plan.id+"-edited")
                draft.restore(redoing:false)
                precondition(draft.document == initial)
                draft.restore(redoing:true)
                precondition(draft.document == reopened)
                draft.restore(redoing:false)
            }
            let copy = output.appendingPathComponent("copy.json")
            try draft.document.encoded().write(to:copy,options:.atomic)
            let loaded = try readDraft(copy)
            precondition(loaded == draft.document)
            return
        }
        draft.turn = 1
        try capture("plan")
        let old = try inspect(Circuit(.indoor),"legacy")
        let standard = try inspect(initial.compile(layout:"standard"),"standard")
        precondition(old == standard,"Investigate visual or driving drift before migrating")
        draft.adjust { $0.turns[1].radius += 1 }
        let file = output.appendingPathComponent("edited.json")
        try draft.document.encoded().write(to:file,options:.atomic)
        let reopened = try readDraft(file)
        precondition(reopened == draft.document)
        let edited = try reopened.compile(layout:"standard")
        let changed = try inspect(edited,"edited")
        precondition(changed.0 != old.0)
        draft.image = preview(Course(track:edited,.electric,versus:.electric,previewOnly:true),turn:1)
        draft.status = changed.1.summary
        try capture("inspection")
        let run = TestRun(track:edited)
        draft.run = run
        run.held.insert(.upArrow)
        for tick in 0...120 {
            run.tick(Double(tick)/120)
            if tick % 6 == 0 { _ = try save(run.scene.preview(640,360),String(format:"frame-%03d",tick/6)) }
        }
        precondition(run.drive.pose.speed > 0 && run.drive.distanceRun > 0)
        print("One second of throttle",run.drive.distanceRun,"m",run.drive.pose.kmh,"km/h")
        _ = try save(run.scene.preview(960,540),"drive")
        run.resetInput()
        precondition(run.held.isEmpty)
        draft.run = nil
        precondition(draft.turn == 1 && draft.document == reopened)
        draft.restore(redoing:false)
        precondition(draft.document == initial)
        draft.restore(redoing:true)
        precondition(draft.document == reopened)
        let oval = try inspect(reopened.compile(layout:"club"),"club")
        for result in [standard,changed,oval] {
            precondition(result.1.finishes.count == 7 && result.1.solo.count == 2 && result.1.clean)
        }
    }
}
