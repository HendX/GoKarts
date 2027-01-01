import Foundation

/// Host-independent actions. All routes use the same SoloRun as the Apple local game.
final class Weekend {
    enum Page: Equatable { case home, venues, garage, setup, rules, settings, section(SettingsCategory), driving, pause, results, standings }
    enum Mode: String, CaseIterable { case trial = "Time Trial", quick = "Quick Race", event = "Race Event" }
    enum Action { case up, down, left, right, confirm, back, camera, restart }
    enum Item: String {
        case garage = "Garage", kit, body, helmet, suit, equip, number, details = "Customise", discard = "Discard"
        case trial = "Time Trial", quick = "Quick Race", event = "Race Event", settings = "Settings"
        case preset, rules, qualifier, second, scoring, finale
        case circuit = "Circuit", start = "Start", grid, length, format, ai, traffic = "Traffic"
        case controls, display, steering = "Steering", audio, kart = "Kart", opponents = "Opponents", cues = "Race cues", menu = "Menu"
        case camera = "Camera", volume = "Master", hud = "HUD", units = "Speed", back = "Back"
        case continueEvent = "Resume event"
        case again = "Race again", configure = "Race setup"
        case resume = "Resume", restart = "Restart", home = "Main menu", points = "Standings", next = "Next heat"
    }
    // Keep controller muscle memory intact when changing platforms. The
    // adapter maps actions to its widgets, never to fixed row numbers.
    private static let finishItems: [(action:EventMenuAction,item:Item)] = EventMenuAction.quickFinish.map { action in
        switch action {
        case .restart: return (action,.again)
        case .garage: return (action,.configure)
        case .exit: return (action,.home)
        default: preconditionFailure("Unmapped Quick Race action: \(action)")
        }
    }
    private static let garageItems = GarageField.overview(field:garageItem,details:Item.details,discard:Item.discard)
    private static let pauseItems: [Item] = EventMenuAction.pauseRows.map { action in
        switch action {
        case .resume: return .resume
        case .settings: return .settings
        case .restart: return .restart
        case .exit: return .home
        default: preconditionFailure("Unmapped pause action: \(action)")
        }
    }
    private static func item(_ field:RaceSetupField) -> Item {
        switch field {
        case .preset: return .preset
        case .rules: return .rules
        case .format: return .format
        case .length: return .length
        case .skill: return .ai
        case .grid: return .grid
        }
    }
    private static func option(_ field:RaceMeeting.Rules.Field) -> Item {
        switch field {
        case .qualifier: return .qualifier
        case .second: return .second
        case .scoring: return .scoring
        case .finale: return .finale
        }
    }
    func ruleField(_ item:Item) -> RaceMeeting.Rules.Field? {
        RaceMeeting.Rules.Field.allCases.first { Self.option($0) == item }
    }
    private static func garageItem(_ field: GarageField) -> Item {
        switch field {
        case .kit: return .kit
        case .body: return .body
        case .helmet: return .helmet
        case .suit: return .suit
        case .number: return .number
        case .equip: return .equip
        }
    }
    // Only expose sections with working backends. The portable renderer
    // does not yet draw a racing line or provide the lean assist.
    private static let sections: [(category:SettingsCategory,item:Item)] = SettingsCategory.allCases.compactMap {
        switch $0 {
        case .controls: return ($0,.controls)
        case .audio: return ($0,.audio)
        case .display: return ($0,.display)
        case .assists: return nil
        }
    }
    private var inSettings: Bool {
        if case .section = page { return true }
        return page == .settings
    }
    func title(_ item:Item) -> String {
        if page == .results, let row = Self.finishItems.first(where:{ $0.item == item }) { return row.action.quickTitle }
        if let section = Self.sections.first(where:{ $0.item == item }) { return section.category.rawValue }
        if let field = GarageField.allCases.first(where:{ Self.garageItem($0) == item }) { return field.rawValue }
        if let field = ruleField(item) { return field.rawValue }
        if page == .standings, let row = standingsItems.first(where:{ $0.item == item }) {
            return row.action.title(in:beforeRound)
        }
        if item == .points && run.qualifying { return "Starting grid" }
        if item == .back && page == .rules { return "Done" }
        if item == .start { return RaceSetupField.launchTitle(mode.rawValue) }
        return RaceSetupField.allCases.first { Self.item($0) == item }?.rawValue ?? item.rawValue
    }
    private(set) var course = Course()
    var browser = VenueMenu([],layout:"")
    var layout = Venue.hindmarsh.rawValue
    var venue: VenueEntry? { browser.entries.first { $0.layouts.contains(layout) } }
    var venueName: String { venue?.title ?? "Hindmarsh" }
    var kits = [[String]]()
    var equipped = [0,0,0], draft = [0,0,0]
    struct Combination: Equatable {
        let parts: [Int]
        var tints = [String:String]()
    }
    // Only offer parts represented by the installed wardrobe. The mesh stream
    // stays indexed in bake order even when the editor changes display order.
    static let styles: [Int:Item] = [1:.body,14:.helmet,19:.suit]
    var paint: PaintCatalogue? {
        didSet {
            let ids = paint?.regions.compactMap { Int($0.id) } ?? []
            editorPages = GarageParts.available(Set(ids).union(Self.styles.keys))
            editorPage = 0
            editorRow = 0
        }
    }
    private(set) var editorPages: [(String,[Int])] = []
    private(set) var editorPage = 0
    private(set) var editorRow = 0
    // Keep the selected surface in view. Manual orbit remains available.
    private var inspectionAngle: Float? {
        guard editing else { return nil }
        if editorParts.contains(13) { return -1.25 }
        if editorPart == 12 { return .pi/2 }
        return nil
    }
    var editorParts: [Int] { editorPages[editorPage].1 }
    var editorPart: Int? { editorParts.indices.contains(editorRow-1) ? editorParts[editorRow-1] : nil }
    func channelForPart(_ id:Int) -> PaintCatalogue.Region? {
        paint?.regions.first { $0.id == String(id) }
    }
    private func cycleStyle(_ item:Item,by step:Int) {
        let part = item == .body ? 0 : item == .helmet ? 2 : 1
        draft[part] = (draft[part]+kits.count+step)%kits.count
        if item == .helmet { cockpit = false }
    }
    private var kitStart: Combination?
    var editing = false
    var exitChoice: GarageExit?
    private(set) var tints = [String:String]()
    private(set) var savedTints = [String:String]()
    var displayedTints: [String:String] { page == .garage ? tints : savedTints }

    func tint(_ channel:PaintCatalogue.Region) -> String {
        tints[channel.id] ?? channel.defaults[draft[channel.part]]
    }
    private func requestExit() {
        if garageDirty { exitChoice = .keep }
        else { discardDraft() }
    }
    private func editColour(_ action:Action, _ palette:PaintCatalogue) {
        let previousAngle = inspectionAngle
        switch action {
        case .back: editing = false
        case .up,.down:
            editorRow = MenuFocus.move(editorRow,by:action == .up ? -1:1,count:editorParts.count+2)
        case .left,.right,.confirm:
            let step = action == .left ? -1:1
            if editorRow == 0 {
                editorPage = MenuFocus.move(editorPage,by:step,count:editorPages.count)
                break
            }
            guard let id = editorPart else {
                if action == .confirm { editing = false }
                break
            }
            if let style = Self.styles[id] {
                cycleStyle(style,by:step)
                break
            }
            guard let channel = channelForPart(id) else { return }
            let options = channel.palette?.names ?? palette.colours
            guard let i = options.firstIndex(of:tint(channel)) else { return }
            let next = options[(i+options.count+(action == .left ? -1:1))%options.count]
            tints[channel.id] = next == channel.defaults[draft[channel.part]] ? nil : next
        default: return
        }
        if let target = inspectionAngle, target != previousAngle { angle = target }
        cockpit = editing && editorPart.flatMap(channelForPart)?.cockpit == true
        mixer.trigger(action == .back ? .back : .browse)
    }
    var garageDirty: Bool { draft != equipped || draftNumber != equippedNumber || tints != savedTints }
    private func discardDraft() {
        tints = savedTints
        draft = equipped
        draftNumber = equippedNumber
        kitStart = nil
        returnHome(to:.garage)
    }
    var displayedKit:[Int] { page == .garage ? draft : equipped }
    var draftNumber = 27, equippedNumber = 27
    var displayedNumber:Int { page == .garage ? draftNumber : equippedNumber }
    var angle:Float = 2.3
    var cockpit = false
    func configure(_ entries:[VenueEntry],_ catalogue:[[String]]) {
        kits = catalogue
        if let n = storage?.integer(forKey:"garage.number"), (1...99).contains(n) { equippedNumber = n }
        if let names = storage?.stringArray(forKey:"garage.parts.v1"), names.count == 3 {
            equipped = names.map { name in kits.firstIndex { $0[0] == name } ?? 0 }
        }
        if let paint, let values = storage?.dictionary(forKey:"garage.paint.v1") as? [String:String] {
            for channel in paint.regions {
                if let value = values[channel.id], (channel.palette?.names ?? paint.colours).contains(value) {
                    savedTints[channel.id] = value
                }
            }
        }
        let last = storage?.string(forKey:"garage.layout.v1") ?? layout
        browser = VenueMenu(entries,layout:last)
        if let selected = browser.layout { select(selected) }
        refreshCheckpoint()
    }
    // Keep one speculative course. Do not touch saves, race state or
    // the GPU scene for every card crossed while holding a direction.
    private var previewRoute: (id:String, course:Course)?
    private var pendingRoute: String?
    private var dwell: Float = 0
    private var editingCircuit = false
    var sceneID: String { previewRoute?.id ?? layout }
    var sceneCourse: Course { previewRoute?.course ?? course }

    private func updatePreview(_ seconds:Float) {
        guard let id = browser.layout else { return }
        if pendingRoute != id { pendingRoute = id; dwell = 0 }
        guard id != sceneID else { return }
        dwell += min(0.1,max(0,seconds))
        guard dwell >= 0.16 else { return }
        if id == layout { previewRoute = nil }
        else if let track = Routes.circuit(id) { previewRoute = (id,Course(track)) }
        previewSeconds = 0
    }

    private func select(_ id:String) {
        guard id != layout else { return }
        if let previewRoute, previewRoute.id == id { course = previewRoute.course }
        else if let track = Routes.circuit(id) { course = Course(track) }
        else { return }
        layout = id
        previewSeconds = 0
        run = SoloRun(course:course,racing:true,laps:3,difficulty:.club,storage:nil)
        storage?.set(id,forKey:"garage.layout.v1")
    }
    private func browse(_ action:Action) {
        let command:VenueMenu.Action
        switch action {
        case .up: command = .move(0,-1)
        case .down: command = .move(0,1)
        case .left: command = .move(-1,0)
        case .right: command = .move(1,0)
        case .back: command = .back
        case .confirm: command = .confirm
        default: return
        }
        mixer.trigger(action == .back ? .back : action == .confirm ? .confirm : .browse)
        switch browser.send(command) {
        case .exit:
            browser.restore(layout:layout)
            if editingCircuit { show(.setup) } else { home() }
        case .select(let id):
            select(id)
            let landing = SetupFocus.landing(editing:editingCircuit)
            show(.setup)
            focus = items.firstIndex(of:landing == .launch ? .start : .circuit) ?? 0
        case .stay: break
        }
    }
    private(set) var page = Page.home
    var focus = 0
    var mode = Mode.trial
    var grid = 0, difficulty = 0, traffic = 0, length = 3
    private(set) var response = StickResponse.low
    var timed = false, chase = false, hud = true, mph = false, volume = 8
    var preset = RaceMeeting.Preset.initial
    var rules = RaceMeeting.Rules()
    var plan: RaceMeeting { .make(preset,rules:rules,opponents:QuickGrid.allCases[grid].opponents) }
    var meeting: RaceMeeting?
    // Classifying advances the meeting and awards points. Retry must begin
    // with the original grid and totals, even after the final or qualifying.
    private var beforeRound: RaceMeeting?
    private var standingsItems: [(action:EventMenuAction,item:Item)] {
        EventMenuAction.finishRows(quick:false,hasNext:meeting?.complete == false).map { action in
            switch action {
            case .nextRound: return (action,.next)
            case .restart: return (action,.restart)
            case .exit: return (action,.home)
            default: preconditionFailure("Unmapped event action: \(action)")
            }
        }
    }
    struct Resume {
        let save: LocalMeetingSave
        let event: RaceMeeting
        let gridIndex: Int
        let skillIndex: Int
    }
    private(set) var checkpoint: Resume?
    private(set) var saveFailed = false

    private func refreshCheckpoint() {
        checkpoint = nil
        guard let storage, let save = LocalMeetingSave.load(from:storage),
              !save.night,
              browser.entries.contains(where:{ $0.layouts.contains(save.circuit) }),
              let track = CircuitID.all.first(where:{ $0.name == save.circuit }),
              let event = save.rebuild(for:track),
              let grid = QuickGrid.allCases.firstIndex(where:{ $0.opponents == event.drivers.count-1 }),
              let skill = RaceDifficulty.allCases.firstIndex(of:save.difficulty) else { return }
        checkpoint = Resume(save:save,event:event,gridIndex:grid,skillIndex:skill)
    }

    private func classify(_ scored:RaceMeeting,after previous:RaceMeeting) {
        meeting = scored
        pending = false
        if scored.report?.qualifying == true { show(.standings) }
        saveFailed = false
        guard let storage, let track = CircuitID.all.first(where:{ $0.name == layout }) else { return }
        do {
            _ = try LocalMeetingSave.commit(scored,after:previous,track:track,
                    difficulty:RaceDifficulty.allCases[difficulty],laps:length,night:false,
                    timed:timed,storage:storage)
            refreshCheckpoint()
        } catch { saveFailed = true }
    }
    var run: SoloRun
    var pending = false
    var splits = [Float]()
    var previous = [Float]()
    struct LapReview {
        let time: Float
        let sectors: [Float]
        let invalid: Set<Int>
    }
    var history = [LapReview]()
    var reviewing = 0
    var sectorStart: Float = 0
    var mixer = EffectsMixer()
    var settingsParent = Page.home
    var previewSeconds:Float = 0
    var preview: Bool { page == .venues || page == .home || page == .setup || page == .rules || (inSettings && settingsParent == .home) }
    var cameraMode: Int32 { page == .garage ? (cockpit ? 4:3) : preview || page == .standings || page == .results ? 2 : chase ? 1 : 0 }
    var visiblePose: Pose {
        if page == .garage {
            var parked = course.lap.pose(at:0)
            parked.point = .zero
            parked.forward = V(0,1)
            parked.speed = 0
            return parked
        }
        if preview { return previewPose(0) }
        return run.field?.playerCooldown?.pose ?? run.drive.pose
    }
    func previewPose(_ offset:Float) -> Pose {
        let length = sceneCourse.lap.track.length
        return sceneCourse.lap.pose(at:(previewSeconds*8+length+offset).truncatingRemainder(dividingBy:length))
    }
    private let storage: UserDefaults?
    init(_ storage:UserDefaults? = nil) {
        self.storage = storage
        run = SoloRun(course:course,racing:true,laps:3,difficulty:.club,storage:nil)
        mixer.mix = RaceMix.load(storage)
        if let raw = storage?.string(forKey:"apex.stickResponse"), let saved = StickResponse(rawValue:raw) { response = saved }
        if let raw = storage?.string(forKey:"event.preset.v1"), let value = RaceMeeting.Preset(rawValue:raw) { preset = value }
        if let data = storage?.data(forKey:"event.rules.v1"), let draft = try? JSONDecoder().decode(RaceMeeting.Rules.self,from:data) { rules = draft }
        if let prefs = storage?.dictionary(forKey:"weekend.v1") as? [String:Int] {
            grid = min(QuickGrid.allCases.count-1,max(0,prefs["grid"] ?? 0))
            difficulty = min(RaceDifficulty.allCases.count-1,max(0,prefs["ai"] ?? 0))
            traffic = min(TrialTraffic.allCases.count-1,max(0,prefs["traffic"] ?? 0))
            length = RaceFormat.local(timed:false,amount:prefs["length"] ?? 3).amount
            volume = min(10,max(0,prefs["volume"] ?? 8))
            timed = prefs["timed"] == 1
            chase = prefs["chase"] == 1
            hud = prefs["hud"] != 0
            mph = prefs["mph"] == 1
        }
    }
    private func save() {
        storage?.set(["grid":grid,"ai":difficulty,"traffic":traffic,"length":length,"volume":volume,
                      "timed":timed ? 1:0,"chase":chase ? 1:0,"hud":hud ? 1:0,"mph":mph ? 1:0],forKey:"weekend.v1")
        mixer.mix.save(storage)
    }
    var items: [Item] {
        switch page {
        case .home: return [.trial,.quick,.event] + (checkpoint == nil ? [] : [.continueEvent]) + [.garage,.settings]
        case .venues: return []
        case .garage: return Self.garageItems
        case .setup:
            let picker: [Item] = browser.entries.isEmpty ? [] : [.circuit]
            if mode == .trial { return picker + [.traffic,.start,.back] }
            let rows = RaceSetupField.rows(event:mode == .event ? preset : nil).map(Self.item)
            return picker + rows + [.start,.back]
        case .rules: return RaceMeeting.Rules.Field.allCases.map(Self.option) + [.back]
        case .settings: return Self.sections.map(\.item) + [.back]
        case .section(.controls): return [.steering,.back]
        case .section(.display): return [.camera,.hud,.units,.back]
        case .section(.assists): return [.back]
        case .section(.audio): return [.volume,.kart,.opponents,.cues,.menu,.back]
        case .pause: return Self.pauseItems
        case .results: return mode == .event ? [.points] : Self.finishItems.map(\.item)
        case .standings: return standingsItems.map(\.item)
        case .driving: return []
        }
    }
    var title: String {
        switch page {
        case .home: return "Race"
        case .venues: return mode.rawValue+"  /  Circuits"
        case .garage: return editing ? Item.details.rawValue : "Garage"
        case .setup: return mode.rawValue
        case .rules: return RaceSetupField.rules.rawValue
        case .settings: return "Settings"
        case .section(let category): return category.rawValue
        case .pause: return "Paused"
        case .standings: return run.qualifying ? RaceOrder.screenTitle(qualifying:true) : "Event standings"
        case .results: return RaceOrder.screenTitle(qualifying:run.qualifying)
        case .driving: return ""
        }
    }
    var timeLimit: Bool { mode != .trial && timed }
    func channel(_ item:Item) -> WritableKeyPath<RaceMix,Float>? {
        switch item {
        case .kart: return \.kart
        case .opponents: return \.opponents
        case .menu: return \.menu
        case .cues: return \.raceCues
        default: return nil
        }
    }
    func value(_ item: Item) -> String? {
        if let field = ruleField(item) {
            let values = rules.choices(field)
            return values.titles[values.selected]
        }
        if item == .preset { return preset.rawValue }
        if let key = channel(item) { return String(Int((mixer.mix[keyPath:key]*100).rounded()))+"%" }
        switch item {
        case .number: return String(draftNumber)
        case .kit: return tints.isEmpty && Set(draft).count == 1 ? kits[draft[0]][0] : "Custom"
        case .body: return kits[draft[0]][1]
        case .helmet: return kits[draft[2]][3]
        case .suit: return kits[draft[1]][4]
        case .grid: return QuickGrid.allCases[grid].label
        case .traffic: return TrialTraffic.allCases[traffic].label
        case .ai: return RaceDifficulty.allCases[difficulty].rawValue
        case .length: return RaceFormat.local(timed:timed,amount:length).label
        case .format: return RaceFormat.modeLabel(timed)
        case .volume: return "\(volume*10)%"
        case .steering: return response.rawValue
        case .camera: return chase ? "Chase" : "Driver"
        case .hud: return hud ? "On" : "Off"
        case .units: return mph ? "MPH" : "KM/H"
        default: return nil
        }
    }
    func show(_ page: Page, _ index: Int = 0) {
        if page != .venues {
            if previewRoute != nil { previewSeconds = 0 }
            previewRoute = nil
            pendingRoute = nil
            editingCircuit = false
        }
        self.page = page
        focus = index
    }
    private func returnHome(to item:Item) {
        show(.home)
        focus = items.firstIndex(of:item) ?? 0
    }
    func home() { beforeRound = nil; meeting = nil; show(.home,Mode.allCases.firstIndex(of:mode)!) }
    func suspend() { if page == .driving { show(.pause); mixer.trigger(.pause) } }
    func start() {
        let size = QuickGrid.allCases[grid]
        if mode == .event && meeting == nil { meeting = plan }
        beforeRound = meeting
        let format = RaceFormat.local(timed:timeLimit,amount:length).session(meeting)
        run = SoloRun(course:course,racing:mode != .trial,laps:format.amount,difficulty:RaceDifficulty.allCases[difficulty],
                      storage:nil,grid:meeting?.grid,timed:format.timed,quickGrid:size,traffic:TrialTraffic.allCases[traffic],qualifying:meeting?.qualifying == true)
        pending = false
        splits = []
        previous = []
        history = []
        reviewing = 0
        sectorStart = 0
        show(.driving)
        mixer.trigger(.countdown)
    }
    private func equipDraft() {
        savedTints = tints
        storage?.set(savedTints,forKey:"garage.paint.v1")
        equippedNumber = draftNumber
        storage?.set(equippedNumber,forKey:"garage.number")
        equipped = draft
        storage?.set(equipped.map { kits[$0][0] },forKey:"garage.parts.v1")
        mixer.trigger(.equip)
        returnHome(to:.garage)
    }
    func act(_ action: Action) {
        if page == .venues { browse(action); return }
        if page == .garage, let choice = exitChoice {
            switch action {
            case .up,.down:
                exitChoice = choice.moved(action == .up ? -1 : 1)
                mixer.trigger(.browse)
            case .back: exitChoice = nil
            case .confirm:
                exitChoice = nil
                switch choice {
                case .keep: break
                case .discard: discardDraft()
                case .equip: equipDraft()
                }
            default: break
            }
            return
        }
        if page == .garage && action == .camera { cockpit.toggle(); return }
        if page == .garage && editing, let paint { editColour(action,paint); return }
        if page == .driving {
            switch action {
            case .back,.confirm: suspend()
            case .camera: chase.toggle(); save()
            case .restart: start()
            default: break
            }
            return
        }
        if action == .back {
            mixer.trigger(.back)
            switch page {
            case .section(let category): show(.settings,Self.sections.firstIndex { $0.category == category } ?? 0)
            case .settings:
                if settingsParent == .home { returnHome(to:.settings) }
                else { show(.pause,Self.pauseItems.firstIndex(of:.settings) ?? 0) }
            case .pause: show(.driving)
            case .garage: requestExit()
            case .rules:
                show(.setup)
                focus = items.firstIndex(of:.rules) ?? 0
            case .setup:
                if browser.entries.isEmpty { home() }
                else {
                    browser.restore(layout:layout)
                    show(.venues)
                }
            case .results: if !pending && mode == .event { show(.standings) } else if !pending { home() }
            case .standings: home()
            default: break
            }
            return
        }
        let rows = items
        if page == .results && history.count > 1 && (action == .left || action == .right) {
            reviewing = LapSelection.moving(reviewing,by:action == .left ? -1:1,count:history.count)
            mixer.trigger(.browse)
            return
        }
        if action == .up || action == .down {
            kitStart = nil
            focus = MenuFocus.move(focus,by:action == .down ? 1 : -1,count:rows.count)
            mixer.trigger(.browse)
            return
        }
        let item = rows[focus]
        guard action == .confirm || ((action == .left || action == .right) && value(item) != nil) else { return }
        if pending && page == .results && mode == .event { return }
        let step = action == .left ? -1 : 1
        mixer.trigger(action == .confirm ? .confirm : .browse)
        switch item {
        case .circuit:
            editingCircuit = true
            browser.restore(layout:layout)
            show(.venues)
        case .trial,.quick,.event: mode = Mode.allCases[focus]; show(browser.entries.isEmpty ? .setup : .venues)
        case .continueEvent:
            guard let saved = checkpoint else { return }
            mode = .event
            browser = VenueMenu(browser.entries,layout:saved.save.circuit)
            select(saved.save.circuit)
            grid = saved.gridIndex
            difficulty = saved.skillIndex
            length = saved.save.laps
            timed = saved.save.timed ?? false
            preset = saved.save.preset
            if let draft = saved.save.rules { rules = draft }
            meeting = saved.event
            start()
        case .garage:
            guard !kits.isEmpty else { return }
            kitStart = nil
            tints = savedTints; editorPage = 0; editing = false
            draft = equipped; draftNumber = equippedNumber; cockpit = false; show(.garage)
        case .kit:
            let current = Combination(parts:draft,tints:tints)
            let start = kitStart ?? current
            kitStart = start
            let next = GarageField.cycleKit(kits.indices.map { Combination(parts:[$0,$0,$0]) },
                                           start:start,current:current,step:step)
            draft = next.parts
            tints = next.tints
        case .discard: requestExit()
        case .details:
            editing = paint != nil
            editorRow = 0
            cockpit = false
            angle = inspectionAngle ?? 2.3
        case .body,.helmet,.suit:
            cycleStyle(item,by:step)
        case .number:
            draftNumber = GarageField.adjustedNumber(draftNumber,by:step)
            angle = .pi/2
            cockpit = false
        case .equip:
            equipDraft()
        case .settings: settingsParent = page; show(.settings)
        case .preset:
            let options = RaceMeeting.Preset.allCases
            preset = options[((options.firstIndex(of:preset) ?? 0)+options.count+step)%options.count]
            storage?.set(preset.rawValue,forKey:"event.preset.v1")
        case .rules: show(.rules)
        case .qualifier,.second,.scoring,.finale:
            guard let field = ruleField(item) else { return }
            rules = rules.choices(field).step(step)
            if let data = try? JSONEncoder().encode(rules) { storage?.set(data,forKey:"event.rules.v1") }
        case .restart:
            if page == .standings { meeting = beforeRound }
            start()
        case .start,.again,.next: start()
        case .configure: show(.setup)
        case .points: show(.standings)
        case .home: home()
        case .resume: show(.driving)
        case .back: act(.back)
        case .grid: grid = (grid+QuickGrid.allCases.count+step)%QuickGrid.allCases.count
        case .ai: difficulty = (difficulty+RaceDifficulty.allCases.count+step)%RaceDifficulty.allCases.count
        case .traffic: traffic = (traffic+TrialTraffic.allCases.count+step)%TrialTraffic.allCases.count
        case .length: length = RaceFormat.local(timed:timed,amount:length).adjusted(by:step).amount
        case .format:
            let next = RaceFormat.local(timed:timed,amount:length).selecting(timed:!timed)
            timed = next.timed
            length = next.amount
        case .camera: chase.toggle()
        case .hud: hud.toggle()
        case .units: mph.toggle()
        case .controls,.audio,.display:
            if let section = Self.sections.first(where:{ $0.item == item }) { show(.section(section.category)) }
        case .steering:
            let options = StickResponse.allCases
            let index = options.firstIndex(of:response) ?? 0
            response = options[(index+options.count+step)%options.count]
            storage?.set(response.rawValue,forKey:"apex.stickResponse")
        case .kart,.opponents,.menu,.cues:
            if let key = channel(item) {
                let v = Int((mixer.mix[keyPath:key]*10).rounded())
                mixer.mix[keyPath:key] = Float((v+11+step)%11)/10
            }
        case .volume: volume = (volume+11+step)%11
        }
        // Persist edits at the action boundary, never on a render tick or a preview.
        switch item {
        case .grid,.ai,.traffic,.length,.format,.camera,.hud,.units,.volume,.kart,.opponents,.menu,.cues:
            save()
        default: break
        }
    }
    func advance(_ seconds: Float,_ input: Controls,digital: Bool, thumbstick: Bool = false) {
        if page == .garage && !cockpit && items[focus] != .number && inspectionAngle == nil { angle = (angle+min(seconds,0.1)*0.28).truncatingRemainder(dividingBy:2 * .pi) }
        if page == .venues { updatePreview(seconds) }
        if preview { previewSeconds = (previewSeconds+min(0.1,seconds)).truncatingRemainder(dividingBy:sceneCourse.lap.track.length/8) }
        if page == .results && pending {
            if let event = meeting {
                if let scored = run.resolveMeeting(event) { classify(scored,after:event) }
            } else { pending = !run.advanceFinishers() }
            return
        }
        guard page == .driving else { return }
        if seconds > 0.25 { suspend(); return }
        let lights = run.lights, lap = run.drive.laps
        run.drive.stickResponse = response
        run.drive.thumbstickSteering = thumbstick
        let distance = run.drive.distanceRun, elapsed = run.drive.elapsed
        let contact = run.drive.contact
        run.advance(seconds,input:input,digital:digital)
        let d = run.drive
        if d.contact > contact+0.05 { mixer.trigger(.impact,strength:d.contact) }
        if d.laps > lap {
            if let time = d.lastTime {
                previous = splits.count == 2 ? splits + [time-sectorStart] : []
                if mode != .trial {
                    history.append(LapReview(time:time,sectors:previous,invalid:d.lastContactSectors))
                    reviewing = history.count-1
                }
            }
            splits = []
            sectorStart = 0
        } else if !d.awaitingTimingLine && splits.count < 2 {
            let beam = d.lap.track.length*Float(splits.count+1)/3
            if distance < beam && d.distanceRun >= beam {
                let t = elapsed+(d.elapsed-elapsed)*(beam-distance)/(d.distanceRun-distance)
                splits.append(t-sectorStart)
                sectorStart = t
                mixer.trigger(.sector)
            }
        }
        if let n = run.lights, n != lights { mixer.trigger(n == 0 ? .green : .countdown) }
        if run.field?.playerFinish != nil {
            pending = true
            mixer.trigger(.finish)
            show(.results)
        } else if run.drive.laps > lap { mixer.trigger(.lap) }
    }
    func mix(_ samples: inout [Int16]) {
        let state = page == .driving ? run.sound : SoundState()
        for i in stride(from:0,to:samples.count,by:2) {
            let s = mixer.sample(state,volume:Float(volume)*0.1)
            samples[i] = Int16(max(-1,min(1,s.x))*32767)
            samples[i+1] = Int16(max(-1,min(1,s.y))*32767)
        }
    }
}
