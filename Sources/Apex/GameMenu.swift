import SwiftUI
import RacingCore
import simd

struct GameMenu: View {
    @Bindable var s: Session
    let page: GamePage
    @State private var proposedPower: ElectricPower?
    @State private var previewStart = Date()
    @State private var scrollPosition = ListPosition()
    private static let rowIDs = Dictionary(uniqueKeysWithValues:EventTrack.sites.map { ($0,UUID()) })
    private static let rowHeight: CGFloat = 60
    static let buildLabel: String = {
        guard let version = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String,
              let build = Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String else {
            return "Development build"
        }
        return "Version \(version) (\(build))"
    }()
    let preview: Bool
    private var title: String {
        switch page {
        case .home: return "Apex Kart Lab"
        case .online: return "Online race"
        case .clubRecords: return "Robinson Park lap records"
        case .tracks: return "Choose a track"
        case .vehicles: return "Garage"
        case .kartSetup: return s.selectedVehicle.rawValue+" setup"
        case .settings: return "Settings"
        case .assists: return "Assists"
        case .ghosts: return "Choose ghost"
        case .pause: return "Paused"
        case .finish: return s.eventMode == .online || s.second != nil ? "Race result" : s.drive.retired ? "Car retired" : "Chequered flag"
        }
    }
    private var padHint: String {
        switch page {
        case .pause: return "D-pad or stick   Move      A   Select      B or Menu   Resume"
        case .vehicles: return "D-pad   Browse      A   Select      B   Back"
        case .tracks: return "D-pad   Browse      A   Select      B   Back"
        default: return "D-pad   Browse      A   Confirm      B   Back"
        }
    }
    private var displayScene: Scene {
        var scene = Scene(course:s.course,pose:s.course.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
        scene.showroom = true
        if page == .vehicles {
            scene.showroomVehicle = s.selectedVehicle
            scene.previewConditions = s.eventConditions
        }
        scene.hero = page == .home
        return scene
    }
    var body: some View {
        ZStack {
            Color.base
            if page == .tracks {
                TrackBackdrop(s:s,preview:preview)
                LinearGradient(stops:[.init(color:.black.opacity(0.93),location:0),
                                      .init(color:.black.opacity(0.60),location:0.30),
                                      .init(color:.clear,location:1)],startPoint:.leading,endPoint:.trailing)
                LinearGradient(colors:[.black.opacity(0.48),.clear,.black.opacity(0.10),.black.opacity(0.90)],startPoint:.top,endPoint:.bottom)
            }
            if page == .home || page == .pause || page == .finish {
                CameraView(scene:page == .home ? displayScene : s.drivingScene,preview:preview)
                    .allowsHitTesting(false)
                LinearGradient(colors:[Color.base,Color.base.opacity(page == .finish ? 0.42 : 0.91),Color.base.opacity(0.13)],startPoint:.leading,endPoint:.trailing)
            }
            VStack(alignment:.leading,spacing:page == .pause ? 8 : 22) {
                HStack {
                    Text("APEX").font(.system(size:22,weight:.black).italic())
                    if page == .tracks || page == .vehicles {
                        HStack(spacing:10) {
                            Text(s.eventMode?.rawValue ?? "")
                            Image(systemName:"chevron.right")
                            Text(page == .vehicles ? s.eventTrack.name : "Circuit").foregroundStyle(page == .tracks ? Color.acid : .white)
                            Image(systemName:"chevron.right")
                            Text("Garage").foregroundStyle(page == .vehicles ? Color.acid : Color.muted)
                        }.font(.system(size:15,weight:.semibold)).padding(.leading,20)
                    }
                    Spacer()
                    if page == .settings { CopyDiagnosticsButton(session:s) }
                    if page == .home {
                        Button { s.menu.append(.settings) } label: {
                            Label("Settings",systemImage:"slider.horizontal.3").font(.headline)
                                .padding(.horizontal,16).frame(height:40).background(Color.panel,in:Capsule())
                        }
                    }
                }.frame(height:page == .pause ? 28 : 40)
                if page != .tracks {
                    Spacer(minLength:2)
                    if page == .pause {
                        HStack(alignment:.center,spacing:28) {
                            VStack(alignment:.leading,spacing:4) {
                                Text(s.eventMode.map { $0.rawValue.uppercased()+(s.eventMode == .online ? "   /   RACE MENU" : "   /   PAUSED") } ?? "PAUSED")
                                    .tracking(2).font(.caption.bold()).foregroundStyle(Color.acid)
                                Text(s.track.name).font(.system(size:40,weight:.heavy,design:.rounded))
                                    .lineLimit(2).minimumScaleFactor(0.8)
                            }.frame(maxWidth:355,alignment:.leading)
                            pauseConditions.frame(maxWidth:s.eventMode == .trial ? 460 : 355)
                        }
                    } else {
                        VStack(alignment:.leading,spacing:4) {
                            if let mode = s.eventMode, page == .finish {
                                Text(mode.rawValue.uppercased()).tracking(2).font(.caption.bold()).foregroundStyle(Color.acid)
                            }
                            Text(page == .home ? "Kart Lab" : title).font(.system(size:page == .home ? 70 : 48,weight:.heavy,design:.rounded).italic())
                        }
                    }
                }
                switch page {
                case .home:
                    VStack(alignment:.leading,spacing:9) {
                        if let last = s.lastKartEvent {
                            let kart = last.circuit?.garageLabel(for:last.vehicle).name ?? last.vehicle.rawValue
                            menuRow("Drive again",last.circuitName+" · "+kart+" · "+last.mode.rawValue,"arrow.counterclockwise") {
                                s.driveAgain()
                            }.padPreferred(true)
                        }
                        HStack(spacing:9) {
                            modeTile(.trial,"stopwatch","Chase your ghost")
                            modeTile(.race,"flag.checkered","Race the field")
                        }
                        HStack(spacing:9) {
                            modeTile(.duel,"gamecontroller","Local multiplayer")
                            modeTile(.practice,"steeringwheel","Learn a corner")
                        }
                        menuRow("Online race","2–8 drivers over the internet","network") { s.openOnlineMenu() }
                    }.frame(width:440)
                case .online: OnlineLobby(s:s)
                case .clubRecords: RobinsonRecordsView { s.menuBack() }
                case .tracks: trackPicker
                case .vehicles: garage
                case .kartSetup: kartSettings
                case .pause: eventMenu
                case .finish:
                    HStack(alignment:.top,spacing:18) {
                        VStack(alignment:.leading,spacing:10) {
                            RaceClassification(session:s)
                            eventButtons.frame(width:310)
                        }
                        cornerReview.frame(width:355)
                    }
                case .settings: settingsPanel
                case .assists: assistsPanel
                case .ghosts:
                    VStack(spacing:7) {
                        ForEach([Pace.personal,.last,.pro,.club,.solo],id:\.self) { pace in
                            let available = s.trial.available(pace)
                            menuRow(pace.rawValue,s.trial.ghostDetail(pace),s.trial.pace == pace ? "checkmark.circle.fill" : "circle") {
                                s.selectGhost(pace)
                                s.menuBack()
                            }.disabled(!available).opacity(available ? 1 : 0.55).padPreferred(s.trial.pace == pace)
                        }
                    }.frame(maxWidth:450)
                }
                if page != .tracks { Spacer(minLength:12) }
                let showsHints = s.nav.showPadHints || s.source == .gamepad
                if page == .home || showsHints {
                    HStack {
                        if showsHints { Text(padHint) }
                        if page == .home {
                            Spacer()
                            Text(Self.buildLabel).monospacedDigit().foregroundStyle(.white)
                                .padding(.horizontal,8).padding(.vertical,3)
                                .background(.black.opacity(0.64),in:RoundedRectangle(cornerRadius:4))
                        }
                    }.font(.system(size:13,weight:.medium)).foregroundStyle(Color.muted)
                }
            }.padding(.horizontal,42).padding(.vertical,page == .pause ? 12 : 24)
        }.padSurface(s.nav,active:s.menu.last == page && page != .pause && page != .finish && s.panel == nil && !s.settings).id(page)
    }
    private func modeTile(_ mode: GameMode,_ icon: String,_ subtitle: String) -> some View {
        Button { s.chooseMode(mode) } label: {
            VStack(alignment:.leading,spacing:5) {
                Image(systemName:icon).font(.title3.weight(.bold)).foregroundStyle(Color.acid)
                Text(mode.rawValue).font(.system(size:21,weight:.bold))
                Text(subtitle).font(.subheadline).foregroundStyle(Color.muted)
            }.padding(14).frame(maxWidth:.infinity,alignment:.leading)
             .background(Color.panel.opacity(0.94),in:RoundedRectangle(cornerRadius:9))
        }.padPreferred(s.lastKartEvent == nil && mode == .trial)
    }
    func menuRow(_ name: String,_ detail: String,_ icon: String, focused: Bool = false,_ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:14) {
                Image(systemName:icon).frame(width:24).foregroundStyle(Color.acid)
                VStack(alignment:.leading,spacing:4) {
                    Text(name).font(.system(size:20,weight:.bold))
                    if !detail.isEmpty { Text(detail).font(.system(size:14)).lineSpacing(2).foregroundStyle(Color.muted) }
                }
                Spacer()
                Image(systemName:"chevron.right").foregroundStyle(Color.muted)
            }.padding(.horizontal,18).frame(minHeight:57).padding(.vertical,4)
             .background(Color.panel.opacity(0.96),in:RoundedRectangle(cornerRadius:9))
             .menuFocus(focused)
        }.accessibilityAddTraits(focused ? .isSelected : [])
    }
    func next(_ title: String,_ go: @escaping () -> Void) -> some View {
        Button(action:go) { HStack { Text(title); Image(systemName:"arrow.right") }.font(.headline)
            .padding(.horizontal,21).frame(height:45).foregroundStyle(Color.acid).background(Color.panel,in:RoundedRectangle(cornerRadius:8)) }
    }
    var trackPicker: some View {
        let circuit = s.previewCircuit
        return HStack(alignment:.top,spacing:28) {
            VStack(alignment:.leading,spacing:10) {
                HStack(alignment:.firstTextBaseline) {
                    Text("Circuits").font(.system(size:26,weight:.heavy))
                    Spacer()
                    Text(String(s.trackSites.count)).font(.callout.monospacedDigit().weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                }
                HStack(spacing:6) {
                    ForEach(CircuitFilter.allCases,id:\.self) { filter in
                        Button { s.filterCircuits(filter) } label: {
                            MenuOption(label:filter.rawValue,selected:s.circuitFilter == filter)
                        }.accessibilityAddTraits(s.circuitFilter == filter ? .isSelected : [])
                    }
                }
                catalogue.id(s.circuitFilter)
            }.frame(width:276)
            VStack(alignment:.trailing,spacing:8) {
                GeometryReader { space in
                    let width = min(space.size.width,max(370,space.size.width*0.5))
                    CircuitDiagram(track:circuit)
                        .frame(width:width,height:min(space.size.height,width*0.78))
                        .shadow(color:.black,radius:3)
                        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
                }
                if circuit.worldCircuit == .nuriootpa {
                    Button("Club lap records") { s.menu.append(.clubRecords) }
                }
                if let location = circuit.worldCircuit?.location {
                    Text(location).font(.headline).foregroundStyle(Color.acid)
                }
                Text(s.eventTrack.name).font(.system(size:36,weight:.heavy))
                    .multilineTextAlignment(.trailing).lineLimit(2).minimumScaleFactor(0.75)
                Text("\(Int(circuit.length.rounded())) m   /   \(circuit.corners.count) turns")
                    .font(.headline.monospacedDigit()).foregroundStyle(.white.opacity(0.88))
                if let route = circuit.deckRoute {
                    HStack(spacing:12) {
                        Text(route == .warrington ? "3 levels" : "2 levels").font(.subheadline.bold())
                        Canvas { ctx,size in
                            var path = Path()
                            for i in 0...120 {
                                let s = circuit.length*Float(i)/120, q = circuit.section(s)
                                let z = circuit.height(at:q.point,station:s)
                                let p = CGPoint(x:size.width*CGFloat(i)/120,y:size.height-2-CGFloat(z)*(size.height-5)/(route == .warrington ? 7 : 3.6))
                                if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
                            }
                            ctx.stroke(path,with:.color(.ice),lineWidth:2)
                        }.frame(width:145,height:22).accessibilityLabel("Estimated lap elevation profile")
                    }
                }
                if circuit.venueTerrain != nil {
                    let heights = circuit.road.map { circuit.height(at:$0.point) }
                    let relief = (heights.max() ?? 0)-(heights.min() ?? 0)
                    Text(String(format:circuit.worldCircuit == .portElliot ? "%.1f m relief · Regional elevation grid" : "%.1f m modelled relief · Estimated profile",relief)).font(.caption).foregroundStyle(.white.opacity(0.85))
                }
                if circuit.worldCircuit == .portElliot {
                    Text("Historic map trace · Estimated length and pit layout").font(.callout).foregroundStyle(Color.muted)
                    Link("Surroundings © OpenStreetMap contributors",destination:URL(string:"https://www.openstreetmap.org/copyright")!)
                        .font(.caption).foregroundStyle(Color.muted)
                } else if circuit.worldCircuit == .nuriootpa {
                    Text("7 m wide · 8 m main straight · 3 magnetic strips · Track density 24").font(.caption).foregroundStyle(Color.muted)
                } else if circuit.worldCircuit != nil {
                    Text(circuit.venueTerrain == nil && !circuit.venue.isIndoor ? "Published lap length · Elevation unmeasured" : "Venue-inspired layout · Published lap length").font(.callout).foregroundStyle(Color.muted)
                } else if let provenance = circuit.venue.reconstruction {
                    Text(provenance+" · "+circuit.venue.surface.rawValue).font(.caption).foregroundStyle(Color.muted)
                }
                if case .deck(let route) = s.eventTrack, route.venue == .stratford {
                    HStack {
                        ForEach(route.venue.deckRoutes,id:\.self) { layout in
                            Button { s.pickTrack(.deck(layout)); s.nav.focusPrimary() } label: {
                                MenuOption(label:layout.rawValue,selected:route == layout)
                            }.onMenuHighlight { if s.eventTrack != .deck(layout) { s.pickTrack(.deck(layout)) } }
                        }
                    }
                }
                if case .layout(let route) = s.eventTrack {
                    HStack {
                        ForEach(route.venue.kartLayouts,id:\.self) { layout in
                            Button { s.pickTrack(.layout(layout)); s.nav.focusPrimary() } label: {
                                MenuOption(label:layout.rawValue,selected:route == layout)
                            }.onMenuHighlight { if s.eventTrack != .layout(layout) { s.pickTrack(.layout(layout)) } }
                        }
                    }
                }
                if s.eventTrack.hasTerrain {
                    HStack {
                        if circuit.terrain != nil {
                            let h = circuit.road.map { circuit.height(at:$0.point) }
                            Text(String(format:"%.1f m relief · DEM",(h.max() ?? 0)-(h.min() ?? 0))).help("Mapzen regional terrain · about 31 m per source pixel").accessibilityLabel("Elevation range")
                        } else {
                            terrainStatus
                        }
                    }
                }
                HStack(spacing:14) {
                    if s.eventTrack == .world(.nuriootpa) {
                        Label("Anticlockwise",systemImage:"arrow.counterclockwise")
                    } else { Button { s.reverseGrid.toggle() } label: {
                        Label(s.eventTrack.isMonarto ? (s.reverseGrid ? "Anticlockwise" : "Clockwise") : (s.reverseGrid ? "Reverse" : "Forward"),systemImage:"arrow.left.arrow.right")
                            .padding(.horizontal,12).frame(height:40).background(.black.opacity(0.48),in:Capsule())
                    }.accessibilityLabel("Change driving direction") }
                    next("Garage") { s.enterGarage() }.padPrimary()
                }.padding(.top,6)
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.trailing)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).padding(.top,8)
    }

    private var catalogue: some View {
        let sites = s.trackSites
        let selection = sites.first { $0.siteName == s.eventTrack.siteName }
        let rowHeight = Self.rowHeight
        return GeometryReader { bounds in
            if preview {
                // ImageRenderer cannot capture native scroll documents.
                let bottom = CGFloat((selection.flatMap { sites.firstIndex(of:$0) } ?? 0)+1)*rowHeight
                catalogueRows(sites).offset(y:-max(0,bottom-bounds.size.height))
            } else {
                let size = CGSize(width:bounds.size.width,height:CGFloat(sites.count)*rowHeight)
                let origin = bounds.frame(in:.named("padSurface")).origin
                NativeList(document:catalogueRows(sites).frame(width:size.width,height:size.height)
                            .environment(\.colorScheme,.dark),
                           size:size,initialRow:selection.flatMap { sites.firstIndex(of:$0) } ?? 0,
                           rowHeight:rowHeight,position:scrollPosition)
                    .preference(key:Targets.self,value:sites.enumerated().map { index,item in
                        let rect = CGRect(x:origin.x,y:origin.y+CGFloat(index)*rowHeight-scrollPosition.offset,
                                          width:size.width-7,height:rowHeight)
                        return PadTarget(id:Self.rowIDs[item]!,rect:rect,preferred:item == selection,listIndex:index,
                                         highlight:{
                                             s.browseSite(item)
                                             if s.nav.stepping { scrollPosition.reveal(index,height:rowHeight) }
                                         },press:{ chooseSite(item) })
                    })
            }
        }.clipped()
    }

    private func chooseSite(_ item: EventTrack) {
        s.nav.feedback?(.confirm)
        s.browseSite(item)
        if case .layout = item { s.nav.focusPrimary() }
        else if item == .deck(.nitro) { s.nav.focusPrimary() }
        else { s.enterGarage() }
    }

    private func catalogueRows(_ sites: [EventTrack]) -> some View {
        VStack(alignment:.leading,spacing:0) {
            ForEach(sites,id:\.self) { item in
                let selected = item.siteName == s.eventTrack.siteName
                let id = Self.rowIDs[item]!
                Button { chooseSite(item) } label: {
                    HStack(spacing:12) {
                        Capsule().fill(selected ? Color.acid : .clear).frame(width:3,height:29)
                        VStack(alignment:.leading,spacing:4) {
                            Text(item.siteName).font(.system(size:17,weight:selected ? .bold : .semibold))
                                .foregroundStyle(selected ? Color.acid : .white).lineLimit(1).minimumScaleFactor(0.88)
                            HStack(spacing:10) {
                                Label(item.environment,systemImage:item.environment == "Indoor" ? "building.2" : "sun.max")
                                Label(item.fleet,systemImage:item.fleet == "Electric" ? "bolt.fill" : "fuelpump.fill")
                            }.font(.system(size:13,weight:.medium)).foregroundStyle(.white.opacity(0.82))
                        }
                    }.padding(.leading,5).padding(.trailing,8).frame(maxWidth:.infinity,minHeight:57,alignment:.leading)
                        .background(selected ? Color.white.opacity(0.12) : .clear,in:RoundedRectangle(cornerRadius:6))
                        .menuFocus(s.nav.focus == id || s.nav.focus == nil && selected).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                    .onContinuousHover { phase in if case .active = phase { s.nav.hover(at:id) } }
                    .frame(height:Self.rowHeight)
            }
        }.padding(.trailing,7)
    }
    @ViewBuilder private var terrainStatus: some View {
        let store = s.terrainStore
        if store.grid != nil || store.loading {
            Text(store.status).font(.caption).foregroundStyle(Color.muted).fixedSize()
        } else {
            Button("Load elevation map") { store.load() }.font(.caption)
            if store.status.contains("unavailable") { Text("Using flat terrain").font(.caption).foregroundStyle(Color.muted) }
        }
    }
    private func garageScene(at seconds: Float) -> Scene {
        var scene = displayScene
        scene.weatherTime = seconds
        return scene
    }

    @ViewBuilder private var garagePreview: some View {
        if !preview && !s.track.venue.isIndoor && s.eventConditions.weather.water > 0.5 {
            TimelineView(.animation(minimumInterval:1.0/24)) { tick in
                CameraView(scene:garageScene(at:32+Float(tick.date.timeIntervalSince(previewStart))),preview:false)
            }
        } else {
            CameraView(scene:garageScene(at:32),preview:preview)
        }
    }

    private var kartSettings: some View {
        let kart = s.selectedVehicle
        func adjust(_ title: String,_ key: WritableKeyPath<KartSetup,Int>,_ range: ClosedRange<Int>,_ step: Int,_ unit: String,offset: Int = 0) -> some View {
            let value = s.selectedSetup[keyPath:key]
            func change(_ amount: Int) {
                var setup = s.selectedSetup
                setup[keyPath:key] = min(range.upperBound,max(range.lowerBound,value+amount))
                s.setKartSetup(setup)
            }
            return HStack {
                Text(title).font(.headline)
                Spacer()
                Button { change(-step) } label: { Image(systemName:"minus").frame(width:40,height:34) }.disabled(value <= range.lowerBound)
                    .accessibilityLabel("Decrease "+title)
                Text("\(value+offset) "+unit).monospacedDigit().frame(width:85)
                Button { change(step) } label: { Image(systemName:"plus").frame(width:40,height:34) }.disabled(value >= range.upperBound)
                    .accessibilityLabel("Increase "+title)
            }
        }
        return VStack(alignment:.leading,spacing:12) {
            adjust("Driver mass",\.driverKg,40...140,5,"kg")
            adjust("Ballast",\.ballastKg,0...25,1,"kg")
            if kart != .electric { adjust("Fuel load",\.fuelLitres,1...8,1,"L") }
            adjust("Rear brake pressure",\.brakePercent,60...100,5,"%")
            if kart == .two {
                adjust("Rear sprocket",\.rearTeethChange,-6...6,1,"teeth",offset:s.previewCircuit.sprintRearTeeth)
                Text("More teeth shorten the gearing for stronger drive and a lower rev-limited top speed.").foregroundStyle(Color.muted)
            } else if kart == .electric {
                options("Power",ElectricPower.allCases,selected:s.electricPower,label:{ $0.rawValue }) { s.electricPower = $0 }
            }
            next("Done") { s.prepareVehicle(kart); s.menuBack() }.padPrimary()
        }.padding(20).frame(maxWidth:520).background(Color.panel,in:RoundedRectangle(cornerRadius:12))
    }

    var garage: some View {
        HStack(alignment:.top,spacing:24) {
            VStack(alignment:.leading,spacing:7) {
                ForEach(s.eventTrack.isGP ? [Vehicle.formula] : Vehicle.allCases.filter { $0 != .formula },id:\.self) { v in
                    let label = s.eventTrack.garageLabel(for:v)
                    menuRow(label.name,label.detail,v == s.selectedVehicle ? "checkmark.circle.fill" : "circle") { s.selectedVehicle = v; s.nav.focusPrimary() }
                        .onMenuHighlight { s.selectedVehicle = v }
                }
                if s.eventTrack.isGP, let lab = s.retainedLab {
                    menuRow("Car setup","Formula \(lab.setup.year)","wrench") { s.openPanel(.car) }
                }
                if s.eventMode?.isRace == true {
                    Divider().padding(.vertical,3)
                    options("Race",[false,true],selected:s.raceFormat.timed,label:{ $0 ? "Timed" : "Laps" }) {
                        if $0 != s.raceFormat.timed { s.raceFormat = $0 ? .minutes(5) : .laps(3) }
                    }
                    HStack {
                        Button { changeDistance(-1) } label: { Image(systemName:"minus").frame(width:36,height:30) }
                            .disabled(s.raceFormat.amount <= 1).accessibilityLabel("Shorter race")
                        Text(s.raceFormat.label).font(.headline.monospacedDigit()).frame(minWidth:70)
                        Button { changeDistance(1) } label: { Image(systemName:"plus").frame(width:36,height:30) }
                            .disabled(s.raceFormat.amount >= 99).accessibilityLabel("Longer race")
                    }.background(Color.panel,in:Capsule())
                    if s.raceFormat.timed { Text("Finish your lap when time expires.").font(.caption).foregroundStyle(Color.muted) }
                }
            }.frame(width:280)
            VStack(alignment:.leading,spacing:10) {
                if !s.eventTrack.isGP {
                    Button { s.menu.append(.kartSetup) } label: {
                        Label("Kart setup",systemImage:"wrench.and.screwdriver").font(.headline).padding(.horizontal,14).frame(height:34)
                    }
                }
                garagePreview.frame(maxWidth:.infinity,maxHeight:.infinity).clipShape(RoundedRectangle(cornerRadius:12))
                if s.eventMode == .race {
                    options("AI skill",RaceDifficulty.allCases,selected:s.raceDifficulty,label:{ $0.rawValue }) { s.raceDifficulty = $0 }
                }
                if s.track.venue.isIndoor {
                    Label("Indoor · Dry surface · Slicks",systemImage:"building.2").foregroundStyle(Color.muted)
                } else {
                    options("Weather",TrackWeather.allCases,selected:s.eventConditions.weather,label:{ $0.title }) { s.chooseWeather($0) }
                    options("Time of day",TimeOfDay.allCases,selected:s.eventConditions.timeOfDay,label:{ $0.rawValue }) { s.eventConditions.timeOfDay = $0 }
                    options("Tyres",TyreFitment.allCases,selected:s.eventConditions.tyres,label:{ $0.rawValue }) { s.eventConditions.tyres = $0 }
                }
                HStack {
                    VStack(alignment:.leading) {
                        Text(s.eventTrack.garageLabel(for:s.selectedVehicle).name).font(.title2.bold())
                        if s.selectedVehicle == .formula {
                            Text("8-speed · Formula "+String(s.retainedLab?.setup.year ?? 2026)).foregroundStyle(Color.muted)
                        } else {
                            Text("\(Int((s.track.speedLimit(s.selectedVehicle)*3.6).rounded())) km/h limit · Single speed").foregroundStyle(Color.muted)
                        }
                        if s.eventTrack.hasTerrain {
                            terrainStatus
                        }
                    }
                    Spacer()
                    if s.eventMode == .duel { Text("Controllers  \(s.padCount) / 2").foregroundStyle(Color.muted) }
                    next(s.eventMode == .online ? "Use this setup" : "Start "+(s.eventMode?.rawValue.lowercased() ?? "session")) {
                        if s.eventMode == .online { s.saveOnlineGrid() }
                        else { s.startEvent() }
                    }
                        .padPrimary().padPreferred().disabled((s.eventTrack.hasTerrain && s.terrainStore.loading) || (s.eventMode == .duel && !s.enoughControllers))
                }
            }
        }.frame(minHeight:300,maxHeight:460)
    }
    private func changeDistance(_ delta: Int) {
        let value = min(99,max(1,s.raceFormat.amount+delta))
        s.raceFormat = s.raceFormat.timed ? .minutes(value) : .laps(value)
    }
    func options<T: Hashable>(_ title: String,_ values: [T],selected: T,initialFocus: Bool = false,label: @escaping (T) -> String,choose: @escaping (T) -> Void) -> some View {
        HStack(spacing:6) {
            Text(title).font(.callout.bold()).frame(width:76,alignment:.leading)
            ForEach(values,id:\.self) { value in
                Button { choose(value) } label: {
                    MenuOption(label:label(value),selected:value == selected)
                }.padPreferred(initialFocus && value == selected).accessibilityAddTraits(value == selected ? .isSelected : [])
            }
            Spacer(minLength:0)
        }.accessibilityElement(children:.contain)
    }
    var assistsPanel: some View {
        let inEvent = s.menu.contains(.pause)
        let kart = !inEvent || (s.vehicle != .formula && s.lab == nil)
        let power = proposedPower ?? (inEvent ? s.track.electricPower : s.electricPower)
        return VStack(alignment:.leading,spacing:14) {
            options("Racing line",[false,true],selected:s.lab?.guided ?? s.guide,initialFocus:true,label:{ $0 ? "On" : "Off" }) {
                if let lab = s.lab { lab.guided = $0 } else { s.guide = $0 }
            }
            if inEvent && kart {
                CompareLinesView(lap:s.course.lap)
            }
            if kart {
                options("Auto lean",[false,true],selected:s.automaticLean,label:{ $0 ? "On" : "Off" }) { s.automaticLean = $0 }
                Text("Lean gently to the outside on corner entry and return to centre at the apex. Manual lean takes priority.")
                    .font(.callout).foregroundStyle(Color.muted)
            }
            if kart && (!inEvent || s.vehicle == .electric) {
                Divider()
                options("Power level",ElectricPower.allCases,selected:power,label:{ $0.rawValue }) { selected in
                    if inEvent { proposedPower = selected } else { s.applyElectricPower(selected) }
                }
                let top = Int((power.speedFraction*100).rounded())
                let cap = s.track.speedLimit(.electric)/s.track.electricPower.speedFraction*power.speedFraction*3.6
                let limit = inEvent ? "\(Int(cap.rounded())) km/h at this track" : "\(top)% of the venue speed limit"
                Text("\(Int((power.torqueFraction*100).rounded()))% electric motor output · \(limit)")
                    .font(.callout.monospacedDigit()).foregroundStyle(Color.muted)
                if inEvent && power != s.track.electricPower {
                    next("Restart at "+power.rawValue+" power") { s.applyElectricPower(power) }
                }
            }
        }.onDisappear { proposedPower = nil }
            .padding(20).frame(maxWidth:580,alignment:.leading)
            .background(Color.panel.opacity(0.9),in:RoundedRectangle(cornerRadius:12))
    }

    var settingsPanel: some View {
        VStack(alignment:.leading,spacing:12) {
            if s.second != nil { Text("Player 1 and Player 2 use separate gamepads.") }
            else { options("Input",Session.Source.allCases,selected:s.source,initialFocus:true,label:{ $0.rawValue }) { s.chooseInput($0) } }
            options("Camera",s.lab == nil ? Camera.allCases : [.driver,.chase],selected:s.lab?.camera ?? s.camera,label:{ $0.rawValue }) { camera in
                if let lab = s.lab { lab.camera = camera } else { s.chooseCamera(camera) }
            }
            if s.formulaTracksEnabled { options("Formula damage",[false,true],selected:s.formulaDamage,label:{ $0 ? "Simulation" : "Arcade" }) { s.formulaDamage = $0 } }
            menuRow("Assists","Racing line, kart lean and electric power","steeringwheel") { s.menu.append(.assists) }
            Divider()
            HStack {
                options("Sound",[false,true],selected:s.soundEnabled,label:{ $0 ? "On" : "Off" }) { if s.soundEnabled != $0 { s.toggleSound() } }
                if s.soundEnabled {
                    options("Volume",[Float(0.4),0.8,1],selected:s.soundVolume,label:{ "\(Int(($0*100).rounded()))%" }) { s.soundVolume = $0 }
                }
            }
            if s.soundEnabled {
                HStack {
                    Text(s.soundOutput.isEmpty ? "Waiting for audio output" : "Output · "+s.soundOutput).foregroundStyle(Color.muted)
                    Button("Test sound") { s.testSoundOutput() }
                }.font(.callout)
            }
            if !s.soundError.isEmpty { Text(s.soundError).foregroundStyle(.orange).font(.caption) }
            Divider()
            StickResponsePicker(s:s)
            menuRow("Controls and wheel","Bindings and live input levels","gamecontroller") { s.settings = true }
            menuRow("Driving preferences","HUD size and height, ghost and seat position","wrench") { s.openPanel(.display) }
        }.padding(18).frame(maxWidth:660).background(Color.panel.opacity(0.8),in:RoundedRectangle(cornerRadius:12))
    }
    var eventMenu: some View {
        VStack(alignment:.leading,spacing:12) {
            if s.eventMode == .online { Text("Room relay"+(s.online.roundTripMS.map { " · "+String($0)+" ms" } ?? "")+" · Race clock running").foregroundStyle(Color.acid) }
            if s.second != nil && !s.enoughControllers { Text("Reconnect both controllers to resume.").foregroundStyle(.orange) }
            if s.drive.retired && s.raceEvent?.playerFinish == nil { Text(s.second == nil ? "Retired with crash damage." : "Player 1 retired with crash damage.").foregroundStyle(.orange) }
            if s.second?.drive.retired == true && s.second?.finish == nil { Text("Player 2 retired with crash damage.").foregroundStyle(.orange) }
            eventActionsAndResults
        }
    }
    private var pauseConditions: some View {
        let conditions = s.track.conditions, indoors = s.track.venue.isIndoor
        let sky = indoors ? "Indoor" : conditions.timeOfDay.rawValue+" · "+conditions.weather.title
        let icon = indoors ? "building.2" : conditions.weather.rainfall(at:s.weatherElapsed) > 0 ? "cloud.rain" : conditions.timeOfDay == .day ? "sun.max" : "sun.horizon"
        return VStack(alignment:.leading,spacing:10) {
            HStack {
                Label(sky,systemImage:icon)
                Spacer()
                Text(conditions.tyres.rawValue).foregroundStyle(Color.muted)
            }.font(.subheadline.weight(.semibold))
            Divider()
            HStack(spacing:16) {
                axleReading("Front",s.drive.frontTread)
                axleReading("Rear",s.drive.rearTread)
            }
        }.padding(14).background(Color.glass,in:RoundedRectangle(cornerRadius:12))
    }
    private func axleReading(_ name: String,_ tyre: TreadState) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(name.uppercased()).font(.caption2.bold()).tracking(1).foregroundStyle(Color.muted)
            HStack(alignment:.firstTextBaseline,spacing:6) {
                Text("\(Int(tyre.temperature.rounded()))°C").font(.headline)
                Text("\(Int((tyre.wear*100).rounded()))% wear").font(.caption).foregroundStyle(Color.muted)
            }.monospacedDigit()
        }.frame(maxWidth:.infinity,alignment:.leading).accessibilityElement(children:.combine)
    }
    private var eventButtons: some View {
        VStack(spacing:7) {
                ForEach(s.eventMenuActions,id:\.self) { action in
                    menuRow(action.rawValue,"",action.icon,focused:s.selectedEventAction == action) {
                        s.performEventAction(action)
                    }.onHover { entered in
                        if entered { s.selectedEventAction = action }
                    }
                }
            }.buttonStyle(.plain)
    }
    private var eventActionsAndResults: some View {
        HStack(alignment:.top,spacing:28) {
            eventButtons.frame(maxWidth:355)
            pauseDetails.frame(maxWidth:s.eventMode == .trial ? 460 : 355,alignment:.leading)
        }
    }
    @ViewBuilder private var cornerReview: some View {
        if s.eventMode == .trial || !s.trial.cornerSplits.isEmpty || s.trial.lastCornerLap != nil {
            CornerLossReview(trial:s.trial,plan:s.course.mapPlan,lapNumber:s.drive.laps+1)
        }
    }
    private var pauseDetails: some View {
        VStack(alignment:.leading,spacing:10) {
            cornerReview
            if s.eventMode == .trial {
                VStack(alignment:.leading,spacing:10) {
                    Text("Fastest clean laps").font(.title2.bold())
                    Text(s.eventTrack.garageLabel(for:s.vehicle).name+(s.vehicle == .electric ? " · "+s.track.electricPower.rawValue+" power" : "")).foregroundStyle(Color.muted)
                    if s.trial.records.fastest.isEmpty { Text("Finish a valid lap to set your first time.") }
                    else { CleanLapTable(records:s.trial.records) }
                }.monospacedDigit().padding(16).frame(minWidth:330,maxWidth:460,alignment:.topLeading)
                    .background(Color.glass,in:RoundedRectangle(cornerRadius:12))
            } else if s.raceEvent != nil {
                RaceClassification(session:s)
            }
        }
    }
}

struct CircuitDiagram: View {
    let track: Circuit
    private static let historicOutline: [V] = {
        let historic = Circuit(grandPrix:.adelaide)
        return historic.road.compactMap { historic.adelaideDiagramPoint($0.point) }
    }()
    var body: some View {
        Canvas { ctx,size in
            guard size.width > 0, size.height > 0 else { return }
            // Scale the route markers, text and line weight together while
            // preserving detail on a large display.
            let inkScale = max(1,sqrt(min(size.width/235,size.height/150)))
            ctx.scaleBy(x:inkScale,y:inkScale)
            let w = Float(size.width/inkScale), h = Float(size.height/inkScale)
            let up = track.siteFrame?.mapUp ?? V(0,1), right = -left(up)
            let compare = track.grandPrix == .adelaideMoto
            let points = track.road.map { section in
                if compare, let p = track.adelaideDiagramPoint(section.point) { return p }
                return V(dot(section.point,right),-dot(section.point,up))
            }
            let outline = compare ? Self.historicOutline : []
            let bounds = points + outline
            let low = bounds.reduce(points[0],simd_min), high = bounds.reduce(points[0],simd_max)
            let scale = min((w-min(55,w*0.14))/max(1,high.x-low.x),(h-min(48,h*0.29))/max(1,high.y-low.y))
            func project(_ point: V) -> CGPoint {
                let p = (point-(low+high)/2)*scale+V(w,h)/2
                return CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))
            }
            func xy(_ i: Int) -> CGPoint { project(points[i%points.count]) }
            if let first = outline.first {
                var historic = Path()
                historic.move(to:project(first))
                for i in stride(from:2,to:outline.count,by:2) { historic.addLine(to:project(outline[i])) }
                historic.closeSubpath()
                let style = StrokeStyle(lineWidth:2,lineCap:.round,dash:[4,4])
                ctx.stroke(historic,with:.color(.gray),style:style)
                var key = Path()
                key.move(to:CGPoint(x:14,y:15)); key.addLine(to:CGPoint(x:34,y:15))
                ctx.stroke(key,with:.color(.gray),style:style)
                ctx.draw(Text("1985–95 F1").font(.caption2.bold()).foregroundColor(Color.muted),at:CGPoint(x:40,y:15),anchor:.leading)
            }
            let colours = CircuitMapPlan.sectorColours
            for sector in 0..<3 {
                let a = points.count*sector/3, b = points.count*(sector+1)/3
                var line = Path(); line.move(to:xy(a))
                for i in stride(from:a+1,through:b,by:2) { line.addLine(to:xy(i)) }
                line.addLine(to:xy(b))
                ctx.stroke(line,with:.color(colours[sector]),style:StrokeStyle(lineWidth:4,lineCap:.round,lineJoin:.round))
                let marker = xy((a+b)/2)
                ctx.draw(Text("S\(sector+1)").font(.caption2.bold()).foregroundColor(.white),at:CGPoint(x:marker.x,y:marker.y-11))
            }
            for s in track.overpasses {
                let k = track.index(Int((s/track.step).rounded()))
                let path = CircuitMapPlan.bridge(xy(k),xy(track.index(k-2)),xy(track.index(k+2)),half:8)
                ctx.stroke(path,with:.color(.panel),lineWidth:10)
                ctx.stroke(path,with:.color(colours[min(2,Int(s/track.length*3))]),lineWidth:4)
            }
            let arrowIndex = points.count/15
            let tip = xy(arrowIndex+2), tail = xy(arrowIndex-2)
            let dx = tip.x-tail.x, dy = tip.y-tail.y, length = max(0.01,hypot(dx,dy))
            let u = CGPoint(x:dx/length,y:dy/length)
            var arrow = Path()
            arrow.move(to:CGPoint(x:tip.x+u.x*4,y:tip.y+u.y*4))
            for side: CGFloat in [-1,1] {
                arrow.addLine(to:CGPoint(x:tip.x-u.x*6-u.y*side*5,y:tip.y-u.y*6+u.x*side*5))
            }
            arrow.closeSubpath(); ctx.fill(arrow,with:.color(.white))
            let p = xy(0)
            ctx.fill(Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8)),with:.color(.white))
            ctx.draw(Text("START").font(.caption2.bold()).foregroundColor(.white),at:CGPoint(x:p.x,y:p.y+12))
        }.accessibilityLabel(track.name+", three sectors")
    }
}
