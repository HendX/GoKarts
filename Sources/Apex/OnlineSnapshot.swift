import Foundation
import RacingCore
import simd

/// Nine little-endian words per update. Race-relative time also sequences the
/// unreliable channel and avoids the precision loss of a raw system timestamp.
struct OnlineSnapshot {
    static let byteCount = 36
    var stamp: Float
    var point, velocity: V
    var heading, station, distance, steering: Float

    var data: Data {
        var result = Data(capacity:Self.byteCount)
        for value in [stamp,point.x,point.y,velocity.x,velocity.y,heading,station,distance,steering] {
            var word = value.bitPattern.littleEndian
            withUnsafeBytes(of:&word) { result.append(contentsOf:$0) }
        }
        return result
    }

    init(stamp: Float, pose: Pose, velocity: V, distance: Float) {
        self.stamp = stamp
        self.point = pose.point
        self.velocity = velocity
        heading = atan2(pose.forward.y,pose.forward.x)
        station = pose.station
        self.distance = distance
        steering = pose.input.steering
    }

    init?(data: Data, trackLength: Float) {
        guard data.count == Self.byteCount else { return nil }
        let values: [Float] = data.withUnsafeBytes { bytes in
            (0..<9).map { Float(bitPattern:UInt32(littleEndian:bytes.loadUnaligned(fromByteOffset:$0*4,as:UInt32.self))) }
        }
        guard values.allSatisfy(\.isFinite), (0...86400).contains(values[0]),
              abs(values[1]) < 30000, abs(values[2]) < 30000,
              abs(values[3]) <= 120, abs(values[4]) <= 120, abs(values[5]) <= 3.15,
              (0...trackLength).contains(values[6]), abs(values[7]) < 10000000, abs(values[8]) <= 1 else { return nil }
        stamp = values[0]; point = V(values[1],values[2]); velocity = V(values[3],values[4])
        heading = values[5]; station = values[6]; distance = values[7]; steering = values[8]
    }
}

struct OnlineMotion {
    private var samples = [OnlineSnapshot]()
    var latest: OnlineSnapshot? { samples.last }
    mutating func insert(_ sample: OnlineSnapshot) {
        guard samples.last.map({ sample.stamp > $0.stamp }) ?? true else { return }
        samples.append(sample)
        if samples.count > 12 { samples.removeFirst() }
    }

    func pose(at stamp: Float, track: Circuit, template: Pose) -> Pose? {
        guard let last = samples.last else { return nil }
        let right = samples.firstIndex { $0.stamp >= stamp }
        let b = right.map { samples[$0] } ?? last
        let a = right.map { samples[max(0,$0-1)] } ?? last
        let t = b.stamp > a.stamp ? clamp((stamp-a.stamp)/(b.stamp-a.stamp)) : 0
        let ahead = clamp(stamp-b.stamp,0,0.10)
        var pose = template
        pose.point = a.point+(b.point-a.point)*t+b.velocity*ahead
        pose.forward = unit(a.heading+atan2(sin(b.heading-a.heading),cos(b.heading-a.heading))*t)
        pose.speed = simd_length(a.velocity+(b.velocity-a.velocity)*t)
        pose.station = wrap(a.station+track.delta(a.station,b.station)*t+dot(b.velocity,pose.forward)*ahead,track.length)
        pose.input = Controls(steering:lerp(a.steering,b.steering,t))
        return pose
    }
}
