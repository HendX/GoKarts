import Foundation
import RacingCore

struct FeedbackError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

// USB Physical Interface Device (PID) usage page 0x0F, device-managed effects.
// Report IDs, bit offsets, selector ordinals and ranges come from this wheel's
// HID descriptor. Unsupported layouts fail before any output is attempted.
struct WheelPID {
    static func isR3(vendor: Int, product: Int) -> Bool {
        vendor == 0x346e && (product == 0x0005 || product == 0x0015)
    }

    private struct Globals {
        var page = 0, id = 0, count = 0, size = 0, lo = 0, hi = 0, exponent = 0, unit = 0
    }
    private struct Field {
        let bit: Int
        let g: Globals
        let choices: [Int]
        func option(_ usage: Int) throws -> Int {
            guard let i = choices.firstIndex(of:0x0f0000+usage), i+g.lo <= g.hi else {
                throw FeedbackError(String(format:"Missing PID selector 0x%02X.",usage))
            }
            return i+g.lo
        }
        func get(_ bytes: [UInt8]) -> Int {
            var value = 0
            for j in 0..<g.size {
                let i = bit+j
                value |= Int((bytes[i/8] >> (i%8)) & 1) << j
            }
            return value
        }
        func put(_ value: Int, into bytes: inout [UInt8]) throws {
            guard value >= max(0,g.lo), value <= g.hi, value < 1 << g.size else {
                throw FeedbackError("PID field out of range.")
            }
            for j in 0..<g.size {
                let i = bit+j, mask = UInt8(1 << (i%8))
                bytes[i/8] = (bytes[i/8] & ~mask) | ((value >> j & 1) == 1 ? mask : 0)
            }
        }
    }
    private struct Report {
        let id: Int
        var bits = 8
        var enableActuatorsBit: Int?
        var fields = [Int:Field]()
        func blank() -> [UInt8] { [UInt8(id)] + [UInt8](repeating:0,count:(bits-1)/8) }
        func field(_ usage: Int) throws -> Field {
            guard let field = fields[usage] else {
                throw FeedbackError(String(format:"Missing PID field 0x%02X in report %d.",usage,id))
            }
            return field
        }
        func make(_ values: [(Int,Int)]) throws -> [UInt8] {
            var data = blank()
            for (usage,value) in values { try field(usage).put(value,into:&data) }
            return data
        }
    }

    private static func parse(_ bytes: [UInt8]) throws -> [Int:Report] {
        let invalid = FeedbackError("Unsupported USB force feedback descriptor.")
        guard bytes.count <= 65535 else { throw invalid }
        let required = [0x21,0x73,0x77,0x90,0x95,0xab,0x89]
        var reports = [Int:Report](), owners = [Int:Int]()
        var g = Globals(), stack = [Globals](), collections = [Int](), usages = [Int]()
        var minimum: Int?, i = 0
        while i < bytes.count {
            let key = Int(bytes[i]); i += 1
            let n = [0,1,2,4][key & 3]
            guard key != 0xfe, i+n <= bytes.count else { throw invalid }
            var v = 0
            for j in 0..<n { v |= Int(bytes[i+j]) << (j*8) }
            i += n
            let signed = n > 0 && v >= 1 << (n*8-1) ? v-(1 << (n*8)) : v
            let usage = n == 4 ? v : (g.page << 16) | v
            switch key & 0xfc {
            case 0x04: g.page = v
            case 0x14: g.lo = signed
            case 0x24: g.hi = g.lo < 0 ? signed : v
            case 0x54: g.exponent = (v & 15) >= 8 ? (v & 15)-16 : v & 15
            case 0x64: g.unit = v
            case 0x74: g.size = v
            case 0x84: g.id = v
            case 0x94: g.count = v
            case 0xa4: stack.append(g)
            case 0xb4:
                guard let previous = stack.popLast() else { throw invalid }
                g = previous
            case 0x08: usages.append(usage)
            case 0x18: minimum = usage
            case 0x28:
                if let low = minimum, usage >= low, usage-low < 256 { usages += low...usage }
            case 0xa0: collections.append(usages.first ?? 0)
            case 0xc0:
                guard collections.popLast() != nil else { throw invalid }
            case 0x90,0xb0:
                let feature = key & 0xfc == 0xb0
                let group = collections.first { $0 >> 16 == 15 && required.contains($0 & 0xffff) }
                let kind = (group ?? 0) & 0xffff
                let index = g.id + (feature ? 256 : 0)
                if let owner = owners[index], owner != kind { throw invalid }
                owners[index] = kind
                guard kind != 0 else { break }
                guard feature == (kind == 0xab || kind == 0x89), (1...255).contains(g.id),
                      (1...32).contains(g.size), (1...128).contains(g.count) else { throw invalid }
                var report = reports[kind] ?? Report(id:g.id)
                guard report.id == g.id, report.bits+g.size*g.count <= 1024 else { throw invalid }
                for j in 0..<g.count {
                    defer { report.bits += g.size }
                    if v & 1 != 0 { continue } // Constant padding
                    let array = v & 2 == 0
                    let u = usages.isEmpty ? 0 : usages[min(j,usages.count-1)]
                    // The 346E:0005 descriptor exposes Device Control as six
                    // named switches in an eight-bit field, with logical bounds
                    // 1...6 inherited from the selector form. Enable is bit 0.
                    if kind == 0x95, collections.last == 0x0f0096, !array,
                       g.size == 1, g.count == 8, j == 0, g.lo == 1, g.hi == 6,
                       usages == Array(0x0f0097...0x0f009c) {
                        guard report.enableActuatorsBit == nil else { throw invalid }
                        report.enableActuatorsBit = report.bits
                    }
                    var tag = u >> 16 == 15 ? u & 0xffff : 0
                    if collections.contains(0x0f0057) { tag = 0x57 }
                    if array {
                        guard let parent = collections.last(where:{ $0 >> 16 == 15 }) else { throw invalid }
                        tag = parent & 0xffff
                        if tag == 0x95 { tag = 0x96 }
                    }
                    if ![0x22,0x25,0x50,0x52,0x56,0x57,0x70,0x78,0x7c,0x8b,0x96].contains(tag) { continue }
                    if tag == 0x57 && j > 0 { continue }
                    guard report.fields[tag] == nil, g.hi >= g.lo, g.hi < (1 << g.size) else { throw invalid }
                    report.fields[tag] = Field(bit:report.bits,g:g,choices:array ? usages : [])
                }
                reports[kind] = report
            default: break
            }
            if key & 0x0c == 0 { usages = []; minimum = nil }
        }
        guard stack.isEmpty, collections.isEmpty, required.allSatisfy({ reports[$0] != nil }) else {
            throw FeedbackError("R3 detected, but its complete PID effect interface is unavailable.")
        }
        return reports
    }

    private let effect, constant, operation, free, control, create, load: Report
    static let durationMilliseconds = 70
    private let duration: Int

    init(descriptor: [UInt8]) throws {
        let reports = try Self.parse(descriptor)
        effect = reports[0x21]!; constant = reports[0x73]!; operation = reports[0x77]!
        free = reports[0x90]!; control = reports[0x95]!; create = reports[0xab]!; load = reports[0x89]!
        let time = try effect.field(0x50).g
        let mag = try constant.field(0x70).g
        guard time.unit >> 12 == 1, (-6 ... -3).contains(time.exponent),
              mag.lo <= 0, mag.hi >= 255, mag.hi <= 32767,
              try effect.field(0x57).g.hi >= 255 else {
            throw FeedbackError("Cannot verify force scale, direction or timeout.")
        }
        duration = Self.durationMilliseconds * Int(pow(10.0,Double(-3-time.exponent)))
        guard duration < time.hi else { throw FeedbackError("No short effect duration available.") }
        // Preflight every operation, including shutdown, without touching USB.
        _ = try request(); _ = try enable()
        _ = try load.field(0x22); _ = try load.field(0x8b).option(0x8c)
        _ = try configure(1,positive:true); _ = try configure(1,positive:false)
        _ = try magnitude(1,0); _ = try play(1,true); _ = try play(1,false); _ = try release(1)
    }

    var loadQuery: [UInt8] { load.blank() }
    func request() throws -> [UInt8] { try create.make([(0x25,create.field(0x25).option(0x26))]) }
    func enable() throws -> [UInt8] {
        if let bit = control.enableActuatorsBit {
            var data = control.blank()
            data[bit/8] = 1 << (bit%8)
            return data
        }
        return try control.make([(0x96,control.field(0x96).option(0x97))])
    }
    func block(from bytes: [UInt8]) throws -> Int {
        guard bytes.count == loadQuery.count, bytes.first == loadQuery.first else {
            throw FeedbackError("Unexpected effect allocation reply.")
        }
        let status = try load.field(0x8b), slot = try load.field(0x22)
        let id = slot.get(bytes)
        guard try status.get(bytes) == status.option(0x8c), id > 0, id <= slot.g.hi else {
            throw FeedbackError("The wheel did not allocate an effect.")
        }
        _ = try configure(id,positive:true); _ = try magnitude(id,0)
        _ = try play(id,false); _ = try release(id)
        return id
    }
    func configure(_ id: Int, positive: Bool) throws -> [UInt8] {
        let direction = try effect.field(0x57).g.hi
        return try effect.make([(0x22,id),(0x25,effect.field(0x25).option(0x26)),
                                (0x50,duration),(0x52,effect.field(0x52).g.hi),
                                (0x56,1),(0x57,(direction+1)*(positive ? 1 : 3)/4)])
    }
    func magnitude(_ id: Int,_ value: Float) throws -> [UInt8] {
        guard value.isFinite else { throw FeedbackError("Invalid force sample.") }
        let peak = try constant.field(0x70).g.hi
        let level = Int(Float(peak)*min(abs(value),SteeringFeedback.limit))
        return try constant.make([(0x22,id),(0x70,level)])
    }
    func play(_ id: Int,_ start: Bool) throws -> [UInt8] {
        try operation.make([(0x22,id),(0x78,operation.field(0x78).option(start ? 0x79 : 0x7b)),(0x7c,1)])
    }
    func release(_ id: Int) throws -> [UInt8] { try free.make([(0x22,id)]) }
}
