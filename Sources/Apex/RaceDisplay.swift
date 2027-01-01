import SwiftUI
import RacingCore

enum SpeedDisplay: String, CaseIterable {
    case metric = "km/h", imperial = "mph"
    static let key = "apex.speedUnits"
    static var current: Self { UserDefaults.standard.string(forKey:key).flatMap(Self.init(rawValue:)) ?? .metric }
    var factor: Float { self == .metric ? 3.6 : 3600/1609.344 }
    func reading(_ mps: Float) -> Int { Int((mps*factor).rounded()) }
    func label(_ mps: Float) -> String { "\(reading(mps)) "+rawValue }
}

extension Camera {
    static let driving: [Camera] = [.chase,.driver]
    var roadView: Camera { self == .driver ? .driver : .chase }
}

extension EventTrack {
    static func publicLabel(_ key: String) -> String {
        switch key {
        case "Drift City · Onboard study": "Elizabeth South"
        case "P1 Hindmarsh": "Hindmarsh"
        case "Auscarts Port Melbourne": "Port Melbourne"
        case "OZ EKARTS · Holden Hill · Indoor": "Holden Hill"
        case "Kingston · Indoor Sprint": "Kingston"
        case "Bayswater · Custom anticlockwise": "Bayswater"
        case "Oxley · May 2026 · Custom clockwise": "Oxley"
        case "Power Kart Raceway · Canberra": "Canberra"
        case "Nuriootpa · Robinson Park": "Nuriootpa"
        default: key
        }
    }
    var venueTitle: String { Self.publicLabel(name).components(separatedBy:" · ")[0] }
    var consumerTitle: String { routeCount == 1 ? venueTitle : Self.publicLabel(name) }
}

struct SpeedReadout: View {
    let speed: Float
    let size: CGFloat
    var reverse = false
    @AppStorage(SpeedDisplay.key) private var units = SpeedDisplay.metric
    var body: some View {
        HStack(alignment:.lastTextBaseline,spacing:6) {
            Text(String(units.reading(speed)))
                .font(.raceTiming(size))
                .frame(width:size*2.15,alignment:.trailing)
            Text(units.rawValue.uppercased()).tracking(0.6)
                .font(.raceHeading(max(10,size*0.28)))
                .foregroundStyle(Color.acid).frame(width:42,alignment:.leading)
                .overlay(alignment:.leading) {
                    if reverse { Text("R").font(.raceHeading(size*0.42)).foregroundStyle(Color.orange).offset(y:-size*0.48) }
                }
        }.foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.75)
         .accessibilityElement(children:.ignore).accessibilityLabel("Speed "+units.label(speed))
    }
}

// Focus must move on the input frame. Only the trailing accent follows it.
enum RaceMotion {
    static let focus = Animation.easeOut(duration:0.10)
    static let reveal = Animation.timingCurve(0.18,0.76,0.25,1,duration:0.16)
    static let cameraSeconds: Float = 0.56
}

struct LapRibbon: View {
    let drive: Drive
    let trial: TimeTrial
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        if let colour = trial.reward, trial.rewardLap == drive.laps, drive.elapsed >= 3.2, drive.elapsed < 5 {
            Label(colour.rawValue.capitalized+" paint unlocked",systemImage:"lock.open.fill")
                .font(.system(size:compact ? 14 : 17,weight:.bold).italic())
                .foregroundStyle(Color.racingCream).padding(.horizontal,18).padding(.vertical,6)
                .background(Color.paddockGreen,in:RacePlate())
                .opacity(min(1,Double(5-drive.elapsed)*4)).allowsHitTesting(false)
        } else if let time = drive.lastTime, drive.elapsed < 3.2 {
            let gain = trial.improvement
            let invalid = !trial.race && !drive.lastWasClean
            let accent: Color = invalid ? .racingOrange : gain != nil ? .acid : .racingCream
            let size: CGFloat = compact ? 15 : 19
            let progress = min(1,CGFloat(drive.elapsed)/0.16)
            HStack(spacing:9) {
                Text(invalid ? "INVALID" : gain == nil ? "Lap \(drive.laps) time" : "NEW PB")
                    .font(.raceHeading(size*0.70)).tracking(0.7)
                    .foregroundStyle(Color.base).padding(.horizontal,11).padding(.vertical,4)
                    .background(accent,in:RacePlate())
                Text(clockText(time)).foregroundStyle(.white)
                if let gain {
                    Text(String(format:"−%.3f",Double(gain)/1000)).foregroundStyle(accent)
                }
            }.font(.raceTiming(size))
                .lineLimit(1).minimumScaleFactor(0.72)
                .padding(.leading,5).padding(.trailing,15).padding(.vertical,5)
                .background(Color.black.opacity(0.86),in:RacePlate())
                .offset(y:still ? 0 : -5*(1-progress)*(1-progress))
                .opacity(min(1,Double(3.2-drive.elapsed)*4))
                .accessibilityElement(children:.combine).allowsHitTesting(false)
        }
    }
}

struct StartLights: View {
    let lit: Int
    var handover = false
    var diameter: CGFloat = 34
    private var count: Int { handover && lit > 0 ? SprintRace.lampCount+1-lit : lit }
    var body: some View {
        HStack(spacing:diameter*0.25) {
            ForEach(0..<SprintRace.lampCount,id:\.self) { index in
                let on = index < count
                Circle().fill(RadialGradient(colors:on
                    ? [Color(red:1,green:0.42,blue:0.22),.red,Color(red:0.68,green:0.02,blue:0.01)]
                    : [Color(white:0.21),Color(white:0.085)],
                    center:.center,startRadius:0,endRadius:diameter/2))
                    .frame(width:diameter,height:diameter)
                    .overlay(Circle().strokeBorder(.white.opacity(on ? 0.42 : 0.15),lineWidth:1))
                    .shadow(color:on ? .red.opacity(0.58) : .clear,radius:4)
            }
        }.padding(.horizontal,diameter*0.58).padding(.vertical,diameter*0.26)
            .background(.black.opacity(0.92),in:RacePlate())
            .overlay(RacePlate().stroke(.white.opacity(0.23),lineWidth:1))
         .accessibilityElement(children:.ignore)
         .accessibilityLabel(lit == 0 ? "Lights out" : "\(count) of \(SprintRace.lampCount) red start lights")
    }
}

enum HomeShot: CaseIterable {
    case trial, quick, event, driver, settings

    var camera: Q {
        switch self {
        case .trial:    Q(0.74,0.38,2.42,0.52)
        case .quick:    Q(0.19,0.10,2.47,0.45)
        case .event:    Q(1.88,0.83,2.21,0.38)
        case .driver:   Q(1.10,0.16,4.70,0.85)
        case .settings: Q(2.86,0.43,2.26,0.48)
        }
    }
}

struct ShowroomMove {
    var origin: Q
    var target: HomeShot
    var began: Date
    func camera(at now: Date) -> Q {
        let t = clamp(Float(now.timeIntervalSince(began))/RaceMotion.cameraSeconds)
        return origin+(target.camera-origin)*(t*t*(3-2*t))
    }
    mutating func select(_ shot: HomeShot,at now: Date) {
        origin = camera(at:now)
        target = shot
        began = now
    }
}

struct HomeShowroom: View {
    let scene: Scene
    let shot: HomeShot
    let preview: Bool
    let frozen: Bool
    #if os(iOS) || os(tvOS)
    let renderer: MetalRenderer
    #endif
    @Environment(\.scenePhase) private var phase
    @State private var move: ShowroomMove?
    @State private var opened = Date()
    var body: some View {
        let still = preview || frozen || phase != .active
        TimelineView(.animation(minimumInterval:1.0/30,paused:still)) { tick in
            let camera = still ? shot.camera : move?.camera(at:tick.date) ?? shot.camera
            let t = Float(tick.date.timeIntervalSince(opened))
            let drift = Q(0.105*sin(t*0.38),0.032*sin(t*0.47),0.055*sin(t*0.29),0)
            #if os(iOS) || os(tvOS)
            StudioDisplay(scene:framed(still ? camera : camera+drift),prepared:renderer)
            #else
            CameraView(scene:scene.circuitPreview ? scene : framed(still ? camera : camera+drift),preview:preview)
            #endif
        }.onChange(of:shot) { old,new in
            let now = Date()
            var next = move ?? ShowroomMove(origin:old.camera,target:old,began:now)
            next.select(new,at:now)
            move = still ? nil : next
        }
    }
    private func framed(_ camera: Q) -> Scene {
        var result = scene
        result.showroomShot = camera
        return result
    }
}

/// Exhibition replay. Sample the same timed racing line as the lap guide so
/// corner speeds, wheel rotation and steering agree without running a race.
struct HomeRace: View {
    let scene: Scene
    let preview, frozen: Bool
    var traffic: TrialTraffic? = nil
    #if os(iOS) || os(tvOS)
    let renderer: MetalRenderer
    #endif
    @Environment(\.scenePhase) private var phase
    @State private var opened = Date()

    var body: some View {
        let still = preview || frozen || phase != .active
        TimelineView(.animation(minimumInterval:1.0/30,paused:still)) { tick in
            let elapsed = still ? 0 : max(0,tick.date.timeIntervalSince(opened))
            let race = Self.replay(scene,seconds:elapsed,traffic:traffic)
            #if os(iOS) || os(tvOS)
            StudioDisplay(scene:race,prepared:renderer)
            #else
            CameraView(scene:race,preview:preview)
            #endif
        }
    }

    static func replay(_ source: Scene, seconds: Double, traffic: TrialTraffic? = nil) -> Scene {
        var scene = source
        let lap = scene.course.lap
        let time = Float((seconds*0.52).truncatingRemainder(dividingBy:Double(lap.duration)))
        scene.showroom = false
        scene.showroomVehicle = nil
        scene.pose = lap.pose(time:time)
        scene.motion = lap.motion(at:scene.pose.station)
        scene.motion.roadAngle = scene.pose.input.steering*0.46
        scene.weatherTime = Float(seconds)
        scene.lapElapsed = time
        let field: [(Int,Int,Float)] = [(8,0x14ccea,0.51),(16,0xff6827,-0.43),(31,0xbd76ff,-1.02),(42,0xffcf23,1.19)]
        scene.racers = field.prefix(traffic?.opponents ?? 3).map { number,paint,gap in
            let pose = lap.pose(time:time+gap)
            return RaceEntry(number:number,name:"",paint:paint,pace:1,lane:0,
                             distance:pose.station,speed:pose.speed,pose:pose)
        }
        scene.broadcastTime = seconds
        return scene
    }
}

/// Unit sizes come from the available panel, including desktop window resizing.
struct EventSchedule: View {
    let meeting: RaceMeeting
    let format: RaceFormat
    let size: CGFloat
    var body: some View {
        VStack(alignment:.leading,spacing:size*0.35) {
            HStack {
                Image(systemName:"flag.checkered")
                Text("RACE ORDER").tracking(1)
                Spacer()
                Text(meeting.preset?.rawValue.uppercased() ?? "")
            }.font(.raceHeading(size)).foregroundStyle(Color.racingCream)
            ForEach(meeting.rounds.indices,id:\.self) { i in
                let round = meeting.rounds[i]
                let first = i == meeting.index
                HStack(spacing:size*0.55) {
                    Text(String(format:"%02d",i+1)).monospacedDigit()
                        .foregroundStyle(first ? Color.paddockGreen : Color.racingOrange)
                    Text(round.title).font(.raceHeading(size))
                    Spacer(minLength:2)
                    Text(round.kind == .qualifying ? "\(meeting.qualifyingLaps) laps" : format.label)
                    if round.kind == .final && meeting.customRules?.finale == .double { Text("2×").bold() }
                }.font(.system(size:size,weight:.semibold))
                    .padding(.horizontal,size).frame(height:size*2)
                    .foregroundStyle(first ? Color.paddockGreen : Color.racingCream)
                    .background(first ? Color.racingCream : Color.paddockGreen,in:RacePlate())
            }
        }.lineLimit(1).minimumScaleFactor(0.72)
    }
}

struct EventTable: View {
    let report: RaceMeeting.Report
    let size: CGFloat
    let name: (Int) -> String
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(alignment:.leading,spacing:size*0.24) {
            HStack {
                if let winner = report.winner {
                    Image(systemName:"trophy.fill").foregroundStyle(Color.racingOrange)
                    Text("Winner  "+name(winner))
                } else {
                    Text(report.qualifying ? "Starting grid" : report.nextTitle == nil ? "No classified finishers" : "Event standings")
                }
                Spacer(minLength:3)
                if !report.qualifying && report.nextTitle != nil {
                    Text("NEXT GRID").font(.system(size:size*0.73,weight:.bold)).foregroundStyle(Color.ice)
                }
            }.font(.raceHeading(size*1.17)).padding(.horizontal,size*0.5)
            ForEach(report.rows,id:\.number) { row in
                let player = row.number == 27
                HStack(spacing:size*0.45) {
                    Text("P\(row.rank)").font(.raceHeading(size))
                    Text(name(row.number)).frame(maxWidth:.infinity,alignment:.leading)
                    if report.qualifying {
                        Text(row.time.map(clockText) ?? "No time")
                    } else {
                        Text(row.finish == nil ? "DNF" : "+\(row.earned)").font(.system(size:size*0.8,weight:.bold))
                            .foregroundStyle(player ? Color.paddockGreen : Color.ice)
                        Text("\(row.total) pts").bold().contentTransition(.numericText())
                            .animation(still ? nil : RaceMotion.reveal,value:row.total)
                            .frame(minWidth:size*3.7,alignment:.trailing)
                        if let next = row.next { Text("→ P\(next)") }
                    }
                }.padding(.horizontal,size*0.85).frame(height:size*1.85)
                    .foregroundStyle(player ? Color.paddockGreen : Color.racingCream)
                    .background(player ? Color.racingCream : Color.black.opacity(0.55),in:RacePlate())
                    .accessibilityElement(children:.combine)
            }
        }.font(.system(size:size,weight:.semibold).monospacedDigit())
            .foregroundStyle(Color.racingCream).lineLimit(1).minimumScaleFactor(0.69)
    }
}

// A snapshot for both the live compact panel and the full classification.
// While competitors cross the line, keep pending rows visibly provisional.
struct RaceOrder {
    struct Row {
        let number: Int, name: String, distance: Float, finish: Float?, retired: Bool, gridSlot: Int
        var pending: Bool { finish == nil && !retired }
    }
    let rows: [Row]
    let viewerNumber: Int
    let length: Float
    var expired = false
    var provisional: Bool { !expired && rows.contains(where: \.pending) }
    static func screenTitle(qualifying: Bool) -> String {
        qualifying ? "Qualifying results" : "Race results"
    }

    // Never award a win from a provisional running order or a retirement.
    func headline(qualifying: Bool, event: Bool, pending: Bool, eligible: Bool = true) -> (place:String,status:String,won:Bool) {
        let driver = rows.first { $0.number == viewerNumber }
        let place = qualifying ? "Q" : driver?.retired == true ? "DNF" : viewerRank.map { "P\($0)" } ?? "—"
        let won = eligible && !pending && place == "P1" && driver?.finish != nil
        return (place,pending ? "Provisional" : won ? "Race winner" : event ? "Classified" : "Final results",won)
    }

    var viewerRank: Int? { rows.firstIndex { $0.number == viewerNumber }.map { $0+1 } }

    init(race: SprintRace, drive: Drive) {
        viewerNumber = 27
        expired = race.playerFinish.map { race.time-$0 >= 25 } ?? false
        length = race.lap.track.length
        let distance = Float(drive.laps)*length + (race.playerFinish == nil ? drive.distanceRun : 0)
        rows = Self.sorted(Self.local(race,distance:distance,retired:drive.retired),started:race.time > 0)
    }

    static func local(_ race: SprintRace,distance: Float,retired: Bool,duel: Bool = false) -> [Row] {
        let primary = Row(number:27,name:duel ? "Player 1" : "You",distance:distance,finish:race.playerFinish,
                          retired:retired,gridSlot:duel ? 0 : (race.startingOrder.firstIndex(of:27) ?? race.entrants.count))
        return race.entrants.map { car in
            Row(number:car.number,name:car.name,distance:car.distance,finish:car.finish,
                retired:car.dynamics?.retired == true,gridSlot:race.startingOrder.firstIndex(of:car.number) ?? 0)
        } + [primary]
    }

    static func sorted(_ entries: [Row],started: Bool) -> [Row] {
        entries.sorted { a,b in
            if !started { return a.gridSlot < b.gridSlot }
            if a.retired != b.retired { return b.retired }
            return SprintRace.ahead(distance:a.distance,finish:a.finish,of:b.distance,finish:b.finish)
        }
    }

    func laps(_ row: Row) -> Int {
        let progress = max(0,row.distance/length)
        return Int(row.finish == nil ? floor(progress) : progress.rounded())
    }

    func gap(_ row: Row) -> String {
        guard let leader = rows.first, let winningTime = leader.finish,
              let finish = row.finish, !row.retired else { return "—" }
        if row.number == leader.number { return "Leader" }
        let deficit = laps(leader)-laps(row)
        if deficit > 0 { return "+\(deficit) " + (deficit == 1 ? "lap" : "laps") }
        guard deficit == 0 else { return "—" }
        // Difference between displayed times, even beside a rounding boundary.
        let ms = max(0,(finish*1000).rounded()-(winningTime*1000).rounded())
        return String(format:"+%.3f",Double(ms)/1000)
    }
}

struct RaceResultsTable: View {
    let order: RaceOrder
    let closed: Bool
    let type: CGFloat
    private var narrow: Bool { type < 16 }
    private var compact: Bool { type <= 16 }
    private var inset: CGFloat { narrow ? 7 : compact ? 14 : 20 }
    private func columns(_ rank: String,_ name: String,_ laps: String,_ time: String,_ gap: String) -> some View {
        HStack(spacing:narrow ? 4 : compact ? 10 : 16) {
            Text(rank).frame(width:narrow ? 26 : compact ? 42 : 55,alignment:.leading)
            Text(name).frame(maxWidth:.infinity,alignment:.leading)
            Text(laps).frame(width:narrow ? 28 : compact ? 46 : 62,alignment:.trailing)
            Text(time).frame(width:narrow ? 67 : compact ? 110 : 137,alignment:.trailing)
            Text(gap).frame(width:narrow ? 54 : compact ? 88 : 110,alignment:.trailing)
        }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.82)
            .padding(.horizontal,inset)
    }

    var body: some View {
        let dense = order.rows.count > 4
        return VStack(spacing:0) {
            columns("POS","DRIVER","LAPS","TIME","GAP")
                .font(.system(size:narrow ? 10 : type*0.8,weight:.bold))
                .foregroundStyle(Color.muted).frame(height:narrow ? 24 : compact ? 36 : 44)
            ForEach(Array(order.rows.enumerated()),id:\.element.number) { index,row in
                let mine = row.number == order.viewerNumber
                let time = row.retired || (row.pending && closed) ? "DNF" : row.finish.map(clockText) ?? "On track"
                columns("P\(index+1)",row.name,String(order.laps(row)),time,order.gap(row))
                    .font(.system(size:type,weight:mine ? .bold : .semibold))
                    .foregroundStyle(mine ? Color.paddockGreen : Color.racingCream)
                    .frame(height:narrow ? 28 : dense ? (compact ? 34 : type*2.25) : (compact ? 47 : type*2.95))
                    .background(mine ? Color.racingCream : Color.paddockGreen.opacity(index.isMultiple(of:2) ? 0.69 : 0.42),in:RacePlate())
                    .padding(.bottom,3)
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel("Position \(index+1), \(row.name), \(order.laps(row)) laps, \(time), \(order.gap(row))")
            }
        }.background(Color.black.opacity(0.65))
    }

}

enum SettingsCategory: String, CaseIterable {
    case controls = "Controls", audio = "Audio", assists = "Assists", display = "Display"
    var icon: String {
        switch self {
        case .controls: "gamecontroller.fill"
        case .audio: "speaker.wave.2.fill"
        case .assists: "steeringwheel"
        case .display: "display"
        }
    }
}

struct QuickRaceSummary: View {
    let order: RaceOrder
    let size: CGFloat
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Text(order.headline(qualifying:false,event:false,pending:order.provisional).status)
                .font(.raceHeading(size*1.3)).foregroundStyle(Color.racingCream)
            RaceResultsTable(order:order,closed:!order.provisional,type:size)
        }
    }
}

/// Use the same position, venue and classification hierarchy at every width.
struct ClassificationHeading<Detail: View>: View {
    let order: RaceOrder
    let qualifying, event, pending, eligible: Bool
    let caption, venue: String
    let size: CGFloat
    @ViewBuilder let detail: () -> Detail
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let (place,title,won) = order.headline(qualifying:qualifying,event:event,pending:pending,eligible:eligible)
        let type = max(11,size*0.46)
        let retired = place == "DNF"
        return HStack(spacing:size*0.55) {
            Text(place).font(.system(size:size*2,weight:.black).italic())
                .foregroundStyle(Color.racingCream).padding(.trailing,6)
                .accessibilityLabel(qualifying ? "Qualifying" : retired ? "Did not finish" : "Position \(order.viewerRank ?? 0)")
            VStack(alignment:.leading,spacing:4) {
                Text(caption.uppercased())
                    .font(.system(size:max(10,size*0.4),weight:.bold)).tracking(1.2).foregroundStyle(Color.muted)
                Text(venue).font(.system(size:size,weight:.heavy).italic())
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            Spacer(minLength:4)
            VStack(alignment:.trailing,spacing:5) {
                Label(title.uppercased(),systemImage:pending ? "stopwatch" : won ? "trophy.fill" : "flag.checkered")
                    .font(.system(size:type,weight:.black).italic()).tracking(0.6)
                    .padding(.horizontal,type).padding(.vertical,type*0.48)
                    .foregroundStyle(won ? Color.base : Color.racingCream)
                    .background(won ? Color.acid : Color.paddockGreen,in:RacePlate())
                    .animation(still ? nil : RaceMotion.reveal,value:pending)
                detail()
            }
        }.lineLimit(1).foregroundStyle(Color.racingCream)
    }
}

/// A single read-only report for touch and remote intermissions. The event
/// table is the authority for points and grids, even after a reverse grid.
struct SoloClassification: View {
    let run: SoloRun
    let quick: RaceOrder?
    let meeting: RaceMeeting?
    let result: RaceMeeting?
    let size: CGFloat

    var body: some View {
        if let field = run.field {
            let order = quick ?? RaceOrder(race:field,drive:run.drive)
            let qualifying = meeting?.qualifying == true
            let pending = meeting == nil ? order.provisional : result == nil
            VStack(alignment:.leading,spacing:size*0.55) {
                ClassificationHeading(order:order,qualifying:qualifying,event:meeting != nil,
                    pending:pending,eligible:true,
                    caption:meeting.map { $0.rounds[$0.index].title } ?? "Quick Race",
                    venue:EventTrack.publicLabel(run.course.lap.track.name),size:size*1.28) {
                    if qualifying {
                        Text(run.drive.best.map(clockText) ?? "No time").font(.raceTiming(size))
                    } else if let finish = order.rows.first(where:{ $0.number == order.viewerNumber })?.finish {
                        Text(clockText(finish)).font(.raceTiming(size))
                    }
                }
                if let report = result?.report {
                    EventTable(report:report,size:size) { id in
                        order.rows.first { $0.number == id }?.name ?? "You"
                    }
                }
                if !qualifying {
                    RaceResultsTable(order:order,closed:!pending,type:size)
                }
            }
        }
    }
}

// The action column and lap navigator own separate focus. Late finishers
// update classification without changing the lap the driver is reading.
struct RaceLapReader: View {
    let trial: TimeTrial
    let index: Int
    let type: CGFloat
    let inset: CGFloat
    let buttonSize: CGFloat
    let move: (Int) -> Void
    private var compact: Bool { type <= 16 }

    private func stepButton(_ step: Int) -> some View {
        Button { move(step) } label: {
            Image(systemName:step < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:16,weight:.bold)).frame(width:buttonSize,height:buttonSize)
                .background(Color.white.opacity(0.12))
        }.buttonStyle(.plain).accessibilityLabel(step < 0 ? "Previous lap" : "Next lap")
    }

    var body: some View {
        let laps = trial.raceLaps
        let best = laps.filter(\.clean).min { $0.timing.time < $1.timing.time }
        return VStack(alignment:.leading,spacing:type < 16 ? 3 : compact ? 9 : 13) {
            if laps.indices.contains(index) {
                let lap = laps[index]
                let difference = best.map { (lap.timing.time*1000).rounded()-($0.timing.time*1000).rounded() }
                let fastest = lap.clean && difference == 0
                let bestLabel = trial.recordLap == lap.number ? "New PB" : best?.number == lap.number ? "Best lap" : "Joint best"
                let time = Text(clockText(lap.timing.time)).font(.raceTiming(min(40,type*1.92)))
                let status = Text(!lap.clean ? "Invalid" : fastest ? bestLabel : "Clean")
                    .foregroundStyle(!lap.clean ? Color.orange : fastest ? Color.acid : Color.ice)
                    .font(.system(size:type,weight:.bold))
                HStack(spacing:8) {
                    Text("Lap \(lap.number) / \(laps.count)").font(.system(size:type,weight:.bold))
                    Spacer()
                    if type < 16 {
                        time
                        status
                        Spacer()
                    }
                    if laps.count > 1 {
                        stepButton(-1)
                        stepButton(1)
                    }
                }
                if type >= 16 {
                    HStack(alignment:.firstTextBaseline) {
                        time
                        Spacer()
                        status
                    }
                }
                HStack(spacing:6) {
                    ForEach(0..<3,id:\.self) { i in
                        let fault = lap.affected.contains(i)
                        VStack(alignment:.leading,spacing:3) {
                            Text("S\(i+1)"+(fault ? " ×" : "")).font(.system(size:max(13,type*0.8),weight:.bold))
                                .foregroundStyle(fault ? Color.orange : Color.muted)
                            Text(lap.timing.valid ? String(format:"%.3f",lap.timing.sectors[i]) : "—")
                                .font(.system(size:type,weight:.semibold))
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }.padding(.vertical,7).overlay(alignment:.top) { Divider() }
                if let best {
                    HStack {
                        Text("Best   L\(best.number)    "+clockText(best.timing.time))
                        Spacer()
                        if lap.clean, let difference, difference > 0 {
                            PersonalDeltaReadout(seconds:difference/1000)
                        }
                    }
                } else {
                    Text("No clean lap recorded")
                }
            } else {
                Label("No completed lap",systemImage:"stopwatch")
            }
        }.font(.system(size:type*0.88,weight:.medium)).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.8).padding(inset)
            .frame(maxWidth:.infinity,alignment:.leading).background(Color.base.opacity(0.94))
    }
}

struct SoloLapReader: View {
    let trial: TimeTrial
    @Binding var selection: Int?
    let size: CGFloat
    var body: some View {
        let count = trial.raceLaps.count
        let index = selection ?? max(0,count-1)
        RaceLapReader(trial:trial,index:index,type:size,inset:8,buttonSize:max(44,size*2.4)) {
            selection = LapSelection.moving(index,by:$0,count:count)
        }
    }
}
