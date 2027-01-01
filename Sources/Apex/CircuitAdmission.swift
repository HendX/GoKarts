import RacingCore

// Identity is shared with saved events and network races. Never silently
// reinterpret an unsupported ID as a different venue.
enum CircuitAdmission: Equatable {
    case original, estimate(String), study, prototype

    var released: Bool { self != .prototype && self != .study }
    var badge: String {
        switch self {
        case .original: "Original"
        case .estimate: "Estimate"
        case .study: "Offline study"
        case .prototype: "Prototype"
        }
    }
    var detail: String {
        switch self {
        case .original: "Original circuit"
        case .estimate(let scope): scope
        case .study: "Filmed path · Estimated scale, edges and ramps"
        case .prototype: "Fictional route study · Research incomplete"
        }
    }
}

extension EventTrack {
    var admission: CircuitAdmission { Self.researchIndex[name] ?? .prototype }
    var allowsReverse: Bool { !isVictorianPlan && !isMoorePark && !isPowerPlay && self != .world(.ozEkarts) && self != .world(.oxley) && self != .world(.kingston) && self != .world(.powerKart) && self != .world(.nuriootpa) && admission != .study }
    var routeDisclosure: String {
        Self.disputedRoutes.contains(name) ? "Fictional route · Conflicts with route evidence" : admission.detail
    }

    static func onlineChoice(_ name: String, reverse: Bool) -> EventTrack? {
        all.first { !$0.isVictorianPlan && !$0.isMoorePark && !$0.isPowerPlay && $0 != .world(.oxley) && !$0.isGP && $0.name == name && $0.admission.released &&
            (!reverse || $0.allowsReverse) }
    }

    static func venueChoice(_ venue: Venue) -> Self {
        if let route = venue.deckRoutes.first { return .deck(route) }
        if let route = venue.kartLayouts.first { return .layout(route) }
        return .kart(venue)
    }

    static func model(_ track: Circuit) -> Self {
        if let world = track.worldCircuit { return .world(world) }
        if let gp = track.grandPrix { return .gp(gp) }
        if let route = track.kartLayout { return .layout(route) }
        if let deck = track.deckRoute { return .deck(deck) }
        return .kart(track.venue)
    }
}

#if os(macOS)
extension Session {
    func permitsTrack(_ item: EventTrack) -> Bool {
        guard !item.isGP, EventTrack.all.contains(item) else { return false }
        if eventMode == .online { return features.network && features.admits(item) && EventTrack.onlineChoice(item.name,reverse:false) != nil }
        return features.admitsOffline(item) || (features.researchAccess && (item.admission == .study || circuitLab))
    }

    var displayedAdmission: CircuitAdmission? {
        switch menu.last {
        case .home, .online: nil
        case .tracks, .vehicles: eventTrack.admission
        default: EventTrack.model(track).admission
        }
    }
    var prototypeOnDisplay: Bool {
        circuitLab && displayedAdmission == .prototype
    }
}

#endif
