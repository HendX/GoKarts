import XCTest
import RacingCore
import simd
@testable import Apex

final class IndoorTyreTests: XCTestCase {
    func testBeltClearanceAndOpenings() {
        let site = Circuit(.hindmarsh)
        let sets = IndoorTyres.placements(site)
        let placements = sets.flatMap { $0 }
        let guards = IndoorTyres.guards(site)
        XCTAssertGreaterThan(placements.count,500)
        XCTAssertTrue(sets.allSatisfy { !$0.isEmpty })
        let centres = placements.map { V($0.point.x,$0.point.y) }
        let r = IndoorTyres.radius
        let turn = site.corners[10], bend = site.section(turn.apex)
        let equipment = bend.across(turn.sign*(site.wallOffset+2.25))-0.42*bend.forward
        for (i,p) in centres.enumerated() {
            XCTAssertEqual(length(placements[i].forward),1,accuracy:0.00001)
            XCTAssertEqual(placements[i].point.z,IndoorTyres.floorZ)
            XCTAssertFalse(centres[..<i].contains { distance($0,p)<2*r-0.0001 })
            XCTAssertFalse(guards.contains { distance($0.point,p)<r+$0.radius })
            XCTAssertFalse(site.road.contains { distance($0.point,p)<site.wallOffset+r+0.074 })
            let local = V(dot(p-equipment,left(bend.forward)),dot(p-equipment,bend.forward))
            XCTAssertGreaterThan(length(simd_max(abs(local)-V(1.06,1.28),.zero)),r)
            if p.y < -2.5 {
                for x: Float in [HindmarshPitLane.entryX,HindmarshPitLane.exitX] {
                    XCTAssertGreaterThanOrEqual(abs(p.x-x),HindmarshPitLane.halfWidth+r)
                }
            }
        }
    }

    func testProfileAndDistanceModels() throws {
        let assets = IndoorTyres.assets(Circuit(.hindmarsh))
        XCTAssertEqual(assets.count,4)
        let batches = try assets.map { try XCTUnwrap($0.instances) }
        for asset in assets {
            let tyre = asset.vertices.filter { $0.color.w == 14 }
            XCTAssertFalse(tyre.isEmpty)
            XCTAssertEqual(tyre.map { $0.position.z }.min(),0)
            XCTAssertEqual(tyre.map { $0.position.z }.max(),IndoorTyres.height)
            for v in tyre {
                let r = length(V(v.position.x,v.position.y))
                XCTAssertGreaterThan(r,0.179)
                XCTAssertLessThan(r,0.341)
                XCTAssertTrue(v.normal.x.isFinite && v.normal.y.isFinite && v.normal.z.isFinite)
            }
        }
        let all = Set(batches.dropLast().flatMap { $0.poses.map(\.origin) })
        for quality in RenderQuality.allCases {
            let visible = batches.flatMap { $0.visible([],eye:P(0,0,1),detailScale:quality.hallDetail) }
            XCTAssertEqual(all,Set(visible.map(\.origin)))
            XCTAssertEqual(visible.count,all.count)
        }
        XCTAssertLessThan(assets.last!.vertices.count,assets.first!.vertices.count/6)
    }
}
