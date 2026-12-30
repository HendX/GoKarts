import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class CanberraTests: XCTestCase {
    func testIllustratedLoopAndBothBarrierFaces() throws {
        let track = Circuit(world:.powerKart)
        XCTAssertEqual(track.corners.map { $0.sign > 0 ? "L" : "R" }.joined(),"LLRRLLLRLRRLLRL")
        XCTAssertTrue(track.dryOnly)
        XCTAssertNil(Lap(track,.electric).pitLane)
        let frame = try XCTUnwrap(track.siteFrame)
        XCTAssertLessThan(length(frame.point(PowerKart.beam)),0.1)
        for i in track.road.indices {
            let a = track.road[i], b = track.road[track.index(i+1)]
            for side: Float in [-1,1] {
                let edge = side*track.width/2
                XCTAssertGreaterThan(dot(b.across(edge)-a.across(edge),a.forward),0,"Folded rail at sample \(i)")
                XCTAssertFalse(track.hasKerb(at:track.station(i),side:side))
            }
        }
        let lap = Lap(track,.electric)
        var impacts = 0
        let runs = P1Benchmark(lap).drivenLaps { impacts = $0.impactCount }
        XCTAssertEqual(impacts,0)
        XCTAssertEqual(runs.count,3)
        XCTAssertTrue(runs.allSatisfy { $0.apexTimes.count == 15 && $0.clean })
    }

    func testConcreteAndGuideClearance() {
        let t = Circuit(world:.powerKart)
        XCTAssertEqual(t.surface,.concrete)
        XCTAssertEqual(t.grip,KartSurface.concrete.grip,accuracy:0.0001)
        XCTAssertEqual(Circuit(world:.ozEkarts).surface,.concrete)
        let lap = Lap(t,.electric)
        let offset = lap.dryGroove.map { abs($0) }.max()!
        XCTAssertGreaterThan(offset, t.width/2 - 2*Vehicle.electric.clearance)
        XCTAssertLessThanOrEqual(offset, t.width/2 - Vehicle.electric.clearance - 0.12)
        let runs = P1Benchmark(lap).drivenLaps()
        XCTAssertEqual(runs.count,3)
        XCTAssertTrue(runs.allSatisfy { $0.clean && $0.stayedOnRoad && $0.apexTimes.count == 15 })
    }

    @MainActor func testACTFromVenueThroughGarage() {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race)
        s.filterCircuits(.australia)
        for _ in 0..<3 { s.cycleNational(.state) }
        let item = EventTrack.world(.powerKart)
        XCTAssertEqual(s.trackSites,[item])
        XCTAssertEqual(s.eventTrack,item)
        XCTAssertEqual(s.nationalOptions(.power),["Electric"])
        XCTAssertEqual(s.nationalOptions(.setting),["Indoor"])
        XCTAssertNil(EventTrack.onlineChoice(item.name,reverse:true))
        s.enterGarage()
        XCTAssertEqual(s.selectedVehicle,.electric)
        XCTAssertEqual(s.previewCircuit.worldCircuit,.powerKart)
    }
}
