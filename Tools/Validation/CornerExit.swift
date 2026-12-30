import Foundation
import RacingCore
import simd

/// Replay the frozen 120 Hz Monarto A preview pilot, including its original
/// countersteer. Change only pedal travel after the approach. The tape also
/// stores the old model's state for comparison, never for resetting the car.
@main struct CornerExit {
    enum InputError: Error { case invalidRow(Int), incompleteTape, missingAxle(Int) }

    static func main() throws {
        let path = "Validation/Sprint/monarto-input.csv"
        let rows = try String(contentsOfFile:path,encoding:.utf8).split(separator:"\n").dropFirst()
        let tape = try rows.enumerated().map { index, row -> Controls in
            let data = row.split(separator:",").compactMap { Float($0) }
            guard data.count == 7, data.allSatisfy(\.isFinite) else { throw InputError.invalidRow(index+2) }
            return Controls(steering:data[0],gas:data[1],brake:data[2])
        }
        guard tape.count == 1324 else { throw InputError.incompleteTape }
        let lap = Lap(Circuit(kartLayout:.monartoA),.two)
        let entry = 1049
        print("cap,tick,station,speed,beta,yaw,roadAngle,pedal,shaft,loadL,loadR,kL,kR,slipL,fxL,fxR,fyL,fyR,fyFront,requestedN,loose,kerb")
        for cap: Float in [1,0.9,0.75,0.5,0.25,0] {
            var car = Drive(lap)
            car.useExperimentalContacts()
            for (index,recorded) in tape.enumerated() {
                let tick = index+1
                var command = recorded
                if tick > entry { command.gas = min(cap,command.gas) }
                car.advance(1/120,command,digital:false)
                if tick < entry || (tick-entry)%5 != 0 { continue }
                guard let w = car.kartReadout else { throw InputError.missingAxle(tick) }
                let t = car.tyreContacts
                let data: [Float] = [
                    cap,Float(tick),car.pose.station,car.pose.speed,car.sideslip,car.yawRate,
                    car.motion.roadAngle,car.pose.input.gas,w.rearTread,w.rearLoad.x,w.rearLoad.y,
                    w.rearRatio.x,w.rearRatio.y,t[2].slip,t[2].fx,t[3].fx,t[2].fy,t[3].fy,
                    t[0].fy+t[1].fy,car.requestedDriveForce,max(car.looseBySide.x,car.looseBySide.y),car.kerb
                ]
                print(data.map { String($0) }.joined(separator:","))
            }
        }
    }
}
