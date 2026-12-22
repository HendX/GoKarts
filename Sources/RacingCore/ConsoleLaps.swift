import Foundation

public struct ConsoleSample: Codable {
    public let distance, seconds, throttle, steer, brake: Float
    public let speed, gear: Int
    public let charge, harvest, spent, remaining: Float?
}

public struct ConsoleLap: Codable, Identifiable {
    public var id = UUID()
    public let track, year, sessionType, number: Int
    public let time: Float
    public let samples: [ConsoleSample]
    public func at(_ distance: Float) -> ConsoleSample? {
        samples.first { $0.distance >= distance }
    }
    public func elapsed(_ at: Float) -> Float? {
        guard let i = samples.firstIndex(where:{ $0.distance >= at }), i > 0 else { return nil }
        let a = samples[i-1], b = samples[i]
        return lerp(a.seconds,b.seconds,clamp((at-a.distance)/max(0.001,b.distance-a.distance)))
    }
    public struct Zone: Identifiable {
        public let start, low, end: ConsoleSample
        public var id: Float { start.distance }
        public let shape: FormulaSection
        public var recovered: Int? {
            guard let a = start.harvest, let b = end.harvest, b >= a else { return nil }
            return Int(b-a)
        }
    }
    public var zones: [Zone] {
        var zones = [Zone]()
        var until: Float = -1
        for i in samples.indices.dropFirst() {
            let sample = samples[i]
            guard sample.distance > until, sample.brake > 0.09, samples[i-1].brake <= 0.09,
                  sample.speed >= 150 else { continue }
            let segment = samples[i...].prefix { $0.distance < sample.distance+210 && $0.seconds-sample.seconds < 6 }
            guard let low = segment.min(by:{ $0.speed < $1.speed }), sample.speed-low.speed > 36,
                  let end = at(low.distance+75) else { continue }
            let steering = segment.max(by:{ abs($0.steer) < abs($1.steer) })?.steer ?? 0
            let shape: FormulaSection = steering < 0 ? (low.speed > 160 ? .sweeper : .left) : (low.speed > 112 ? .right : .hairpin)
            zones.append(Zone(start:sample,low:low,end:end,shape:shape))
            until = low.distance+20
        }
        return zones
    }
}

// EA UDP 2025 and 2026 Season Pack. Decode only the local player's fields.
// Explicit little-endian loads avoid padding assumptions and unaligned reads.
public struct ConsoleRecorder {
    public init() {}
    private var uid: UInt64?
    private var track = -1, year = 0, kind = 0, length = 0
    private var lap = 0
    private var invalid = false
    private var samples = [ConsoleSample]()
    private var controls: (t:Float,speed:Int,gas:Float,steer:Float,brake:Float,gear:Int)?
    private var energy: (t:Float,stored:Float,inKJ:Float,outKJ:Float,room:Float?)?
    public private(set) var live: ConsoleSample?
    public private(set) var format = 0
    public private(set) var received = 0
    public private(set) var lapNumber = 0
    public mutating func receive(_ data: Data) -> ConsoleLap? {
        guard data.count >= 29 else { return nil }
        let d = [UInt8](data)
        func uint(_ i: Int) -> UInt32 {
            UInt32(d[i]) | UInt32(d[i+1])<<8 | UInt32(d[i+2])<<16 | UInt32(d[i+3])<<24
        }
        func short(_ i: Int) -> Int { Int(d[i])+Int(d[i+1])*256 }
        func f(_ i: Int) -> Float { Float(bitPattern:uint(i)) }
        let version = short(0), idx = Int(d[27]), modern = version == 2026, n = modern ? 24 : 22
        let t = f(15)
        guard (modern || version == 2025), idx < n, t.isFinite, d[5] == 1 else { return nil }
        let id = UInt64(uint(7)) | UInt64(uint(11))<<32
        if uid != id || version != format {
            self = ConsoleRecorder()
            uid = id
            format = version
            year = version
        }
        received += 1
        switch d[6] {
        case 1:
            guard d.count >= 38 else { return nil }
            track = Int(d[36])
            kind = Int(d[35])
            length = short(33)
            year = d[37] == 13 ? 2026 : 2025
        case 6:
            let stride = modern ? 59 : 60
            guard d.count >= 29+n*stride else { return nil }
            let o = 29+idx*stride
            let speed = short(o), gas = f(o+2), steer = f(o+6), brake = f(o+10)
            guard speed < 500, (0...1).contains(gas), (-1...1).contains(steer), (0...1).contains(brake) else { return nil }
            controls = (t,speed,gas,steer,brake,Int(Int8(bitPattern:d[o+15])))
        case 7:
            let stride = modern ? 59 : 55
            guard d.count >= 29+n*stride else { return nil }
            let o = 29+idx*stride
            let store = f(o+37)/1000, harvested = (f(o+42)+f(o+46))/1000
            let used = f(o+(modern ? 54 : 50))/1000
            let cap = modern ? f(o+50)/1000 : 0
            guard (0...10000).contains(store), (0...100000).contains(harvested),
                  (0...100000).contains(used), (0...100000).contains(cap) else { return nil }
            energy = (t,store,harvested,used,modern ? max(0,cap-harvested) : nil)
        case 2:
            guard d.count >= 29+n*57 else { return nil }
            let o = 29+idx*57, distance = f(o+20), seconds = Float(uint(o+4))/1000
            let number = Int(d[o+33])
            guard (-2000...30000).contains(distance), number > 0 else { return nil }
            lapNumber = number
            var completed: ConsoleLap?
            if number != lap {
                let prior = Float(uint(o))/1000
                if number == lap+1, !invalid, track >= 0, track < 255, length > 500,
                   samples.count > 70, let first = samples.first, let last = samples.last,
                   first.distance < 60, last.distance > Float(length)-70, prior >= last.seconds, prior < last.seconds+3 {
                    completed = ConsoleLap(track:track,year:year,sessionType:kind,number:lap,time:prior,samples:samples)
                }
                lap = number
                invalid = false
                samples = []
            }
            if d[o+37] != 0 || d[o+34] != 0 { invalid = true }
            guard let c = controls, abs(t-c.t) < 0.18, distance >= 0 else { return completed }
            let e = energy.flatMap { abs($0.t-t) < 0.25 ? $0 : nil }
            let point = ConsoleSample(distance:distance,seconds:seconds,throttle:c.gas,steer:c.steer,brake:c.brake,
                speed:c.speed,gear:c.gear,charge:e?.stored,harvest:e?.inKJ,spent:e?.outKJ,remaining:e?.room)
            live = point
            if let last = samples.last {
                if seconds < last.seconds-0.3 || distance < last.distance-20 || seconds-last.seconds > 1 { invalid = true }
                if seconds <= last.seconds || distance-last.distance < 2 { return completed }
            }
            if samples.count < 12000 { samples.append(point) }
            return completed
        default: break
        }
        return nil
    }
}
