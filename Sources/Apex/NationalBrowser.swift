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
            case .world(.oxley), .world(.kingston), .world(.powerKart), .kart(.hindmarsh), .kart(.auscarts), .deck(.driftCity),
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
            case .world(.oxley), .world(.kingston), .world(.powerKart), .kart(.hindmarsh), .world(.ozEkarts), .deck(.driftCity): return ["Electric"]
            case .kart(.auscarts), .world(.pooraka): return ["Petrol"]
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
