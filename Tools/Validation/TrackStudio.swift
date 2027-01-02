@testable import struct Apex.Scene
// Developer host only. The document is a value, never the active game session.
import SwiftUI
import RacingCore
@testable import Apex

private func readDraft(_ url: URL) throws -> TrackDocument {
    let file = try FileHandle(forReadingFrom:url)
    defer { try? file.close() }
    return try TrackDocument.load(file.read(upToCount:TrackDocument.maximumBytes+1) ?? Data())
}

private func preview(_ course: Course, turn: Int) -> CGImage {
    let lap = course.lap
    let station = lap.track.corners[turn].apex-8
    let scene = Scene(course:course,pose:lap.pose(at:station),camera:.driver,
                      guide:false,compare:false,motion:lap.motion(at:station))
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
        for _ in 0..<20000 {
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
    @Published var layout = 0
    @Published var turn = 0
    @Published var image: CGImage?
    @Published var run: TestRun?
    @Published var status = ""
    @Published var busy = false
    @Published private(set) var circuit: Circuit?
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
        if let r = plan.ribbon {
            circuit = nil
            status = "\(r.environment)    /    \(r.centre.count) road samples    /    \(r.bends.count) bends    /    \(r.lights.count) emitters"
            return
        }
        do {
            let course = try document.compile(layout:plan.id)
            circuit = course
            status = String(format:"%.2f m    /    %d bends    /    %d road samples",course.length,course.corners.count,course.count)
        } catch {
            circuit = nil
            status = String(describing:error)
        }
    }

    func adjust(_ change: (inout TrackDocument.Layout) -> Void) {
        undo.append(document)
        if undo.count > 80 { undo.removeFirst() }
        redo.removeAll()
        change(&document.layouts[layout])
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
        let selected = (0..<turn).filter { plan.turns[$0].name != plan.turns[$0+1].name }.count
        DispatchQueue.global(qos:.userInitiated).async {
            // Rebuild on the worker from a Sendable value, never move live
            // renderer or simulation objects between actors.
            let track: Circuit
            do { track = try snapshot.compile(layout:id) }
            catch {
                DispatchQueue.main.async {
                    self.status = String(describing:error)
                    self.busy = false
                }
                return
            }
            let index = min(selected,track.corners.count-1)
            let course = Course(track:track,.electric,versus:.electric,previewOnly:true)
            let image = preview(course,turn:index)
            let summary = simulate ? Trial(course.lap).summary : "Driver view · 8 m before apex"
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
        let course = Course(track:track,.electric,versus:.electric)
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
        if let r = draft.plan.ribbon {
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

    private var editor: some View {
        let selected = draft.plan.turns[draft.turn]
        return VStack(spacing:16) {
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
            Text(draft.status).monospacedDigit().frame(maxWidth:.infinity,alignment:.leading)
        }.padding(22).background(Color.paddockGreen.gradient).disabled(draft.busy)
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

    // Fixed Dock 12 acceptance fixture. Never writes back to its input.
    @MainActor private static func review(_ draft: Draft, at output: URL) throws {
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        func save(_ image: CGImage, _ name: String) throws -> Data {
            let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
            try data.write(to:output.appendingPathComponent(name+".png"))
            return data
        }
        func inspect(_ track: Circuit,_ name: String) throws -> (Data,Trial) {
            let course = Course(track:track,.electric,versus:.electric,previewOnly:true)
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
