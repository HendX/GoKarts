import Foundation
@testable import RacingCore
@testable import Apex

/// Controlled driver commands after device acquisition. No HID required.
@main struct RigControl {
    static func main() {
        print("kart,input,entryMps,tick,steer,gas,brake,x,y,speed,yaw,beta,force")
        for kart: Vehicle in [.electric,.four,.two,.rt8] {
            let lap = Lap(Circuit(kartLayout:.monartoA),kart)
            for pad in [true,false] {
                for speed: Float in [2,15,22] {
                    let road = lap.track.section(0)
                    var start = lap.pose(at:0)
                    start.forward = road.forward
                    start.point = road.point
                    var drive = Drive(lap,start:start,speed:speed)
                    drive.thumbstickSteering = pad
                    drive.directWheel = !pad
                    drive.directPedals = !pad
                    var feel = SteeringFeedback()
                    for i in 0..<360 {
                        let t = Float(i)/120
                        let steering: Float
                        switch i {
                        case 0..<30: steering = 0
                        case 30..<90: steering = pad ? 0.19 : 0.035
                        case 90..<180: steering = pad ? -0.46 : -0.13
                        default: steering = sin(8*t)*(pad ? 0.52 : 0.14)
                        }
                        let c = Controls(steering:steering,gas:i<96 ? 0.6 : i>190 ? 0.86 : 0,
                                         brake:i<96 ? 0 : clamp(0.86-(t-0.8)*1.3))
                        drive.advance(1/120,c,digital:false)
                        let f = pad ? Float(0) : feel.update(drive:drive,wheel:steering,strength:0.4,dt:1/120)
                        if i%4 == 3 {
                            let p = drive.pose
                            let values = [p.input.steering,p.input.gas,p.input.brake,p.point.x,p.point.y,p.speed,drive.yawRate,drive.sideslip,f]
                            print("\(kart.rawValue),\(pad ? "stick":"rim"),\(speed),\(i+1),"+values.map { String($0) }.joined(separator:","))
                        }
                    }
                }
            }
        }
    }
}
