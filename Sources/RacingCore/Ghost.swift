import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// A timed path. Distance is unwrapped at the stripe, so the final sample
/// has station == length even though its position is on the starting grid.
public struct Ghost: Codable {
    private struct Frame: Codable {
        let t, s: Float
        let point, forward: V
        let speed, steering: Float
        init(_ p: Pose, _ time: Float, _ station: Float) {
            t = time
            s = station
            point = p.point
            forward = p.forward
            speed = p.speed
            steering = p.input.steering
        }
    }
    private var frames: [Frame]
    public var duration: Float { frames.last!.t }
    public var progress: Float { frames.last!.s }

    public init(start: Pose, station: Float = 0) { frames = [Frame(start,0,station)] }

    public init(target lap: Lap, pace: Float, standing: Bool) {
        let pace = clamp(pace,0.1,1)
        var start = lap.samples[0]
        start.speed = standing ? 0 : start.speed*pace
        self.init(start:start)
        var previous = start
        // The first opponent launches from rest with this vehicle's motor.
        for i in 1...lap.samples.count {
            var p = lap.samples[i % lap.samples.count]
            let ds = distance(p.point,previous.point), v = previous.speed
            p.speed = min(p.speed*pace,sqrt(v*v+2*ds*lap.track.power(lap.vehicle,at:v)))
            let time = duration + 2*ds/(p.speed+v)
            frames.append(Frame(p,time,i == lap.samples.count ? lap.track.length : p.station))
            previous = p
        }
    }

    public mutating func append(_ p: Pose, time: Float, station: Float, finish: Bool = false) {
        guard time > duration, station > progress else { return }
        if finish || time-duration >= 0.04 {
            frames.append(Frame(p,time,station))
        }
    }

    public func valid(for lap: Lap, fromGrid: Bool = false) -> Bool {
        guard frames.count >= 2, let first = frames.first, first.t == 0,
              first.s == 0 || (fromGrid && first.s < 0 && first.s > -lap.track.length),
              progress == lap.track.length else { return false }
        let track = lap.track
        let extent = track.mapSpan*0.5+V(repeating:track.wallOffset+3)
        for (i,f) in frames.enumerated() {
            let offset = abs(f.point-track.mapCenter)
            guard f.t.isFinite, f.t <= 86400, f.s.isFinite, (0...100).contains(f.speed),
                  abs(f.steering) <= 1.1,
                  abs(length(f.forward)-1) < 0.01, offset.x <= extent.x, offset.y <= extent.y,
                  i == 0 || (frames[i-1].t < f.t && frames[i-1].s < f.s) else { return false }
        }
        return true
    }

    private func interval(_ x: Float, _ key: KeyPath<Frame,Float>) -> (Frame,Frame,Float) {
        var lo = 0, hi = frames.count-1
        while lo+1 < hi {
            let mid = (lo+hi)/2
            if frames[mid][keyPath:key] <= x { lo = mid } else { hi = mid }
        }
        let a = frames[lo], b = frames[hi]
        let start = a[keyPath:key]
        return (a,b,hi == lo ? 0 : clamp((x-start)/(b[keyPath:key]-start)))
    }
    public func time(at station: Float) -> Float {
        let (a,b,t) = interval(station,\.s)
        return lerp(a.t,b.t,t)
    }
    public func pose(at time: Float) -> Pose {
        let (a,b,t) = interval(time,\.t)
        let direction = a.forward+(b.forward-a.forward)*t
        return Pose(point:t == 1 ? b.point : a.point+(b.point-a.point)*t,
                    forward:length_squared(direction) > 0.001 ? normalize(direction) : a.forward,
                    speed:lerp(a.speed,b.speed,t),station:lerp(a.s,b.s,t),
                    input:Controls(steering:lerp(a.steering,b.steering,t)))
    }
}
