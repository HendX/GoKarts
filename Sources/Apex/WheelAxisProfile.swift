import Foundation
import RacingCore

/// HID enumeration order can change when the wheel or a separate pedal set
/// reconnects. Persist the device and element identity alongside calibration.
struct WheelAxisID: Codable, Equatable {
    let vendor, product: Int
    let serial: String?
    let location: Int?
    let page, usage, cookie, minimum, maximum: Int

    var reportID: Int? = nil

    func feedbackPreferenceKey(direction: Float) -> String {
        // Element cookies and enumeration order can change on reconnect. A
        // serialised base can also move ports without changing its identity.
        let device = serial.map { "serial."+$0 } ?? location.map { "port."+String($0) } ?? "model"
        return "apex.r3ConfirmedPull.v1.\(vendor).\(product).\(page).\(usage).\(reportID ?? -1).\(direction > 0 ? 1 : -1).\(device)"
    }

    /// A cookie identifies one element within a single IOHIDDevice. Some
    /// inventories list the same element twice. Cookies on separate devices
    /// are unrelated, so call this once per device, before combining axes.
    static func distinctOnDevice<T>(_ elements: [T], cookie: (T) -> Int) -> [T] {
        var seen = Set<Int>()
        return elements.filter { seen.insert(cookie($0)).inserted }
    }

    enum Match {
        case found(Int), missing, ambiguous
    }

    func match(in available: [Self]) -> Match {
        guard vendor > 0, product > 0 else { return .missing }
        var matches = available.indices.filter {
            let item = available[$0]
            return item.vendor == vendor && item.product == product && item.page == page && item.usage == usage
        }
        if let serial {
            let exact = matches.filter { available[$0].serial == serial }
            matches = exact.isEmpty ? matches.filter { available[$0].serial == nil } : exact
        }
        if let location, matches.contains(where:{ available[$0].location == location }) {
            matches = matches.filter { available[$0].location == location }
        }
        guard !matches.isEmpty else { return .missing }
        guard Set(matches.map { available[$0].location }).count <= 1,
              Set(matches.map { available[$0].serial }).count <= 1 else { return .ambiguous }
        if let reportID { matches = matches.filter { available[$0].reportID == reportID } }
        guard !matches.isEmpty else { return .missing }
        // Calibration is normalised. A changed logical range or element cookie
        // can disambiguate duplicate usages, but need not invalidate a unique axis.
        let sameRange = matches.filter { available[$0].minimum == minimum && available[$0].maximum == maximum }
        if !sameRange.isEmpty { matches = sameRange }
        if matches.count == 1 { return .found(matches[0]) }
        let exact = matches.filter { available[$0].cookie == cookie }
        return exact.count == 1 ? .found(exact[0]) : .ambiguous
    }

    func index(in available: [Self]) -> Int? {
        if case .found(let index) = match(in:available) { return index }
        return nil
    }
}

struct WheelAxisProfile {
    private struct Entry: Codable {
        let id: WheelAxisID
        let rest, direction: Float
    }
    private let storage: UserDefaults?
    private static let key = "apex.usbAxes.v1"
    private var entries: [String:Entry]

    init(_ storage: UserDefaults?) {
        self.storage = storage
        entries = storage?.data(forKey:Self.key).flatMap { try? JSONDecoder().decode([String:Entry].self,from:$0) } ?? [:]
    }

    var savedCount: Int { entries.count }
    func status(_ axis: USB.Axis, available: [WheelAxisID], activeIndex: Int? = nil) -> String {
        guard let entry = entries[axis.rawValue] else { return "Unassigned" }
        let result: String
        switch entry.id.match(in:available) {
        case .missing: result = "waiting for matching device or axis"
        case .ambiguous:
            let candidates = available.filter {
                $0.vendor == entry.id.vendor && $0.product == entry.id.product && $0.page == entry.id.page && $0.usage == entry.id.usage
            }.map { "r\($0.reportID.map(String.init) ?? "?")/c\($0.cookie)" }
            let sessionSelection = activeIndex.map { " · using manually selected cookie \(available[$0].cookie) this session" } ?? ""
            result = "multiple matching axes [\(candidates.joined(separator:", "))]"+sessionSelection
        case .found(let i): result = "matched cookie \(available[i].cookie)"
        }
        return String(format:"Saved %04X:%04X %04X:%04X · %@ · rest %.3f · direction %+.0f",
                      entry.id.vendor,entry.id.product,entry.id.page,entry.id.usage,result,entry.rest,entry.direction)
    }

    func resolve(in available: [WheelAxisID]) -> [USB.Axis:AxisBinding] {
        var result = [USB.Axis:AxisBinding]()
        var used = Set<Int>()
        for axis in USB.Axis.allCases {
            guard let entry = entries[axis.rawValue], (0...1).contains(entry.rest), abs(entry.direction) == 1,
                  let i = entry.id.index(in:available), used.insert(i).inserted else { continue }
            result[axis] = AxisBinding(index:i,rest:entry.rest,direction:entry.direction)
        }
        return result
    }

    mutating func assign(_ axis: USB.Axis, binding: AxisBinding, in available: [WheelAxisID]) {
        entries = entries.filter { $0.value.id.index(in:available) != binding.index }
        entries[axis.rawValue] = Entry(id:available[binding.index],rest:binding.rest,direction:binding.direction)
        if let data = try? JSONEncoder().encode(entries) { storage?.set(data,forKey:Self.key) }
    }
}
