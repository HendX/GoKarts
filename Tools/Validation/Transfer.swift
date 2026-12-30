@testable import Apex
import RacingCore

@main struct Transfer {
    static func main() {
        let sweep = CommandLine.arguments.contains("--sweep")
        let scales: [Float?] = sweep ? [0.75,0.80,0.84,0.88,0.92,0.94,0.97] : [nil]
        print("track,vehicle,contactsModel,previewPilot,laps,clean,flyingTime"+(sweep ? ",targetScale" : ""))
        for (track,vehicle) in [(Circuit(.hindmarsh),Vehicle.electric),(Circuit(.indoor),.electric),
                                (Circuit(.auscarts),.electric),(Circuit(kartLayout:.monartoA),.two),
                                (Circuit(world:.nuriootpa),.two),(Circuit(world:.portElliot),.four)] {
            let pilot = P1Benchmark(Lap(track,vehicle))
            for contacts in [false,true] {
                for preview in [false,true] {
                    for scale in scales {
                        let runs = pilot.drivenLaps(fourContact:contacts,previewPilot:preview,targetScale:scale)
                        let flying = runs.dropFirst().first?.time.description ?? ""
                        let clean = runs.filter(\.clean).count
                        print("\(track.name),\(vehicle.rawValue),\(contacts),\(preview),\(runs.count),\(clean),\(flying)"+(scale.map { ",\($0)" } ?? ""))
                    }
                }
            }
        }
    }
}
