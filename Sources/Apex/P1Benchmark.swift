import Foundation
import RacingCore
import simd

/// Reproduce the comparison using the same track, driver inputs and timing
/// beam as free driving. The pilot is repeatable, not a lap-time optimiser.
struct P1Benchmark {
    static let adultRecord: Float = 20.226
    // Lap 19 in the timing overlay of the supplied 21-lap onboard.
    static let onboardMedian: Float = 27.396
    static let onboardBest: Float = 26.300
    static let secondOnboardBest: Float = 25.777
    let lap: Lap
    let metres: Float
    init(_ lap: Lap = Lap(Circuit(.hindmarsh),.electric)) {
        self.lap = lap
        let points = lap.samples
        metres = points.indices.reduce(0) { $0+distance(points[$1].point,points[($1+1)%points.count].point) }
    }

    // Independent sensitivity check along the guide. Permit instantaneous
    // longitudinal acceleration and braking. Only planar curvature, a lateral
    // acceleration ceiling and the speed limiter constrain each segment.
    func corneringTime(capKmh: Float, lateralG: Float) -> Float {
        let track = lap.track, points = lap.samples
        return points.indices.reduce(0) { time,i in
            let before = points[i].point-points[track.index(i-3)].point
            let after = points[track.index(i+3)].point-points[i].point
            let curvature = abs(2*dot(left(normalize(before)),normalize(after))/length(before+after))
            let speed = min(capKmh/3.6,sqrt(lateralG*9.81/max(curvature,0.00001)))
            return time+distance(points[i].point,points[track.index(i+1)].point)/speed
        }
    }

    func report() {
        print(String(format:"P1 adult record %.3f s. Next two 20.531 and 20.583 s (supplied leaderboard).",Self.adultRecord))
        print(String(format:"Centreline %.1f m; guide %.1f m; planned flying lap %.3f s; record on this line requires %.1f km/h average.",
                     lap.track.length,metres,lap.duration,3.6*metres/Self.adultRecord))
        print(String(format:"Onboard best %.3f s (lap 19 of 21). Guide gap %+.3f s. Simulated electric governor %.0f km/h. Session setting unknown.",
                     Self.onboardBest,lap.duration-Self.onboardBest,lap.track.speedLimit(lap.vehicle)*3.6))
        let split = lap.time(at:Hindmarsh.columnStation(lap.track))
        print(String(format:"Grid to inside column in T12: guide %.1f s, onboard about 20 s. Column to grid: guide %.1f s, onboard about 6 s. Landmark placement estimated.",
                     split,lap.duration-split))
        for cap: Float in [50,60] {
            for g: Float in [lap.vehicle.lateral(0)*lap.track.surface.grip/9.81,1.5] {
                print(String(format:"Fixed guide, unrestricted acceleration/braking, %.2f g lateral, %.0f km/h cap: %.2f s.",g,cap,corneringTime(capKmh:cap,lateralG:g)))
            }
        }
        let evaluating = CommandLine.arguments.contains("--four-contact")
        let preview = evaluating && CommandLine.arguments.contains("--preview-pilot")
        if evaluating {
            print(preview ? "Experimental contacts, longer preview pilot." : "Experimental contacts, original pilot.")
        }
        let runs = drivenLaps(fourContact:evaluating,previewPilot:preview)
        for (i,run) in runs.enumerated() {
            let start = i == 0 ? "Standing" : "Flying"
            print(String(format:"%@ lap %d: %.3f s, %.1f m, %.1f–%.1f km/h, %.2f s above 49 km/h, %@.",
                         start,i+1,run.time,run.metres,run.minimum,run.maximum,run.above49,run.clean ? "clean" : "contact"))
        }
        if runs.count != 3 { print("Benchmark did not complete three laps.") }
        if let flying = runs.dropFirst().first {
            print(String(format:"Driven flying lap vs first onboard median %.3f s: %+.3f s. Versus independent second onboard best %.3f s: %+.3f s.",
                         Self.onboardMedian,flying.time-Self.onboardMedian,Self.secondOnboardBest,flying.time-Self.secondOnboardBest))
        }
    }

    struct DrivenLap {
        let time, metres, minimum, maximum, above49: Float
        let clean, stayedOnRoad: Bool
        let apexTimes: [Float]
        let launchTo30: Float?
    }
    func drivenLaps(on reference: Lap? = nil, count: Int = 3, fullThrottle: ClosedRange<Float>? = nil,
                    fourContact: Bool = false, previewPilot: Bool = false,
                    targetScale: Float? = nil, meterThrottle: Bool = false,
                    observe: ((Drive) -> Void)? = nil) -> [DrivenLap] {
        var runs = [DrivenLap]()
        // Keep the rubbered groove fixed to the event when steering along
        // alternative lines, especially on wet or prepared pavement.
        var car = Drive(reference ?? lap)
        if fourContact { car.useExperimentalContacts() }
        var stayedOnRoad = true
        var distanceDriven: Float = 0, minimum: Float = .infinity, maximum: Float = 0
        var launchTo30: Float?
        var above49: Float = 0
        var apexTimes = [Float]()
        let dt: Float = 1/120
        // The sprint kart covers much more ground between corrections.
        // One fixed driver profile is used on every layout in its class.
        let sprint = lap.vehicle == .two
        // Alternative controller for measuring path tracking independently
        // of the original pilot. Keep the standard benchmark unchanged.
        let lookTime: Float = previewPilot ? 0.37 : sprint ? 0.32 : 0.29
        let slipLimit: Float = previewPilot ? 0.10 : 0.05
        let speedScale: Float = targetScale ?? (previewPilot ? 0.94 : sprint ? 0.92 : 0.97)
        let limit = max(18000,Int(lap.duration*5/dt))
        for _ in 0..<limit {
            let pose = car.pose, speed = pose.speed, station = pose.station
            let look = clamp(speed*lookTime,2.3,sprint ? 7 : 5)
            let diff = lap.pose(at:station+look).point-pose.point
            let travel = unit(atan2(pose.forward.y,pose.forward.x)+car.sideslip)
            let angle = atan(2*lap.vehicle.wheelbase*dot(diff,left(travel))/max(1,length_squared(diff)))
            let front = atan2(speed*sin(car.sideslip)+0.59*car.yawRate,max(2,speed*cos(car.sideslip)))
            let steer = -clamp(angle*(previewPilot ? 1.3 : 1),front-slipLimit,front+slipLimit)/0.46
            let target = lap.pose(at:station+speed*(sprint ? 0.28 : 0.10)).speed
            let error = target*speedScale-speed
            let before = car.laps, clock = car.elapsed
            let flat = fullThrottle?.contains(station) == true
            var controls = Controls(steering:steer,gas:flat ? 1 : clamp(0.23+error*1.2),brake:flat ? 0 : clamp((-error-0.25)*0.75))
            // Diagnostic counterfactual. Leave target speed, steering,
            // braking and vehicle physics alone. A speed controller alone
            // demands MORE torque when the rear starts sliding at exit.
            if meterThrottle && sprint && !flat {
                let curvature = abs(tan(angle)/lap.vehicle.wheelbase)
                let limit = lap.vehicle.lateral(speed)*lap.track.grip*car.tyreGrip
                let predicted = curvature*speed*speed/max(0.1,limit)
                let demand = clamp(max(car.rearCorneringDemand,predicted))
                // Leave full pedal available until about 75% lateral use.
                let available = sqrt(1-demand*demand)
                controls.gas = min(controls.gas,1.5*available)
            }
            car.advance(dt,controls,digital:false)
            observe?(car)
            let threshold: Float = 30/3.6
            if before == 0 && speed < threshold && car.pose.speed >= threshold && launchTo30 == nil {
                launchTo30 = clock+dt*(threshold-speed)/(car.pose.speed-speed)
            }
            if apexTimes.count < lap.track.corners.count {
                let gate = lap.track.corners[apexTimes.count].apex, moved = lap.track.delta(station,car.pose.station)
                if station <= gate && moved > 0 && station+moved >= gate {
                    apexTimes.append(clock+dt*(gate-station)/moved)
                }
            }

            let section = lap.track.section(car.pose.station)
            let lateral = abs(dot(car.pose.point-section.point,left(section.forward)))
            if lateral > lap.track.width(at:car.pose.station)/2 { stayedOnRoad = false }
            let ds = distance(pose.point,car.pose.point)
            if lap.track.deckRoute != nil {
                let dz = lap.track.height(at:car.pose.point,station:car.pose.station)-lap.track.height(at:pose.point,station:pose.station)
                distanceDriven += hypot(ds,dz)
            } else { distanceDriven += ds }
            minimum = min(minimum,car.pose.speed*3.6)
            maximum = max(maximum,car.pose.speed*3.6)
            if car.pose.speed*3.6 >= 49 { above49 += dt }
            if car.laps != before, let time = car.lastTime {
                runs.append(DrivenLap(time:time,metres:distanceDriven,minimum:minimum,maximum:maximum,
                                      above49:above49,clean:car.lastWasContactFree,stayedOnRoad:stayedOnRoad,apexTimes:apexTimes,launchTo30:runs.isEmpty ? launchTo30 : nil))
                apexTimes.removeAll(keepingCapacity:true)
                stayedOnRoad = true
                distanceDriven = 0
                minimum = .infinity
                maximum = 0
                above49 = 0
                if runs.count == count { break }
            }
        }
        return runs
    }
}
