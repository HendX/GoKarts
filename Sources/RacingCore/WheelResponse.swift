import Foundation

/// Input is normalised after binding and polarity calibration. Gain and
/// lock-to-lock rotation are two views of the same saturation point.
public struct WheelResponse {
    let gain, deadZone, curve, brakeTravel: Float
    let progressiveBrake: Bool

    public init(gain: Float, deadZone: Float, curve: Float, brakeTravel: Float, progressiveBrake: Bool) {
        self.gain = gain.isFinite ? clamp(gain,0.5,6) : 1
        self.deadZone = deadZone.isFinite ? clamp(deadZone,0,0.12) : 0
        self.curve = curve.isFinite ? clamp(curve) : 0
        self.brakeTravel = brakeTravel.isFinite ? clamp(brakeTravel,0.1,1) : 1
        self.progressiveBrake = progressiveBrake
    }

    /// Fraction of physical range. Values over one mean reduced maximum lock.
    public var lockFraction: Float { deadZone+(1-deadZone)/gain }
    public var minimumFraction: Float { deadZone+(1-deadZone)/6 }

    public func gainForLock(fraction: Float) -> Float {
        guard fraction.isFinite else { return gain }
        return (1-deadZone)/(clamp(fraction,minimumFraction,1)-deadZone)
    }

    public func apply(_ raw: Controls) -> Controls {
        guard raw.steering.isFinite, raw.gas.isFinite, raw.brake.isFinite else { return Controls() }
        let travel = clamp((abs(raw.steering)-deadZone)/(1-deadZone))
        let axis = clamp(travel*gain)
        let shaped = axis*(1-curve+curve*axis)
        let pressure = clamp(raw.brake/brakeTravel)
        return Controls(steering:copysign(shaped,raw.steering),gas:clamp(raw.gas),
                        brake:progressiveBrake ? pressure*(0.45+0.55*pressure) : pressure)
    }
}
