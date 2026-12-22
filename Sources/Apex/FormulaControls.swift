import RacingCore
import Foundation

extension FormulaLab {
    var shortFeedback: String {
        let result = run.result
        if run.isDemo { return "Your turn. Steer, brake and accelerate from the start." }
        if run.drive.touchedWall { return "Try braking sooner so you can turn before the barrier." }
        if result.finish == nil { return "Release the brake earlier and carry speed through the bend." }
        if result.off { return "Keep inside the white lines. Try slowing down before turn-in." }
        if result.lockTime > 0.08 { return "You locked a wheel. Ease off the brake as you turn." }
        if setup.task == .brake, let point = result.brake {
            let gap = point-targetPoint
            if abs(gap) <= 3 { return "Within 3 m of the braking target. Try to repeat it." }
            return "You braked \(Int(abs(gap).rounded())) m \(gap < 0 ? "before" : "after") the target. Compare your next finish time."
        }
        if setup.task == .energy, let end = result.finish {
            return "Recovered \(Int(end.gained)) kJ and used \(Int(end.used)) kJ. Try lifting earlier and compare your time."
        }
        return feedback
    }
}
