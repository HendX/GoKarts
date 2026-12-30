import Foundation
import RacingCore
import simd

/// Keep the first 12 seconds identical to the existing ramp. Then ask the
/// existing skidpad driver to settle back to 9 m/s without resetting the kart.
/// Report incurred error alongside actual speed, rather than scoring a spin
/// that scrubs off speed as better tracking.
enum Recovery {
    static func run(_ url: URL) throws {
        var csv = "vehicle,model,phase,seconds,endMps,rmsRadiusM,peakErrorM,peakBetaRad,peakYaw,frontSlipRad,rearSlipRad,skidTicks,settleS\n"
        for vehicle: Vehicle in [.two,.electric,.four,.rt8] {
            let lap = Lap(.provingGround(narrow:false),vehicle)
            for contacts in [false,true] {
                var ramp = Experiment(.ramp,lap:lap,contacts:contacts)
                // Each model drives its own closed loop. PairedRun remains
                // the separate, identical-input comparison.
                var drive = ramp.drive
                for (name,seconds) in [("approach",8),("limit",2),("over",2),("return",8),("ease",12)] {
                    var sum: Float = 0, peak: Float = 0, beta: Float = 0, yaw: Float = 0
                    var front: Float = 0, rear: Float = 0, lastMiss = 0, skids = 0
                    let returning = ramp.ended
                    // Branch both returns from exactly the same end-of-ramp state.
                    drive = ramp.drive
                    let duration = seconds*120
                    for tick in 1...duration {
                        if returning {
                            // Reuse the original driver's speed schedule in reverse
                            // for the gentle return. Same gaze, steering and pedals.
                            let goalTick = max(360,1200-(tick-1))
                            let input = name == "ease" ? Manoeuvre.ramp.command(drive,tick:goalTick)
                                                       : Manoeuvre.skidpad.command(drive,tick:tick-1)
                            drive.advance(Experiment.dt,input,digital:false)
                        } else {
                            ramp.step()
                            drive = ramp.drive
                        }
                        let error = abs(distance(drive.pose.point,V(0,14))-14)
                        let slip = abs(drive.sideslip)
                        guard error.isFinite, drive.pose.speed.isFinite, slip.isFinite,
                              drive.yawRate.isFinite, drive.impactCount == 0 else { throw LabError.invalidState }
                        if drive.brakingSkid > 0.9 { skids += 1 }
                        sum += error*error
                        peak = max(peak,error)
                        beta = max(beta,slip)
                        yaw = max(yaw,abs(drive.yawRate))
                        front = max(front,abs(drive.frontTyres.slip))
                        rear = max(rear,abs(drive.rearTyres.slip))
                        if error > 0.5 || abs(drive.pose.speed-9) > 0.5 || slip > 0.05 {
                            lastMiss = tick
                        }
                    }
                    let model = contacts ? "contacts" : "standard"
                    let rms = sqrt(sum/Float(duration))
                    // Require at least one full second inside all three bands.
                    let settle = returning && lastMiss <= duration-120 ? String(Float(lastMiss)/120) : ""
                    csv += "\(vehicle.rawValue),\(model),\(name),\(seconds),\(drive.pose.speed),\(rms),\(peak),\(beta),\(yaw),\(front),\(rear),\(skids),\(settle)\n"
                }
            }
        }
        try csv.write(to:url,atomically:true,encoding:.utf8)
    }
}
