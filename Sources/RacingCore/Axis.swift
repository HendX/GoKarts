import Foundation

/// A binding is learned from rest and one positive excursion. Pedals may
/// report either polarity. Steering uses the opposite half for left turns.
public struct AxisBinding {
    public let index: Int
    public let rest: Float
    public let direction: Float

    public init(index: Int, rest: Float, direction: Float) {
        self.index = index
        self.rest = rest
        self.direction = direction
    }

    public static func learn(from idle: [Float], to moved: [Float]) -> AxisBinding? {
        guard idle.count == moved.count else { return nil }
        var choice: AxisBinding?
        var largest: Float = 0.08
        for i in idle.indices {
            let motion = moved[i]-idle[i]
            if motion.isFinite && abs(motion) > largest {
                largest = abs(motion)
                choice = AxisBinding(index:i,rest:idle[i],direction:motion > 0 ? 1 : -1)
            }
        }
        return choice
    }

    public func read(_ value: Float, steering: Bool, gain: Float) -> Float {
        let travel = (value-rest)*direction
        let increasing = steering ? value >= rest : direction > 0
        let range = increasing ? 1-rest : rest
        let output = travel/max(0.01,range)*(steering ? gain : 1)
        if !steering && abs(output)<0.02 { return 0 }
        return clamp(output,steering ? -1 : 0,1)
    }
}
