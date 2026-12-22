import Foundation
import RacingCore
import simd

// Shared by the Metal uniforms and the software preview. The fourth
// components carry direct sunlight, cloud cover, rainfall and elapsed time.
struct OutdoorLighting {
    var sun, horizon, zenith, tint: Q

    init(_ conditions: TrackConditions, seconds: Float) {
        let rain = conditions.weather.rainfall(at:seconds)
        let cloud: Float
        switch conditions.weather {
        case .dry: cloud = 0
        case .damp: cloud = 0.62
        case .wet: cloud = 0.96
        case .showers: cloud = 0.40+0.58*rain
        }
        let direction, skyLow, skyHigh, daylight: P
        switch conditions.timeOfDay {
        case .morning:
            direction = P(0.90,-0.31,0.28)
            skyLow = P(1,0.82,0.65); skyHigh = P(0.31,0.53,0.78); daylight = P(1.04,0.94,0.83)
        case .day:
            direction = P(0.41,-0.49,0.77)
            skyLow = P(0.91,0.95,1); skyHigh = P(0.16,0.46,0.85); daylight = P(repeating:1)
        case .dusk:
            direction = P(-0.93,0.35,0.10)
            skyLow = P(0.98,0.56,0.37); skyHigh = P(0.26,0.29,0.53); daylight = P(0.91,0.73,0.66)
        }
        let overcast = conditions.timeOfDay == .dusk ? P(0.51,0.48,0.54) : P(0.66,0.71,0.75)
        sun = Q(normalize(direction),1-0.88*cloud)
        horizon = Q(skyLow+(overcast-skyLow)*cloud,cloud)
        zenith = Q(skyHigh+(overcast*0.66-skyHigh)*cloud,rain)
        tint = Q(daylight*(P(repeating:1)-cloud*P(0.23,0.18,0.10)),seconds)
    }
}

enum RainField {
    // A tiled volume in world coordinates. Moving the camera reveals new
    // columns. Falling drops keep their positions through turns and reversals.
    private static let seeds: [Q] = {
        var state: UInt32 = 997
        func sample() -> Float {
            state = state &* 1664525 &+ 1013904223
            return Float(state >> 8)/16777216
        }
        return (0..<1024).map { _ in Q(sample(),sample(),sample(),sample()) }
    }()
    static func drops(_ f: Frame) -> [Q] {
        let rain = f.lighting.zenith.w
        guard rain > 0, f.above.w == 0, f.ahead.w == 0 else { return [] }
        let eye = P(f.eye.x,f.eye.y,f.eye.z)
        let forward = P(f.ahead.x,f.ahead.y,f.ahead.z)
        let drift = V(0.13,-0.05), spacing: Float = 1.35
        let center = (V(eye.x,eye.y)-drift*eye.z)/spacing
        let x0 = Int(floor(center.x)), y0 = Int(floor(center.y))
        var points = [Q]()
        points.reserveCapacity(320)
        for y in (y0-12)...(y0+12) {
            for x in (x0-12)...(x0+12) {
                let seed = seeds[(y & 31)*32+(x & 31)]
                let strength = clamp((rain-seed.w)*9)
                if strength <= 0 { continue }
                let anchor = (V(Float(x),Float(y))+V(seed.x,seed.y))*spacing
                let z0 = seed.z*6-f.lighting.tint.w*(6.5+2*seed.x)
                let nearest = z0+6*floor((eye.z-z0)/6)
                for layer in -1...2 {
                    let z = nearest+Float(layer)*6, xy = anchor+drift*z
                    let head = P(xy.x,xy.y,z), delta = head-eye
                    let depth = dot(delta,forward), fade = clamp((16-length(delta))/5)
                    if depth > 0.38 && fade > 0 {
                        points.append(Q(head,0.36*strength*fade*clamp((depth-0.38)/0.9)))
                    }
                }
            }
        }
        return points
    }
}
