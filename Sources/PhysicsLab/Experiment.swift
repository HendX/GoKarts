import Foundation
import RacingCore
import simd

enum Manoeuvre: String, Codable, CaseIterable {
    case launch, coast, stop, skidpad, ramp, step, slalom, trail, exit, kerb, runoff, wall, stress, cadence
    var duration: Int {
        switch self {
        case .skidpad,.ramp: 12
        case .kerb,.wall,.runoff: 2
        case .stress: 24
        case .step,.trail,.exit,.cadence: 3
        default: 6
        }
    }
    var narrow: Bool { self == .kerb || self == .runoff || self == .wall }

    func start(_ lap: Lap, contacts: Bool = true) -> Drive {
        let entry = lap.track.corners[0]
        let station = self == .kerb ? entry.apex : 0
        let side: Float = self == .kerb ? entry.sign : 1
        let offset: Float = self == .wall ? 4 : narrow ? 3.05 : 0
        let heading: Float = self == .wall ? 0.48 : narrow ? 0.105 : 0
        let speed: Float
        switch self {
        case .launch: speed = 0
        case .exit,.ramp: speed = 6
        case .skidpad,.kerb: speed = 9
        case .stop,.coast: speed = 16
        default: speed = 12
        }
        return Drive(lab:lap,station:station,offset:offset*side,heading:heading*side,speed:speed,fourContact:contacts)
    }

    func command(_ d: Drive, tick: Int) -> Controls {
        let t = Float(tick)/120
        switch self {
        case .launch: return Controls(gas:1)
        case .coast,.kerb,.wall,.runoff: return Controls()
        case .stop: return Controls(brake:1)
        case .step: return Controls(steering:(0.5..<1.5).contains(t) ? -0.135 : 0,gas:0.18)
        case .slalom: return Controls(steering:0.16*sin(t*Float.pi*1.25),gas:0.16)
        case .trail: return Controls(steering:-0.17*clamp((t-0.35)*2),brake:0.74*clamp((1.45-t)/1.1))
        case .exit: return Controls(steering:-0.32*clamp(1.25-t*0.45),gas:clamp((t-0.45)*2))
        case .stress:
            let n = UInt32(tick/13) &* 2654435761
            return Controls(steering:Float(n%201)/100-1,gas:n%7 < 5 ? 1 : 0,brake:n%7 >= 5 ? 1 : 0)
        case .cadence: return Controls(steering:-0.085,gas:0.15)
        case .skidpad,.ramp:
            // Preview a point along the target circle. Track radial error
            // separately so an unattainable target cannot masquerade as grip.
            let fromCentre = d.pose.point-V(0,14)
            let target = V(0,14)+14*unit(atan2(fromCentre.y,fromCentre.x)+0.35)
            let aim = target-d.pose.point
            let curve = 2*dot(aim,left(d.pose.forward))/max(1,length_squared(aim))
            let goal: Float = self == .skidpad ? 9 : min(16,6+t)
            return Controls(steering:clamp(-atan(d.lap.vehicle.wheelbase*curve)/0.46,-1,1),
                            gas:clamp(0.23+(goal-d.pose.speed)*0.9),brake:clamp((d.pose.speed-goal)*0.4))
        }
    }
}

struct Tape: Codable {
    let version: Int
    let vehicle: Vehicle
    let event: Manoeuvre
    var inputs: [SIMD3<Float>]
    func validated() throws -> Self {
        guard version == 1, vehicle != .formula, (1...72000).contains(inputs.count),
              inputs.allSatisfy({ abs($0.x)<=1 && (0...1).contains($0.y) && (0...1).contains($0.z) })
        else { throw LabError.badTape }
        return self
    }
}
enum LabError: Error { case badTape, divergentReplay, invalidState, missingEvent }

struct Experiment {
    static let dt: Float = 1/120
    let event: Manoeuvre
    var drive: Drive
    var tick = 0
    var acceleration = V.zero
    var microseconds = 0.0
    var tape: Tape
    var playback = false
    private(set) var command = Controls()
    var ended: Bool { playback ? tick >= tape.inputs.count : tick >= event.duration*120 }

    init(_ event: Manoeuvre, lap: Lap, recording: Tape? = nil, contacts: Bool = true) {
        self.event = event
        drive = event.start(lap,contacts:contacts)
        tape = recording ?? Tape(version:1,vehicle:lap.vehicle,event:event,inputs:[])
        playback = recording != nil
    }

    mutating func step(_ manual: Controls? = nil) {
        guard !ended else { return }
        let c: Controls
        if playback {
            let sample = tape.inputs[tick]
            c = Controls(steering:sample.x,gas:sample.y,brake:sample.z)
        } else {
            c = manual ?? event.command(drive,tick:tick)
            tape.inputs.append(SIMD3(c.steering,c.gas,c.brake))
        }
        command = c
        let v = drive.velocity, f = drive.pose.forward
        let t = DispatchTime.now().uptimeNanoseconds
        drive.advance(Self.dt,c,digital:false)
        microseconds = Double(DispatchTime.now().uptimeNanoseconds-t)/1000
        let a = (drive.velocity-v)/Self.dt
        acceleration = V(dot(f,a),dot(left(f),a))
        tick += 1
    }
}

/// Drive the second model with the exact command issued to the first.
/// A second closed-loop skidpad controller would change the steering tape.
struct PairedRun {
    var contacts: Experiment
    var standard: Experiment
    init(_ event: Manoeuvre, lap: Lap, recording: Tape? = nil) {
        contacts = Experiment(event,lap:lap,recording:recording)
        standard = Experiment(event,lap:lap,recording:recording,contacts:false)
    }

    mutating func step(_ manual: Controls? = nil) {
        guard !contacts.ended else { return }
        contacts.step(manual)
        standard.step(contacts.command)
    }

    var separation: Float { distance(contacts.drive.pose.point,standard.drive.pose.point) }
    var speedDifference: Float { contacts.drive.pose.speed-standard.drive.pose.speed }
    var yawDifference: Float { contacts.drive.yawRate-standard.drive.yawRate }
}
