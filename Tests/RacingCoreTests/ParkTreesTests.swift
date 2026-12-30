import XCTest
import RacingCore
import simd
@testable import Apex

final class ParkTreesTests: XCTestCase {
    func testRobinsonParkStandsKeepRoadAndMappedTreesClear() throws {
        let frame = try XCTUnwrap(Circuit(world:.nuriootpa).siteFrame)
        let a = frame.point(V(-230,1940)), b = frame.point(V(2970,1850))
        let normal = left(normalize(b-a))
        var occupied = RobinsonPark.trees.map(frame.point)
        let stems = ParkTrees.stands(frame)
        XCTAssertTrue((60...140).contains(stems.count))
        XCTAssertEqual(stems.map(\.point),ParkTrees.stands(frame).map(\.point))
        for stem in stems {
            XCTAssertGreaterThan(abs(dot(stem.point-a,normal)),6.2)
            XCTAssertFalse(occupied.contains { distance_squared(stem.point,$0) < 9 })
            occupied.append(stem.point)
        }
    }
}

extension ParkTreesTests {
    func testBoundaryKeepsTheTrackGateAndServiceRoadClear() throws {
        let track = Circuit(world:.nuriootpa)
        let frame = try XCTUnwrap(track.siteFrame)
        let pit = try XCTUnwrap(Lap(track,.two).pitLane)
        let road = ParkBoundary.road
        let a = frame.point(road.0), normal = left(normalize(frame.point(road.1)-a))
        let stems = ParkBoundary.understorey(frame)
        XCTAssertGreaterThan(stems.count,100)
        XCTAssertEqual(stems.map(\.position),ParkBoundary.understorey(frame).map(\.position))
        func clear(_ p: V, radius: Float) {
            XCTAssertGreaterThan(abs(dot(p-a,normal)),3.8+radius)
            XCTAssertFalse(pit.path.contains { distance($0.point,p) < pit.halfWidth+radius })
            XCTAssertFalse(track.road.contains { distance($0.point,p) < 4+radius })
        }
        for tree in stems { clear(tree.position,radius:tree.height) }
        let fence = ParkBoundary.fence.map(frame.point)
        for (a,b) in zip(fence,fence.dropFirst()) {
            for step in 0...100 { clear(a+(b-a)*(Float(step)/100),radius:0.8) }
        }
    }
}
