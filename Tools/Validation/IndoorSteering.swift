import Foundation
@testable import RacingCore

@main enum IndoorSteering {
    static func main() {
        print("track,speed_mps,axis,gas,steering,rack_deg,yaw_rad_s,front_usage,rear_usage,front_slip,rear_slip,hits")
        let rentals = DeckRoute.allCases.filter(\.isPowerPlay).map { Circuit(deckRoute:$0) }
        for track in [Circuit(.hindmarsh),Circuit(.driftCity),Circuit(world:.powerKart)] + rentals {
            let lap = Lap(track,.electric)
            for v: Float in [6,10,13,16] {
                for gas: Float in [0,1] {
                    for axis: Float in [0.5,0.8,1] {
                        var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:v)
                        d.thumbstickSteering = true
                        d.advance(0.35,Controls(steering:axis,gas:gas),digital:false)
                        let values = [v,axis,gas,d.pose.input.steering,d.motion.roadAngle*180/Float.pi,abs(d.yawRate),d.frontTyres.usage,d.rearTyres.usage,d.frontTyres.slip,d.rearTyres.slip]
                        print(track.name+","+values.map { String(format:"%.4f",$0) }.joined(separator:",")+",\(d.impactCount)")
                    }
                }
            }
        }
    }
}
