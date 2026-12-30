import Foundation
import RacingCore

/// Sample the production path. Keep height keyed by station so both branches
/// at the same XY survive the projection.
@main enum RentalPlans {
    struct Plan: Encodable {
        let road: [[Float]]
        let service: [[Float]]
        let turns: [Float]
        let width, length: Float
        init(_ t: Circuit, _ vehicle: Vehicle) {
            let lap = Lap(t,vehicle)
            road = t.road.enumerated().map { i,q in
                let s = t.station(i)
                return [q.point.x,q.point.y,t.height(at:q.point,station:s)]
            }
            service = lap.pitLane?.path.map { [$0.point.x,$0.point.y] } ?? []
            turns = t.corners.map { $0.apex }
            width = t.width
            length = t.length
        }
    }
    /// Time short branches from known rolling poses. This excludes replay
    /// setup, control lookup, rendering, sound and the display scheduler.
    static func cost(_ name: String, _ t: Circuit, _ vehicle: Vehicle) {
        let lap = Lap(t,vehicle)
        var us = [Double]()
        var check: Float = 0
        let dt: Float = 1/120
        for n in -30..<300 {
            let s = Float((n+300)%300)*t.length/300
            var drive = Drive(rolling:lap,at:s)
            let inputs = (0..<60).map { tick in lap.pose(at:s+Float(tick)*dt*drive.pose.speed).input }
            let start = DispatchTime.now().uptimeNanoseconds
            for input in inputs { drive.advance(dt,input,digital:false) }
            let elapsed = DispatchTime.now().uptimeNanoseconds-start
            check += drive.pose.station
            if n >= 0 { us.append(Double(elapsed)/60000) }
        }
        us.sort()
        print("\(name),300,60,\(us[149]),\(us[284]),\(check)")
    }

    static func main() throws {
        let sites: [(String,Circuit,Vehicle)] = CommandLine.arguments.contains("--mallala") ? [
                ("Mallala",Circuit(world:.mallala),WorldCircuit.mallala.kart)] : CommandLine.arguments.contains("--north") ? [
            ("Holden",Circuit(world:.ozEkarts),WorldCircuit.ozEkarts.kart),
            ("Championship",Circuit(world:.bolivar),WorldCircuit.bolivar.kart),
            ("Classic",Circuit(world:.bolivarClassic),WorldCircuit.bolivarClassic.kart),
            ("Adult",Circuit(world:.xkarts),WorldCircuit.xkarts.kart),
            ("Junior",Circuit(world:.xkartsJunior),WorldCircuit.xkartsJunior.kart)] : [("Pooraka",Circuit(world:.pooraka),.four),
            ("Kartmania",Circuit(world:.kartmania),.four),("Drift",Circuit(deckRoute:.driftCity),.electric)]
        if CommandLine.arguments.contains("--timing") {
            print("venue,batches,steps,median_batch_us_per_step,p95_batch_us_per_step,station_checksum")
            for (name,site,kart) in sites { cost(name,site,kart) }
            return
        }
        let plans = Dictionary(uniqueKeysWithValues:sites.map { ($0.0,Plan($0.1,$0.2)) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try FileHandle.standardOutput.write(contentsOf:encoder.encode(plans))
    }
}
