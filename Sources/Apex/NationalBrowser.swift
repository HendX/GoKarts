import Foundation
import RacingCore

// Separate venue attributes from the kart currently selected in the garage.
// A mixed course matches either setting. Unknown attributes never match a filter.
enum NationalFacet: String, CaseIterable {
    case state = "State", use = "Use", setting = "Setting", power = "Power"

    func values(_ site: EventTrack) -> [String] {
        guard let state = site.australianState else { return [] }
        switch self {
        case .state: return [state]
        case .use:
            if site.isPowerPlay { return ["Rental"] }
            if site == .world(.mallala) { return ["Club","Rental"] }
            if site.isMonarto || site == .world(.nuriootpa) { return ["Club"] }
            if case .world(let world) = site, world.southern { return ["Club"] }
            switch site {
            case .world(.bayswater), .world(.thomastown), .world(.moorePark), .world(.mooreInfield), .world(.mooreSprint), .world(.oxley), .world(.kingston), .world(.powerKart), .kart(.hindmarsh), .kart(.auscarts), .deck(.driftCity),
                 .world(.portElliot), .world(.pooraka), .world(.kartmania), .world(.ozEkarts): return ["Rental"]
            case .layout(let l) where l.venue == .theBend: return ["Rental"]
            case .world(let w) where w.evanston: return ["Rental"]
            default: return []
            }
        case .setting:
            if site.isPowerPlay || site == .deck(.driftCity) { return ["Indoor","Multi-level"] }
            if site == .world(.kartmania) { return ["Indoor","Outdoor","Mixed"] }
            return [site.environment]
        case .power:
            if site.isPowerPlay { return ["Electric"] }
            // Only classify identified fleets. Club engine eligibility varies by meeting.
            switch site {
            case .world(.thomastown), .world(.moorePark), .world(.mooreInfield), .world(.mooreSprint), .world(.oxley), .world(.kingston), .world(.powerKart), .kart(.hindmarsh), .world(.ozEkarts), .deck(.driftCity): return ["Electric"]
            case .world(.bayswater), .kart(.auscarts), .world(.pooraka): return ["Petrol"]
            case .layout(let l) where l.venue == .theBend: return ["Petrol"]
            default: return []
            }
        }
    }
}

struct NationalSelection: Hashable {
    var choices: [NationalFacet:String] = [:]
    func includes(_ site: EventTrack, except: NationalFacet? = nil) -> Bool {
        choices.allSatisfy { key,value in key == except || key.values(site).contains(value) }
    }
}

#if os(macOS)
extension Session {
    var offlineMenu: VenueMenu {
        var choices = [VenueMenu.Filter:String]()
        for filter in VenueMenu.Filter.allCases {
            if let facet = NationalFacet(rawValue:filter.rawValue.capitalized) { choices[filter] = national.choices[facet] }
        }
        return VenueMenu(OfflineCircuits.catalogue,layout:eventTrack.name,choices:choices)
    }
    func cycleOfflineFilter(_ filter: VenueMenu.Filter) {
        guard features.electricOnly, let facet = NationalFacet(rawValue:filter.rawValue.capitalized) else { return }
        var browser = offlineMenu
        browser.send(.cycle(filter,1))
        national.choices[facet] = browser.choices[filter]
        circuitFilter = national.choices.isEmpty ? .all : .australia
        if let site = OfflineCircuits.sites.first(where:{ $0.siteName == browser.preview }) { browseSite(site) }
    }

    var catalogueSummary: String {
        let sites = trackSites
        guard circuitFilter == .australia else { return "\(sites.count) venues" }
        let selectable = sites.filter { $0.admission != .prototype }
        let layouts = selectable.reduce(0) { $0+$1.routeCount }
        var parts = [String]()
        if !selectable.isEmpty {
            parts.append(selectable.count == 1 ? "1 venue" : "\(selectable.count) venues")
            parts.append(layouts == 1 ? "1 layout" : "\(layouts) layouts")
        }
        if sites.contains(where:{ $0.admission == .prototype }) { parts.append("Lab") }
        return parts.joined(separator:" / ")
    }

    func nationalOptions(_ facet: NationalFacet) -> [String] {
        let candidates = EventTrack.sites.filter {
            permitsTrack($0) && national.includes($0,except:facet)
        }
        let options = Set(candidates.flatMap(facet.values)).sorted()
        // Preserve the established SA → VIC navigation order as states join.
        if facet == .state {
            return ["SA","VIC"].filter(options.contains) + options.filter { $0 != "SA" && $0 != "VIC" }
        }
        return options
    }

    func cycleNational(_ facet: NationalFacet) {
        guard circuitFilter == .australia else { return }
        let options = nationalOptions(facet)
        let next = national.choices[facet].flatMap { options.firstIndex(of:$0) }.map { $0+1 } ?? 0
        national.choices[facet] = next < options.count ? options[next] : nil
        if !national.includes(eventTrack), let first = trackSites.first { browseSite(first) }
    }
}

#endif

/// One tile per physical venue, retaining the selected layout when revisiting it.
enum OfflineCircuits {
    static let library = EventTrack.all.filter { GameFeatures.shipping.admitsOffline($0) }
    static let sites: [EventTrack] = {
        var seen = Set<String>()
        return library.filter { seen.insert($0.siteName).inserted }
    }()
    static func choices(keeping selected: EventTrack) -> [EventTrack] {
        sites.map { $0.siteName == selected.siteName ? selected : $0 }
    }
    static func layouts(for selected: EventTrack) -> [EventTrack] {
        library.filter { $0.siteName == selected.siteName }
    }
    static func layoutName(_ track: EventTrack) -> String {
        if case .world(let route) = track { return route.routeLabel }
        return track.consumerTitle
    }
}

import SwiftUI

extension OfflineCircuits {
    static let catalogue = sites.map { site in
        VenueEntry(key:site.siteName,title:site.venueTitle,layouts:layouts(for:site).map(\.name),
                   states:NationalFacet.state.values(site),settings:NationalFacet.setting.values(site),
                   uses:NationalFacet.use.values(site))
    }
    static func menu(_ track: EventTrack) -> VenueMenu { VenueMenu(catalogue,layout:track.name) }
}

struct VenueSummary: View {
    let site: EventTrack
    let circuit: Circuit?
    let size: CGFloat
    var body: some View {
        let caption = Font.system(size:max(12,size*0.38),weight:.bold)
        let names = ["SA":"South Australia","VIC":"Victoria","NSW":"New South Wales","WA":"Western Australia",
                     "ACT":"Australian Capital Territory","QLD":"Queensland","TAS":"Tasmania","NT":"Northern Territory"]
        VStack(alignment:.leading,spacing:size*0.15) {
            if let state = site.australianState {
                Text(names[state] ?? state).font(caption).foregroundStyle(Color.ice)
            }
            Text(site.consumerTitle).font(.raceHeading(size)).foregroundStyle(Color.racingCream)
                .multilineTextAlignment(.leading).lineLimit(2).minimumScaleFactor(0.64)
            if let circuit, site.admission != .study {
                let turns = circuit.worldCircuit == .mooreSprint ? "9 numbered turns" : "\(circuit.corners.count) turns"
                Text("\(Int(circuit.length.rounded())) m   /   "+turns)
                    .font(caption.monospacedDigit()).foregroundStyle(.white.opacity(0.9))
            }
            if let route = circuit?.deckRoute, size >= 32 {
                Text(route == .warrington ? "3 levels" : "2 levels").font(caption)
            }
        }.lineLimit(1).minimumScaleFactor(0.65)
    }
}

struct VenueCounter: View {
    let index, count: Int
    let size: CGFloat
    var body: some View {
        HStack {
            Text("PICK YOUR CIRCUIT").tracking(1.5)
            Spacer()
            Text(String(format:"%02d  /  %02d",count == 0 ? 0 : index+1,count)).monospacedDigit()
        }.font(.raceHeading(size)).foregroundStyle(Color.racingCream)
    }
}

struct VenueFilterLabel: View {
    let filter: VenueMenu.Filter
    let value: String?
    let focused: Bool
    let size: CGFloat
    var body: some View {
        let label = filter.allLabel
        HStack(spacing:5) {
            Text(value ?? label).lineLimit(1).minimumScaleFactor(0.68)
            Image(systemName:"chevron.right").font(.system(size:size*0.76,weight:.bold))
        }.font(.system(size:size,weight:.bold)).padding(.horizontal,size)
            .frame(minHeight:max(44,size*2.4))
            .foregroundStyle(focused ? Color.paddockGreen : value == nil ? Color.racingCream : Color.ice)
            .background(focused ? Color.racingCream : Color.black.opacity(0.65),in:RacePlate())
            .accessibilityLabel(filter.rawValue.capitalized+" filter, "+(value ?? "All"))
    }
}

/// The host acquires input and owns navigation. Remote, touch and pad share
/// a preview, a single confirmation action and the same safe-area viewport.
struct VenueScreen: View {
    let menu: VenueMenu
    let mode: String
    let inset: CGFloat
    let safe: EdgeInsets
    var direct = true
    var previewCircuit: Circuit? = nil
    let send: (VenueMenu.Action) -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var loaded: (String,Circuit)?
    var body: some View {
        GeometryReader { box in
            let size = max(14,min(26,box.size.width/57))
            VStack(spacing:4) {
                HStack(spacing:4) {
                    if direct {
                    Button { send(.back) } label: {
                        Image(systemName:"chevron.left").frame(width:44,height:44)
                    }.accessibilityLabel("Back")
                    }
                    Text(mode.uppercased()).font(.raceHeading(size)).lineLimit(1).minimumScaleFactor(0.65)
                    Spacer(minLength:0)
                    ForEach(menu.filters,id:\.self) { filter in
                        Button { send(.cycle(filter,1)) } label: {
                            VenueFilterLabel(filter:filter,value:menu.choices[filter],focused:menu.filter == filter,size:size)
                        }
                    }
                }.padding(.horizontal,inset).buttonStyle(.plain)
                VenuePicker(menu:menu,circuit:previewCircuit ?? (loaded?.0 == menu.layout ? loaded?.1 : nil),
                            inset:inset,safe:safe,still:still,direct:direct,snapshot:previewCircuit != nil,send:send)
            }
        }.task(id:menu.layout) {
            guard previewCircuit == nil, let site = OfflineCircuits.library.first(where:{ $0.name == menu.layout }) else { return }
            let value = await Task.detached { site.circuit(reverse:false,terrain:nil) }.value
            if !Task.isCancelled { loaded = (site.name,value) }
        }
    }
}

struct VenuePicker: View {
    let menu: VenueMenu
    let circuit: Circuit?
    let inset: CGFloat
    let safe: EdgeInsets
    let still: Bool
    let direct: Bool
    var snapshot = false
    let send: (VenueMenu.Action) -> Void
    var body: some View {
        GeometryReader { box in
            let metrics = VenueMetrics(width:box.size.width,height:box.size.height,inset:inset)
            let small = metrics.compact
            let scale = CGFloat(metrics.scale)
            let size = CGFloat(metrics.heading)
            let rows = menu.visible
            let index = rows.firstIndex { $0.key == menu.preview } ?? 0
            let layout = menu.layout
            let card = CGFloat(metrics.cardHeight)
            if let site = OfflineCircuits.library.first(where:{ $0.name == layout }) {
                VStack(spacing:small ? 3 : 10) {
                    HStack(spacing:12) {
                        VStack(alignment:.leading,spacing:small ? 3 : 10) {
                            VenueSummary(site:site,circuit:circuit,size:size)
                            if circuit?.deckRoute != nil && !small { DeckPreview.legendView }
                            if menu.layouts.count > 1 {
                                HStack(spacing:4) {
                                    ForEach(menu.layouts,id:\.self) { key in
                                        if let route = OfflineCircuits.library.first(where:{ $0.name == key }) {
                                            Button { send(.layout(key)) } label: {
                                                Text(OfflineCircuits.layoutName(route)).font(.raceHeading(small ? 13 : 17*scale))
                                                    .lineLimit(1).minimumScaleFactor(0.6)
                                                    .frame(maxWidth:.infinity,minHeight:44)
                                                    .foregroundStyle(key == layout ? Color.paddockGreen : Color.racingCream)
                                                    .background(key == layout ? Color.racingCream : Color.black.opacity(0.65),in:RacePlate())
                                                    .overlay(alignment:.bottom) {
                                                        if key == layout && menu.choosingLayout { Color.orange.frame(height:4) }
                                                    }
                                            }.accessibilityAddTraits(key == layout ? .isSelected : [])
                                        }
                                    }
                                }
                            }
                            if direct {
                            Button { send(.preview(site.siteName)); send(.confirm) } label: {
                                Label("Select",systemImage:"checkmark").font(.raceHeading(small ? 16 : 20))
                                    .frame(maxWidth:.infinity,minHeight:44)
                                    .foregroundStyle(Color.paddockGreen).background(Color.racingCream,in:RacePlate())
                            }
                            }
                        }.frame(width:metrics.summaryWidth,alignment:.leading)
                        if let circuit { CircuitShowcase(circuit:circuit,still:still || snapshot).id(site) }
                        else { Color.clear }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    if !small { VenueCounter(index:index,count:rows.count,size:15*scale) }
                    let strip = HStack(spacing:8) {
                                ForEach(rows,id:\.key) { entry in
                                    if let route = OfflineCircuits.sites.first(where:{ $0.siteName == entry.key }) {
                                        let current = entry.key == menu.preview
                                        Button { send(.preview(entry.key)) } label: {
                                            CircuitTile(site:current ? site : route,kart:.electric,focused:current && menu.filter == nil && !menu.choosingLayout,compact:small,large:!small && scale >= 1.45)
                                                .frame(width:metrics.cardWidth,height:card)
                                        }.accessibilityLabel(entry.title).id(entry.key)
                                    }
                                }
                            }.padding(.leading,safe.leading+inset).padding(.trailing,safe.trailing+inset)
                    Group {
                        if snapshot {
                            GeometryReader { bounds in
                                strip.fixedSize().frame(width:bounds.size.width,alignment:.leading).clipped()
                            }
                        } else {
                            ScrollViewReader { reader in
                                ScrollView(.horizontal,showsIndicators:false) { strip }
                                .onChange(of:rows.map(\.key),initial:true) { _,_ in reader.scrollTo(menu.preview,anchor:.center) }
                                .onChange(of:menu.preview) { _,key in
                                    withAnimation(still ? nil : RaceMotion.focus) { reader.scrollTo(key,anchor:.center) }
                                }
                            }
                        }
                    }.frame(height:card+5)
                        .padding(.leading,-safe.leading-inset).padding(.trailing,-safe.trailing-inset)
                }.padding(.horizontal,inset).buttonStyle(.plain)
            }
        }
    }
}
