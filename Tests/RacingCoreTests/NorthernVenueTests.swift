import simd
import XCTest
@testable import Apex
@testable import RacingCore

final class NorthernVenueTests: XCTestCase {
    func testHoldenClearWidthAndRailContinuity() {
        let track = Circuit(world:.ozEkarts)
        let reverse = track.reversed()
        var total: Float = 0
        for i in track.road.indices {
            let s = track.station(i)
            let width = track.width(at:s)
            total += width
            XCTAssertGreaterThan(width,3.3)
            XCTAssertLessThanOrEqual(width,5.001)
            for side: Float in [-1,1] {
                let p = track.barrierPoint(index:i,side:side)
                let q = track.barrierPoint(index:i+1,side:side)
                XCTAssertGreaterThan(dot(q-p,track.road[i].forward),0)
                XCTAssertEqual(p,reverse.barrierPoint(index:-i,side:-side))
            }
        }
        XCTAssertGreaterThan(total/Float(track.count),4.3)
        XCTAssertEqual(track.width(at:0),4.5,accuracy:0.01)
        XCTAssertGreaterThan(track.width(at:31),4.8)
        for s: Float in [65,100,130,157] {
            XCTAssertGreaterThan(track.width(at:s),4.15,"station \(s)")
        }
        for i in 0..<10 {
            let box = track.gridBox(i)
            XCTAssertEqual(box.lane > 0,i.isMultiple(of:2))
            XCTAssertGreaterThan(abs(box.lane),box.width/2)
            XCTAssertGreaterThan(track.barrierOffset(at:box.station,side:box.lane),abs(box.lane)+box.width/2)
            for j in 0..<i {
                let other = track.gridBox(j)
                XCTAssertLessThan(box.station,other.station)
                XCTAssertGreaterThan(distance(box.section.point,other.section.point),2.04)
            }
        }
    }

    func testPreviewPositionMatchesFullPoseAcrossTheSeam() {
        for route: WorldCircuit in [.bolivar,.bolivarClassic,.ozEkarts,.xkarts,.xkartsJunior,.mallala] {
            let track = Circuit(world:route)
            for t in [track,track.reversed()] {
                let lap = Lap(t,route.kart)
                for s in stride(from:-t.length*1.15,through:t.length*1.2,by:0.37) {
                    XCTAssertEqual(lap.linePoint(at:s),lap.pose(at:s).point)
                }
                for s: Float in [0,t.length.nextDown,t.length,t.length.nextUp,-t.length] {
                    XCTAssertEqual(lap.linePoint(at:s),lap.pose(at:s).point)
                }
            }
        }
    }

    func testSouthernCommonGridApproachAndReturn() throws {
        let classic = Circuit(world:.bolivarClassic)
        let championship = Circuit(world:.bolivar)
        XCTAssertEqual(classic.corners.count,9)
        XCTAssertEqual(championship.length-classic.length,222)
        XCTAssertNotEqual(classic.timingLayout,championship.timingLayout)
        XCTAssertEqual(classic.geographicScale,championship.geographicScale,accuracy:0.0001)
        for i in classic.corners.indices {
            let a = classic.corners[i]
            let b = championship.corners[i < 5 ? i : i+6]
            XCTAssertEqual(a.radius,b.radius,accuracy:0.001)
            XCTAssertEqual(a.sign,b.sign)
            XCTAssertEqual(a.apex+(i < 5 ? 0 : 222),b.apex,accuracy:0.002)
        }
        for s in stride(from:Float(0),to:classic.length,by:1) {
            guard s < classic.corners[4].end || s > classic.corners[5].start else { continue }
            let p = classic.section(s), q = championship.section(s+(s > classic.corners[5].start ? 222 : 0))
            XCTAssertLessThan(distance(p.point,q.point),0.025)
        }
        let a = try XCTUnwrap(Lap(classic,.two).pitLane)
        let b = try XCTUnwrap(Lap(championship,.two).pitLane)
        XCTAssertEqual(a.path.count,b.path.count)
        for (p,q) in zip(a.path,b.path) { XCTAssertLessThan(distance(p.point,q.point),0.002) }
        for t in [classic,championship] {
            let reversed = t.reversed()
            for i in 0..<t.count {
                let station = t.station(i)
                for side: Float in [-1,1] {
                    XCTAssertEqual(t.hasKerb(at:station,side:side),reversed.hasKerb(at:t.length-station,side:-side))
                }
            }
            XCTAssertTrue(t.hasKerb(at:t.corners[0].apex,side:1))
            XCTAssertFalse(t.hasKerb(at:t.corners[0].apex,side:-1))
            XCTAssertFalse(t.hasKerb(at:0))
        }
    }

    func testPitDividerNeverProjectsIntoSouthernRunoff() throws {
        for site: WorldCircuit in [.bolivar,.bolivarClassic] {
            for track in [Circuit(world:site),Circuit(world:site).reversed()] {
                let lane = try XCTUnwrap(Lap(track,.two).pitLane)
                XCTAssertEqual(lane.rails.count,2)
                for rail in lane.rails {
                    for p in rail {
                        XCTAssertGreaterThanOrEqual(abs(p.y),track.wallOffset-0.001)
                    }
                }
            }
        }
    }

    func testRentalClassesProfilesAndClearance() {
        for (route,count,limit): (WorldCircuit,Int,Float?) in [(.ozEkarts,10,35),(.xkarts,10,nil),(.xkartsJunior,8,30)] {
            var t = Circuit(world:route)
            XCTAssertEqual(t.corners.count,count)
            XCTAssertEqual(t.dryOnly,route == .ozEkarts)
            if route.evanston { XCTAssertEqual(t.width,6) }
            if let limit {
                XCTAssertEqual(route.kart,.electric)
                for level in ElectricPower.allCases {
                    t.electricPower = level
                    XCTAssertEqual(t.speedLimit(.electric)*3.6,limit*level.speedFraction,accuracy:0.001)
                }
            } else { XCTAssertEqual(route.kart,.four) }
        }
        for route: WorldCircuit in [.ozEkarts,.xkarts,.xkartsJunior,.bolivar,.bolivarClassic] {
            let t = Circuit(world:route)
            for c in t.corners {
                XCTAssertGreaterThan(c.radius,t.wallOffset+0.48,"Folded barrier on \(route) T\(c.number)")
            }
        }
    }

    @MainActor func testPairedCatalogueRoutesRetainDistinctConfigurations() {
        let s = Session.mainMenu(storage:nil)
        s.circuitLab = true
        s.chooseMode(.race)
        s.filterCircuits(.australia)
        s.pickTrack(.world(.bolivarClassic))
        s.reverseGrid = true
        s.browseSite(.world(.xkarts))
        XCTAssertFalse(s.reverseGrid)
        s.pickTrack(.world(.xkartsJunior))
        s.browseSite(.world(.bolivar))
        XCTAssertEqual(s.eventTrack,.world(.bolivarClassic))
        XCTAssertTrue(s.reverseGrid)
        XCTAssertEqual(s.eventTrack.directionName(reverse:s.reverseGrid),"Clockwise")
        XCTAssertTrue(s.previewCircuit.isReversed)
        s.browseSite(.world(.xkarts))
        XCTAssertEqual(s.eventTrack,.world(.xkartsJunior))
        XCTAssertEqual(s.eventTrack.recommended,.electric)
        XCTAssertEqual(s.previewCircuit.length,220)
        XCTAssertFalse(s.reverseGrid)
        XCTAssertEqual(s.eventTrack.directionName(reverse:true),"Custom reverse")
    }
}
