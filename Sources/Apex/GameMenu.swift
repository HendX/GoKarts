import SwiftUI
import RacingCore
import simd

struct GameMenu: View {
    @Bindable var s: Session
    let page: GamePage
    @AppStorage(ImpactLevel.key) private var impacts = ImpactLevel.normal
    @AppStorage(SpeedDisplay.key) private var units = SpeedDisplay.metric
    @AppStorage(RenderQuality.preference) private var quality = RenderQuality.balanced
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
        case .audio: return SettingsCategory.audio.rawValue
        case .display: return SettingsCategory.display.rawValue
        case .assists: return SettingsCategory.assists.rawValue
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
            if page == .tracks || (s.features.electricOnly && page == .vehicles && !preview) {
                TrackBackdrop(s:s,preview:preview,garage:page == .vehicles ? garageScene(at:32) : nil)
            }
            if page == .tracks {
                if s.features.electricOnly { CircuitLivery(lowStripes:true) } else {
                LinearGradient(stops:[.init(color:.black.opacity(0.93),location:0),
                                      .init(color:.black.opacity(0.60),location:0.30),
                                      .init(color:.clear,location:1)],startPoint:.leading,endPoint:.trailing)
                LinearGradient(colors:[.black.opacity(0.48),.clear,.black.opacity(0.10),.black.opacity(0.90)],startPoint:.top,endPoint:.bottom)
                }
            }
            if page == .home || page == .pause || page == .finish {
                if page == .home && s.features.electricOnly {
                    HomeRace(scene:displayScene,preview:preview,
                                 frozen:studio || reduceMotion).allowsHitTesting(false)
                } else {
                    CameraView(scene:page == .home ? displayScene : s.drivingScene,preview:preview)
                        .allowsHitTesting(false)
                }
                LinearGradient(colors:[Color.base,Color.base.opacity(page == .home ? 0.55 : 0.84),Color.base.opacity(0.06)],startPoint:.leading,endPoint:.trailing)
            }
            if s.features.electricOnly && page != .tracks {
                if page == .vehicles && preview && s.eventMode == .trial {
                    HomeRace(scene:displayScene,preview:true,frozen:true,traffic:s.trialTraffic)
                } else if (page == .vehicles && preview) || page == .kartPicker {
                    garagePreview.allowsHitTesting(false)
                }
                CircuitLivery()
            }
            ConsoleLayer { layout in
                content(layout)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .overlay(alignment:.topTrailing) {
                        if page == .home {
                            VStack(alignment:.trailing,spacing:10) {
                                Text(Self.buildLabel)
                                if s.nav.showPadHints && !s.nav.wheelHints {
                                    Text("↕ Move    Ⓐ Select").padding(.horizontal,16).padding(.vertical,8)
                                        .background(.black.opacity(0.75),in:RacePlate())
                                }
                            }
                                .font(.system(size:15,weight:.bold).monospacedDigit())
                                .foregroundStyle(Color.racingCream)
                                .shadow(color:.black,radius:3,y:1)
                                .padding(.trailing,layout.inset)
                                .padding(.top,layout.compact ? 22 : 32)
                                .allowsHitTesting(false)
                        }
                    }
                    .padSurface(s.nav,active:!studio && s.menu.last == page && page != .pause && page != .finish && s.panel == nil && !s.settings)
                    .modifier(MenuEntrance(enabled:!preview && !reduceMotion))
                    .id(page)
            }
        }
        .overlay { if studio { DriverStudio(store:club,session:s) { studio = false } } }
        .onChange(of:club.equipped,initial:true) { _,look in
            if s.features.electricOnly && !preview { s.identity = look }
        }
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var titledPage: Bool {
        s.features.electricOnly && [.settings,.audio,.display,.assists,.ghosts,.kartPicker,.kartSetup,.finish].contains(page)
    }

    private func header(_ layout: MenuLayout) -> some View {
        HStack(spacing:24) {
            if s.features.electricOnly {
                MenuMasthead(title:page == .finish ? RaceOrder.screenTitle(qualifying:s.meeting?.qualifying == true) : titledPage ? title : s.modeTitle,
                             height:page == .finish ? 44 : 68, back:page == .finish ? nil : { s.menuBack() })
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
            if s.nav.showPadHints && !s.nav.wheelHints && s.features.electricOnly && [.tracks,.vehicles,.kartPicker,.kartSetup].contains(page) {
                Text(page == .tracks ? "← → Circuit    ↑ Options    Ⓐ Select    Ⓑ Back" : "↕ ↔ Move    Ⓐ Select    Ⓑ Back")
                    .font(.system(size:16,weight:.bold)).foregroundStyle(Color.racingCream)
                    .lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal,16).padding(.vertical,8)
                    .background(.black.opacity(0.75),in:RacePlate())
            }
            if page == .finish, let identity = s.identity { Text(identity.badge).bold() }
            if s.prototypeOnDisplay { CircuitLabBadge() }
            if page == .settings && s.features.researchAccess { CopyDiagnosticsButton(session:s) }
            if page == .home {
                Label(s.source.rawValue,systemImage:s.source == .keyboard ? "keyboard" : s.source == .gamepad ? "gamecontroller" : "steeringwheel")
                    .font(.system(size:15,weight:.semibold))
            } else if (!s.features.electricOnly || [.settings,.assists,.audio,.display,.ghosts].contains(page)) && page != .pause && page != .finish {
                Button { s.menuBack() } label: {
                    Label("Back",systemImage:s.nav.showPadHints && !s.nav.wheelHints ? "b.circle" : "chevron.left").font(.system(size:15,weight:.semibold))
                        .padding(.horizontal,12).frame(height:36).background(Color.dim)
                }.buttonStyle(.plain)
            }
        }.frame(height:s.features.electricOnly ? (page == .finish ? 44 : 68) : 40)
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
                } else if page != .home && page != .finish && !titledPage {
                    VStack(alignment:.leading,spacing:4) {
                        Text(title).font(.raceHeading(compact ? 38 : 48)).tracking(-1).foregroundStyle(Color.racingCream)
                    }
                }
            }
            switch page {
            case .home: home(layout)
            case .online: OnlineLobby(s:s,compact:compact,preview:preview)
            case .clubRecords: RobinsonRecordsView { s.menuBack() }
            case .tracks:
                if s.features.electricOnly { circuitBrowser(layout) } else { trackPicker }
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
            case .kartSetup: kartSettings.padPanel()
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
            case .settings: settingsPanel.padPanel()
            case .audio: audioPanel.padPanel()
            case .display: displayPanel.padPanel()
            case .assists: assistsPanel.padPanel()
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
            if s.features.electricOnly {
                Divider().padding(.vertical,7)
                modeTile("Garage","paintbrush.fill",row*0.74,shot:.driver) { studio = true }
            }
            modeTile("Settings","slider.horizontal.3",row*0.74,shot:.settings) { s.menu.append(.settings) }
        }.frame(width:compact ? 425 : 495).frame(maxWidth:.infinity,alignment:.leading)
    }

    private func modeTile(_ name: String,_ icon: String,_ height: CGFloat,shot: HomeShot? = nil,
                          _ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            GridAction(name:name,icon:icon,height:height,padConfirm:s.nav.showPadHints && !s.nav.wheelHints)
        }.environment(\.racingTile,true)
         .transformPreference(Targets.self) { items in
             for i in items.indices { items[i].homeShot = s.features.electricOnly ? shot : nil }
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
                    let ideal: CGFloat = 60
                    let height = CircuitViewport.height(available.size.height,stride:ideal,count:s.trackSites.count)
                    catalogue(rowHeight:ideal).id(s.circuitFilter).id(s.national)
                        .frame(height:height)
                }
            }.frame(width:320)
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
                circuitDetails(circuit)
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.trailing)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).padding(.top,8)
    }

    private func circuitBrowser(_ layout: MenuLayout) -> some View {
        let circuit = s.previewCircuit
        let sites = s.trackSites
        let index = sites.firstIndex { $0.siteName == s.eventTrack.siteName } ?? 0
        return VStack(spacing:10) {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:10) {
                    let menu = s.offlineMenu
                    HStack(spacing:4) {
                        ForEach(menu.filters,id:\.self) { f in
                            Button { s.cycleOfflineFilter(f) } label: {
                                VenueFilterLabel(filter:f,value:menu.choices[f],focused:false,size:14)
                            }.catalogueTarget(.facet(NationalFacet(rawValue:f.rawValue.capitalized)!))
                        }
                    }
                    circuitDetails(circuit)
                    if circuit.deckRoute != nil {
                        DeckPreview.legendView.padding(.top,8)
                    }
                }.frame(width:335,alignment:.leading)
                CircuitShowcase(circuit:circuit,still:preview || reduceMotion)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            VenueCounter(index:index,count:sites.count,size:15)
            GeometryReader { bounds in
                // Leave part of the next tile visible even at window breakpoints.
                let slots = max(1,floor(bounds.size.width/215))
                let stride = bounds.size.width/(slots+0.36)
                catalogue(rowHeight:stride,horizontal:true)
            }.frame(height:140)
                // Extend only the strip past the reading column, including on ultrawides.
                .padding(.horizontal,-layout.inset-(layout.viewportWidth-layout.width)/2)
        }
    }

    @ViewBuilder private func circuitDetails(_ circuit: Circuit) -> some View {
        if circuit.worldCircuit == .nuriootpa {
            Button("Club lap records") { s.menu.append(.clubRecords) }
        }
        if s.features.electricOnly {
            VenueSummary(site:s.eventTrack,circuit:circuit,size:47)
        } else {
            if let location = s.eventTrack.locationLabel {
                let region = location.hasPrefix(s.eventTrack.consumerTitle+", ") ? String(location.dropFirst(s.eventTrack.consumerTitle.count+2)) : location
                Text(s.eventTrack.isMoorePark ? "New South Wales" : s.eventTrack == .world(.oxley) ? "Queensland" : region == "SA" ? "South Australia" : region == "WA" ? "Western Australia" : region).font(.headline).foregroundStyle(.cyan)
            }
            Text(s.eventTrack.consumerTitle).font(.raceHeading(s.features.electricOnly ? 47 : 39)).foregroundStyle(Color.racingCream)
                .multilineTextAlignment(s.features.electricOnly ? .leading : .trailing).lineLimit(2).minimumScaleFactor(0.75)
            if s.eventTrack.admission != .study {
                let turns = circuit.worldCircuit == .mooreSprint ? "9 numbered turns" : "\(circuit.corners.count) turns"
                Text("\(Int(circuit.length.rounded())) m   /   \(turns)")
                    .font(.headline.monospacedDigit()).foregroundStyle(.white.opacity(0.88))
            }
            if let route = circuit.deckRoute {
                Text(route == .warrington ? "3 levels" : "2 levels").font(.headline.monospacedDigit())
            }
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
                        VenueLayoutLabel(name:layout.routeLabel,selected:route == layout,size:15)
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
        }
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

    private func catalogue(rowHeight: CGFloat,horizontal: Bool = false) -> some View {
        let sites = s.trackSites
        let selection = sites.first { $0.siteName == s.eventTrack.siteName }
        let initial = selection.flatMap { sites.firstIndex(of:$0) } ?? 0
        return GeometryReader { bounds in
            let span = CGFloat(sites.count)*rowHeight
            let size = horizontal ? CGSize(width:span,height:bounds.size.height) : CGSize(width:bounds.size.width,height:span)
            let document = catalogueRows(sites,rowHeight:rowHeight,horizontal:horizontal)
                .frame(width:size.width,height:size.height).environment(\.colorScheme,.dark)
            if preview {
                let end = CGFloat(initial+1)*rowHeight
                let x = min(max(0,span-bounds.size.width),max(0,end+0.32*rowHeight-bounds.size.width))
                document.offset(x:horizontal ? -x : 0,y:horizontal ? 0 : -max(0,end-bounds.size.height))
                    .preference(key:Targets.self,value:selection.map { site in
                        [PadTarget(id:Self.rowIDs[site]!,rect:.zero,preferred:true,press:{ chooseSite(site) })]
                    } ?? [])
            } else {
                let origin = bounds.frame(in:.named("padSurface")).origin
                NativeList(document:document,size:size,initialRow:initial,rowHeight:rowHeight,
                           position:scrollPosition,horizontal:horizontal)
                    .preference(key:Targets.self,value:sites.enumerated().map { index,item in
                        let delta = CGFloat(index)*rowHeight-scrollPosition.offset
                        let rect = horizontal
                            ? CGRect(x:origin.x+delta,y:origin.y,width:rowHeight,height:size.height)
                            : CGRect(x:origin.x,y:origin.y+delta,width:size.width-7,height:rowHeight)
                        return PadTarget(id:Self.rowIDs[item]!,rect:rect,preferred:item == selection,listIndex:index,
                                         catalogue:horizontal ? .strip : nil,highlight:{
                                             s.browseSite(item)
                                             guard s.nav.stepping else { return }
                                             if horizontal { scrollPosition.revealTile(index,stride:rowHeight) }
                                             else { scrollPosition.reveal(index,height:rowHeight) }
                                         },press:{ chooseSite(item) })
                    })
            }
        }.clipped()
    }

    private func chooseSite(_ item: EventTrack) {
        if s.features.electricOnly {
            s.selectCatalogueCircuit(item)
            return
        }
        s.browseSite(item)
        if case .layout = item { s.nav.focusPrimary() }
        else if item == .deck(.nitro) { s.nav.focusPrimary() }
        else { s.enterGarage() }
    }

    private func catalogueRows(_ sites: [EventTrack],rowHeight: CGFloat,horizontal: Bool) -> some View {
        let layout = horizontal ? AnyLayout(HStackLayout(spacing:0)) : AnyLayout(VStackLayout(alignment:.leading,spacing:0))
        return layout {
            ForEach(sites,id:\.self) { item in
                let selected = item.siteName == s.eventTrack.siteName
                let id = Self.rowIDs[item]!
                Button { chooseSite(item) } label: {
                    if s.features.electricOnly {
                        CircuitTile(site:item,kart:s.features.kart(for:item),focused:s.nav.focus == id || s.nav.focus == nil && selected)
                            .padding(.horizontal,3).padding(.bottom,10).transaction { if preview { $0.disablesAnimations = true } }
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
                    .frame(width:horizontal ? rowHeight : nil,height:horizontal ? nil : rowHeight)
            }
        }.padding(.trailing,horizontal ? 0 : 7)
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
        if s.features.electricOnly {
            HomeShowroom(scene:garageScene(at:32),shot:.trial,preview:preview,frozen:reduceMotion)
        } else if !preview && !s.track.dryOnly && s.eventConditions.weather.water > 0.5 {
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
            }.padRow(title)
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
                    SettingChoice(text:label(value),selected:on,compact:compact)
                }.environment(\.racingTile,true)
                .padCurrent(on)
                .accessibilityLabel(title+", "+label(value))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }.font(.system(size:compact ? 15 : 17,weight:.semibold))
         .accessibilityElement(children:.contain).padRow(title)
    }

    private func startingGrid(_ layout: MenuLayout) -> some View {
        let compact = layout.compact
        return VStack(alignment:.leading,spacing:compact ? 8 : 11) {
            ForEach(RaceSetupField.rows(event:s.meeting?.preset,inlineRules:true),id:\.self) { field in
                switch field {
                case .preset:
                    garageChoices(field.rawValue,RaceMeeting.Preset.allCases,s.meeting?.preset ?? .initial,layout,label:{ $0.rawValue }) {
                        s.configureMeeting(preset:$0)
                    }
                case .rules: EmptyView() // The adjacent meeting board owns these controls.
                case .format:
                    garageChoices(field.rawValue,[false,true],s.raceFormat.timed,layout,label:RaceFormat.modeLabel) {
                        s.raceFormat = s.raceFormat.selecting(timed:$0)
                    }
                case .length:
                    HStack(spacing:6) {
                        Text(field.rawValue).foregroundStyle(Color.muted).frame(width:compact ? 76 : 96,alignment:.leading)
                        Button { changeDistance(-1) } label: {
                            Image(systemName:"minus").frame(width:48,height:compact ? 37 : 43).background(Color.panel)
                        }.disabled(s.raceFormat.amount <= RaceFormat.lengths.lowerBound).accessibilityLabel("Shorter race")
                        Text(s.raceFormat.label).monospacedDigit().frame(maxWidth:.infinity).lineLimit(1).minimumScaleFactor(0.8)
                        Button { changeDistance(1) } label: {
                            Image(systemName:"plus").frame(width:48,height:compact ? 37 : 43).background(Color.panel)
                        }.disabled(s.raceFormat.amount >= RaceFormat.lengths.upperBound).accessibilityLabel("Longer race")
                    }.font(.system(size:compact ? 15 : 17,weight:.semibold)).padRow(field.rawValue)
                    if s.raceFormat.timed {
                        Text(RaceFormat.timedHint).font(.system(size:compact ? 14 : 16)).foregroundStyle(Color.muted)
                    }
                case .skill:
                    if s.eventMode == .race {
                        garageChoices(field.rawValue,RaceDifficulty.allCases,s.raceDifficulty,layout,label:{ $0.rawValue }) { s.raceDifficulty = $0 }
                    }
                case .grid:
                    if s.features.electricOnly && s.eventMode == .race {
                        if let meeting = s.meeting {
                            let current = QuickGrid.allCases.first { $0.opponents == meeting.drivers.count-1 } ?? .four
                            garageChoices(field.rawValue,QuickGrid.allCases,current,layout,label:{ $0.label }) { s.setMeetingGrid($0) }
                        } else {
                            garageChoices(field.rawValue,QuickGrid.allCases,s.quickGrid,layout,label:{ $0.label }) { s.quickGrid = $0 }
                        }
                    }
                }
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
                    Text(label.name).font(.raceHeading(compact ? 32 : 41))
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
            EventSchedule(meeting:meeting,format:s.raceFormat,size:small ? 16 : 19)
            if let rules = meeting.customRules {
                ForEach(RaceMeeting.Rules.Field.allCases,id:\.self) { field in
                    let row = rules.choices(field)
                    // Keep long option lists readable and give each line its own focus group.
                    let width = row.titles.count > 4 ? 3 : 4
                    ForEach(Array(stride(from:0,to:row.titles.count,by:width)),id:\.self) { start in
                        let indices = Array(row.titles.indices.dropFirst(start).prefix(width))
                        garageChoices(start == 0 ? field.rawValue : "Time",indices,row.selected,layout,label:{ row.titles[$0] }) {
                            s.configureMeeting(preset:.custom,rules:row.drafts[$0])
                        }
                    }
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
            VStack(alignment:.leading,spacing:s.meeting != nil ? (layout.compact ? 9 : 14) : (layout.compact ? 14 : 20)) {
                SetupVenueHeading(track:s.eventTrack,size:layout.compact ? 30 : 38)
                menuRow("Kart setup",s.selectedVehicle.rawValue,"wrench.and.screwdriver.fill") { s.menu.append(.kartSetup) }
                if s.eventMode == .race {
                    startingGrid(layout)
                } else if s.eventMode == .trial {
                    garageChoices("Traffic",TrialTraffic.allCases,s.trialTraffic,layout,label:{ $0.label }) { s.trialTraffic = $0 }
                }
                garageChoices("Lights",[false,true],s.nightLighting,layout,label:{ $0 ? "Night" : "Standard" }) {
                    s.nightLighting = $0
                }
                modeTile(RaceSetupField.launchTitle(s.modeTitle),"flag.checkered",66) { s.startEvent() }
                    .padPrimary().padPreferred()
            }.frame(width:layout.compact ? 395 : 460).padPanel()
            Spacer()
            if let meeting = s.meeting { meetingBoard(meeting,layout).padPanel(1) }
            else if s.eventMode == .trial && !s.awaitingCatalogueCourse {
                DrivingMap(course:s.course,pose:s.course.lap.pose(at:0),inPitLane:false,cars:[])
                    .frame(width:layout.compact ? 176 : 232,height:layout.compact ? 132 : 172)
                    .shadow(color:.black,radius:5)
                    .frame(maxHeight:.infinity,alignment:.topTrailing)
                    .accessibilityLabel(s.eventTrack.consumerTitle+" circuit map")
            }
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
                            Text(s.eventMode == .online ? "Use this setup" : RaceSetupField.launchTitle(s.modeTitle))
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
        s.raceFormat = s.raceFormat.adjusted(by:delta)
    }
    func options<T: Hashable>(_ title: String,_ values: [T],selected: T,initialFocus: Bool = false,label: @escaping (T) -> String,choose: @escaping (T) -> Void) -> some View {
        HStack(spacing:6) {
            Text(title).font(.callout.bold()).frame(width:76,alignment:.leading)
            ForEach(values,id:\.self) { value in
                Button { choose(value) } label: {
                    MenuOption(label:label(value),selected:value == selected)
                }.padCurrent(value == selected).padPreferred(initialFocus && value == selected).accessibilityAddTraits(value == selected ? .isSelected : [])
            }
            Spacer(minLength:0)
        }.accessibilityElement(children:.contain).padRow(title)
    }
    var assistsPanel: some View {
        let inEvent = s.menu.contains(.pause)
        let kart = s.lab == nil && (!inEvent || s.vehicle != .formula)
        let power = proposedPower ?? (inEvent ? s.track.electricPower : s.electricPower)
        return VStack(alignment:.leading,spacing:8) {
            setting("Racing line",[false,true],s.lab?.guided ?? s.guide,first:true,label:{ $0 ? "On" : "Off" }) {
                if let lab = s.lab { lab.guided = $0 } else { s.guide = $0 }
            }
            if kart {
                setting("Auto lean",AutoLean.allCases,s.autoLean,label:{ $0.label }) {
                    s.autoLean = $0
                    s.posture = .neutral
                }
                Text("Manual lean overrides auto lean.")
                    .font(.callout).foregroundStyle(Color.muted)
            }
            if s.lab == nil && s.drill == nil && s.raceEvent == nil && (!inEvent || s.eventMode == .trial) {
                menuRow("Ghost",s.trial.pace.rawValue,"stopwatch") { s.menu.append(.ghosts) }
            }
            if kart && (!inEvent || s.vehicle == .electric) {
                Divider()
                setting("Power level",ElectricPower.allCases,power,label:{ $0.rawValue }) { selected in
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
            .padding(20).frame(maxWidth:790,alignment:.leading)
            .background(.black.opacity(0.62))
    }

    private var settingsPanel: some View {
        VStack(alignment:.leading,spacing:12) {
            ForEach(SettingsCategory.allCases,id:\.self) { category in
                menuRow(category.rawValue,"",category.icon) {
                    switch category {
                    case .controls: s.settings = true
                    case .audio: s.menu.append(.audio)
                    case .assists: s.menu.append(.assists)
                    case .display: s.menu.append(.display)
                    }
                }.padPreferred(category == .controls)
            }
        }.frame(width:455)
    }

    private func setting<T: Hashable>(_ title: String,_ choices: [T],_ current: T,
                                       first: Bool = false, label: @escaping (T)->String,
                                       select: @escaping (T)->Void) -> some View {
        HStack(spacing:5) {
            Text(title).foregroundStyle(Color.muted).font(.system(size:17,weight:.semibold)).frame(width:185,alignment:.leading)
            ForEach(choices,id:\.self) { value in
                let active = value == current
                Button { select(value) } label: {
                    SettingChoice(text:label(value),selected:active)
                }.environment(\.racingTile,true).padCurrent(active).padPreferred(first && active)
                    .accessibilityLabel(title+", "+label(value))
                    .accessibilityAddTraits(active ? .isSelected : [])
            }
        }.accessibilityElement(children:.contain).padRow(title)
    }

    private var displayPanel: some View {
        VStack(alignment:.leading,spacing:8) {
            setting("Graphics",RenderQuality.allCases,quality,first:true,label:{ $0.rawValue }) { quality = $0 }
            setting("Camera",s.lab == nil ? s.drivingCameras : [.driver,.chase],s.lab?.camera ?? s.camera,label:{ $0.rawValue }) { camera in
                if let lab = s.lab { lab.camera = camera } else { s.chooseCamera(camera) }
            }
            setting("Driver field of view",DriverLens.allCases,s.driverLens,label:{ $0 == .original ? "Default" : "\($0.rawValue)°" }) { s.driverLens = $0 }
            if s.vehicle == .rt8 && s.lab == nil {
                setting("Seat position",[Float(-0.06),0,0.06],s.seatOffset,label:{ $0 < 0 ? "Back" : $0 > 0 ? "Forward" : "Centre" }) { s.seatOffset = $0 }
            }
            if s.lab == nil {
                setting("Cockpit motion",[false,true],s.steadyView,label:{ $0 ? "Reduced" : "Standard" }) { s.steadyView = $0 }
            }
            setting("Speed units",SpeedDisplay.allCases,units,label:{ $0.rawValue }) { units = $0 }
            setting("HUD size",RaceHUDSize.allCases,s.hudSize,label:{ $0.rawValue }) { s.hudSize = $0 }
            setting("HUD height",RaceHUDHeight.allCases,s.hudHeight,label:{ $0.rawValue }) { s.hudHeight = $0 }
            if s.lab == nil {
                setting("Minimap",[false,true],s.showMinimap,label:{ $0 ? "On" : "Off" }) { s.showMinimap = $0 }
            }
        }.padding(16).frame(maxWidth:860).background(.black.opacity(0.62))
    }

    private func mixLevel(_ title: String,_ level: Binding<Float>) -> some View {
        setting(title,[Float(0),0.25,0.5,0.75,1],level.wrappedValue,label:{ $0 == 0 ? "Off" : "\(Int($0*100))%" }) {
            level.wrappedValue = $0
        }
    }

    private var audioPanel: some View {
        VStack(alignment:.leading,spacing:12) {
            let master = s.soundEnabled ? s.soundVolume : 0
            let levels = Array(Set<Float>([0,0.2,0.4,0.6,0.8,1,master])).sorted()
            setting("Game audio",levels,master,first:true,label:{ $0 == 0 ? "Mute" : "\(Int(($0*100).rounded()))%" }) { value in
                if value > 0 { s.soundVolume = value }
                if s.soundEnabled != (value > 0) { s.toggleSound() }
            }
            mixLevel("Your kart",$s.raceMix.kart)
            mixLevel("Opponents",$s.raceMix.opponents)
            mixLevel("Race cues",$s.raceMix.raceCues)
            mixLevel("Menu cues",$s.raceMix.menu)
            if !s.soundError.isEmpty { Text(s.soundError).foregroundStyle(.orange).lineLimit(2) }
            HStack {
                if s.soundEnabled {
                    Button("Test race cue") { s.testSoundOutput() }.disabled(s.raceMix.raceCues == 0)
                    Text(s.soundOutput).foregroundStyle(Color.muted).lineLimit(1)
                }
                Spacer()
                Button("Reset mix") {
                    s.raceMix = RaceMix()
                    impacts = .normal
                }
            }.font(.headline).padding(.vertical,8).padRow("Audio actions")
        }.padding(20).frame(maxWidth:790).background(.black.opacity(0.62))
    }
    private var pitBoard: some View {
        HStack(spacing:30) {
            VStack(alignment:.leading,spacing:12) {
                Text(s.drive.outsideVenue ? "OFF COURSE  /  RESUME TO RETURN" : "PAUSED").tracking(3).bold().foregroundStyle(Color.racingOrange)
                Text(s.eventTrack.consumerTitle).font(.raceHeading(36))
                    .lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Color.racingCream).padding(.bottom,12)
                ForEach(s.eventMenuActions,id:\.self) { action in
                    Button { s.performEventAction(action) } label: {
                        GridAction(name:action.title(in:s.meeting),icon:action.icon,height:66,selected:s.selectedEventAction == action,
                                   padConfirm:s.nav.showPadHints && !s.nav.wheelHints)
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
                if let colour = s.trial.reward {
                    Label(colour.rawValue.capitalized+" paint unlocked",systemImage:"lock.open.fill")
                        .font(.headline.bold()).foregroundStyle(Color.acid)
                }
                pauseDetails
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
        return HStack {
            Label(sky,systemImage:icon)
            Spacer()
            Text(conditions.tyres.rawValue).foregroundStyle(Color.muted)
        }.font(.subheadline.weight(.semibold))
            .padding(14).background(Color.glass,in:RoundedRectangle(cornerRadius:12))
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
                LapHighlights(trial:s.trial,last:s.drive.lastTime,valid:s.drive.lastWasClean)
            } else if s.raceEvent != nil {
                RaceClassification(session:s)
            }
        }
    }
}
