import Foundation

public enum StickResponse: String, CaseIterable {
    case veryLow = "Very low", low = "Low", circuit = "Circuit", medium = "Medium", high = "High"

    /// Normalised driver demand after taking up the centre dead zone.
    public func demand(_ axis: Float) -> Float {
        let t = clamp((abs(axis)-0.075)/0.925)
        let curve: Float
        switch self {
        case .veryLow: curve = 0.96
        case .low: curve = 0.76
        case .circuit:
            // Preserve Low's centre tangent. Redistribute demand from the
            // last part of travel into the middle. The slope at lock falls
            // from 2.52 to 1.56 without a flat spot or a second input filter.
            curve = 0.76-0.48*t*t
        case .medium: curve = 0.48
        case .high: curve = 0.18
        }
        let amount = lerp(t,t*t*t,curve)
        return axis < 0 ? -amount : amount
    }

    func steering(_ axis: Float, from current: Float, dt: Float) -> Float {
        let target = demand(axis)
        let rise: Float
        switch self {
        case .veryLow: rise = 3.5
        case .low, .circuit: rise = 5
        case .medium: rise = 7
        case .high: rise = 10
        }
        // Unwind promptly. Crossing centre spends only the remaining time
        // building fresh lock, so flicking the stick cannot snap the rack.
        let release = max(10,rise)
        var start = current, remaining = dt
        if target*current < 0 {
            let toCentre = abs(current)/release
            if toCentre >= dt { return current*(1-dt/toCentre) }
            start = 0
            remaining -= toCentre
        }
        let rate = abs(target) < abs(start) ? release : rise
        let change = (target-start)*(1-exp(-20*remaining))
        return start+clamp(change,-rate*remaining,rate*remaining)
    }
}
