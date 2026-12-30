import Foundation
import RacingCore
import simd

extension Experiment {
    var state: [Float] {
        let d = drive, p = d.pose
        var values = [p.point.x,p.point.y,p.forward.x,p.forward.y,p.speed,d.yawRate,d.sideslip,
                      d.motion.roadAngle,acceleration.x,acceleration.y,d.requestedDriveForce,
                      d.motion.engineRPM,d.kerb,d.verge,Float(d.impactCount),d.brakingSkid]
        for w in d.tyreContacts {
            values += [w.normal,w.fx,w.fy,w.slip,w.ratio ?? 0,w.usage,w.steer]
        }
        return values
    }
    static let header = "tick,x,y,hx,hy,mps,yawRadSec,betaRad,rackRightRad,ax,ay,driveN,rpm,kerb,loose,hits,skid," +
        ["fl","fr","rl","rr"].flatMap { id in
            ["Fz","Fx","Fy","Alpha","Ratio","Usage","Angle"].map { id+$0 }
        }.joined(separator:",")
    var csv: String {
        var fields = state.map { String($0) }
        for (i,w) in drive.tyreContacts.enumerated() where w.ratio == nil { fields[20+i*7] = "" }
        return "\(tick),"+fields.joined(separator:",")+"\n"
    }

    static func replay(_ source: URL, to destination: URL, contacts: Bool = true) throws {
        let tape = try JSONDecoder().decode(Tape.self,from:Data(contentsOf:source)).validated()
        let lap = Lap(.provingGround(narrow:tape.event.narrow),tape.vehicle)
        var run = Experiment(tape.event,lap:lap,recording:tape,contacts:contacts)
        var output = header+"\n"
        while !run.ended { run.step(); output += run.csv }
        try output.write(to:destination,atomically:true,encoding:.utf8)
    }

    static func suite(_ folder: URL) throws {
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var results = "vehicle,event,endMps,metres,peakYaw,peakAy,minRearN,peakSlipRad,skid,kerb,loose,hits,radiusRMS,meanUs,p95Us\n"
        var paired = "vehicle,event,peakDistanceM,endDistanceM,peakSpeedGapMps,peakYawGapRadSec,standardHits,contactHits\n"
        var rate = "vehicle,hz,endMps,x,y,positionDeltaM,yawDeltaRadSec\n"
        for vehicle: Vehicle in [.electric,.four,.rt8,.two] {
            let strip = Lap(.provingGround(narrow:false),vehicle)
            let lane = Lap(.provingGround(narrow:true),vehicle)
            for event in Manoeuvre.allCases {
                let lap = event.narrow ? lane : strip
                var run = Experiment(event,lap:lap), states = [[Float]]()
                var path: Float = 0, yaw: Float = 0, ay: Float = 0, load: Float = .infinity
                var slip: Float = 0, skid: Float = 0, kerb: Float = 0, off: Float = 0, error: Float = 0
                var times = [Double]()
                while !run.ended {
                    let p = run.drive.pose.point
                    run.step()
                    let d = run.drive, state = run.state
                    guard state.allSatisfy({ $0.isFinite }), abs(length(d.pose.forward)-1)<0.001,
                          d.pose.speed >= 0, d.pose.speed <= 33, abs(d.yawRate)<25 else { throw LabError.invalidState }
                    states.append(state)
                    times.append(run.microseconds)
                    path += distance(d.pose.point,p)
                    yaw = max(yaw,abs(d.yawRate))
                    if d.contact == 0 { ay = max(ay,abs(run.acceleration.y)) }
                    for w in d.tyreContacts.suffix(2) {
                        load = min(load,w.normal)
                        slip = max(slip,abs(w.slip))
                    }
                    skid = max(skid,d.brakingSkid)
                    kerb = max(kerb,d.kerb)
                    off = max(off,d.verge)
                    error += pow(length(d.pose.point-V(0,14))-14,2)
                }
                let tape = try JSONEncoder().encode(run.tape)
                let input = try JSONDecoder().decode(Tape.self,from:tape).validated()
                var check = PairedRun(event,lap:lap,recording:input)
                var live = PairedRun(event,lap:lap)
                var separation: Float = 0, speedGap: Float = 0, yawGap: Float = 0
                for expected in states {
                    check.step()
                    live.step()
                    guard check.contacts.state == expected, live.contacts.state == expected,
                          check.standard.state == live.standard.state,
                          check.standard.state.allSatisfy({ $0.isFinite }) else { throw LabError.divergentReplay }
                    separation = max(separation,check.separation)
                    speedGap = max(speedGap,abs(check.speedDifference))
                    yawGap = max(yawGap,abs(check.yawDifference))
                }
                guard live.contacts.tape.inputs == live.standard.tape.inputs else { throw LabError.divergentReplay }
                paired += "\(vehicle.rawValue),\(event.rawValue),\(separation),\(check.separation),\(speedGap),\(yawGap),\(check.standard.drive.impactCount),\(run.drive.impactCount)\n"
                if event == .cadence {
                    for hz in [30,60,90,120,144,165,240] {
                        var sample = event.start(lap)
                        for _ in 0..<hz*event.duration {
                            sample.advance(1/Float(hz),event.command(sample,tick:0),digital:false)
                        }
                        let p = sample.pose
                        rate += "\(vehicle.rawValue),\(hz),\(p.speed),\(p.point.x),\(p.point.y),\(distance(p.point,run.drive.pose.point)),\(abs(sample.yawRate-run.drive.yawRate))\n"
                    }
                }
                let rms = event == .ramp || event == .skidpad ? String(sqrt(error/Float(run.tick))) : ""
                let hits = run.drive.impactCount
                times.sort()
                let avg = times.reduce(0,+)/Double(times.count)
                results += "\(vehicle.rawValue),\(event.rawValue),\(run.drive.pose.speed),\(path),\(yaw),\(ay),\(load),\(slip),\(skid),\(kerb),\(off),\(hits),\(rms),\(avg),\(times[times.count*95/100])\n"
                try tape.write(to:folder.appendingPathComponent("\(vehicle.rawValue)-\(event.rawValue).json"),options:.atomic)
                if (event == .wall && hits == 0) || (event == .kerb && kerb < 0.25) ||
                    (event == .runoff && off < 0.1) || (event == .stop && run.drive.pose.speed > 0.02) ||
                    (event == .skidpad && sqrt(error/Float(run.tick)) > 2) {
                    print("Missed intended event",vehicle,event,results.split(separator:"\n").last!)
                    throw LabError.missingEvent
                }
            }
        }
        try results.write(to:folder.appendingPathComponent("summary.csv"),atomically:true,encoding:.utf8)
        try paired.write(to:folder.appendingPathComponent("paired.csv"),atomically:true,encoding:.utf8)
        try rate.write(to:folder.appendingPathComponent("cadence.csv"),atomically:true,encoding:.utf8)
        print("Verified 56 paired runs with exact per-tick replay, plus 28 display-rate runs")
    }
}
