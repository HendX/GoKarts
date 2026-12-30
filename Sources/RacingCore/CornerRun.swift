import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// A repeatable section of the circuit. Distances are relative to the start
/// of the drill so a section may straddle the lap timing beam.
public struct CornerRun {
    public enum Mode: String, CaseIterable {
        case pedals = "Pedals only", manual = "Full control"
    }
    public struct Sample {
        public let pose: Pose
        public let distance, time, error: Float
        public let contact: Bool
    }
    public let lap: Lap
    public let turn: Corner
    public let mode: Mode
    public let start, length, apex, referenceTime: Float
    public private(set) var benchmarkExit: Int
    public private(set) var benchmarkTime: Float
    public private(set) var benchmarkClean = false
    public let referenceExit: Int
    public let referenceBrake, referenceLift: Float?
    public private(set) var samples: [Sample]
    public private(set) var time: Float = 0
    public private(set) var contact = false
    public private(set) var brakeAt: Float?
    public private(set) var liftAt: Float?
    public private(set) var slideTime: Float = 0
    private var errorIntegral: Float = 0
    public var progress: Float { samples.last!.distance }
    public var error: Float { errorIntegral/max(progress,0.001) }
    public var completed: Bool { progress >= length }
    public var exitSpeed: Int { samples.last!.pose.kmh }
    public var targetSpeed: Int { Int(ceil(Float(min(referenceExit,benchmarkExit))*0.90)) }
    public var lineLimit: Float { lap.track.width*0.14 }
    public var clean: Bool { completed && !contact }
    public var goals: [Bool] {
        [clean,completed && error <= lineLimit,completed && exitSpeed >= targetSpeed]
    }
    public var stars: Int { goals.filter { $0 }.count }
    public var ended: Bool { completed || time >= max(20,referenceTime*4) }

    public init(_ lap: Lap, _ turn: Corner, mode: Mode) {
        self.lap = lap
        self.turn = turn
        self.mode = mode
        let study = CornerStudy(lap,turn), track = lap.track
        let previous = track.corners[track.indexForCorner(turn.number-2)]
        let next = track.corners[track.indexForCorner(turn.number)]
        let approach = wrap(turn.start-previous.end,track.length)
        let departure = wrap(next.start-turn.end,track.length)
        // Include the pedal cue and some run-up. Closely linked corners
        // start on the previous exit with its actual rolling heading.
        let aim = turn.apex-(study.slowingDistance ?? 0)-8
        let entry = min(turn.start-7,max(turn.start-approach,min(turn.start-20,aim)))
        var exitRun = min(8,departure*0.55)
        // Finish before braking for the following corner can be counted
        // against this one (in particular, P1's fast left into the double left).
        if let brake = CornerStudy(lap,next).brakingDistance {
            let marker = track.delta(turn.end,next.apex-brake)
            exitRun = min(exitRun,max(0,marker-track.step))
        }
        let finish = turn.end+exitRun
        start = entry
        length = finish-entry
        apex = turn.apex+study.apexOffset-entry
        referenceTime = wrap(lap.time(at:finish)-lap.time(at:entry),lap.duration)
        referenceExit = lap.pose(at:finish).kmh
        benchmarkExit = referenceExit
        benchmarkTime = referenceTime
        referenceLift = study.liftDistance.map { turn.apex-$0-entry }
        referenceBrake = study.brakingDistance.map { turn.apex-$0-entry }
        samples = [Sample(pose:lap.pose(at:entry),distance:0,time:0,error:0,contact:false)]
        // Replay the planned pedals through the same tyre, drag and steering
        // dynamics as a live attempt. Never ask for more than a clean replay.
        var simulated = rollingStart()
        let dt: Float = 1/120
        for tick in 1...2400 {
            let p = simulated.pose
            let input = benchmarkInput(for:simulated)
            let previous = simulated.distanceRun
            simulated.advance(dt,input,digital:false)
            if simulated.distanceRun >= length {
                let f = clamp((length-previous)/max(0.00001,simulated.distanceRun-previous))
                benchmarkClean = !simulated.touchedWall
                benchmarkTime = (Float(tick-1)+f)*dt
                benchmarkExit = Int((lerp(p.speed,simulated.pose.speed,f)*3.6).rounded())
                break
            }
        }
    }

    public func rollingStart() -> Drive { Drive(rolling:lap, at:start) }

    /// Pure pursuit sets only the steering input. It cannot erase a slide,
    /// change the player's speed or move the kart back onto the reference.
    public func controls(_ input: Controls, for drive: Drive, keyboard: Bool = false) -> Controls {
        guard mode == .pedals else { return input }
        var pedals = input
        if keyboard {
            // A key can only be on or off. Help with pressure when the
            // player picks the right pedal, never apply a pedal for them.
            let target = pedalTarget(for:drive)
            if target.gas > 0.08 { pedals.gas *= target.gas }
            if target.brake > 0.03 { pedals.brake *= target.brake }
        }
        return assisted(pedals,for:drive)
    }

    public func benchmarkInput(for drive: Drive) -> Controls {
        let ref = lap.pose(at:drive.pose.station)
        var target = ref.input
        // Formula can lose speed to scrub much faster than the plan.
        // Relax the reference brake pressure after the car falls behind.
        if lap.vehicle == .formula { target.brake *= clamp(1+(drive.pose.speed-ref.speed)*0.5) }
        return assisted(target,for:drive)
    }

    public func pedalTarget(for drive: Drive) -> Controls {
        lap.pedalGuide.pedals(at:drive.pose.station,speed:drive.pose.speed)
    }

    private func assisted(_ input: Controls, for drive: Drive) -> Controls {
        let p = drive.pose
        let look = lap.vehicle == .formula ? clamp(p.speed*0.42,3.6,12) : clamp(p.speed*0.29,2.3,5)
        let d = lap.pose(at:p.station+look).point-p.point
        let velocity = unit(atan2(p.forward.y,p.forward.x)+drive.sideslip)
        let curve = 2*dot(d,left(velocity))/max(1,length_squared(d))
        let steering = -atan(curve*lap.vehicle.wheelbase)/0.46
        return Controls(steering:steering,gas:input.gas,brake:input.brake)
    }

    public mutating func record(_ drive: Drive, dt: Float) {
        guard !ended, dt > 0 else { return }
        let last = samples.last!
        let distance = min(length,drive.distanceRun)
        let endTime = time+dt
        time = endTime
        if drive.contact > 0 || drive.touchedWall { contact = true }
        if drive.sliding { slideTime += dt }
        if brakeAt == nil && drive.pose.input.brake > 0.07 { brakeAt = distance }
        if liftAt == nil && drive.pose.input.gas <= 0.08 && last.pose.input.gas > 0.08 { liftAt = distance }
        guard distance > last.distance else { return }
        var p = drive.pose
        if drive.distanceRun > length {
            let f = clamp((length-last.distance)/(drive.distanceRun-last.distance))
            p.point = last.pose.point+(p.point-last.pose.point)*f
            p.speed = lerp(last.pose.speed,p.speed,f)
            p.station = wrap(start+length,lap.track.length)
            time = lerp(last.time,endTime,f)
        }
        let target = lap.pose(at:start+distance)
        let error = simd_distance(target.point,p.point)
        errorIntegral += (distance-last.distance)*(error+last.error)*0.5
        samples.append(Sample(pose:p,distance:distance,time:time,error:error,contact:drive.contact > 0))
    }
}

private extension Circuit {
    func indexForCorner(_ i: Int) -> Int { (i+corners.count)%corners.count }
}
