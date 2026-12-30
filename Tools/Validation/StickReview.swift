import Foundation
@testable import RacingCore

/// Report the road angle after the same stick has settled on two very
/// different karts. Keep the 120 Hz step and the production assist limits.
@main enum StickReview {
    static func main() {
        print("vehicle,profile,entry_mps,stick,demand,rack_deg,reverse_ms,speed_mps,yaw_rad_s,impacts")
        for (kart,track) in [(Vehicle.electric,Circuit(.hindmarsh)),(.two,Circuit(kartLayout:.monartoA))] {
            let lap = Lap(track,kart)
            for profile in [StickResponse.low,.circuit] {
                for speed: Float in [2,kart == .two ? 22 : 11] {
                    for input: Float in [0.075,0.10,0.20,0.35,0.5,0.7,0.8,0.9,0.95,1] {
                        var drive = Drive(lab:lap,station:0,offset:0,heading:0,speed:speed)
                        drive.thumbstickSteering = true
                        drive.stickResponse = profile
                        drive.advance(0.36,Controls(steering:input),digital:false)
                        let road = drive.motion.roadAngle * 180 / .pi
                        let demand = drive.pose.input.steering, yaw = drive.yawRate, v = drive.pose.speed
                        var delay = 0
                        while drive.pose.input.steering > 0 && delay < 60 {
                            drive.advance(1/120,Controls(steering:-input),digital:false)
                            delay += 1
                        }
                        let values = [speed,input,demand,road,Float(delay)*1000/120,v,yaw]
                        print("\(kart.rawValue),\(profile.rawValue),"+values.map { String($0) }.joined(separator:",")+",\(drive.impactCount)")
                    }
                }
            }
        }
    }
}
