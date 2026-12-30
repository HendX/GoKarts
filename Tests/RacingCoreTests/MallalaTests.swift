import simd
import XCTest
@testable import Apex
@testable import RacingCore

final class MallalaTests: XCTestCase {
    func testPhysicalLinkAndSharedFinish() throws {
        let t = Circuit(world:.mallala)
        XCTAssertEqual(t.length,790)
        XCTAssertEqual(t.corners.map(\.sign),[-1,1,-1,-1,-1,1,-1,1,-1])
        XCTAssertTrue(t.overpasses.isEmpty)
        let reverse = t.reversed()
        var link = 0
        for i in 0..<790 {
            let s = Float(i)+0.5
            if t.onMallalaLink(at:s) { link += 1 }
            XCTAssertEqual(t.onMallalaLink(at:s),reverse.onMallalaLink(at:790-s))
            XCTAssertLessThan(distance(t.section(s).point,reverse.section(790-s).point),0.01)
        }
        XCTAssertEqual(link,386)
        XCTAssertEqual(790-link,404)
        for c in t.corners {
            XCTAssertEqual(t.onMallalaLink(at:c.apex),c.number <= 6)
            XCTAssertGreaterThan(c.radius,t.wallOffset+0.48)
        }
        for track in [t,reverse] {
            let lap = Lap(track,.rt8)
            let lane = try XCTUnwrap(lap.pitLane)
            XCTAssertTrue(lane.path.allSatisfy { abs($0.point.x)<30 })
            var hit = false
            let runs = P1Benchmark(lap).drivenLaps { if $0.contact > 0 { hit = true } }
            XCTAssertFalse(hit)
            XCTAssertEqual(runs.count,3)
            XCTAssertTrue(runs.allSatisfy { $0.apexTimes.count == 9 })
        }
    }

    @MainActor func testSingleVenueAndRentalRecommendation() {
        let s = Session.mainMenu(storage:nil)
        s.circuitLab = true
        s.chooseMode(.race)
        s.filterCircuits(.australia)
        let event = EventTrack.world(.mallala)
        XCTAssertTrue(s.trackSites.contains(event))
        XCTAssertEqual(event.routeCount,1)
        XCTAssertEqual(event.directionName(reverse:false),"Clockwise")
        XCTAssertEqual(event.directionName(reverse:true),"Custom reverse")
        s.pickTrack(event)
        s.enterGarage()
        XCTAssertEqual(s.selectedVehicle,.rt8)
        XCTAssertEqual(s.previewCircuit.worldCircuit,.mallala)
        XCTAssertEqual(s.previewCircuit.speedLimit(.rt8)*3.6,70,accuracy:0.001)
    }
}
