// Shared button snapshot and menu repeat behaviour for controller hosts.
// Positive Y on a stick maps to the preceding row.
struct PadState {
    var left = false, right = false, confirm = false, back = false, menu = false, view = false
    var lt = false, rt = false
    var upshift = false, downshift = false
    var x: Float = 0, y: Float = 0
    init() {}
}

struct PadDirection {
    private var direction = SIMD2<Int>.zero
    private var nextRepeat = 0.0
    private var awaitingNeutral = false
    private let releaseThreshold: Float = 0.40

    // A newly active controller may still be holding controls from another screen.
    mutating func requireNeutral() {
        direction = .zero
        awaitingNeutral = true
    }

    private func dominantDirection(x: Float,y: Float) -> SIMD2<Int> {
        let magnitude = max(abs(x),abs(y))
        guard magnitude > (direction == .zero ? 0.55 : releaseThreshold) else { return .zero }
        // Keep the axis through small stick wobbles near the diagonal.
        if direction.x != 0 && abs(x)+0.12 >= abs(y) { return SIMD2(x > 0 ? 1 : -1,0) }
        if direction.y != 0 && abs(y)+0.12 >= abs(x) { return SIMD2(0,y > 0 ? -1 : 1) }
        return abs(x) > abs(y) ? SIMD2(x > 0 ? 1 : -1,0) : SIMD2(0,y > 0 ? -1 : 1)
    }
    mutating func waitForNewDirection(_ pad: PadState) {
        if max(abs(pad.x),abs(pad.y)) <= releaseThreshold { awaitingNeutral = false }
        direction = dominantDirection(x:pad.x,y:pad.y)
        nextRepeat = .infinity
    }
    mutating func movement(x: Float,y: Float,time: Double) -> SIMD2<Int>? {
        if awaitingNeutral {
            if max(abs(x),abs(y)) <= releaseThreshold { awaitingNeutral = false }
            return nil
        }
        let d = dominantDirection(x:x,y:y)
        guard d != .zero else { direction = .zero; return nil }
        guard d != direction || time >= nextRepeat else { return nil }
        // Preserve the intended cadence across polling rates, but never replay
        // a backlog of actions after a long frame or suspension.
        if d != direction {
            nextRepeat = time + 0.36
        } else {
            nextRepeat += 0.14
            if nextRepeat <= time { nextRepeat = time + 0.14 }
        }
        direction = d
        return d
    }
}
