import SwiftUI
import RacingCore
import simd

struct GameMenu: View {
    @Bindable var s: Session
    let page: GamePage
    @AppStorage(ImpactLevel.key) private var impacts = ImpactLevel.normal
    @AppStorage(SpeedDisplay.key) private var units = SpeedDisplay.metric
    @State private var studio = false
    @ObservedObject private var club = ClubStore.shared
    @State private var proposedPower: ElectricPower?
    @State private var previewStart = Date()
    @State private var scrollPosition = ListPosition()
    private static let rowIDs = Dictionary(uniqueKeysWithValues:EventTrack.sites.map { ($0,UUID()) })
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
        case .home: return "Emu Karts"
        case .online:
            if s.online.phase == .lobby { return "Race room" }
            switch s.online.panel {
            case .join: return "Join with a code"
            case .server,.codeServer: return "Room server"
            case .invite: return "Race invitation"
            case .main: return "Online race"
            }
        case .clubRecords: return "Nuriootpa lap records"
        case .tracks: return "Choose a track"
        case .vehicles: return "Garage"
        case .kartPicker: return "Choose kart"
        case .kartSetup: return s.selectedVehicle.rawValue+" setup"
        case .settings: return "Settings"
        case .assists: return "Assists"
        case .ghosts: return "Choose ghost"
        case .sessionInfo: return "Session details"
        case .pause: return "Paused"
        case .finish: return s.eventMode == .online || s.second != nil ? "Race result" : s.drive.retired ? "Car retired" : "Chequered flag"
        }
    }
    private var displayScene: Scene {
        var scene = Scene(course:s.course,pose:s.course.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
        scene.showroom = true
        if page == .vehicles || page == .kartPicker {
            scene.nightLighting = s.nightLighting
            scene.showroomVehicle = s.selectedVehicle
            scene.previewConditions = s.track.sessionConditions(s.eventConditions)
        }
        if let identity = s.identity { scene.wear(identity) }
        scene.hero = page == .home || ((page == .vehicles || page == .kartPicker) && s.features.electricOnly)
        if scene.hero && s.features.electricOnly { scene.showroomVehicle = .electric }
        return scene
    }
    var body: some View {
        ZStack {
            Color.base
            if page == .tracks {
                TrackBackdrop(s:s,preview:preview)
                if s.features.electricOnly { CircuitLivery() } else {
                LinearGradient(stops:[.init(color:.black.opacity(0.93),location:0),
                                      .init(color:.black.opacity(0.60),location:0.30),
                                      .init(color:.clear,location:1)],startPoint:.leading,endPoint:.trailing)
                LinearGradient(colors:[.black.opacity(0.48),.clear,.black.opacity(0.10),.black.opacity(0.90)],startPoint:.top,endPoint:.bottom)
                }
            }
            if page == .home || page == .pause || page == .finish {
                if page == .home && s.features.electricOnly {
                    HomeShowroom(scene:displayScene,shot:s.nav.homeShot,preview:preview,
                                 frozen:studio || reduceMotion).allowsHitTesting(false)
                } else {
                    CameraView(scene:page == .home ? displayScene : s.drivingScene,preview:preview)
                        .allowsHitTesting(false)
                }
                LinearGradient(colors:[Color.base,Color.base.opacity(page == .home ? 0.55 : 0.84),Color.base.opacity(0.06)],startPoint:.leading,endPoint:.trailing)
            }
            if s.features.electricOnly && page != .tracks {
                if page == .vehicles || page == .kartPicker { garagePreview.allowsHitTesting(false) }
                CircuitLivery()
            }
            ConsoleLayer { layout in
                content(layout)
                    .padSurface(s.nav,active:!studio && s.menu.last == page && page != .pause && page != .finish && s.panel == nil && !s.settings)
                    .modifier(MenuEntrance(enabled:!preview && !reduceMotion))
                    .id(page)
            }
        }
        .overlay { if studio { DriverStudio(store:club,session:s) { studio = false } } }
        .onChange(of:club.equipped,initial:true) { _,look in
            if s.features.edition == .consumer && !preview { s.identity = look }
        }
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func header(_ layout: MenuLayout) -> some View {
        HStack(spacing:24) {
            if s.features.electricOnly {
                Button { s.menuBack() } label: {
                    Image(nsImage:GridMark.wordmark).resizable().scaledToFit().frame(width:136,height:70)
                        .rotationEffect(.degrees(-5))
                }.buttonStyle(.plain).accessibilityLabel("Back").help("Back")
                if page == .tracks || page == .vehicles || page == .pause {
                    Text(s.modeTitle.uppercased()).tracking(1.5)
                        .font(.system(size:15,weight:.black).italic()).foregroundStyle(Color.racingCream)
                }
            } else { GridMark() }
            if !s.features.electricOnly && (page == .tracks || page == .vehicles) {
                HStack(spacing:12) {
                    Text(s.modeTitle)
                    Image(systemName:"chevron.right")
                    Text(page == .vehicles ? s.eventTrack.consumerTitle : "Circuit").foregroundStyle(page == .tracks ? Color.acid : .white)
                    Image(systemName:"chevron.right")
                    Text("Garage").foregroundStyle(page == .vehicles ? Color.acid : Color.muted)
                }.font(.system(size:16,weight:.semibold)).lineLimit(1)
            }
            Spacer()
            if page == .finish, let identity = s.identity { Text(identity.badge).bold() }
            if s.prototypeOnDisplay { CircuitLabBadge() }
            if page == .settings && s.features.researchAccess { CopyDiagnosticsButton(session:s) }
            if page == .home {
                Label(s.source.rawValue,systemImage:s.source == .keyboard ? "keyboard" : s.source == .gamepad ? "gamecontroller" : "steeringwheel")
                    .font(.system(size:15,weight:.semibold))
            } else if !s.features.electricOnly && page != .pause && page != .finish {
                Button { s.menuBack() } label: {
                    Label("Back",systemImage:"chevron.left").font(.system(size:15,weight:.semibold))
                        .padding(.horizontal,12).frame(height:36).background(Color.dim)
                }.buttonStyle(.plain)
            }
        }.frame(height:s.features.electricOnly ? (page == .tracks || page == .vehicles || page == .pause ? 68 : 44) : 40)
    }

    private func content(_ layout: MenuLayout) -> some View {
        let compact = layout.compact
        let tight = page == .pause || page == .finish
        let spacing: CGFloat = tight ? 8 : compact ? 12 : 18
        return VStack(alignment:.leading,spacing:spacing) {
            if page != .home { header(layout) }
            if page != .tracks && page != .vehicles {
                Spacer(minLength:0)
                if page == .pause && s.features.electricOnly { EmptyView() } else if page == .pause {
                    VStack(alignment:.leading,spacing:5) {
                        Text(s.drive.outsideVenue ? "OFF COURSE  /  RESTART OR RETURN" : s.eventMode.map { (s.meeting.map { $0.rounds[$0.index].title } ?? s.modeTitle).uppercased()+($0 == .online ? "   /   RACE MENU" : "   /   PAUSED") } ?? "PAUSED")
                            .tracking(2).font(.system(size:13,weight:.bold)).foregroundStyle(Color.acid)
                        let route = EventTrack.model(s.track)
                        Text(route.consumerTitle)
                            .font(.system(size:34,weight:.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                    }.padding(.bottom,8)
                } else if page != .home && page != .finish {
                    VStack(alignment:.leading,spacing:4) {
                        Text(title).font(.system(size:compact ? 38 : 48,weight:.black,design:.rounded).italic()).tracking(-1).foregroundStyle(Color.racingCream)
                    }
                }
            }
            switch page {
            case .home: home(layout)
            case .online: OnlineLobby(s:s,compact:compact,preview:preview)
            case .clubRecords: RobinsonRecordsView { s.menuBack() }
            case .tracks: trackPicker
            case .vehicles:
                if s.features.electricOnly { raceSetup(layout) } else { garage(layout) }
            case .kartPicker:
                VStack(alignment:.leading,spacing:13) {
                    menuRow("Electric","Selected","checkmark.circle.fill") { s.menuBack() }
                        .padPreferred().frame(width:300)
                    if s.features.electricOnly {
                        modeTile("Kart setup","wrench.and.screwdriver",63) { s.menu.append(.kartSetup) }.frame(width:275)
                    } else { machine(layout) }
                }
            case .kartSetup: kartSettings
            case .pause:
                if s.features.electricOnly { pitBoard } else { eventMenu }
            case .sessionInfo:
                HStack(alignment:.top,spacing:20) {
                    VStack(spacing:12) {
                        pauseConditions
                        cornerReview
                    }.frame(maxWidth:410)
                    pauseDetails.frame(maxWidth:460)
                }
            case .finish: RaceDebrief(s:s,layout:layout)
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
            if page != .tracks && page != .vehicles { Spacer(minLength:0) }

        }.padding(.horizontal,layout.inset).padding(.vertical,tight ? 16 : compact ? 20 : 30)
    }

    private func home(_ layout: MenuLayout) -> some View {
        let compact = layout.compact
        let row: CGFloat = s.features.twoPlayer ? (compact ? 43 : 52) : compact ? 66 : 76
        return VStack(alignment:.leading,spacing:7) {
            Image(nsImage:GridMark.wordmark).resizable().scaledToFit()
                .frame(height:compact ? 115 : 147).rotationEffect(.degrees(-6))
                .padding(.leading,18).padding(.bottom,20).accessibilityLabel("Emu Karts")
            modeTile("Time Trial","stopwatch",row,shot:.trial) { s.chooseMode(.trial) }.padPreferred()
            modeTile("Quick Race","flag.checkered",row,shot:.quick) { s.chooseMode(.race) }
            modeTile("Race Event","trophy",row,shot:.event) { s.chooseMeeting() }
            if s.features.twoPlayer {
                modeTile("Two-player race","gamecontroller",row) { s.chooseMode(.duel) }
            }
            if s.features.practice {
                modeTile("Practice","steeringwheel",row) { s.chooseMode(.practice) }
            }
            if s.features.network {
                modeTile("Online race","network",row) { s.openOnlineMenu() }
            }
            if s.features.edition == .consumer {
                Divider().padding(.vertical,7)
                modeTile("Driver studio","person.crop.circle",row*0.74,shot:.driver) { studio = true }
            }
            modeTile("Settings","slider.horizontal.3",row*0.74,shot:.settings) { s.menu.append(.settings) }
        }.frame(width:compact ? 425 : 495).frame(maxWidth:.infinity,alignment:.leading)
    }

    private func modeTile(_ name: String,_ icon: String,_ height: CGFloat,shot: HomeShot? = nil,
                          _ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            GridAction(name:name,icon:icon,height:height)
        }.environment(\.racingTile,true)
         .transformPreference(Targets.self) { items in
             for i in items.indices { items[i].homeShot = shot }
         }
    }
    func menuRow(_ name: String,_ detail: String,_ icon: String, focused: Bool = false,_ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            GridAction(name:name,icon:icon,height:63,detail:detail,selected:focused)
        }.environment(\.racingTile,true).accessibilityAddTraits(focused ? .isSelected : [])
    }
    func next(_ title: String,_ go: @escaping () -> Void) -> some View {
        Button(action:go) { HStack { Text(title); Image(systemName:"arrow.right") }.font(.headline)
            .padding(.horizontal,21).frame(height:45).foregroundStyle(Color.acid).background(Color.panel,in:RoundedRectangle(cornerRadius:4)) }
    }
    var trackPicker: some View {
        let circuit = s.previewCircuit
        return HStack(alignment:.top,spacing:28) {
            VStack(alignment:.leading,spacing:10) {
                HStack(alignment:.firstTextBaseline) {
                    if !s.features.electricOnly {
                    Text("Circuits").font(.system(size:26,weight:.heavy))
                    Spacer()
                    Text(s.catalogueSummary).lineLimit(1).minimumScaleFactor(0.83).font(.callout.monospacedDigit().weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                    }
                }
                if !s.features.electricOnly {
                    if s.circuitFilter == .australia { nationalFacets }
                    HStack(spacing:6) {
                        ForEach(CircuitFilter.allCases,id:\.self) { filter in
                            Button { s.filterCircuits(filter) } label: {
                                MenuOption(label:filter.rawValue,selected:s.circuitFilter == filter)
                            }.catalogueTarget(.filter(selected:s.circuitFilter == filter))
                            .accessibilityAddTraits(s.circuitFilter == filter ? .isSelected : [])
                        }
                    }
                }
                GeometryReader { available in
                    let ideal: CGFloat = s.features.electricOnly ? 120 : 60
                    let height = CircuitViewport.height(available.size.height,stride:ideal,count:s.trackSites.count)
                    catalogue(rowHeight:ideal).id(s.circuitFilter).id(s.national)
                        .frame(height:height)
                }
            }.frame(width:s.features.electricOnly ? 410 : 320)
            VStack(alignment:.trailing,spacing:8) {
                GeometryReader { space in
                    let fraction: CGFloat = circuit.kartLayout == nil ? 0.50 : 0.68
                    let width = min(space.size.width,max(370,space.size.width*fraction))
                    if circuit.deckRoute != nil {
                        DeckPreview(track:circuit,still:preview || reduceMotion)
                    } else if circuit.venue.isIndoor && !preview && !reduceMotion {
                        SpinningCircuit(track:circuit)
                    } else {
                        CircuitDiagram(track:circuit)
                            .frame(width:width,height:min(space.size.height,width*0.78))
                            .shadow(color:.black,radius:3)
                            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
                    }
                }
                if circuit.worldCircuit == .nuriootpa {
                    Button("Club lap records") { s.menu.append(.clubRecords) }
                }
                if let location = s.eventTrack.locationLabel {
                    let region = location.hasPrefix(s.eventTrack.consumerTitle+", ") ? String(location.dropFirst(s.eventTrack.consumerTitle.count+2)) : location
                    Text(s.eventTrack == .world(.oxley) ? "Queensland" : region == "SA" ? "South Australia" : region == "WA" ? "Western Australia" : region).font(.headline).foregroundStyle(.cyan)
                }
                Text(s.eventTrack.consumerTitle).font(.system(size:39,weight:.black,design:.rounded).italic()).foregroundStyle(Color.racingCream)
                    .multilineTextAlignment(.trailing).lineLimit(2).minimumScaleFactor(0.75)
                if s.eventTrack.admission != .study {
                    Text((s.eventTrack == .world(.oxley) || s.eventTrack.isPowerPlay ? "≈ " : "") + "\(Int(circuit.length.rounded())) m   /   \(circuit.corners.count) turns")
                        .font(.headline.monospacedDigit()).foregroundStyle(.white.opacity(0.88))
                }
                if let route = circuit.deckRoute {
                    Text(route == .warrington ? "3 levels" : "2 levels").font(.headline.monospacedDigit())
                }
                if circuit.venueTerrain != nil && circuit.worldCircuit != .kartmania {
                    let heights = circuit.road.map { circuit.height(at:$0.point) }
                    let relief = (heights.max() ?? 0)-(heights.min() ?? 0)
                    Text(String(format:"~%.1f m relief",relief)).font(.caption).foregroundStyle(.white.opacity(0.85))
                }
                if s.eventTrack.admission == .prototype {
                    Text(s.eventTrack.routeDisclosure).font(.callout.bold()).foregroundStyle(Color.orange)
                }
                if circuit.worldCircuit == .portElliot {
                    Link("Surroundings © OpenStreetMap contributors",destination:URL(string:"https://www.openstreetmap.org/copyright")!)
                        .font(.caption).foregroundStyle(Color.muted)
                }
                if case .world(let route) = s.eventTrack, route.localRoutes.count > 1 {
                    HStack {
                        ForEach(route.localRoutes.filter { s.permitsTrack(.world($0)) },id:\.self) { layout in
                            Button { s.pickTrack(.world(layout)); s.nav.focusPrimary() } label: {
                                MenuOption(label:layout.routeLabel,selected:route == layout)
                            }.catalogueTarget(route == layout ? .route : nil)
                            .onMenuHighlight { if s.eventTrack != .world(layout) { s.pickTrack(.world(layout)) } }
                        }
                    }
                }
                if case .deck(let route) = s.eventTrack, route.venue == .stratford {
                    HStack {
                        ForEach(route.venue.deckRoutes.filter { s.permitsTrack(.deck($0)) },id:\.self) { layout in
                            Button { s.pickTrack(.deck(layout)); s.nav.focusPrimary() } label: {
                                MenuOption(label:layout.rawValue,selected:route == layout)
                            }.catalogueTarget(route == layout ? .route : nil)
                            .onMenuHighlight { if s.eventTrack != .deck(layout) { s.pickTrack(.deck(layout)) } }
                        }
                    }
                }
                if case .layout(let route) = s.eventTrack {
                    HStack {
                        ForEach(route.venue.kartLayouts.filter { s.permitsTrack(.layout($0)) },id:\.self) { layout in
                            Button { s.pickTrack(.layout(layout)); s.nav.focusPrimary() } label: {
                                MenuOption(label:layout.rawValue,selected:route == layout)
                            }.catalogueTarget(route == layout ? .route : nil)
                            .onMenuHighlight { if s.eventTrack != .layout(layout) { s.pickTrack(.layout(layout)) } }
                        }
                    }
                }
                if s.eventTrack.hasTerrain {
                    HStack {
                        if circuit.terrain != nil {
                            let h = circuit.road.map { circuit.height(at:$0.point) }
                            if circuit.kartLayout != nil {
                                Text("Other routes in grey").foregroundStyle(Color.muted)
                                Text("·").foregroundStyle(Color.muted)
                            }
                            Text(String(format:"~%.0f m relief",(h.max() ?? 0)-(h.min() ?? 0))).help("Mapzen regional terrain · about 31 m per source pixel").accessibilityLabel("Elevation range")
                        } else {
                            terrainStatus
                        }
                    }.font(.callout).lineLimit(1).minimumScaleFactor(0.8)
                }
                if !s.features.electricOnly {
                    HStack(spacing:14) {
                        if s.eventTrack == .world(.nuriootpa) {
                            Label("Anticlockwise",systemImage:"arrow.counterclockwise")
                        } else if !s.features.researchAccess || !s.eventTrack.allowsReverse {
                            Text(s.eventTrack.directionName(reverse:false))
                        } else { Button { s.reverseGrid.toggle() } label: {
                            Label(s.eventTrack.directionName(reverse:s.reverseGrid),systemImage:"arrow.left.arrow.right")
                                .padding(.horizontal,12).frame(height:40).background(.black.opacity(0.48),in:Capsule())
                        }.accessibilityLabel("Change driving direction") }
                        next("Garage") { s.enterGarage() }.padPrimary()
                    }.padding(.top,6)
                } else {
                    Color.clear.frame(height:48).allowsHitTesting(false)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.trailing)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).padding(.top,8)
    }

    private var nationalFacets: some View {
        HStack(spacing:4) {
            ForEach(NationalFacet.allCases,id:\.self) { facet in
                let value = s.national.choices[facet]
                let available = !s.nationalOptions(facet).isEmpty
                Button { s.cycleNational(facet) } label: {
                    VStack(alignment:.leading,spacing:4) {
                        Text(facet.rawValue.uppercased()).font(.system(size:10,weight:.bold)).tracking(1)
                            .foregroundStyle(Color.ice)
                        HStack(spacing:2) {
                            Text(value ?? (available ? "Any" : "—")).lineLimit(1).minimumScaleFactor(0.78)
                            Spacer(minLength:0)
                            if available { Image(systemName:"chevron.right").font(.caption2) }
                        }.font(.system(size:14,weight:.bold))
                    }.padding(.horizontal,7).frame(maxWidth:.infinity,minHeight:46)
                        .foregroundStyle(value == nil ? Color.white : Color.acid)
                        .background(Color.panel.opacity(0.94),in:RoundedRectangle(cornerRadius:4))
                }.catalogueTarget(.facet(facet))
                    .accessibilityLabel(facet.rawValue)
                    .accessibilityValue(value ?? (available ? "Any" : "No recorded options"))
                    .accessibilityHint("Select to cycle available values. Select Australia to reset.")
            }
        }
    }

    private func catalogue(rowHeight: CGFloat) -> some View {
        let sites = s.trackSites
        let selection = sites.first { $0.siteName == s.eventTrack.siteName }
        return GeometryReader { bounds in
            if preview {
                // ImageRenderer cannot capture native scroll documents.
                let bottom = CGFloat((selection.flatMap { sites.firstIndex(of:$0) } ?? 0)+1)*rowHeight
                catalogueRows(sites,rowHeight:rowHeight).offset(y:-max(0,bottom-bounds.size.height))
                    .preference(key:Targets.self,value:selection.map { site in
                        [PadTarget(id:Self.rowIDs[site]!,rect:.zero,preferred:true,press:{ chooseSite(site) })]
                    } ?? [])
            } else {
                let size = CGSize(width:bounds.size.width,height:CGFloat(sites.count)*rowHeight)
                let origin = bounds.frame(in:.named("padSurface")).origin
                NativeList(document:catalogueRows(sites,rowHeight:rowHeight).frame(width:size.width,height:size.height)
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

    private func catalogueRows(_ sites: [EventTrack],rowHeight: CGFloat) -> some View {
        VStack(alignment:.leading,spacing:0) {
            ForEach(sites,id:\.self) { item in
                let selected = item.siteName == s.eventTrack.siteName
                let id = Self.rowIDs[item]!
                Button { chooseSite(item) } label: {
                    if s.features.electricOnly {
                        CircuitTile(site:item,kart:s.features.kart(for:item),focused:s.nav.focus == id || s.nav.focus == nil && selected)
                            .frame(height:rowHeight-9).transaction { if preview { $0.disablesAnimations = true } }
                    } else {
                        HStack(spacing:12) {
                            Capsule().fill(selected ? Color.acid : .clear).frame(width:3,height:29)
                            VStack(alignment:.leading,spacing:4) {
                                Text(EventTrack.publicLabel(item.siteName)).font(.system(size:17,weight:selected ? .bold : .semibold))
                                    .foregroundStyle(selected ? Color.acid : .white).lineLimit(1).minimumScaleFactor(0.88)
                                HStack(spacing:8) {
                                    if s.circuitFilter == .australia, let state = item.australianState {
                                        Text(state).bold().foregroundStyle(Color.ice)
                                    }
                                    if item.admission == .prototype { Text("Lab").bold().foregroundStyle(Color.orange) }
                                    Label(item.environment,systemImage:item == .world(.kartmania) ? "building.2.fill" : item.environment == "Indoor" ? "building.2" : "sun.max")
                                    if item.routeCount > 1 {
                                        Text("\(item.routeCount) layouts").bold()
                                    } else {
                                        Label(item.fleet,systemImage:item.fleet == "Electric" ? "bolt.fill" : "fuelpump.fill")
                                    }
                                }.lineLimit(1).minimumScaleFactor(0.9)
                                    .font(.system(size:13,weight:.medium)).foregroundStyle(.white.opacity(0.82))
                            }
                        }.padding(.leading,5).padding(.trailing,8).frame(maxWidth:.infinity,minHeight:57,alignment:.leading)
                            .background(selected ? Color.white.opacity(0.12) : .clear,in:RoundedRectangle(cornerRadius:6))
                            .menuFocus(s.nav.focus == id || s.nav.focus == nil && selected).contentShape(Rectangle())
                    }
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                    .onContinuousHover { phase in if case .active = phase { s.nav.hover(at:id) } }
                    .frame(height:rowHeight)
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
        if !preview && !s.track.dryOnly && s.eventConditions.weather.water > 0.5 {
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

    // A stable column grid avoids moving the next D-pad target as ticks
    // appear. Keep rows aligned even with mixed labels and race formats.
    private func garageChoices<T: Hashable>(_ title: String,_ choices: [T],_ selection: T,
                                           _ layout: MenuLayout, label: @escaping (T)->String,
                                           choose: @escaping (T)->Void) -> some View {
        let compact = layout.compact
        return HStack(spacing:6) {
            Text(title).foregroundStyle(Color.muted).frame(width:compact ? 76 : 96,alignment:.leading)
            ForEach(choices,id:\.self) { value in
                let on = selection == value
                Button { choose(value) } label: {
                    HStack(spacing:4) {
                        if on && choices.count < 4 { Image(systemName:"checkmark").font(.system(size:12,weight:.black)) }
                        Text(label(value)).lineLimit(1).minimumScaleFactor(0.84)
                    }
                    .frame(maxWidth:.infinity,minHeight:compact ? 37 : 43)
                    .foregroundStyle(on ? Color.racingCream : Color.white)
                    .background(on ? Color.paddockGreen : Color.black.opacity(0.65),in:RacePlate())
                    .overlay(alignment:.bottom) { if on { Color.racingOrange.frame(height:3).padding(.horizontal,6) } }
                }
                .accessibilityLabel(title+", "+label(value))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }.font(.system(size:compact ? 15 : 17,weight:.semibold))
         .accessibilityElement(children:.contain)
    }

    private func startingGrid(_ layout: MenuLayout) -> some View {
        let compact = layout.compact
        return VStack(alignment:.leading,spacing:compact ? 8 : 11) {
            if let meeting = s.meeting {
                garageChoices("Event",RaceMeeting.Preset.allCases,meeting.preset ?? .cup,layout,label:{ $0.rawValue }) {
                    s.configureMeeting(preset:$0)
                }
            }
            garageChoices("Race",[false,true],s.raceFormat.timed,layout,label:{ $0 ? "Timed" : "Laps" }) {
                if $0 != s.raceFormat.timed { s.raceFormat = $0 ? .minutes(5) : .laps(3) }
            }
            HStack(spacing:6) {
                Text("Length").foregroundStyle(Color.muted).frame(width:compact ? 76 : 96,alignment:.leading)
                Button { changeDistance(-1) } label: {
                    Image(systemName:"minus").frame(width:48,height:compact ? 37 : 43).background(Color.panel)
                }.disabled(s.raceFormat.amount <= 1).accessibilityLabel("Shorter race")
                Text(s.raceFormat.label).monospacedDigit().frame(maxWidth:.infinity).lineLimit(1).minimumScaleFactor(0.8)
                Button { changeDistance(1) } label: {
                    Image(systemName:"plus").frame(width:48,height:compact ? 37 : 43).background(Color.panel)
                }.disabled(s.raceFormat.amount >= 99).accessibilityLabel("Longer race")
            }.font(.system(size:compact ? 15 : 17,weight:.semibold))
            if s.raceFormat.timed {
                Text("Finish your lap when time expires.").font(.system(size:compact ? 14 : 16)).foregroundStyle(Color.muted)
            }
            if s.eventMode == .race {
                garageChoices("AI skill",RaceDifficulty.allCases,s.raceDifficulty,layout,label:{ $0.rawValue }) { s.raceDifficulty = $0 }
            }
        }
    }

    private func machine(_ layout: MenuLayout) -> some View {
        let vehicle = s.selectedVehicle
        let compact = layout.compact
        let label = s.eventTrack.garageLabel(for:vehicle)
        return garagePreview.frame(maxWidth:.infinity,maxHeight:.infinity)
            .overlay {
                LinearGradient(stops:[.init(color:.black.opacity(0.94),location:0),
                                      .init(color:.black.opacity(0.70),location:0.26),
                                      .init(color:.clear,location:0.57)],startPoint:.leading,endPoint:.trailing)
            }
            .overlay(alignment:.leading) {
                VStack(alignment:.leading,spacing:5) {
                    Text(label.name).font(.system(size:compact ? 32 : 41,weight:.black).italic())
                        .tracking(-1).lineLimit(1).minimumScaleFactor(0.74)
                    Text(label.detail).font(.system(size:compact ? 16 : 19,weight:.semibold))
                    if vehicle == .formula {
                        Text("8-speed · Formula "+String(s.retainedLab?.setup.year ?? 2026))
                    } else {
                        HStack(alignment:.firstTextBaseline,spacing:6) {
                            Text(String(units.reading(s.track.speedLimit(vehicle))))
                                .font(.system(size:compact ? 30 : 38,weight:.bold).monospacedDigit())
                            Text(units.rawValue+" limit").font(.system(size:compact ? 15 : 18,weight:.semibold))
                        }.foregroundStyle(Color.acid).padding(.top,compact ? 6 : 14)
                        Button { s.menu.append(.kartSetup) } label: {
                            Label("Kart setup",systemImage:"wrench.and.screwdriver")
                                .font(.system(size:compact ? 15 : 17,weight:.bold))
                                .padding(.horizontal,16).frame(height:42).background(Color.panel)
                        }.padding(.top,compact ? 10 : 18)
                    }
                }.frame(width:compact ? 225 : 290,alignment:.leading).padding(.leading,compact ? 18 : 28)
            }.clipped()
    }

    private func meetingBoard(_ meeting: RaceMeeting,_ layout: MenuLayout) -> some View {
        let small = layout.compact
        return VStack(alignment:.leading,spacing:small ? 9 : 14) {
            HStack {
                Image(systemName:"flag.checkered")
                Text("RACE ORDER").tracking(2)
                Spacer()
                Text(meeting.preset?.rawValue.uppercased() ?? "")
            }.font(.headline.italic()).foregroundStyle(Color.racingCream)
            ForEach(meeting.rounds.indices,id:\.self) { i in
                let round = meeting.rounds[i]
                HStack(spacing:12) {
                    Text(String(format:"%02d",i+1)).foregroundStyle(i == 0 ? Color.paddockGreen : Color.racingOrange)
                    Text(round.title).bold().italic()
                    Spacer()
                    Text(round.kind == .qualifying ? "\(meeting.qualifyingLaps) laps" : s.raceFormat.label)
                    if round.kind == .final && meeting.customRules?.finale == .double { Text("2×").bold() }
                }.font(.system(size:small ? 16 : 19,weight:.semibold))
                    .padding(.horizontal,18).frame(height:small ? 36 : 41)
                    .foregroundStyle(i == 0 ? Color.paddockGreen : Color.racingCream)
                    .background(i == 0 ? Color.racingCream : Color.paddockGreen,in:RacePlate())
            }
            if var rules = meeting.customRules {
                garageChoices("Qualify",RaceMeeting.Rules.Qualifier.allCases,rules.qualifier,layout,label:{ $0.rawValue }) {
                    rules.qualifier = $0
                    s.configureMeeting(preset:.custom,rules:rules)
                }
                garageChoices("Heat 2",RaceMeeting.Rules.SecondGrid.allCases,rules.second,layout,label:{ $0.rawValue }) {
                    rules.second = $0
                    s.configureMeeting(preset:.custom,rules:rules)
                }
                garageChoices("Points",RaceMeeting.Rules.Scoring.allCases,rules.scoring,layout,label:{ $0.rawValue }) {
                    rules.scoring = $0
                    s.configureMeeting(preset:.custom,rules:rules)
                }
                garageChoices("Final",RaceMeeting.Rules.Finale.allCases,rules.finale,layout,label:{ $0.rawValue }) {
                    rules.finale = $0
                    s.configureMeeting(preset:.custom,rules:rules)
                }
            }
            Text(meeting.customRules?.summary ?? meeting.preset?.rule ?? "")
                .font(.system(size:small ? 15 : 17,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
            if meeting.preset != .grandPrix {
                Text(meeting.pointsSummary).lineLimit(1).minimumScaleFactor(0.75).bold().italic().foregroundStyle(Color.ice)
            }
        }.padding(small ? 14 : 20).background(.black.opacity(0.76))
            .frame(maxWidth:small ? 420 : 490,maxHeight:.infinity,alignment:.topTrailing)
    }

    private func raceSetup(_ layout: MenuLayout) -> some View {
        HStack(spacing:layout.compact ? 24 : 36) {
            VStack(alignment:.leading,spacing:layout.compact ? 14 : 20) {
                Text(s.eventTrack.consumerTitle).font(.system(size:38,weight:.black,design:.rounded).italic())
                    .foregroundStyle(Color.racingCream).lineLimit(1).minimumScaleFactor(0.7)
                menuRow("Kart setup",s.selectedVehicle.rawValue,"wrench.and.screwdriver.fill") { s.menu.append(.kartSetup) }
                if s.eventMode == .race { startingGrid(layout) }
                garageChoices("Lights",[false,true],s.nightLighting,layout,label:{ $0 ? "Night" : "Standard" }) {
                    s.nightLighting = $0
                }
                modeTile("Start "+s.modeTitle.lowercased(),"flag.checkered",66) { s.startEvent() }
                    .padPrimary().padPreferred()
            }.frame(width:layout.compact ? 395 : 460)
            Spacer()
            if let meeting = s.meeting { meetingBoard(meeting,layout) }
        }.frame(maxHeight:.infinity).padding(.bottom,32)
    }

    func garage(_ layout: MenuLayout) -> some View {
        let compact = layout.compact
        return HStack(alignment:.top,spacing:compact ? 18 : 30) {
            VStack(alignment:.leading,spacing:compact ? 7 : 9) {
                ForEach(s.eventTrack.isGP ? [Vehicle.formula] : Vehicle.allCases.filter { $0 != .formula },id:\.self) { v in
                    let label = s.eventTrack.garageLabel(for:v)
                    let selected = v == s.selectedVehicle
                    menuRow(label.name,label.detail,selected ? "checkmark.circle.fill" : "circle") {
                        s.selectedVehicle = v
                        s.nav.focusPrimary()
                    }
                    .overlay(alignment:.leading) { if selected { Color.acid.frame(width:4).allowsHitTesting(false) } }
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .garageSelection(selected)
                    .onMenuHighlight { s.selectedVehicle = v }
                }
                if s.eventTrack.isGP, let lab = s.retainedLab {
                    menuRow("Car setup","Formula \(lab.setup.year)","wrench") { s.openPanel(.car) }
                }
                if s.eventMode?.isRace == true {
                    Divider().padding(.vertical,compact ? 6 : 13)
                    startingGrid(layout)
                }
            }.frame(width:compact ? 328 : min(410,layout.width*0.286))
            VStack(alignment:.leading,spacing:compact ? 8 : 11) {
                if let meeting = s.meeting {
                    Text(meeting.preset?.rule ?? "")
                        .font(.callout.bold())
                    Text("Each race  ·  "+s.raceFormat.label+"  /  10–7–5–3 points").foregroundStyle(Color.ice)
                }
                machine(layout)
                if s.track.venue.isIndoor {
                    Label("Indoor · Dry surface · Slicks",systemImage:"building.2")
                        .font(.system(size:17,weight:.semibold)).foregroundStyle(Color.muted).frame(height:42)
                } else if s.track.dryOnly {
                    Label("Mixed circuit · Dry only · Slicks",systemImage:"sun.max")
                        .font(.system(size:17,weight:.semibold)).foregroundStyle(Color.muted).frame(height:42)
                    garageChoices("Light",TimeOfDay.allCases,s.eventConditions.timeOfDay,layout,label:{ $0.rawValue }) { s.eventConditions.timeOfDay = $0 }
                } else {
                    garageChoices("Weather",TrackWeather.allCases,s.eventConditions.weather,layout,label:{ $0.title }) { s.chooseWeather($0) }
                    garageChoices("Light",TimeOfDay.allCases,s.eventConditions.timeOfDay,layout,label:{ $0.rawValue }) { s.eventConditions.timeOfDay = $0 }
                    garageChoices("Tyres",TyreFitment.allCases,s.eventConditions.tyres,layout,label:{ $0.rawValue }) { s.eventConditions.tyres = $0 }
                }
                HStack {
                    if s.eventTrack.hasTerrain && (s.terrainStore.loading || s.terrainStore.grid == nil) {
                        terrainStatus
                    } else if s.eventMode == .duel {
                        Text("Controllers  \(s.padCount) / 2").foregroundStyle(Color.muted)
                    } else if !s.track.dryOnly && s.eventConditions.tyres != s.eventConditions.weather.recommendedTyres {
                        Label(s.eventConditions.weather.recommendedTyres.rawValue+" recommended",systemImage:"exclamationmark.triangle")
                            .foregroundStyle(Color.orange)
                    } else {
                        let distance = s.eventMode?.isRace == true && !s.raceFormat.timed ?
                            s.track.length*Float(s.raceFormat.amount) : s.track.length
                        Label(String(format:"%.2f km",distance/1000)+(distance == s.track.length ? " per lap" : " race distance"),
                              systemImage:"flag.checkered").foregroundStyle(Color.muted)
                    }
                    Spacer(minLength:4)
                    Button {
                        if s.eventMode == .online { s.saveOnlineGrid() }
                        else { s.startEvent() }
                    } label: {
                        HStack(spacing:18) {
                            Text(s.eventMode == .online ? "Use this setup" : "Start "+(s.modeTitle.lowercased()))
                            Image(systemName:"arrow.right")
                        }.font(.system(size:compact ? 17 : 20,weight:.bold))
                        .padding(.horizontal,26).frame(minHeight:compact ? 49 : 56)
                        .foregroundStyle(Color.acid).background(Color.panel)
                    }.padPrimary().padPreferred()
                        .disabled((s.eventTrack.hasTerrain && s.terrainStore.loading) || (s.eventMode == .duel && !s.enoughControllers))
                }.font(.system(size:compact ? 15 : 17,weight:.semibold))
            }
        }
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
                let cap = s.track.speedLimit(.electric)/s.track.electricPower.speedFraction*power.speedFraction
                let limit = inEvent ? "\(units.label(cap)) at this track" : "\(top)% of the venue speed limit"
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

    private func settingsSection<Items: View>(_ number: String,_ name: String,
                                               @ViewBuilder body: () -> Items) -> some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:12) {
                Text(number).font(.system(size:15,weight:.bold,design:.monospaced)).foregroundStyle(Color.racingOrange)
                Text(name.uppercased()).font(.system(size:16,weight:.bold)).tracking(1)
                Rectangle().fill(Color.dim).frame(height:1)
            }
            body()
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    var settingsPanel: some View {
        HStack(alignment:.top,spacing:30) {
            VStack(alignment:.leading,spacing:26) {
                settingsSection("01","Driving") {
                    if s.second != nil { Text("Player 1 and Player 2 use separate gamepads.") }
                    else { options("Input",Session.Source.allCases,selected:s.source,initialFocus:true,label:{ $0.rawValue }) { s.chooseInput($0) } }
                    options("Camera",s.lab == nil ? s.drivingCameras : [.driver,.chase],selected:s.lab?.camera ?? s.camera,label:{ $0.rawValue }) { camera in
                        if let lab = s.lab { lab.camera = camera } else { s.chooseCamera(camera) }
                    }
                    options("Speed",SpeedDisplay.allCases,selected:units,label:{ $0.rawValue }) { units = $0 }
                    menuRow("Assists","Racing line, kart lean and electric power","steeringwheel") { s.menu.append(.assists) }
                }
                settingsSection("02","Audio") {
                    options("Sound",[false,true],selected:s.soundEnabled,label:{ $0 ? "On" : "Off" }) { if s.soundEnabled != $0 { s.toggleSound() } }
                    if s.soundEnabled {
                        options("Volume",[Float(0.4),0.8,1],selected:s.soundVolume,label:{ "\(Int(($0*100).rounded()))%" }) { s.soundVolume = $0 }
                        options("Impacts",ImpactLevel.allCases,selected:impacts,label:{ $0.rawValue }) { impacts = $0 }
                        HStack {
                            if !s.soundOutput.isEmpty { Text(s.soundOutput).foregroundStyle(Color.muted).lineLimit(1) }
                            Spacer()
                            Button("Test sound") { s.testSoundOutput() }.foregroundStyle(Color.acid).padding(4)
                        }
                    }
                    if !s.soundError.isEmpty { Text(s.soundError).foregroundStyle(.orange).font(.callout).lineLimit(3).help(s.soundError) }
                }
            }.frame(minWidth:478,maxWidth:.infinity)
            VStack(alignment:.leading,spacing:26) {
                settingsSection("03","Controls & display") {
                    if s.menu.first == .pause && s.eventMode == .trial {
                        menuRow("Choose ghost",s.trial.pace.rawValue,"stopwatch") { s.menu.append(.ghosts) }
                    }
                    menuRow("Controls and wheel","Bindings, force feedback and live input","steeringwheel") { s.settings = true }
                    menuRow("Driving preferences","Graphics, HUD, ghost and seat position","wrench") { s.openPanel(.display) }
                }
                settingsSection("04","Gamepad") {
                    StickResponsePicker(s:s)
                }
            }.frame(maxWidth:.infinity)
        }.frame(maxWidth:1210)
    }
    private var pitBoard: some View {
        HStack(spacing:30) {
            VStack(alignment:.leading,spacing:12) {
                Text(s.drive.outsideVenue ? "OFF COURSE  /  RESUME TO RETURN" : "PAUSED").tracking(3).bold().foregroundStyle(Color.racingOrange)
                Text(s.eventTrack.consumerTitle).font(.system(size:36,weight:.black,design:.rounded).italic())
                    .lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Color.racingCream).padding(.bottom,12)
                ForEach(s.eventMenuActions,id:\.self) { action in
                    Button { s.performEventAction(action) } label: {
                        GridAction(name:action.rawValue,icon:action.icon,height:66,selected:s.selectedEventAction == action)
                    }.buttonStyle(.plain).onHover { if $0 { s.selectedEventAction = action } }
                     .accessibilityAddTraits(s.selectedEventAction == action ? .isSelected : [])
                }
            }.frame(width:365)
            Spacer(minLength:0)
            VStack(alignment:.leading,spacing:9) {
                HStack {
                    Text("SESSION").tracking(2)
                    Spacer()
                    Text("LAP  "+String(s.drive.laps+1))
                }.font(.headline.italic()).foregroundStyle(Color.racingCream).padding(12)
                    .background(Color.paddockGreen,in:RacePlate())
                pauseDetails
                cornerReview
                pauseConditions
            }.frame(maxWidth:460).font(.system(size:14))
        }.padding(.bottom,24)
    }
    var eventMenu: some View {
        VStack(alignment:.leading,spacing:12) {
            if s.eventMode == .online { Text("Room relay"+(s.online.roundTripMS.map { " · "+String($0)+" ms" } ?? "")+" · Race clock running").foregroundStyle(Color.acid) }
            if s.second != nil && !s.enoughControllers { Text("Reconnect both controllers to resume.").foregroundStyle(.orange) }
            if s.drive.retired && s.raceEvent?.playerFinish == nil { Text(s.second == nil ? "Retired with crash damage." : "Player 1 retired with crash damage.").foregroundStyle(.orange) }
            if s.second?.drive.retired == true && s.second?.finish == nil { Text("Player 2 retired with crash damage.").foregroundStyle(.orange) }
            eventButtons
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
        VStack(spacing:6) {
            ForEach(s.eventMenuActions,id:\.self) { action in
                let focused = s.selectedEventAction == action
                Button { s.performEventAction(action) } label: {
                    HStack(spacing:14) {
                        Image(systemName:action.icon).frame(width:22).foregroundStyle(Color.acid)
                        Text(action.rawValue).font(.system(size:18,weight:.semibold))
                        Spacer()
                        if [.settings,.assists,.ghosts,.sessionInfo].contains(action) {
                            Image(systemName:"chevron.right").font(.caption)
                        }
                    }.padding(.horizontal,16).frame(height:52)
                     .background(Color.panel.opacity(0.9),in:RoundedRectangle(cornerRadius:6))
                     .menuFocus(focused)
                }.accessibilityAddTraits(focused ? .isSelected : [])
                 .onHover { if $0 { s.selectedEventAction = action } }
            }
        }.buttonStyle(.plain).frame(width:330)
    }
    @ViewBuilder private var cornerReview: some View {
        if s.eventMode == .trial || !s.trial.cornerSplits.isEmpty || s.trial.lastCornerLap != nil {
            CornerLossReview(trial:s.trial,plan:s.course.mapPlan,lapNumber:s.drive.laps+1)
        }
    }
    private var pauseDetails: some View {
        VStack(alignment:.leading,spacing:10) {
            if s.eventMode == .trial {
                LapHighlights(records:s.trial.records,last:s.drive.lastTime,valid:s.drive.lastWasClean)
            } else if s.raceEvent != nil {
                RaceClassification(session:s)
            }
        }
    }
}

private struct SpinningCircuit: View {
    let track: Circuit
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/24)) { tick in
            CircuitDiagram(track:track,angle:Float(tick.date.timeIntervalSince(start))*0.16)
                .shadow(color:.black,radius:3)
        }
    }
}

struct CircuitDiagram: View {
    let track: Circuit
    var angle: Float? = nil
    private static let plans: [Venue:[[V]]] = [
        .monarto: KartLayout.monartoA.siteRoads,
        .theBend: KartLayout.bendGP.siteRoads
    ]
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
            // Hold the whole facility in frame while browsing its layouts.
            // Each variant is calibrated about its own timing stripe.
            let roads: [[V]]
            if let layout = track.kartLayout, let site = track.siteFrame {
                roads = Self.plans[layout.venue,default:[]].map { route in
                    route.map { pixel in
                        let p = site.point(pixel)
                        return V(dot(p,right),-dot(p,up))
                    }
                }
            } else { roads = [] }
            let bounds = roads.isEmpty ? points + outline : roads.flatMap { $0 }
            let low = bounds.reduce(points[0],simd_min), high = bounds.reduce(points[0],simd_max)
            let scale = min((w-min(55,w*0.14))/max(1,high.x-low.x),(h-min(48,h*0.29))/max(1,high.y-low.y))
            let center = (low+high)/2
            let axis = V(cos(angle ?? 0),sin(angle ?? 0))
            let radius = angle == nil ? 1 : sqrt(bounds.reduce(Float(1)) { max($0,length_squared($1-center)) })
            let spinScale = min(w-54,(h-50)/0.74)/(2*radius)
            func project(_ point: V) -> CGPoint {
                let offset = point-center
                let p: V
                if angle != nil {
                    p = V(dot(offset,axis),dot(offset,left(axis))*0.74)*spinScale+V(w,h)/2
                } else {
                    p = offset*scale+V(w,h)/2
                }
                return CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))
            }
            func xy(_ i: Int) -> CGPoint { project(points[i%points.count]) }
            if !roads.isEmpty {
                var base = Path()
                for road in roads where !road.isEmpty {
                    base.move(to:project(road[0]))
                    for p in road.dropFirst() { base.addLine(to:project(p)) }
                }
                ctx.stroke(base,with:.color(.black.opacity(0.60)),style:StrokeStyle(lineWidth:6,lineJoin:.round))
                ctx.stroke(base,with:.color(Color(white:0.54)),style:StrokeStyle(lineWidth:2.7,lineJoin:.round))
                var course = Path()
                course.move(to:xy(0))
                for i in points.indices { course.addLine(to:xy(i)) }
                course.closeSubpath()
                ctx.stroke(course,with:.color(.black.opacity(0.82)),style:StrokeStyle(lineWidth:7,lineJoin:.round))
            }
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
            let colours = track.venue.isIndoor ? [Color.mint,.racingOrange,.racingCream] : CircuitMapPlan.sectorColours
            for sector in 0..<3 {
                let a = points.count*sector/3, b = points.count*(sector+1)/3
                var line = Path(); line.move(to:xy(a))
                for i in stride(from:a+1,through:b,by:2) { line.addLine(to:xy(i)) }
                line.addLine(to:xy(b))
                if angle != nil {
                    ctx.stroke(line.applying(.init(translationX:0,y:3)),with:.color(.paddockGreen),
                               style:StrokeStyle(lineWidth:7,lineCap:.round,lineJoin:.round))
                }
                ctx.stroke(line,with:.color(colours[sector]),style:StrokeStyle(lineWidth:track.venue.isIndoor ? 6 : 4,lineCap:.round,lineJoin:.round))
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
            // Paint labels last. On rotating plans the cream sector can
            // pass under any upright label, so give each its own dark key.
            func mark(_ name:String,_ anchor:CGPoint,_ offset:CGFloat) {
                let pos = CGPoint(x:anchor.x,y:anchor.y+offset)
                if angle != nil {
                    let width: CGFloat = name == "START" ? 44 : 21
                    let box = CGRect(x:pos.x-width/2,y:pos.y-7,width:width,height:14)
                    ctx.fill(Path(roundedRect:box,cornerRadius:4),with:.color(.black.opacity(0.87)))
                }
                ctx.draw(Text(name).font(.caption2.bold()).foregroundColor(.white),at:pos)
            }
            for i in 0..<3 {
                mark("S"+String(i+1),xy(points.count*(2*i+1)/6),angle == nil ? -11 : 0)
            }
            mark("START",p,13)
        }.accessibilityLabel(EventTrack.publicLabel(track.name)+", three sectors"+(track.kartLayout == nil ? "" : ", other routes in grey"))
    }
}


struct GridAction: View {
    let name: String
    let icon: String
    let height: CGFloat
    var detail = ""
    var selected = false
    @Environment(\.racingFocus) private var focused
    var body: some View {
        let on = focused || selected
        HStack(spacing:14) {
            Image(systemName:icon).frame(width:26).foregroundStyle(on ? Color.paddockGreen : .racingOrange)
            VStack(alignment:.leading,spacing:3) {
                Text(name).font(.system(size:height >= 65 ? 24 : 18,weight:.black).italic())
                if !detail.isEmpty { Text(detail).font(.system(size:13,weight:.medium)).opacity(0.85) }
            }.lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength:0)
            if on { Image(systemName:"chevron.right.2").bold() }
        }.padding(.horizontal,28).frame(height:height)
            .foregroundStyle(on ? Color.paddockGreen : .racingCream)
            .background {
                ZStack(alignment:.trailing) {
                    on ? Color.racingCream : Color.black.opacity(0.62)
                    Chequer().frame(width:75).foregroundStyle(on ? Color.paddockGreen : .racingCream).opacity(on ? 0.14 : 0.05)
                }.clipShape(RacePlate())
                 .background(RacePlate().fill(on ? Color.racingOrange : .clear).offset(y:4))
            }.contentShape(RacePlate()).padding(.trailing,on ? 0 : 16)
    }
}

private struct DeckPreview: View {
    let track: Circuit
    let still: Bool
    @State private var start = Date()
    var body: some View {
        let samples = (0..<256).map { i -> SIMD3<Float> in
            let station = track.length*Float(i)/256
            let point = track.section(station).point
            return SIMD3(point,track.height(at:point,station:station))
        }
        let apron = PitApron(track.deckRoute)
        let center = samples.reduce(.zero,+)/Float(samples.count)
        let radius = samples.map { distance(V($0.x,$0.y),V(center.x,center.y)) }.max() ?? 1
        TimelineView(.animation(minimumInterval:1/24,paused:still)) { tick in
            let angle: Float = still ? 0.48 : 0.48+Float(tick.date.timeIntervalSince(start))*0.16
            Canvas { ctx,size in
                let scale = Float(min(size.width*0.45,size.height*0.52))/max(radius,1)
                let right = SIMD3<Float>(cos(angle),sin(angle),0)
                let up = SIMD3<Float>(-sin(angle),cos(angle),0)
                // Orthographic cutaway. Exaggerate vertical separation for readability.
                func project(_ p: SIMD3<Float>) -> CGPoint {
                    let x = dot(p-center,right)*scale
                    let y = (dot(p-center,up)*0.58+(p.z-center.z)*2.6)*scale
                    return CGPoint(x:size.width/2+CGFloat(x),y:size.height/2-CGFloat(y))
                }
                let points = samples.map(project)
                let width = max(6,min(size.width,size.height)*0.027)
                if let apron {
                    var area = Path()
                    area.addLines(apron.corners.map { project(SIMD3($0,0)) })
                    area.closeSubpath()
                    ctx.fill(area,with:.color(.purple.opacity(0.85)))
                    ctx.stroke(area,with:.color(Color(red:0.84,green:0.70,blue:1)),lineWidth:1.5)
                }
                // Stroke continuous decks bottom-up so internal joins have no shadow seams.
                for upper in [false,true] {
                    var path = Path()
                    var open = false
                    for i in samples.indices {
                        guard (samples[i].z > center.z) == upper else { open = false; continue }
                        if !open { path.move(to:points[i]); open = true }
                        path.addLine(to:points[(i+1)%points.count])
                    }
                    ctx.stroke(path.applying(.init(translationX:0,y:width*0.45)),with:.color(.paddockGreen),
                               style:.init(lineWidth:width*1.2,lineCap:.round,lineJoin:.round))
                    ctx.stroke(path,with:.color(upper ? .racingOrange : .racingCream),
                               style:.init(lineWidth:width,lineCap:.round,lineJoin:.round))
                }
                let p = points[0]
                let marker = CGRect(x:p.x-width*0.65,y:p.y-width*0.65,width:width*1.3,height:width*1.3)
                ctx.fill(Path(ellipseIn:marker),with:.color(.cyan))
                ctx.stroke(Path(ellipseIn:marker),with:.color(.paddockGreen),lineWidth:1.5)
            }.shadow(color:.black,radius:3)
        }.overlay(alignment:.bottomTrailing) {
            HStack {
                Label("Lower",systemImage:"minus").foregroundStyle(Color.racingCream)
                Label("Upper",systemImage:"minus").foregroundStyle(Color.racingOrange)
                if apron != nil {
                    Label("Pits",systemImage:"rectangle.fill").foregroundStyle(Color(red:0.84,green:0.70,blue:1))
                }
                Label("Start",systemImage:"circle.fill").foregroundStyle(.cyan)
            }.font(.headline.italic()).padding(12).background(.black.opacity(0.68),in:RacePlate())
        }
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
        let t = clamp(Float(now.timeIntervalSince(began))/0.85)
        return origin+(target.camera-origin)*(t*t*(3-2*t))
    }
    mutating func select(_ shot: HomeShot,at now: Date) {
        origin = camera(at:now)
        target = shot
        began = now
    }
}

private struct HomeShowroom: View {
    let scene: Scene
    let shot: HomeShot
    let preview: Bool
    let frozen: Bool
    @Environment(\.scenePhase) private var phase
    @State private var move: ShowroomMove?
    @State private var opened = Date()
    var body: some View {
        let still = preview || frozen || phase != .active
        TimelineView(.animation(minimumInterval:1.0/30,paused:still)) { tick in
            let camera = still ? shot.camera : move?.camera(at:tick.date) ?? shot.camera
            let t = Float(tick.date.timeIntervalSince(opened))
            let drift = Q(0.105*sin(t*0.38),0.032*sin(t*0.47),0.055*sin(t*0.29),0)
            CameraView(scene:framed(still ? camera : camera+drift),preview:preview)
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
