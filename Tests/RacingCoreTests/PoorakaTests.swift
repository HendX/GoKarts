import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class PoorakaTests: XCTestCase {
    func testImageFrameAndWorkshopSequence() throws {
        let t = Circuit(world:.pooraka)
        let frame = try XCTUnwrap(t.siteFrame)
        XCTAssertGreaterThan(dot(frame.mapUp,normalize(frame.point(V(500,480))-frame.point(V(30,480)))),0.999)
        XCTAssertLessThan(distance(frame.point(Pooraka.beam),t.section(0).point),0.1)
        XCTAssertLessThan(distance(t.section(0).point,t.section(t.length-0.1).point),0.11)
        XCTAssertEqual(t.corners.count,12)
        XCTAssertEqual(t.timingLayout,t.name+".layout2")
        XCTAssertEqual(t.reversed().timingLayout,t.reversed().name+".layout2")
        // Landmarks in travel order, not just a bounding box or lap length.
        var last: Float = 0
        for pixel in [V(205,713),V(341,792),V(143,889),V(387,935),V(508,768),
                      V(451,614),V(320,630),V(251,484),V(201,433),V(490,390),V(229,354),V(98,420)] {
            let p = frame.point(pixel)
            let i = try XCTUnwrap(t.road.indices.min { distance(t.road[$0].point,p) < distance(t.road[$1].point,p) })
            XCTAssertLessThan(distance(t.road[i].point,p),1.1)
            XCTAssertGreaterThan(t.station(i),last)
            last = t.station(i)
        }
        for i in t.road.indices {
            let j = t.index(i+1)
            for sign: Float in [-1,1] {
                let d = t.barrierPoint(index:j,side:sign)-t.barrierPoint(index:i,side:sign)
                XCTAssertGreaterThan(dot(d,t.road[i].forward),0,"folded face at \(i)")
            }
        }
    }

    func testServiceMouthsStayOpenInBothDirections() throws {
        let track = Circuit(world:.pooraka)
        let forward = try XCTUnwrap(Lap(track,.four).pitLane)
        let back = try XCTUnwrap(Lap(track.reversed(),.four).pitLane)
        XCTAssertEqual(back.path.first?.point,forward.departure.last?.point)
        XCTAssertEqual(back.departure.last?.point,forward.path.first?.point)
        for site in [track,track.reversed()] {
            let lap = Lap(site,.four), pit = try XCTUnwrap(lap.pitLane)
            XCTAssertEqual(pit.branches.count,2)
            let signs = Mesh()
            signs.turnMarkers(site,keepingClearOf:pit)
            let posts = signs.vertices.map { V($0.position.x,$0.position.y) }
            let tyres = IndoorTyres.placements(track,pit:pit)
            XCTAssertEqual(tyres.count,4)
            XCTAssertTrue(tyres.allSatisfy { !$0.isEmpty })
            let stacks = tyres.flatMap { $0 }.map { V($0.point.x,$0.point.y) }
            for p in pit.branches.flatMap({ $0 }) {
                XCTAssertFalse(posts.contains { distance(p.point,$0)<pit.halfWidth })
                XCTAssertFalse(stacks.contains { distance(p.point,$0)<pit.halfWidth+IndoorTyres.radius })
            }
        }
    }
}
