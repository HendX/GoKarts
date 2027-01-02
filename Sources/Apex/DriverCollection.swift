import ImageIO
import SwiftUI
import StoreKit
import GameController
import RacingCore

private enum AppleCatalogue {
    static let coast = "apex.cosmetics.coast.v1"
}

enum ClubColour: String, CaseIterable, Codable {
    case lime, blue, red, white, graphite, orange, mint, orchid, gold, lagoon
    var paint: P {
        switch self {
        case .lime: rgb(0xc5ef19)
        case .blue: rgb(0x218cf0)
        case .red: rgb(0xe93638)
        case .white: rgb(0xf4f6fc)
        case .graphite: rgb(0x27314a)
        case .orange: rgb(0xff712c)
        case .mint: rgb(0x36e9ae)
        case .orchid: rgb(0xb470fa)
        case .gold: rgb(0xeeb74a)
        case .lagoon: rgb(0x088e91)
        }
    }
    var target: Int {
        switch self { case .orange: 1; case .mint: 2; case .orchid: 3; default: 0 }
    }
    var premium: Bool { self == .gold || self == .lagoon }
    func unlocked(_ count: Int, owned: Bool) -> Bool { premium ? owned : count >= target }
}

enum KartWrap: String, CaseIterable, Codable {
    case classic, stealth, chequer, sunset, apex, coast, pulse, sprint, talon, prism, flash, crest

    var accent: P {
        switch self {
        case .classic, .apex, .coast, .pulse, .sprint, .talon, .prism, .flash, .crest: rgb(0xeeeae4)
        case .stealth: rgb(0xd7e0e6)
        case .chequer: rgb(0xfbf5e9)
        case .sunset: rgb(0xff5726)
        }
    }

}

// Colour regions follow panel lofts, leaving the underside and mechanical
// parts in their original materials. Also used to draw the style samples.
enum VinylFinish: String, CaseIterable, Codable {
    case satin, gloss, matte, polished
    var shine: Float {
        switch self {
        case .satin: 0.42
        case .gloss: 0.74
        case .matte: 0.13
        case .polished: 0.96
        }
    }
}

enum NumberBoard: String, CaseIterable, Codable {
    case yellow, white, black, navy, gold, snow, carbon, ocean
    var base: P {
        switch self {
        case .yellow, .gold: rgb(0xffdf46)
        case .white, .snow: rgb(0xfff9ed)
        case .black, .carbon: rgb(0x101217)
        case .navy, .ocean: rgb(0x11224b)
        }
    }
    // Two legible inks per backing. Keep the original four saved IDs stable.
    var digits: P {
        switch self {
        case .black, .navy: rgb(0xfff9ed)
        case .gold, .snow: rgb(0x9b1727)
        case .carbon: rgb(0xffdf46)
        case .ocean: rgb(0x54e5ff)
        default: rgb(0x11131b)
        }
    }
}

struct KartVinyl: Hashable {
    let style: KartWrap
    var secondary: ClubColour?
    var pin: ClubColour?
    var finish: VinylFinish?
    var board: NumberBoard?
    var custom = false
    static let classic = KartVinyl(style:.classic)
    var accent: P { pin?.paint ?? style.accent }
    var contrast: P { (secondary ?? .graphite).paint }

}

enum KartGlow: String, CaseIterable, Codable {
    case amber, ice, mint, violet, pink, blue, lime, off
    var light: P {
        switch self {
        case .amber: P(1,0.64,0.21)
        case .ice: P(0.06,0.86,1)
        case .mint: P(0.04,1,0.45)
        case .violet: P(0.57,0.07,1)
        case .pink: P(1,0.05,0.4)
        case .blue: P(0.04,0.23,1)
        case .lime: P(0.65,1,0.04)
        case .off: .zero
        }
    }
}

enum KartDecal: String, CaseIterable, Codable {
    case retro, graffiti, rally, comic, sundown, sprint, electric, surf, clean, automatic
    var index: Int { Self.allCases.firstIndex(of:self)! }
    static func standard(_ number: Int) -> Self {
        [.retro,.rally,.comic,.sundown,.electric][Int(number.magnitude % 5)]
    }
}

enum WheelBinding: String, CaseIterable, Codable {
    case amber = "Amber", ice = "Ice", vermilion = "Red", ivory = "Ivory"
    var ink: P {
        switch self {
        case .amber: rgb(0xffbd32)
        case .ice: rgb(0x48dafe)
        case .vermilion: rgb(0xff392a)
        case .ivory: rgb(0xffefd6)
        }
    }
}

enum KartRim: String, CaseIterable, Codable {
    case sport = "Sport", round = "Round", flat = "D-cut", yoke = "Yoke"
}

/// Transient showroom choices. Equipping a livery cannot change the race class.
enum InspectionKart: String, CaseIterable {
    case venue = "Current", guarded = "E · Guard", electric = "Electric", rental = "4-stroke", sport = "RT8", racing = "2-stroke"
    var vehicle: Vehicle? {
        switch self {
        case .venue: nil
        case .guarded, .electric: .electric
        case .rental: .four
        case .sport: .rt8
        case .racing: .two
        }
    }
}

enum VisorTint: String, CaseIterable, Codable {
    case smoke = "Smoke", copper = "Copper", glacier = "Glacier", iris = "Iris"
    var lens: P {
        switch self {
        case .smoke: rgb(0x0d2534)
        case .copper: rgb(0xa24815)
        case .glacier: rgb(0x027b99)
        case .iris: rgb(0x53268d)
        }
    }
}

enum HelmetGraphic: String, CaseIterable, Codable {
    case classic = "Classic", twin = "Twin", check = "Check", solid = "Solid"
    case falcon = "Falcon", halo = "Halo", comet = "Comet", rally = "Rally"
}

enum SuitDesign: String, CaseIterable, Codable {
    case club = "Club", heritage = "Heritage", chevron = "Chevron", enduro = "Enduro"
}

enum GloveDesign: String, CaseIterable, Codable {
    case race = "Race", classic = "Classic", stealth = "Stealth", split = "Split"
}

enum HelmetShell: String, CaseIterable, Codable {
    case club = "Club", aero = "Aero", touring = "Touring", sprint = "Sprint"
}

// Templates write ordinary editable channels. A manual change therefore
// leaves the kit without losing the other colours or inventing ownership.
enum TeamKit: String, CaseIterable {
    case reef = "Reef", ember = "Ember", wattle = "Wattle", night = "Midnight"
    case squall = "Squall", iron = "Iron", surge = "Surge", gum = "Mallee"
    func applying(to source: DriverLook) -> DriverLook {
        var look = source
        let palette: (ClubColour,ClubColour,ClubColour,KartWrap,HelmetShell,HelmetGraphic,VisorTint,VinylFinish)
        switch self {
        case .squall: palette = (.blue,.graphite,.white,.talon,.aero,.falcon,.glacier,.satin)
        case .iron: palette = (.graphite,.red,.white,.prism,.touring,.halo,.smoke,.polished)
        case .surge: palette = (.red,.white,.graphite,.flash,.sprint,.comet,.iris,.gloss)
        case .gum: palette = (.lime,.white,.graphite,.crest,.club,.rally,.copper,.matte)
        case .reef: palette = (.blue,.white,.graphite,.coast,.aero,.twin,.glacier,.gloss)
        case .ember: palette = (.red,.graphite,.white,.apex,.sprint,.classic,.copper,.satin)
        case .wattle: palette = (.lime,.graphite,.white,.sprint,.club,.check,.smoke,.polished)
        case .night: palette = (.graphite,.blue,.white,.pulse,.touring,.twin,.iris,.matte)
        }
        let (base,contrast,accent,wrap,shell,graphic,visor,finish) = palette
        look.body = base
        look.secondary = contrast
        look.pin = accent
        look.wrap = wrap
        look.finish = finish
        look.helmet = contrast
        look.stripe = base
        look.shell = shell
        look.graphic = graphic
        look.visor = visor
        look.suit = contrast
        look.suitTrim = base
        look.gloves = base
        switch self {
        case .squall: look.tailoring = .chevron; look.gloveDesign = .race; look.binding = .ice
        case .iron: look.tailoring = .enduro; look.gloveDesign = .split; look.binding = .vermilion
        case .surge: look.tailoring = .club; look.gloveDesign = .stealth; look.binding = .ivory
        case .gum: look.tailoring = .heritage; look.gloveDesign = .classic; look.binding = .amber
        case .reef: look.tailoring = .heritage; look.gloveDesign = .split
        case .ember: look.tailoring = .chevron; look.gloveDesign = .classic
        case .night: look.tailoring = .enduro; look.gloveDesign = .stealth
        case .wattle: look.tailoring = .club; look.gloveDesign = .race
        }
        return look
    }
}

struct DriverLook: Codable, Equatable {
    var teamKit: TeamKit? { TeamKit.allCases.first { $0.applying(to:self) == self } }
    static let key = "apex.driver.v1"
    var name = "Driver"
    var number = 27
    var body = ClubColour.lime
    var helmet = ClubColour.white
    var stripe = ClubColour.lime
    var suit = ClubColour.graphite
    // Older profiles used kart trim. Preserve that until explicitly changed.
    var gloveOverride: ClubColour?
    // Optional additions keep existing profiles and their number-based art.
    var wrap: KartWrap?
    var decal: KartDecal?
    var glow: KartGlow?
    var rim: KartRim?
    var binding: WheelBinding?
    var secondary: ClubColour?
    var pin: ClubColour?
    var finish: VinylFinish?
    var board: NumberBoard?
    var visor: VisorTint?
    var graphic: HelmetGraphic?
    var suitTrim: ClubColour?
    var shell: HelmetShell?
    var tailoring: SuitDesign?
    var gloveDesign: GloveDesign?
    var trimColour: ClubColour {
        get { suitTrim ?? body }
        set { suitTrim = newValue }
    }
    var contrastColour: ClubColour {
        get { secondary ?? .graphite }
        set { secondary = newValue }
    }
    var accentColour: ClubColour {
        get { pin ?? (wrap == .sunset ? .orange : .white) }
        set { pin = newValue }
    }
    var vinyl: KartVinyl { KartVinyl(style:wrap ?? .classic,secondary:secondary,pin:pin,finish:finish,board:board,custom:true) }
    var gloves: ClubColour {
        get { gloveOverride ?? body }
        set { gloveOverride = newValue }
    }
    static func read(_ store: UserDefaults) -> Self {
        guard let data = store.data(forKey:key), let value = try? JSONDecoder().decode(Self.self,from:data) else { return Self() }
        return value
    }
    func validated(count: Int, owned: Bool) -> Self {
        var result = self
        result.number = min(99,max(1,number))
        result.name = String(name.filter { !$0.isNewline }.trimmingCharacters(in:.whitespacesAndNewlines).prefix(18))
        if result.name.isEmpty { result.name = "Driver" }
        for path in [\Self.body,\.helmet,\.stripe,\.suit] where !self[keyPath:path].unlocked(count,owned:owned) {
            result[keyPath:path] = Self()[keyPath:path]
        }
        for path in [\Self.secondary,\.pin,\.suitTrim] {
            if let colour = result[keyPath:path], !colour.unlocked(count,owned:owned) { result[keyPath:path] = nil }
        }
        if let gloves = result.gloveOverride, !gloves.unlocked(count,owned:owned) {
            result.gloveOverride = nil
        }
        return result
    }
    var badge: String { "#\(number)  \(name)" }
}

enum Mastery {
    static let milestones = ClubColour.allCases.filter { !$0.premium && $0.target > 0 }.sorted { $0.target < $1.target }
    static func progress(_ stamps: Set<String>) -> String {
        let current = stamps.intersection(GameFeatures.candidates).count
        let legacy = stamps.intersection(GameFeatures.legacyRoutes).count
        return "Clean layouts   \(current) / \(GameFeatures.candidates.count)" + (legacy > 0 ? "   +\(legacy) legacy" : "")
    }
    static let key = "apex.cleanRoutes.v1"
    static func routes(_ store: UserDefaults) -> Set<String> {
        Set(store.stringArray(forKey:key) ?? []).intersection(GameFeatures.candidates.union(GameFeatures.legacyRoutes))
    }
    @discardableResult static func record(_ name: String, store: UserDefaults) -> ClubColour? {
        guard GameFeatures.candidates.contains(name) else { return nil }
        var list = routes(store)
        guard list.insert(name).inserted else { return nil }
        store.set(list.sorted(),forKey:key)
        return milestones.first { $0.target == list.count }
    }
}

@MainActor final class ClubStore: ObservableObject {
    static let shared = ClubStore()
    static let productID = AppleCatalogue.coast
    private var grants: Set<ContentGrant> = [] {
        didSet { owned = grants.contains(.coast) }
    }
    @Published private(set) var owned = false
    @Published private(set) var item: Product?
    @Published private(set) var busy = false
    @Published private(set) var message = ""
    @Published var saved = DriverLook.read(.standard)
    private var listener: Task<Void,Never>?
    private var generation = 0
    var equipped: DriverLook { saved.validated(count:Mastery.routes(.standard).count,owned:owned) }

    func activate() async {
        if listener == nil {
            listener = Task { [weak self] in
                for await result in StoreKit.Transaction.updates {
                    guard let self else { break }
                    await self.process(result)
                }
            }
        }
        await refresh()
    }
    deinit { listener?.cancel() }

    private func refresh() async {
        generation += 1
        let token = generation
        var entitled = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let tx) = result, tx.productID == Self.productID,
               tx.productType == .nonConsumable, tx.revocationDate == nil { entitled = true }
        }
        if token == generation { grants = entitled ? [.coast] : [] }
    }
    private func process(_ result: VerificationResult<StoreKit.Transaction>) async {
        guard case .verified(let tx) = result else {
            message = "Purchase could not be verified. Try restoring purchases."
            return
        }
        guard tx.productID == Self.productID, tx.productType == .nonConsumable else { return }
        generation += 1
        grants = tx.revocationDate == nil ? [.coast] : []
        message = owned ? "Coast colours unlocked." : "Coast purchase revoked."
        await tx.finish()
        await refresh()
    }
    func discover() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        item = try? await Product.products(for:[Self.productID]).first { $0.id == Self.productID && $0.type == .nonConsumable }
        message = item == nil && !owned ? "Store unavailable. Free colours are always available." : ""
    }
    func buy() async {
        guard !busy, !owned, let item else { return }
        busy = true
        defer { busy = false }
        do {
            switch try await item.purchase() {
            case .success(let result): await process(result)
            case .pending: message = "Awaiting approval. You can keep driving."
            case .userCancelled: message = ""
            @unknown default: message = "Purchase incomplete."
            }
        } catch { message = "Purchase interrupted. Check purchases before retrying." }
    }
    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            message = owned ? "Coast colours restored." : "No eligible purchase found."
        } catch { message = "Could not restore. Check your App Store connection." }
    }
}

extension Scene {
    mutating func wear(_ identity: DriverLook) {
        driverNumber = identity.number
        driverPaint = identity.body.paint
        appearance = identity
    }
}

enum StudioCommand: Equatable {
    case finish, cycle(Int), group(Int), section(Int), part(Int), number(Int), move(Int,Int), pick(Int), rotate, cancel, accept, equip, unlocks
}

struct StudioFlow: Equatable {
    enum Entry: Hashable {
        case field(GarageField), details, discard, category, part(Int), name, unlocks, done
        static let rows = GarageField.overview(field:Entry.field,details:.details,discard:.discard)
        var title: String {
            switch self {
            case .field(let field): return field.rawValue
            case .details: return "Customise"
            case .discard: return "Discard"
            case .category: return "Category"
            case .part(let id): return StudioFlow.parts[id]
            case .name: return "Driver name"
            case .unlocks: return "Unlocks"
            case .done: return "Done"
            }
        }
    }
    static let pages = GarageParts.pages
    var detailRow = Entry.category
    var editing: Bool { !overview && entry == .details }
    var page: Int { Self.pages.firstIndex { $0.1.contains(part) } ?? 0 }
    var menuRows: [Entry] {
        if overview { return Entry.rows }
        return [.category] + Self.pages[page].1.map(Entry.part) + [.name,.unlocks,.done]
    }
    var activeRow: Entry { overview ? entry : detailRow }
    var overview = false
    var entry = Entry.field(.kit)
    var onboard = false
    // Cycling back to a custom combination must restore even implicit colours.
    var cycleStart: DriverLook?
    var unlockedDraft: DriverLook?
    mutating func select(_ row: Entry) {
        if editing {
            if row != detailRow {
                if let unlockedDraft { draft = unlockedDraft }
                unlockedDraft = nil
                cycleStart = nil
            }
            detailRow = row
            if case .part(let id) = row { part = id }
            return
        }
        if row != entry { cycleStart = nil }
        if row == .field(.number) { angleStep = 0; onboard = false }
        entry = row
    }
    func value(_ row: Entry) -> String? {
        switch row {
        case .category: return Self.pages[page].0
        case .part(let id):
            var line = self
            line.part = id
            return line.item(draft).capitalized
        case .field(.kit): return draft.teamKit?.rawValue ?? "Custom"
        case .field(.body): return (draft.wrap ?? .classic).rawValue.capitalized
        case .field(.helmet): return (draft.graphic ?? .classic).rawValue
        case .field(.suit): return (draft.tailoring ?? .club).rawValue
        case .field(.number): return "#"+String(draft.number)
        default: return nil
        }
    }
    private mutating func adjust(_ step: Int) {
        if cycleStart == nil { cycleStart = draft }
        let start = cycleStart ?? draft
        func next<T: Equatable>(_ values: [T], _ value: T) -> T {
            let i = values.firstIndex(of:value) ?? 0
            return values[(i+values.count+step)%values.count]
        }
        switch activeRow {
        case .field(.kit), .part(18):
            let options = TeamKit.allCases.map { $0.applying(to:start) }
            draft = GarageField.cycleKit(options,start:start,current:draft,step:step)
        case .field(.body):
            let wrap = next(KartWrap.allCases,draft.wrap ?? .classic)
            draft.wrap = wrap == (start.wrap ?? .classic) ? start.wrap : wrap
        case .field(.helmet):
            let graphic = next(HelmetGraphic.allCases,draft.graphic ?? .classic)
            draft.graphic = graphic == (start.graphic ?? .classic) ? start.graphic : graphic
        case .field(.suit):
            let suit = next(SuitDesign.allCases,draft.tailoring ?? .club)
            draft.tailoring = suit == (start.tailoring ?? .club) ? start.tailoring : suit
            draft.gloveDesign = suit == (start.tailoring ?? .club) ? start.gloveDesign :
                TeamKit.allCases.lazy.map { $0.applying(to: start) }.first { $0.tailoring == suit }?.gloveDesign
        case .field(.number): draft.number = GarageField.adjustedNumber(draft.number,by:step)
        default: break
        }
    }
    mutating func changePage(_ step: Int) {
        let pages = Self.pages
        part = pages[(page+step+pages.count)%pages.count].1[0]
        select(.category)
        cycleStart = nil
    }
    private mutating func detailAction(_ action: StudioCommand, available: Bool) -> Effect {
        if action == .cancel || (action == .accept && detailRow == .done) {
            if !available, let unlockedDraft { draft = unlockedDraft }
            unlockedDraft = nil
            overview = true
            model = .venue
            cycleStart = nil
            return .stay
        }
        switch action {
        case .move(_,let y) where y != 0:
            let rows = menuRows
            let i = rows.firstIndex(of:detailRow) ?? 0
            select(rows[MenuFocus.move(i,by:y,count:rows.count)])
        case .group(let step), .cycle(let step): changePage(step)
        case .accept where detailRow == .name:
            before = draft
            cursor = 0
            focus = .rename
        case .accept where detailRow == .unlocks: showShop()
        case .accept:
            if detailRow == .category { changePage(1) }
            else if !available { showShop() }
            else { cycleStart = nil; browse() }
        case .move(let x,_) where x != 0:
            if detailRow == .category { changePage(x) }
            else if detailRow == .part(18) { adjust(x) }
            else if case .part = detailRow {
                // Reuse the picker’s conversion and preserve inherited defaults
                // if the player cycles back to the starting value.
                if cycleStart == nil { cycleStart = draft }
                let count = rows*columns
                before = cycleStart
                preview((index+x+count)%count)
                focus = .category
                before = nil
                priorModel = nil
            }
        case .rotate:
            if cockpit { steeringStep = (steeringStep+1)%4 } else { angleStep += 1 }
        case .unlocks: showShop()
        case .finish, .equip:
            if available { return .save }
            showShop()
        default: break
        }
        return .stay
    }
    private mutating func overviewAction(_ action: StudioCommand, available: Bool, dirty: Bool) -> Effect {
        switch action {
        case .move(_,let y) where y != 0:
            let i = Entry.rows.firstIndex(of:entry) ?? 0
            select(Entry.rows[MenuFocus.move(i,by:y,count:Entry.rows.count)])
        case .move(let x,_) where x != 0: adjust(x)
        case .group(let step), .cycle(let step): onboard = false; angleStep += step
        case .rotate: onboard.toggle()
        case .unlocks: showShop()
        case .cancel:
            if !dirty { return .leave }
            exitChoice = .keep
            focus = .exit
        case .accept where entry == .details:
            overview = false
            cycleStart = nil
            onboard = false
        case .accept where entry == .discard: return overviewAction(.cancel,available:available,dirty:dirty)
        case .accept where entry != .field(.equip): adjust(1)
        case .accept, .finish, .equip:
            if available { return .save }
            showShop()
        default: break
        }
        return .stay
    }
    enum Focus: Hashable {
        case undoChoice, keepChoice, tabs, exit, name, number, digits, category, items, rewards, apply, rename
        case shopBack, progress, buy, restore
    }
    enum Effect: Equatable { case stay, leave, save, buy, restore }
    static let parts = GarageParts.parts
    static let groups = GarageParts.groups
    static let sections = GarageParts.sections
    var group: Int { Self.sections.firstIndex { $0.contains(part) } ?? 0 }
    var sectionColumns: Int { Self.sections[group].count == 5 ? 5 : 4 }
    var lastPart = [0,4,6,7,16,8]
    var model = InspectionKart.venue
    var priorModel: InspectionKart?
    mutating func switchGroup(_ step: Int) {
        undo()
        lastPart[group] = part
        part = lastPart[(group+step+Self.groups.count)%Self.groups.count]
    }
    var draft: DriverLook
    var part = 0
    var focus = Focus.category
    var angleStep = 0
    var steeringStep = 0
    var cockpit: Bool { overview ? onboard : group == 5 || group == 3 }
    var rackPreview: Float { steeringStep == 1 ? 0.42 : steeringStep == 3 ? -0.42 : 0 }
    var rear: Bool { angleStep % 4 == 2 || angleStep % 4 == -2 }
    var origin: Focus?
    var before: DriverLook?
    var cursor = 0
    var lastProfile = Focus.number
    var channel: WritableKeyPath<DriverLook,ClubColour> {
        switch part {
        case 4: \.helmet
        case 5: \.stripe
        case 6: \.suit
        case 7: \.gloves
        case 9: \.contrastColour
        case 10: \.accentColour
        case 15: \.trimColour
        default: \.body
        }
    }
    func colour(_ id: Int) -> ClubColour? {
        var line = self
        line.part = id
        return line.columns == 5 && id != 2 ? draft[keyPath:line.channel] : nil
    }
    var browsing: Bool { focus == .items || focus == .undoChoice || focus == .keepChoice }
    var exitChoice = GarageExit.keep
    var rows: Int { part == 1 ? 3 : 2 }
    var columns: Int {
        switch part {
        case 8,11,13,17,19,20,21: 2
        case 1,3,12,14,18: 4
        case 16: 3
        default: 5
        }
    }
    func item(_ look: DriverLook) -> String {
        switch part {
        case 19: (look.tailoring ?? .club).rawValue
        case 20: (look.gloveDesign ?? .race).rawValue
        case 17: (look.shell ?? .club).rawValue
        case 18: look.teamKit?.rawValue ?? "Custom"
        case 13: (look.visor ?? .smoke).rawValue
        case 14: (look.graphic ?? .classic).rawValue
        case 16: model.rawValue
        case 11: (look.finish ?? .satin).rawValue
        case 12: (look.board ?? .yellow).rawValue
        case 21: (look.binding ?? .amber).rawValue
        case 8: (look.rim ?? .sport).rawValue
        case 1: (look.wrap ?? .classic).rawValue
        case 2: (look.decal ?? .automatic).rawValue
        case 3: (look.glow ?? .amber).rawValue
        default: look[keyPath:channel].rawValue
        }
    }
    var index: Int {
        switch part {
        case 19: SuitDesign.allCases.firstIndex(of:draft.tailoring ?? .club)!
        case 20: GloveDesign.allCases.firstIndex(of:draft.gloveDesign ?? .race)!
        case 17: HelmetShell.allCases.firstIndex(of:draft.shell ?? .club)!
        case 18: TeamKit.allCases.firstIndex(of:draft.teamKit ?? .reef)!
        case 13: VisorTint.allCases.firstIndex(of:draft.visor ?? .smoke)!
        case 14: HelmetGraphic.allCases.firstIndex(of:draft.graphic ?? .classic)!
        case 16: InspectionKart.allCases.firstIndex(of:model)!
        case 11: VinylFinish.allCases.firstIndex(of:draft.finish ?? .satin)!
        case 12: NumberBoard.allCases.firstIndex(of:draft.board ?? .yellow)!
        case 21: WheelBinding.allCases.firstIndex(of:draft.binding ?? .amber)!
        case 8: KartRim.allCases.firstIndex(of:draft.rim ?? .sport)!
        case 1: KartWrap.allCases.firstIndex(of:draft.wrap ?? .classic)!
        case 2: (draft.decal ?? .automatic).index
        case 3: KartGlow.allCases.firstIndex(of:draft.glow ?? .amber)!
        default: ClubColour.allCases.firstIndex(of:draft[keyPath:channel])!
        }
    }
    mutating func preview(_ i: Int) {
        guard (0..<rows*columns).contains(i) else { return }
        // Returning to the original tile also restores implicit defaults
        // (for example gloves that automatically follow the kart colour).
        let initial = before ?? draft
        if part != 16 && part != 18 {
            var original = self
            original.draft = initial
            if i == original.index {
                draft = initial
                focus = .items
                return
            }
        }
        if before == nil { before = draft }
        focus = .items
        switch part {
        case 19: draft.tailoring = SuitDesign.allCases[i]
        case 20: draft.gloveDesign = GloveDesign.allCases[i]
        case 17: draft.shell = HelmetShell.allCases[i]
        case 18: draft = TeamKit.allCases[i].applying(to:draft)
        case 13: draft.visor = VisorTint.allCases[i]
        case 14: draft.graphic = HelmetGraphic.allCases[i]
        case 16:
            if priorModel == nil { priorModel = model }
            model = InspectionKart.allCases[i]
        case 11: draft.finish = VinylFinish.allCases[i]
        case 12: draft.board = NumberBoard.allCases[i]
        case 21: draft.binding = WheelBinding.allCases[i]
        case 8: draft.rim = KartRim.allCases[i]
        case 1: draft.wrap = KartWrap.allCases[i]
        case 2: draft.decal = KartDecal.allCases[i] == .automatic ? nil : KartDecal.allCases[i]
        case 3: draft.glow = KartGlow.allCases[i]
        default: draft[keyPath:channel] = ClubColour.allCases[i]
        }
    }
    mutating func browse() {
        focus = .items
        if part == 18 && draft.teamKit == nil { preview(0) }
    }
    mutating func undo() {
        if let priorModel { model = priorModel }
        priorModel = nil
        if let before { draft = before }
        before = nil
        focus = .category
    }
    mutating func showShop() {
        origin = focus
        focus = .shopBack
    }
    // The shop can change asynchronously. Never let Restore inherit a Buy press.
    mutating func repairShop(canBuy: Bool) {
        if focus == .buy && !canBuy { focus = .progress }
    }
    static let letters = Array(" ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_'")
    mutating func editName(_ action: StudioCommand) {
        var text = Array(draft.name)
        switch action {
        case .cancel: undo(); focus = .name; return
        case .accept:
            draft.name = String(text).trimmingCharacters(in:.whitespaces)
            if draft.name.isEmpty { draft.name = "Driver" }
            before = nil
            focus = .name
            return
        case .move(let x,let y):
            cursor = min(17,text.count,max(0,cursor+x))
            if y != 0 {
                if cursor == text.count { text.append(" ") }
                let i = Self.letters.firstIndex(of:text[cursor]) ?? 0
                text[cursor] = Self.letters[(i-y+Self.letters.count)%Self.letters.count]
            }
        case .rotate:
            if cursor == text.count && cursor > 0 { cursor -= 1 }
            if cursor < text.count { text.remove(at:cursor) }
        default: return
        }
        draft.name = String(text)
    }
    @discardableResult mutating func send(_ action: StudioCommand, count: Int, owned: Bool,
                                         canBuy: Bool = false, busy: Bool = false, dirty: Bool = false) -> Effect {
        if focus == .exit {
            switch action {
            case .move(_,let y): exitChoice = exitChoice.moved(y)
            case .cancel: focus = .category
            case .accept:
                if exitChoice == .equip { return .save }
                if exitChoice == .discard { return .leave }
                focus = .category
            default: break
            }
            return .stay
        }
        if let origin {
            let rows: [Focus] = [.shopBack,.progress] + (canBuy && !owned ? [.buy] : []) + [.restore]
            switch action {
            case .move(_,let y):
                if let i = rows.firstIndex(of:focus), rows.indices.contains(i+y) { focus = rows[i+y] }
            case .accept where focus == .buy && canBuy && !owned && !busy: return .buy
            case .accept where focus == .restore && !busy: return .restore
            case .cancel, .unlocks, .accept:
                if action == .accept && focus != .shopBack { return .stay }
                self.origin = nil
                focus = origin
            default: break
            }
            return .stay
        }
        if focus == .rename {
            editName(action)
            if editing && focus == .name { focus = .category }
            return .stay
        }
        let available = draft == draft.validated(count:count,owned:owned)
        if editing && focus == .category {
            let previous = draft
            let effect = detailAction(action,available:available)
            // A locked swatch is temporary. Keep the last eligible combination
            // when moving on, including edits made earlier on this same row.
            if draft == draft.validated(count:count,owned:owned) { unlockedDraft = nil }
            else if available && !browsing { unlockedDraft = previous }
            return effect
        }
        // Bumpers can change the active part while the palette is open.
        defer { if editing && !overview, case .part = detailRow { detailRow = .part(part) } }
        if overview { return overviewAction(action,available:available,dirty:dirty) }
        switch action {
        case .finish:
            guard available, [.category,.tabs,.apply,.rewards].contains(focus) else { return .stay }
            return .save
        case .cycle(let step):
            let cells = Self.sections[group]
            guard cells.count > 1, browsing || focus == .category,
                  let i = cells.firstIndex(of:part) else { return .stay }
            let reopen = browsing
            undo()
            part = cells[(i+cells.count+step)%cells.count]
            if reopen { browse() }
        case .rotate:
            if cockpit { steeringStep = (steeringStep+1)%4 }
            else { angleStep += 1 }
        case .unlocks: showShop()
        case .cancel:
            if focus == .category {
                if !dirty { return .leave }
                exitChoice = .keep
                focus = .exit
                return .stay
            }
            let editingNumber = focus == .digits
            undo()
            if editingNumber { focus = .number }
        case .group(let step):
            switchGroup(step)
        case .section(let target):
            guard Self.parts.indices.contains(target) else { return .stay }
            undo()
            lastPart[group] = part
            part = target
        case .part(let step):
            undo()
            let order = Self.sections.flatMap { $0 }
            let index = order.firstIndex(of:part) ?? 0
            lastPart[group] = part
            part = order[(index+order.count+step)%order.count]
        case .number(let step):
            undo()
            focus = .number
            draft.number = min(99,max(1,draft.number+step))
        case .pick(let i):
            preview(i)
            if draft == draft.validated(count:count,owned:owned) { before = nil; priorModel = nil; focus = .category }
        case .equip:
            if available { return .save }
            showShop()
        case .accept:
            switch focus {
            case .name: before = draft; cursor = 0; focus = .rename
            case .number: before = draft; focus = .digits
            case .digits: before = nil; focus = .number
            case .tabs: focus = .category
            case .category: browse()
            case .undoChoice: undo()
            case .items, .keepChoice:
                if available { before = nil; priorModel = nil; focus = .category } else { showShop() }
            case .rewards: showShop()
            case .apply: return send(.equip,count:count,owned:owned)
            default: break
            }
        case .move(let x,let y):
            switch focus {
            case .tabs:
                if x != 0 { switchGroup(x); focus = .tabs }
                if y < 0 { focus = lastProfile }
                if y > 0 { focus = .category }
            case .category:
                let cells = Self.sections[group]
                let i = cells.firstIndex(of:part) ?? 0
                let next = i + sectionColumns*y + x
                if cells.indices.contains(next), x == 0 || next/sectionColumns == i/sectionColumns {
                    part = cells[next]
                } else if y < 0 { focus = .tabs }
                else if y > 0 { focus = i%sectionColumns*2 < min(sectionColumns,cells.count) ? .rewards : .apply }
            case .digits: draft.number = min(99,max(1,draft.number+x))
            case .number:
                if y > 0 { focus = .tabs }
                if x < 0 { focus = .name; lastProfile = .name }
            case .name:
                if x > 0 { focus = .number; lastProfile = .number }
                if y > 0 { focus = .tabs }
            case .items:
                let row = index/columns+y, col = index%columns+x
                if (0..<rows).contains(row), (0..<columns).contains(col) { preview(row*columns+col) }
                else if y > 0 && row == rows { focus = col*2 < columns ? .undoChoice : .keepChoice }
            case .undoChoice, .keepChoice:
                if y < 0 { focus = .items }
                else if x != 0 { focus = x < 0 ? .undoChoice : .keepChoice }
            case .rewards, .apply:
                if y < 0 {
                    let cells = Self.sections[group]
                    let i = cells.firstIndex(of:part) ?? 0
                    let width = min(cells.count,sectionColumns)
                    let left = i%width*2 < width
                    if left != (focus == .rewards) {
                        part = cells[cells.count-width+(focus == .rewards ? (width-1)/2 : width/2)]
                    }
                    focus = .category
                }
                else if x != 0 { focus = x < 0 ? .rewards : .apply }
            default: break
            }
        }
        return .stay
    }
}

private struct StudioCamera: View, Animatable {
    let scene: Scene
    let review: Bool
    var animatableData: AnimatablePair<AnimatablePair<Double,Double>,Double>
    init(_ scene: Scene, review: Bool) {
        self.scene = scene
        self.review = review
        animatableData = .init(.init(Double(scene.studioDetail),Double(scene.studioOrbit ?? (scene.studioRear == true ? 1 : 0))),Double(scene.motion.roadAngle))
    }
    private var framed: Scene {
        var frame = scene
        frame.studioDetail = Float(animatableData.first.first)
        frame.studioOrbit = Float(animatableData.first.second)
        frame.motion.roadAngle = Float(animatableData.second)
        frame.pose.input.steering = frame.motion.roadAngle/0.46
        return frame
    }
    var body: some View {
        #if os(macOS)
        CameraView(scene:framed,preview:review)
        #else
        StudioDisplay(scene:framed)
        #endif
    }
}

/// Keep venue identity independent of the preview (live kart or circuit).
struct SetupVenueHeading: View {
    let track: EventTrack
    let size: CGFloat

    var body: some View {
        VStack(alignment:.leading,spacing:size*0.1) {
            Text([track.australianState ?? "Australia",track.environment,"Electric"].joined(separator:"   /   ").uppercased())
                .tracking(size*0.042).font(.system(size:max(11,size*0.32),weight:.heavy))
                .foregroundStyle(Color.racingOrange)
            Text(track.consumerTitle).font(.raceHeading(size)).foregroundStyle(Color.racingCream)
        }.lineLimit(1).minimumScaleFactor(0.58)
    }
}

/// Mode configuration and Garage use one horizontal screen identity.
struct MenuMasthead: View {
    let title: String
    let height: CGFloat
    var back: (() -> Void)? = nil
    private var wordmark: Image {
        #if os(macOS)
        Image(nsImage:GridMark.wordmark)
        #else
        Image("Wordmark")
        #endif
    }

    private var content: some View {
        HStack(spacing:height*0.34) {
            wordmark.resizable().scaledToFit().frame(width:height*1.94,height:height)
                .rotationEffect(.degrees(-5)).accessibilityLabel("Emu Karts")
            if !title.isEmpty {
                Text(title.uppercased()).tracking(max(1,height*0.021))
                    .font(.raceHeading(max(13,height*0.215))).foregroundStyle(Color.racingCream)
                    .lineLimit(1).minimumScaleFactor(0.68)
            }
        }.contentShape(Rectangle())
    }
    var body: some View {
        if let back {
            Button(action:back) { content }.buttonStyle(.plain).accessibilityHint("Back")
        } else { content }
    }
}

/// The footer may own focus outside the scrolling list. In that case
/// preserve the scroll offset until focus actually moves back into the list.
struct MenuScroll<Content: View>: View {
    let index: Int
    let count: Int
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.vertical,showsIndicators:true) { content() }
                .scrollBounceBehavior(.basedOnSize)
                .defaultScrollAnchor(index == count-1 ? .bottom : .top)
                .onChange(of:[index,count],initial:true) { _,_ in
                    guard (0..<count).contains(index) else { return }
                    reader.scrollTo(index,anchor:index == 0 ? .top : index == count-1 ? .bottom : .center)
                }
        }
    }
}

struct DriverStudio: View {
    #if os(macOS)
    private var close: (() -> Void)?
    private var session: Session?
    init(store: ClubStore, session: Session, close: @escaping () -> Void) {
        self.init(store:store)
        self.session = session
        if !session.eventTrack.isGP {
            site = session.eventTrack
            vehicle = session.selectedVehicle == .formula ? site.recommended : session.selectedVehicle
        }
        self.close = close
    }
    #endif
    @ObservedObject var store: ClubStore
    @Environment(\.dismiss) private var dismiss
    @State private var flow: StudioFlow
    private var vehicle = Vehicle.electric
    private var site = EventTrack.kart(.hindmarsh)
    @State private var course: Course?
    private var review = false
    private let stamps = Mastery.routes(.standard)
    init(store: ClubStore, site: EventTrack = .kart(.hindmarsh), reviewCourse: Course? = nil, reviewPart: Int = 0, reviewFlow: StudioFlow? = nil) {
        self.site = site
        review = reviewCourse != nil
        _course = State(initialValue:reviewCourse)
        self.store = store
        _flow = State(initialValue:reviewFlow ?? StudioFlow(overview:reviewPart == 0,draft:store.equipped,part:reviewPart))
    }
    private var draft: DriverLook { flow.draft }
    private var part: Int { flow.part }
    private var rear: Bool { flow.rear }
    private var collection: Bool { flow.origin != nil }
    private var chosen: String { flow.item(draft) }
    private var available: Bool { draft == draft.validated(count:stamps.count,owned:store.owned) }
    private var canBuy: Bool { !store.owned && store.item != nil }
    private var status: String {
        if part == 16 { return "Inspection only · Race class unchanged" }
        if !available {
            guard flow.columns == 5, part != 2 else { return "Preview only" }
            let c = draft[keyPath:flow.channel]
            return c.premium ? "Preview only  ·  Coast collection" : "Preview only  ·  \(c.target) clean layout\(c.target == 1 ? "" : "s")"
        }
        if chosen == flow.item(store.equipped) { return draft == store.equipped ? "Equipped" : "Unsaved changes" }
        return flow.before == nil ? "Selected" : "Preview"
    }
    private func preview(_ c: Course) -> Scene {
        var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:flow.cockpit ? .driver : .chase,guide:false,compare:false,motion:Motion())
        scene.showroom = true
        if flow.cockpit { scene.motion.roadAngle = clamp(flow.rackPreview + dragAngle,-1,1)*0.46 }
        scene.studioRear = part == 12 ? !rear : rear
        let quarterTurn = Float.pi/2
        let initial: Float = part == 12 ? 1 : 0
        // Stop short of the number hoop when inspecting helmet artwork.
        // Start graphics at the side so the visor cannot hide the artwork.
        let step = flow.angleStep + (part == 14 ? 1 : 0)
        let turn = Float(step)*quarterTurn
        // Wrap the view identity only. Wrapping the animated angle would
        // send the camera three quarters of a turn backwards across zero.
        let view = (step % 4 + 4) % 4
        let correction: Float = flow.group == 1 ? (view == 1 ? -0.32 : view == 2 ? 0.35 : 0) : 0
        scene.studioOrbit = initial + (turn+correction)/2.08 + rotation + dragAngle
        scene.studioDetail = part == 18 ? 0 : flow.group == 1 ? 2 : (flow.group == 2 || flow.group == 3 ? 1 : 0)
        scene.nightLighting = part == 3
        scene.showroomVehicle = flow.model.vehicle ?? vehicle
        if flow.model != .venue { scene.studioProtection = flow.model == .guarded ? .integrated : .open }
        if flow.overview {
            scene.studioDetail = 0
            scene.studioRear = false
            scene.studioOrbit = (flow.entry == .field(.number) ? 1 : 0) + Float(flow.angleStep)*quarterTurn/2.08 + rotation + dragAngle
            scene.nightLighting = false
        }
        scene.wear(draft)
        return scene
    }
    private func leave() {
        #if os(macOS)
        close?()
        #else
        dismiss()
        #endif
    }
    // Pointer input may switch rows during a controller rename. Complete that
    // transaction before routing the tap so it cannot edit the wrong field.
    private func activate(_ row: StudioFlow.Entry, _ action: StudioCommand) {
        if naming { finishName() }
        if flow.focus == .rename { command(.accept) }
        flow.select(row)
        if row == .name && !remote { priorName = draft.name; naming = true }
        else { command(action) }
    }
    private func command(_ action: StudioCommand) {
        if naming {
            if action == .cancel { flow.draft.name = priorName }
            else { finishName() }
            naming = false
            return
        }
        let previous = flow
        let effect = flow.send(action,count:stamps.count,owned:store.owned,canBuy:canBuy,busy:store.busy,dirty:draft != store.equipped)
        if previous.entry != flow.entry && flow.entry == .field(.number) { rotation = 0 }
        if previous.overview != flow.overview || previous.part != flow.part && (flow.part == 12 || flow.part == 13) {
            rotation = 0
            flow.angleStep = 0
        }
        #if os(macOS)
        if previous != flow || effect != .stay {
            let cue: SoundCue = effect == .save ? .equip :
                action == .cancel ? .back : action == .accept || effect != .stay ? .confirm : .browse
            session?.playSound(cue)
        }
        #endif
        switch effect {
        case .stay: break
        case .buy: Task { await store.buy() }
        case .restore: Task { await store.restore() }
        case .leave: leave()
        case .save:
            guard available, let data = try? JSONEncoder().encode(draft) else { return }
            UserDefaults.standard.set(data,forKey:DriverLook.key)
            store.saved = draft
            leave()
        }
    }
    private func finishName() {
        flow.draft.name = draft.name.trimmingCharacters(in:.whitespacesAndNewlines)
        if draft.name.isEmpty { flow.draft.name = "Driver" }
        naming = false
    }
    @State private var priorName = ""
    @State private var naming = false
    @FocusState private var nameFocus: Bool

    private func numberArrow(_ direction: Int) -> some View {
        Button {
            command(.number(direction))
        } label: {
            Image(systemName:direction < 0 ? "chevron.left" : "chevron.right")
                .frame(width:44,height:44).contentShape(Rectangle())
        }.accessibilityLabel((direction < 0 ? "Previous " : "Next ") + "number")
    }

    @ViewBuilder private func equippedMark(_ name: String) -> some View {
        if part != 16 && name == flow.item(store.equipped) {
            Image(systemName:"checkmark.circle.fill")
                .font(.system(size:13,weight:.bold)).foregroundStyle(Color.racingCream,Color.paddockGreen)
                .padding(.top,4).padding(.trailing,6).allowsHitTesting(false)
        }
    }
    private func swatch(_ c: ClubColour, height: CGFloat) -> some View {
        let p = c.paint
        let selected = draft[keyPath:flow.channel] == c
        let locked = !c.unlocked(stamps.count,owned:store.owned)
        return Button { command(.pick(ClubColour.allCases.firstIndex(of:c)!)) } label: {
            ZStack {
                RacePlate().fill(Color(red:Double(p.x),green:Double(p.y),blue:Double(p.z))).padding(3)
                previewRing(selected).padding(3)
                if locked || (selected && c.rawValue != flow.item(store.equipped)) {
                    Image(systemName:locked ? "lock.fill" : flow.before != nil ? "eye.fill" : "checkmark")
                        .font(.system(size:13,weight:.black)).padding(5).background(.black.opacity(0.75),in:Circle())
                }
            }.frame(maxWidth:.infinity).frame(height:height).contentShape(Rectangle())
                .overlay(alignment:.topTrailing) { equippedMark(c.rawValue) }
        }.accessibilityLabel(c.rawValue + (locked ? ", locked preview" : c.rawValue == flow.item(store.equipped) ? ", equipped" : ""))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private static let artwork: [CGImage] = {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        guard let url = bundle.url(forResource:"Murals",withExtension:"png",subdirectory:"Brand")
                ?? bundle.url(forResource:"Murals",withExtension:"png"),
              let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(source,0,nil) else { return [] }
        let rows = [0,222,443,665,887]
        return (0..<8).compactMap { i in
            image.cropping(to:CGRect(x:i%2*887+2,y:rows[i/2]+2,width:883,height:rows[i/2+1]-rows[i/2]-4))
        }
    }()

    private func shade(_ p: P) -> Color {
        Color(red:Double(p.x),green:Double(p.y),blue:Double(p.z))
    }

    private func helmetSample(_ graphic: HelmetGraphic) -> some View {
        let primary = draft.helmet.paint, stripe = draft.stripe.paint
        let sweep = graphic.sweep(primary:primary,paint:stripe)
        return Canvas { context,size in
            let w = size.width/48, h = size.height/12
            for y in 0..<12 {
                for x in 0..<48 {
                    let side = abs(Float(x)-23.5)*0.66
                    let ring = Float(13-y)+0.5
                    let ink: P
                    if let sweep, ring < Float(sweep.limit) {
                        let u = sweep.coordinate(ring,side)
                        ink = sweep.inks[sweep.cuts.firstIndex { u < $0 } ?? sweep.cuts.count]
                    } else {
                        switch graphic {
                        case .solid: ink = primary
                        case .twin: ink = (2...5).contains(side) || y == 10 ? stripe : primary
                        case .check: ink = (x/6+y/2)%2 == 0 ? stripe : primary
                        default: ink = side < 2 ? rgb(0x121820) : (5...9).contains(y) ? stripe : primary
                        }
                    }
                    let cell = CGRect(x:CGFloat(x)*w,y:CGFloat(y)*h,width:w+0.5,height:h+0.5)
                    context.fill(Path(cell),with:.color(shade(ink)))
                }
            }
        }.clipShape(Capsule()).padding(.horizontal,10)
    }

    private func previewRing(_ selected: Bool) -> some View {
        let active = selected && flow.focus == .items
        return RacePlate().stroke(selected ? Color.racingCream : .clear,lineWidth:active ? 5 : 1)
            .overlay(RacePlate().stroke(active ? Color.racingOrange : .clear,lineWidth:3))
            .allowsHitTesting(false)
    }

    private func options<T: RawRepresentable & Hashable>(_ list: [T], row: CGFloat,
            @ViewBuilder label: @escaping (T)->some View) -> some View where T.RawValue == String {
        Grid(horizontalSpacing:3,verticalSpacing:0) {
            ForEach(0..<flow.rows,id:\.self) { i in
                GridRow {
                    ForEach(list.dropFirst(i*flow.columns).prefix(flow.columns),id:\.self) { option in
                        let on = option.rawValue == chosen
                        Button { command(.pick(list.firstIndex(of:option)!)) } label: {
                            label(option).frame(maxWidth:.infinity).frame(height:row-9)
                                .background(.black.opacity(0.8)).clipShape(RacePlate())
                                .overlay { previewRing(on) }
                                .overlay(alignment:.topTrailing) { equippedMark(option.rawValue) }
                                .padding(3).frame(height:row).contentShape(Rectangle())
                        }.accessibilityLabel(option.rawValue + (part != 16 && option.rawValue == flow.item(store.equipped) ? ", equipped" : "")).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        }
    }

    @ViewBuilder private func choices(_ row: CGFloat) -> some View {
        switch part {
        case 19:
            options(SuitDesign.allCases,row:row) { Text($0.rawValue).italic() }
        case 20:
            options(GloveDesign.allCases,row:row) { Text($0.rawValue).italic() }
        case 17:
            options(HelmetShell.allCases,row:row) { Text($0.rawValue).italic() }
        case 18:
            options(TeamKit.allCases,row:row) { kit in
                let look = kit.applying(to:draft)
                VStack(spacing:3) {
                    HStack(spacing:0) {
                        Rectangle().fill(shade(look.body.paint))
                        Rectangle().fill(shade(look.contrastColour.paint))
                        Rectangle().fill(shade(look.accentColour.paint)).frame(width:9)
                    }.frame(width:row*0.86,height:row*0.16).clipShape(RacePlate())
                    Text(kit.rawValue).italic().font(.system(size:row*0.25,weight:.heavy))
                }
            }
        case 16:
            options(InspectionKart.allCases,row:row) { Text($0.rawValue).italic() }
        case 13:
            options(VisorTint.allCases,row:row) { tint in
                HStack {
                    Capsule().fill(LinearGradient(colors:[shade(tint.lens),.white,shade(tint.lens)],startPoint:.topLeading,endPoint:.bottomTrailing)).frame(width:32,height:14)
                    Text(tint.rawValue).italic()
                }
            }
        case 14:
            options(HelmetGraphic.allCases,row:row) { graphic in
                VStack(spacing:2) {
                    helmetSample(graphic).frame(height:row*0.32)
                    Text(graphic.rawValue).italic().font(.system(size:row*0.24,weight:.heavy))
                }
            }
        case 11:
            options(VinylFinish.allCases,row:row) { finish in
                Text(finish.rawValue.capitalized).italic()
            }
        case 12:
            options(NumberBoard.allCases,row:row) { board in
                Text("#"+String(draft.number)).bold().italic()
                    .foregroundStyle(shade(board.digits)).padding(.horizontal,14)
                    .background(shade(board.base),in:RacePlate())
            }
        case 21:
            options(WheelBinding.allCases,row:row) { binding in
                HStack {
                    RacePlate().fill(shade(binding.ink)).frame(width:19,height:16)
                    Text(binding.rawValue).italic()
                }
            }
        case 8:
            options(KartRim.allCases,row:row) { rim in
                Text(rim.rawValue).italic()
            }
        case 1:
            options(KartWrap.allCases,row:row) { style in
                Canvas { context, size in
                    let sample = KartVinyl(style:style,secondary:draft.secondary,pin:draft.pin).artwork(draft.body.paint)
                    let w = size.width/64, h = size.height/16
                    for y in 0..<16 {
                        for x in 0..<64 {
                            let tint = sample.sample(P((Float(x)-32)*0.014,Float(y)*0.023,0))
                            let tile = CGRect(x:CGFloat(x)*w,y:CGFloat(y)*h,width:w+0.5,height:h+0.5)
                            context.fill(Path(tile),with:.color(shade(tint)))
                        }
                    }
                }.overlay { Text(style.rawValue.capitalized).italic().font(.system(size:row*0.23,weight:.heavy)).padding(3).background(.black.opacity(0.78)) }
            }
        case 2:
            options(KartDecal.allCases,row:row) { decal in
                if decal == .clean || decal == .automatic {
                    Text(decal == .clean ? "None" : "Auto").italic()
                } else if Self.artwork.count == 8 {
                    Image(decorative:Self.artwork[decal.index],scale:1).resizable().scaledToFit()
                } else { Text(decal.rawValue.capitalized) }
            }
        case 3:
            options(KartGlow.allCases,row:row) { glow in
                if glow == .off { Image(systemName:"lightbulb.slash") }
                else {
                    Capsule().fill(shade(glow.light)).frame(height:8).padding(.horizontal,12)
                        .shadow(color:shade(glow.light),radius:7)
                }
            }
        default:
            Grid(horizontalSpacing:1,verticalSpacing:0) {
                ForEach(0..<2,id:\.self) { i in
                    GridRow {
                        ForEach(ClubColour.allCases.dropFirst(i*5).prefix(5),id:\.self) { colour in
                            swatch(colour,height:row)
                        }
                    }
                }
            }
        }
    }

    private func categories(_ row: CGFloat) -> some View {
        HStack(spacing:2) {
            ForEach(StudioFlow.groups.indices,id:\.self) { i in
                let active = i == flow.group
                let focused = active && flow.focus == .tabs
                Button { command(.group(i-flow.group)) } label: {
                    Text(StudioFlow.groups[i]).italic().lineLimit(1).minimumScaleFactor(0.72).font(.system(size:min(17,row*0.285),weight:.black))
                        .padding(.horizontal,4)
                        .foregroundStyle(focused ? Color.paddockGreen : Color.racingCream)
                        .frame(maxWidth:.infinity,minHeight:max(44,row*0.74))
                        .background(focused ? Color.racingCream : Color.black.opacity(0.76),in:RacePlate())
                        .overlay(alignment:.bottom) { if active { Color.racingOrange.frame(height:3) } }
                }.accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }

    private var singleSectionTitle: String {
        switch part {
        case 16: "Inspect kart · Preview only"
        case 8: "Steering wheel"
        case 7: "Glove colour"
        default: StudioFlow.parts[part]
        }
    }

    private func sections(_ row: CGFloat) -> some View {
        let parts = StudioFlow.sections[flow.group]
        let width = flow.sectionColumns
        return VStack(spacing:3) {
            ForEach(0..<(parts.count+width-1)/width,id:\.self) { r in
                HStack(spacing:3) {
                    ForEach(parts.dropFirst(width*r).prefix(width),id:\.self) { i in
                        let active = part == i && flow.focus == .category
                        Button { command(.section(i)); flow.browse() } label: {
                            VStack(spacing:2) {
                                Text(parts.count == 1 ? singleSectionTitle : StudioFlow.parts[i]).italic()
                                    .font(.system(size:min(21,row*0.29),weight:.heavy))
                                if row >= 55 && i != 16 {
                                    Text(StudioFlow(draft:draft,part:i).item(draft).capitalized)
                                        .font(.system(size:min(15,row*0.21),weight:.semibold)).opacity(0.82)
                                }
                            }.lineLimit(1).minimumScaleFactor(0.65)
                                .foregroundStyle(active ? Color.paddockGreen : Color.racingCream)
                                .padding(.horizontal,5).frame(maxWidth:.infinity,minHeight:max(44,row*0.81))
                                .background(active ? Color.racingCream : Color.black.opacity(0.58),in:RacePlate())
                                .overlay { ring(active && flow.focus == .category) }
                        }.accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
            }
        }
    }

    @State private var rotation: Float = 0
    @GestureState private var dragAngle: Float = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private func inspection(_ course: Course) -> some View {
        let scene = preview(course)
        let motion: Animation? = reduceMotion || review ? nil : .easeInOut(duration:0.29)
        return StudioCamera(scene,review:review)
            .animation(motion,value:scene.studioDetail)
            .animation(motion,value:flow.angleStep)
            .animation(motion,value:flow.steeringStep)
            .animation(motion,value:part == 12)
    }
    private func ring(_ active: Bool) -> some View {
        RacePlate().stroke(active ? Color.racingOrange : .clear,lineWidth:3).padding(2)
            .allowsHitTesting(false).animation(reduceMotion ? nil : RaceMotion.focus,value:active)
    }
    private var sessionKeyboard: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }
    private var gamepad: Bool {
        #if os(macOS)
        return session.map { $0.nav.showPadHints && !$0.nav.wheelHints } ?? review
        #elseif os(tvOS)
        return false
        #else
        return GCController.controllers().contains { $0.extendedGamepad != nil }
        #endif
    }
    private var canShortcut: Bool {
        #if !os(tvOS)
        available && [.category,.tabs,.apply,.rewards].contains(flow.focus)
        #else
        false
        #endif
    }
    private var remote: Bool {
        #if os(tvOS)
        true
        #else
        false
        #endif
    }
    private var prompt: String {
        #if os(macOS)
        let wheel = session?.nav.wheelHints == true
        let groups = gamepad ? "LB/RB" : wheel ? "Shoulders" : "[ ]"
        let pad = session?.nav.showPadHints ?? review
        let a = wheel ? "Select" : pad ? "Ⓐ" : "Return"
        let b = wheel ? "Back" : pad ? "Ⓑ" : "Esc"
        let x = wheel ? "" : pad ? "Ⓧ" : "Space"
        #else
        let groups = "LB/RB"
        let a = "Ⓐ", b = "Ⓑ", x = "Ⓧ"
        #endif
        #if !os(tvOS)
        let parts = gamepad && StudioFlow.sections[flow.group].count > 1 ? "   LT/RT Part" : ""
        #else
        let parts = ""
        #endif
        if remote {
            switch flow.focus {
            case .category: return "↑ Categories    Select · Edit    Play · Rotate    Back · Exit"
            case .items: return "Select · "+(available ? "Keep" : "Unlocks")+"    Play · Rotate    Back · Undo"
            case .rename: return "↔ Cursor    ↕ Letter    Play · Delete    Select · Done"
            case .digits: return "↔ Number    Select · Keep    Back · Undo"
            default: return "↕ ↔ Move    Select · Confirm    Back · Return"
            }
        }
        switch flow.focus {
        case .undoChoice, .keepChoice: return "↑ Preview   ← → Choose   "+a+" Select   "+b+" Undo"
        case .rename: return "← → Cursor   ↑ ↓ Letter   "+(x.isEmpty ? "" : x+" Delete   ")+a+" Done   "+b+" Undo"
        case .name: return a+" Edit name   "+b+" Back"
        case .number: return a+" Edit number   "+b+" Back"
        case .digits: return "← → Number   "+a+" Keep   "+b+" Undo"
        case .tabs: return "← → Category   ↓ Parts   ↑ Driver   "+b+" Back"
        case .exit: return "↑ ↓ Choose   "+a+" Confirm   "+b+" Keep editing"
        case .category:
            return groups+" Category"+parts+"   "+a+" Edit   "+b+" Back"
        case .items where part == 16: return a+" Inspect   "+b+" Undo"
        case .items: return groups+" Category"+parts+"   "+a+(available ? " Keep   " : " Unlocks   ")+b+" Undo"
        case .apply: return a+(available ? " Equip   " : " Unlocks   ")+b+" Back"
        case .rewards: return a+" Unlocks   "+b+" Back"
        case .progress: return "↑ ↓ Browse   "+b+" Back"
        default: return a+" Select   "+b+" Back"
        }
    }
    private var namePreview: some View {
        let chars = Array(draft.name)
        return HStack(spacing:0) {
            Text(String(chars.prefix(flow.cursor)))
            Text(flow.cursor < chars.count ? String(chars[flow.cursor]) : "_")
                .foregroundStyle(Color.paddockGreen).background(Color.racingCream)
            Text(String(chars.dropFirst(flow.cursor+1)))
        }.monospaced()
    }
    private func studioAction(_ title: String,_ focused: Bool,_ row: CGFloat) -> some View {
        Text(title).italic().frame(maxWidth:.infinity).frame(height:row)
            .foregroundStyle(focused ? Color.paddockGreen : Color.racingCream)
            .background(focused ? Color.racingCream : Color.paddockGreen,in:RacePlate())
            .overlay { ring(focused) }
    }
    private func paintShop(_ row: CGFloat) -> some View {
        VStack(spacing:row <= 44 ? 1 : 3) {
            if flow.focus == .exit {
                Text(GarageExit.title).font(.title2.bold().italic()).padding(.bottom,12)
                ForEach(GarageExit.allCases,id:\.self) { choice in
                    Button { flow.exitChoice = choice; command(.accept) } label: {
                        studioAction(choice.rawValue,flow.exitChoice == choice,row)
                    }
                }
            } else if flow.browsing {
                categories(row)
                HStack {
                    Text(StudioFlow.parts[part]+" / "+chosen.capitalized).font(.system(size:row*0.31,weight:.black)).italic().lineLimit(1).minimumScaleFactor(0.65)
                    Spacer()
                    if part != 16 {
                        Text("Equipped · "+flow.item(store.equipped).capitalized)
                            .font(.system(size:row*0.24,weight:.semibold))
                    }
                }.padding(.horizontal,9).padding(.vertical,4)
                choices(row)
                HStack {
                    Button { command(.cancel) } label: { studioAction(gamepad ? "Ⓑ Undo" : "Undo",flow.focus == .undoChoice,row) }
                    Button { flow.focus = .keepChoice; command(.accept) } label: {
                        studioAction((gamepad && flow.focus != .undoChoice ? "Ⓐ " : "")+(part == 16 ? "Inspect" : available ? "Keep" : "Unlocks"),flow.focus == .keepChoice,row)
                    }
                }
            } else {
                HStack(spacing:3) {
                    Group {
                        if flow.focus == .rename { namePreview } else if naming {
                            TextField("Driver name",text:$flow.draft.name).textFieldStyle(.plain)
                                .focused($nameFocus).onAppear { nameFocus = true }
                                .onSubmit { finishName() }
                                .onChange(of:nameFocus) { _,focused in if !focused && naming { finishName() } }
                        } else {
                            Button { flow.undo(); priorName = draft.name; naming = true } label: {
                                HStack {
                                    Text(draft.name.isEmpty ? "Driver" : draft.name)
                                    Spacer()
                                    Image(systemName:"pencil")
                                }.frame(minHeight:44).contentShape(Rectangle())
                            }
                        }
                    }
                        .accessibilityLabel("Driver name")
                        .onChange(of:draft.name) { _,v in flow.draft.name = String(v.prefix(18)) }
                        .padding(.horizontal,16).frame(height:row).background(.black.opacity(0.72),in:RacePlate())
                        .overlay { ring(flow.focus == .name || flow.focus == .rename) }
                    HStack(spacing:0) {
                        numberArrow(-1)
                        Text("#\(draft.number)").monospacedDigit().accessibilityLabel("Race number \(draft.number)")
                        numberArrow(1)
                    }.frame(height:row).background(Color.paddockGreen,in:RacePlate())
                        .overlay { ring(flow.focus == .number || flow.focus == .digits) }
                }
                categories(row)
                sections(row)
                HStack(spacing:5) {
                    Button { command(.unlocks) } label: { studioAction(gamepad ? "Ⓨ Unlocks" : "Unlocks",flow.focus == .rewards,row) }
                    Button { command(.equip) } label: { studioAction(gamepad && canShortcut ? "☰  Equip and exit" : "Equip and exit",flow.focus == .apply,row) }
                }
            }
        }.lineLimit(1).minimumScaleFactor(0.65)
    }

    private var rewards: some View {
        VStack(alignment:.leading,spacing:8) {
            Button { command(.cancel) } label: {
                Label("Garage",systemImage:"chevron.left").frame(maxWidth:.infinity,minHeight:44)
                    .background(Color.paddockGreen,in:RacePlate())
            }.overlay { ring(flow.focus == .shopBack) }
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment:.leading,spacing:10) {
                        VStack(alignment:.leading,spacing:6) {
                            Text(Mastery.progress(stamps)).font(.headline)
                            HStack(spacing:6) {
                                ForEach(Mastery.milestones,id:\.self) { colour in
                                    let p = colour.paint
                                    let earned = stamps.count >= colour.target
                                    HStack(spacing:4) {
                                        if earned { Image(systemName:"checkmark") }
                                        else { Text(String(colour.target)) }
                                        Text(colour.rawValue.capitalized)
                                    }.font(.callout.bold().italic()).lineLimit(1).minimumScaleFactor(0.72)
                                        .frame(maxWidth:.infinity,minHeight:30)
                                        .foregroundStyle(Color.black)
                                        .background(Color(red:Double(p.x),green:Double(p.y),blue:Double(p.z)),in:RacePlate())
                                        .accessibilityElement(children:.ignore)
                                        .accessibilityLabel(colour.rawValue.capitalized + (earned ? " unlocked" : " at \(colour.target) clean layouts"))
                                }
                            }
                            ForEach(GameFeatures.candidates.sorted(),id:\.self) { name in
                                Label(EventTrack.publicLabel(name),systemImage:stamps.contains(name) ? "checkmark.circle.fill" : "circle").font(.callout)
                            }
                        }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                            .overlay { Rectangle().stroke(flow.focus == .progress ? Color.racingOrange : .clear,lineWidth:2) }
                            .id(StudioFlow.Focus.progress)
                        Text("Coast collection").font(.headline)
                        Text("Gold and Lagoon for all colour slots. One permanent cosmetic purchase.").font(.callout)
                        if store.owned { Label("Owned",systemImage:"checkmark.circle") }
                        else if let product = store.item {
                            Button { flow.focus = .buy; command(.accept) } label: {
                                Text("Buy Coast · "+product.displayPrice).frame(maxWidth:.infinity,minHeight:44)
                                    .background(Color.paddockGreen,in:RacePlate())
                            }.disabled(store.busy).overlay { ring(flow.focus == .buy) }.id(StudioFlow.Focus.buy)
                        }
                        Button { flow.focus = .restore; command(.accept) } label: {
                            Text("Restore purchases").frame(maxWidth:.infinity,minHeight:44)
                                .background(Color.paddockGreen,in:RacePlate())
                        }.disabled(store.busy).overlay { ring(flow.focus == .restore) }
                        if store.busy { ProgressView() }
                        if !store.message.isEmpty { Text(store.message).font(.callout) }
                        Color.clear.frame(height:1).id(StudioFlow.Focus.restore)
                    }.padding(12)
                }.background(.black.opacity(0.82))
                .onChange(of:flow.focus) { _,f in
                    withAnimation(reduceMotion ? nil : .easeOut(duration:0.12)) {
                        scroll.scrollTo(f == .shopBack ? .progress : f,anchor:f == .restore ? .bottom : .top)
                    }
                }
                .onChange(of:canBuy) { _,value in flow.repairShop(canBuy:value) }
            }
        }
    }

    private func overviewList(_ h: CGFloat) -> some View {
        let list = flow.menuRows
        let head = min(114,max(32,h*0.10))
        let row = max(44,min(90,(h*0.92-head)/(9*1.05)))
        let gap = max(1,row*0.044)
        let size = max(13,min(row*0.42,h*0.032))
        return VStack(alignment:.leading,spacing:max(1,row*0.044)) {
            MenuMasthead(title:flow.overview ? "Garage" : "Customise",height:head,back:{ command(.cancel) })
                .padding(.bottom,row*0.18)
            let rows = VStack(spacing:gap) {
                ForEach(list.indices,id:\.self) { index in
                    let item = list[index]
                    let active = flow.activeRow == item
                    HStack(spacing:0) {
                        Button {
                            activate(item,.accept)
                        } label: {
                            HStack {
                                Text(item.title)
                                if item == .name && !naming {
                                    Spacer()
                                    if flow.focus == .rename { namePreview } else { Text(draft.name).truncationMode(.middle).padding(.trailing,14) }
                                }
                                if item == .details { Spacer(); Image(systemName:"slider.horizontal.3").padding(.trailing,12) }
                            }.frame(maxWidth:.infinity,minHeight:row,alignment:.leading)
                                .contentShape(Rectangle())
                        }
                        if item == .name && naming {
                            TextField("Driver name",text:$flow.draft.name).textFieldStyle(.plain)
                                .focused($nameFocus).onAppear { nameFocus = true }
                                .onSubmit { finishName() }
                                .onChange(of:nameFocus) { _,focused in if !focused && naming { finishName() } }
                                .onChange(of:draft.name) { _,v in flow.draft.name = String(v.prefix(18)) }
                        }
                        if let value = flow.value(item) {
                            Button { activate(item,.move(-1,0)) } label: {
                                Image(systemName:"chevron.left").frame(width:row*0.63,height:row).contentShape(Rectangle())
                            }.accessibilityLabel("Previous "+item.title)
                            Button { activate(item,.move(1,0)) } label: {
                                HStack(spacing:0) {
                                    if case .part(let id) = item, let colour = flow.colour(id) {
                                        Circle().fill(shade(colour.paint)).frame(width:size,height:size)
                                            .overlay { Circle().stroke(.white.opacity(0.55)) }.padding(.trailing,6)
                                    }
                                    Text(value).layoutPriority(1)
                                    Image(systemName:"chevron.right").frame(width:row*0.63)
                                }.frame(height:row).contentShape(Rectangle())
                            }.accessibilityLabel(item.title+", "+value+", next")
                        }
                    }
                    .font(.raceHeading(size)).lineLimit(1).minimumScaleFactor(0.61)
                    .padding(.leading,row*0.42).padding(.trailing,row*0.13)
                    .foregroundStyle(active ? Color.paddockGreen : Color.racingCream)
                    .background(active ? Color.racingCream : Color.black.opacity(0.68),in:RacePlate())
                    .accessibilityAddTraits(active ? .isSelected : []).id(index)
                }
            }
            if head + row*0.18 + CGFloat(list.count)*(row+gap) > h*0.92 {
                MenuScroll(index:list.firstIndex(of:flow.activeRow) ?? 0,count:list.count) { rows }
                    .id(flow.overview ? -1 : flow.page)
            } else { rows }
        }
    }
    private func overviewTools(_ h: CGFloat) -> some View {
        let size = max(13,min(32,h*0.027))
        let keys = sessionKeyboard && h > 420
        let pad = gamepad && h > 420
        return VStack(alignment:.trailing) {
            HStack(spacing:0) {
                Button { command(.cancel) } label: {
                    Text(pad ? "Ⓑ  Back" : keys ? "Esc  Back" : "Back").padding(.horizontal,12).frame(minHeight:44)
                }
                if !remote && flow.overview {
                    Button { command(.group(1)) } label: {
                        Text(pad ? "LB/RB  Rotate" : keys ? "[ / ]  Rotate" : "Rotate").padding(.horizontal,12).frame(minHeight:44)
                    }
                }
                Button { command(.rotate) } label: {
                    Text((pad ? "Ⓧ  " : keys ? "Space  " : remote ? "▶Ⅱ  " : "") + (flow.overview ? "Camera" : flow.cockpit ? "Steer" : "Rotate"))
                        .padding(.horizontal,12).frame(minHeight:44)
                }
            }.font(.raceHeading(max(13,size*0.82))).background(.black.opacity(0.72),in:RacePlate())
            Spacer()
            VStack(alignment:.leading,spacing:4) {
                if flow.editing {
                    Text(flow.detailRow == .name ? draft.name : StudioFlow.parts[part]+"    /    "+chosen.capitalized)
                        .foregroundStyle(Color.acid)
                    Text(flow.focus == .rename ? prompt : status).font(.raceHeading(size*0.8))
                } else {
                Text((available ? draft == store.equipped ? "Equipped" : "Preview" : "Preview only")+"    /    "+(draft.teamKit?.rawValue ?? draft.body.rawValue.capitalized)+"   #"+String(draft.number))
                    .foregroundStyle(Color.acid)
                Text((draft.shell ?? .club).rawValue+" helmet   /   "+(draft.tailoring ?? .club).rawValue+" suit   /   "+(draft.gloveDesign ?? .race).rawValue+" gloves")
                    .font(.raceHeading(size*0.79))
                }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,size*1.5).padding(.vertical,size*0.65)
                .background(.black.opacity(0.78),in:RacePlate())
        }.font(.raceHeading(size)).lineLimit(1).minimumScaleFactor(0.6)
    }
    @ViewBuilder private var studioContent: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let row = max(44,min(76,h*0.102))
            let quick = !collection && (flow.overview && flow.focus != .exit || flow.editing && (flow.focus == .category || flow.focus == .rename))
            let width = quick ? min(w*0.49,max(250,w*0.35)) : min(w*0.59,max(292,min(w*0.45,610)))
            ZStack {
                Color.base.ignoresSafeArea()
                if let course {
                    inspection(course)
                } else { ProgressView() }
            }.frame(width:w-width*0.99,height:h).contentShape(Rectangle())
                #if !os(tvOS)
                .gesture(DragGesture(minimumDistance:5)
                    .updating($dragAngle) { drag,state,_ in
                        if !collection { state = Float(drag.translation.width)/155 }
                    }.onEnded { drag in
                        if !collection && !flow.cockpit { rotation += Float(drag.translation.width)/155 }
                    })
                #endif
                .position(x:w/2+width*0.495,y:h/2)
            LinearGradient(stops:[.init(color:.paddockGreen,location:0),.init(color:.base,location:width/w),.init(color:.clear,location:width/w+0.1)],startPoint:.leading,endPoint:.trailing)
                .ignoresSafeArea().allowsHitTesting(false)
            HStack(spacing:0) {
                if quick {
                    overviewList(h).frame(width:width).frame(maxHeight:.infinity,alignment:.top)
                    overviewTools(h).padding(.leading,w*0.075)
                } else {
                VStack(spacing:6) {
                    if h > 475 {
                        MenuMasthead(title:collection ? "Unlocks" : flow.editing ? "Customise" : "Garage",
                                     height:min(70,row*0.97),back:{ command(.cancel) })
                    }
                    if collection { rewards } else { paintShop(row) }
                    if gamepad || (h > 435 && sessionKeyboard) || remote {
                        Text(prompt).font(.system(size:min(row*0.25,19),weight:.bold))
                            .lineLimit(1).minimumScaleFactor(0.65).padding(.vertical,8)
                            .frame(maxWidth:.infinity).background(.black.opacity(0.76),in:RacePlate())
                    }
                }.frame(width:width)
                Spacer()
                VStack(alignment:.trailing) {
                    Button { command(.cancel) } label: {
                        Label(flow.focus == .category && flow.entry != .details ? "Exit" : "Back",systemImage:"xmark").padding(.horizontal,18).frame(minHeight:44)
                            .background(.black.opacity(0.7),in:RacePlate())
                    }
                    Spacer()
                    if !collection && flow.focus != .exit {
                        VStack(alignment:.trailing,spacing:3) {
                            if flow.model != .venue && part != 16 {
                                Text(flow.model.rawValue+" preview").font(.caption.bold())
                            }
                            Text(chosen.capitalized).italic().lineLimit(1)
                            Text(status).font(.caption.bold()).foregroundStyle(Color.cyan).lineLimit(2)
                        }.padding(12).background(.black.opacity(0.8),in:RacePlate())
                    }
                    if !collection && flow.focus != .exit && flow.focus != .rename {
                        Button { command(.rotate) } label: {
                            Label(flow.cockpit ? "Steer" : "Rotate",systemImage:gamepad ? "x.circle" : flow.cockpit ? "steeringwheel" : "rotate.3d").padding(.horizontal,18)
                                .frame(minHeight:44).background(.black.opacity(0.7),in:RacePlate())
                        }
                    }
                }
            }
            }.padding(.horizontal,w*0.03).padding(.vertical,max(0,(h-330)*0.06))
                .font(.system(size:row*0.31,weight:.heavy)).foregroundStyle(Color.racingCream)
        }.background(Color.base.ignoresSafeArea()).buttonStyle(.plain).environment(\.colorScheme,.dark).tint(Color.racingOrange)
        #if os(macOS)
        .onAppear {
            session?.nav.waitForNewDirection(session?.previousPad ?? PadState())
            session?.studioCommand = command
        }
        .onDisappear { session?.studioCommand = nil }
        #elseif os(tvOS)
        .remoteSurface(confirm:{ command(.accept) },move:{ command(.move($0,$1)) })
        .onPlayPauseCommand { command(.rotate) }
        .onExitCommand { command(.cancel) }
        #else
        .modifier(PadMenu(editingLook:true) { key in
            switch key {
            case .finish: command(.finish)
            case .previousPart: command(.cycle(-1))
            case .nextPart: command(.cycle(1))
            case .previous: command(.move(0,-1))
            case .next: command(.move(0,1))
            case .shorter: command(.group(-1))
            case .longer: command(.group(1))
            case .colourLeft: command(.move(-1,0))
            case .colourRight: command(.move(1,0))
            case .difficulty: command(.rotate)
            case .studio: command(.unlocks)
            case .accept: command(.accept)
            case .back: command(.cancel)
            default: break
            }
        })
        #endif
    }
    var body: some View {
        studioContent.task {
            guard !review else { return }
            let selected = site, model = vehicle
            course = await Task.detached {
                Course(studio:selected.circuit(reverse:false,terrain:nil),vehicle:model)
            }.value
            await store.discover()
        }
    }
}

#if os(iOS) || os(tvOS)
import MetalKit
struct StudioDisplay: UIViewRepresentable {
    let scene: Scene
    var prepared: MetalRenderer? = nil
    final class Display: MTKView {
        var renderer: MetalRenderer?
        var scene: Scene?
        override func layoutSubviews() {
            super.layoutSubviews()
            guard !autoResizeDrawable, bounds.width > 0, bounds.height > 0 else { return }
            let scale = min(traitCollection.displayScale,1440/bounds.width)
            let size = CGSize(width:floor(bounds.width*scale),height:floor(bounds.height*scale))
            if drawableSize != size { drawableSize = size }
        }
        override func draw(_ rect: CGRect) {
            guard let renderer, let scene, let target = currentDrawable else { return }
            _ = renderer.render(scene,to:target.texture,drawable:target,quality:.performance)
        }
    }
    func makeUIView(context: Context) -> Display {
        let gpu = MTLCreateSystemDefaultDevice()
        let view = Display(frame:.zero,device:gpu)
        if let prepared {
            view.renderer = prepared
            view.autoResizeDrawable = false
        } else if let gpu { view.renderer = try? MetalRenderer(gpu) }
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        return view
    }
    func updateUIView(_ view: Display,context: Context) {
        view.scene = scene
        if prepared == nil { view.renderer?.resetHistory() }
        view.setNeedsDisplay()
    }
}
#endif

struct SetupValueFace: View {
    let title,value:String
    let height:CGFloat
    let focused:Bool
    var previous:(()->Void)? = nil

    var body: some View {
        HStack(spacing:0) {
            Text(title)
            Spacer(minLength:4)
            if let previous {
                Button(action:previous) {
                Image(systemName:"chevron.left").frame(width:44,height:height).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Previous "+title)
            } else { Image(systemName:"chevron.left").frame(width:44) }
            Text(value)
            Image(systemName:"chevron.right").frame(width:42)
        }
        .font(.raceHeading(height >= 75 ? 30 : 20)).lineLimit(1).minimumScaleFactor(0.75)
        .padding(.leading,22).padding(.trailing,5).frame(height:height)
        .foregroundStyle(focused ? Color.paddockGreen : .racingCream)
        .background(focused ? Color.racingCream : Color.black.opacity(0.68),in:RacePlate())
        .contentShape(Rectangle())
    }
}
