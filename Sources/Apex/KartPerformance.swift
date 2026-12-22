import Foundation
import RacingCore

struct KartPerformance {
    let to30: Float?
    let speedAt100m: Float?

    /// Isolate the installed motor, gearing and governor on a level straight.
    /// The on-circuit column below uses the full driven simulation separately.
    init(track: Circuit, vehicle: Vehicle) {
        let dt: Float = 1/120, target: Float = 30/3.6
        let limit = track.speedLimit(vehicle)
        var speed: Float = 0, x: Float = 0
        var to30: Float?, speedAt100m: Float?
        for i in 0..<7200 {
            let next = min(limit,speed+track.power(vehicle,at:speed)*dt)
            let dx = (speed+next)*0.5*dt
            if speed < target && next >= target {
                to30 = (Float(i)+(target-speed)/(next-speed))*dt
            }
            if x+dx >= 100 {
                speedAt100m = lerp(speed,next,(100-x)/dx)*3.6
                break
            }
            x += dx
            speed = next
        }
        self.to30 = to30
        self.speedAt100m = speedAt100m
    }
    static func report() {
        print("Dry, full electric power, forward layouts. Standing-start engine estimates on a level straight. Speeds in km/h.")
        print("The venue fleet also drives a standing and a flying lap with track geometry, tyres and elevation (local DEM downloads excluded).")
        print("Circuit\tKart\t0–30 (s)\t100 m speed\tSpeed limit\tDriven 0–30 (s)\tFlying peak\tPilot lap")
        for event in EventTrack.all where !event.isGP {
            let track = event.circuit(reverse:false,terrain:nil)
            for kart in [Vehicle.electric,.four,.rt8,.two] {
                let run = KartPerformance(track:track,vehicle:kart)
                var onTrack = "—\t—\t—"
                if kart == event.recommended {
                    let laps = P1Benchmark(Lap(track,kart)).drivenLaps(count:2)
                    let launch = fmt(laps.first?.launchTo30)
                    let flying = laps.count == 2 ? String(format:"%.1f\t%@",laps[1].maximum,laps[1].clean ? "clean" : "contact") : "—\tincomplete"
                    onTrack = launch+"\t"+flying
                }
                func fmt(_ n: Float?) -> String { n.map { String(format:"%.2f",$0) } ?? "—" }
                print([track.name,kart.rawValue,fmt(run.to30),fmt(run.speedAt100m),fmt(track.speedLimit(kart)*3.6),onTrack].joined(separator:"\t"))
            }
        }
    }
}
