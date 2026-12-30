import Foundation
import RacingCore
import simd

/// Capture one second of recovery commands. Each experiment forks the same
/// warmed-up Drive. Only the reference uses live steering feedback.
struct BrakeSweep {
    static let caps: [Float] = [0,0.00001,0.25,0.50,0.60,0.70,0.75,0.80,0.85,0.90,0.95,1]
    let approach: Int
    let initial: Drive
    let reference: [Drive]
    let commands: [Controls]

    init(approach: Int) {
        self.approach = approach
        var ramp = Experiment(.ramp,lap:Lap(.provingGround(narrow:false),.two))
        for _ in 0..<approach*120 { ramp.step() }
        initial = ramp.drive
        var drive = ramp.drive, trace = [drive]
        var tape = [Controls]()
        for tick in 0..<120 {
            let input = Manoeuvre.skidpad.command(drive,tick:tick)
            drive.advance(Experiment.dt,input,digital:false)
            trace.append(drive)
            tape.append(input)
        }
        commands = tape
        reference = trace
    }

    func branch(cap: Float, direct: Bool) -> [Drive] {
        var drive = initial, trace = [initial]
        // A real wheel would also change rack processing. Isolate pedals here.
        drive.directPedals = direct
        for var input in commands {
            input.brake = min(cap,input.brake)
            drive.advance(Experiment.dt,input,digital:false)
            trace.append(drive)
        }
        return trace
    }

    static func run(_ url: URL) throws {
        var csv = "approachS,direct,cap,tick,brake,speed,beta,yaw,tread,frontN,rearN,frontUsage,rearUsage,rearFx,rearFy,frontSlip,rearSlip,skid,radiusError\n"
        for approach in [8,10,12] {
            let test = Self(approach:approach)
            for direct in [false,true] {
                for cap in caps {
                    let trace = test.branch(cap:cap,direct:direct)
                    for tick in 1...120 {
                        let drive = trace[tick]
                        if !direct && cap == 1 {
                            guard test.reference[tick].pose.point == drive.pose.point,
                                  test.reference[tick].yawRate == drive.yawRate
                            else { throw LabError.divergentReplay }
                        }
                        let row = try sample(drive)
                        csv += "\(approach),\(direct),\(cap),\(tick)," + row.map { String($0) }.joined(separator:",") + "\n"
                    }
                }
            }
        }
        try csv.write(to:url,atomically:true,encoding:.utf8)
    }

    private static func sample(_ drive: Drive) throws -> [Float] {
        guard let axle = drive.kartReadout, drive.impactCount == 0 else { throw LabError.invalidState }
        let p = drive.tyreContacts, fl = p[0], fr = p[1], rl = p[2], rr = p[3]
        let front = fl.normal+fr.normal, rear = rl.normal+rr.normal
        let row: [Float] = [
            drive.pose.input.brake,drive.pose.speed,drive.sideslip,drive.yawRate,axle.rearTread,
            front,rear,max(fl.usage,fr.usage),max(rl.usage,rr.usage),
            rl.fx+rr.fx,rl.fy+rr.fy,drive.frontTyres.slip,drive.rearTyres.slip,
            drive.brakingSkid,distance(drive.pose.point,V(0,14))-14
        ]
        guard row.allSatisfy(\.isFinite), abs(front+rear-drive.loadedMass*9.81)<0.01
        else { throw LabError.invalidState }
        return row
    }
}
