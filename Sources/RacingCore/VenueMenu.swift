// Renderer-free contract. Keys come from the approved offline catalogue,
// never from translated titles, array offsets or the active input device.
public struct VenueEntry: Codable, Equatable {
    public let key, title: String
    public let layouts, states, settings, uses: [String]
    public init(key: String, title: String, layouts: [String], states: [String], settings: [String], uses: [String]) {
        self.key = key
        self.title = title
        self.layouts = layouts
        self.states = states
        self.settings = settings
        self.uses = uses
    }
    public func values(_ filter: VenueMenu.Filter) -> [String] {
        switch filter {
        case .state: states
        case .setting: settings
        case .use: uses
        }
    }
}

public struct VenueMenu {
    public enum Filter: String, CaseIterable, Codable {
        case state, setting, use
        public var allLabel: String {
            switch self {
            case .state: return "All states"
            case .setting: return "All types"
            case .use: return "All uses"
            }
        }
    }
    public enum Action { case move(Int,Int), preview(String), layout(String), cycle(Filter,Int), confirm, back }
    public enum Result: Equatable { case stay, select(String), exit }
    public let entries: [VenueEntry]
    public private(set) var preview: String
    public private(set) var choosingLayout = false
    public private(set) var filter: Filter?
    public private(set) var choices: [Filter:String] = [:]
    private var remembered: [String:String] = [:]

    private let filtering: Bool
    public init(_ entries: [VenueEntry], layout: String, choices: [Filter:String] = [:], filtering: Bool = false) {
        self.filtering = filtering
        self.entries = entries
        let selected = entries.first { $0.layouts.contains(layout) }
        preview = selected?.key ?? entries.first?.key ?? ""
        if let selected { remembered[selected.key] = layout }
        self.choices = filtering ? choices : [:]
        if !visible.contains(where:{ $0.key == preview }) {
            if let first = visible.first { preview = first.key }
            else { self.choices = [:] }
        }
    }
    /// Returning from setup restores the committed route, not the last hovered card.
    /// Retain compatible filters and each venue's remembered alternate layout.
    public mutating func restore(layout id: String) {
        guard let entry = entries.first(where: { $0.layouts.contains(id) }) else { return }
        choices = choices.filter { entry.values($0.key).contains($0.value) }
        preview = entry.key
        remembered[preview] = id
        choosingLayout = false
        filter = nil
    }

    public struct LayoutOption {
        public let id, title: String
        public let selected, focused: Bool
    }

    /// Keep focus separate from the chosen route as the player moves up to filters.
    public var layoutOptions: [LayoutOption] {
        let current = layout
        return layouts.map { id in
            LayoutOption(id:id,title:WorldCircuit(rawValue:id)?.routeLabel ?? id,
                         selected:id == current,focused:choosingLayout && id == current)
        }
    }

    public var layouts: [String] { entries.first { $0.key == preview }?.layouts ?? [] }
    public var layout: String? { remembered[preview] ?? entries.first { $0.key == preview }?.layouts.first }
    private func matches(_ entry: VenueEntry, except: Filter? = nil) -> Bool {
        choices.allSatisfy { $0.key == except || entry.values($0.key).contains($0.value) }
    }
    public var visible: [VenueEntry] { entries.filter { matches($0) } }
    public var filters: [Filter] {
        guard filtering else { return [] }
        return Filter.allCases.filter { f in Set(entries.flatMap { $0.values(f) }).count > 1 }
    }
    public func options(_ f: Filter) -> [String] {
        Set(entries.filter { matches($0,except:f) }.flatMap { $0.values(f) }).sorted()
    }
    @discardableResult public mutating func send(_ action: Action) -> Result {
        switch action {
        case .back:
            if choosingLayout { choosingLayout = false; return .stay }
            if filter == nil { return .exit }
            filter = nil
        case .confirm:
            if let filter { return send(.cycle(filter,1)) }
            if let layout { return .select(layout) }
        case .layout(let key):
            guard layouts.contains(key) else { return .stay }
            remembered[preview] = key
            filter = nil
        case .preview(let key):
            guard visible.contains(where:{ $0.key == key }) else { return .stay }
            filter = nil
            choosingLayout = false
            preview = key
        case .cycle(let f,let step):
            choosingLayout = false
            guard filters.contains(f) else { return .stay }
            let values = options(f)
            let current = choices[f].flatMap { values.firstIndex(of:$0) }.map { $0+1 } ?? 0
            let next = (current + step.signum() + values.count+1) % (values.count+1)
            choices[f] = next == 0 ? nil : values[next-1]
            let rows = visible
            if !rows.contains(where:{ $0.key == preview }), let first = rows.first { preview = first.key }
        case .move(let x,let y):
            if y > 0 {
                choosingLayout = filter != nil && layouts.count > 1
                filter = nil
            } else if y < 0 {
                if filter == nil && !choosingLayout && layouts.count > 1 { choosingLayout = true }
                else if let first = filters.first { filter = filter ?? first; choosingLayout = false }
            } else if choosingLayout {
                if let layout, let i = layouts.firstIndex(of:layout), layouts.indices.contains(i+x) {
                    remembered[preview] = layouts[i+x]
                }
            } else if let f = filter, let i = filters.firstIndex(of:f) {
                if filters.indices.contains(i+x) { filter = filters[i+x] }
            } else {
                let rows = visible
                if let i = rows.firstIndex(where:{ $0.key == preview }), rows.indices.contains(i+x) { preview = rows[i+x].key }
            }
        }
        return .stay
    }
}

/// Logical units for the available picker area below the mode bar.
public struct VenueMetrics {
    public let compact: Bool
    public let scale, heading, cardWidth, cardHeight, summaryWidth: Double
    public init(width: Double, height: Double, inset: Double) {
        compact = height < 430
        scale = min(1.6,max(1,width/1100))
        heading = compact ? 24 : 40*scale
        cardWidth = compact ? 232 : 210*scale
        cardHeight = compact ? 80 : 136*scale
        summaryWidth = max(0,width-2*inset)*0.41
    }
}

extension WorldCircuit {
    public var routeLabel: String {
        switch self {
        case .moorePark: "Main 2024"
        case .mooreInfield: "Infield"
        case .mooreSprint: "Sprint"
        case .bolivar: "Championship"
        case .bolivarClassic: "Classic"
        case .xkarts: "Adult"
        case .xkartsJunior: "Junior"
        default: rawValue
        }
    }
}
