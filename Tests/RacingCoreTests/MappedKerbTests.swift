import simd
import XCTest
@testable import RacingCore
@testable import Apex

final class MappedKerbTests: XCTestCase {
    func testMonartoMasksAndPaintStayOnTheSamePhysicalEdge() {
        for layout in Venue.monarto.kartLayouts {
            let cw = Circuit(kartLayout:layout)
            let ccw = Circuit(kartLayout:layout,anticlockwise:true)
            let generic = cw.reversed()
            var strips = 0
            for i in cw.road.indices {
                let j = cw.count-1-i
                for side: Float in [-1,1] {
                    let s = cw.station(i)+cw.step/2
                    let on = cw.hasKerb(at:s,side:side)
                    if side > 0 && on && !cw.hasKerb(at:s-cw.step,side:side) { strips += 1 }
                    for other in [ccw,generic] {
                        XCTAssertEqual(on,other.hasKerb(at:cw.length-s,side:-side))
                        if on {
                            XCTAssertEqual(cw.monartoPaintCell(i,side:side),other.monartoPaintCell(j,side:-side))
                        }
                    }
                }
            }
            XCTAssertEqual(strips,3)
            XCTAssertFalse(cw.hasKerb(at:0))
        }
    }

    func testInnerHairpinCarriesAnExitStripAndThenABreak() {
        let t = Circuit(kartLayout:.monartoD)
        XCTAssertFalse(t.hasKerb(at:305,side:1))
        XCTAssertTrue(t.hasKerb(at:347,side:1))
        XCTAssertTrue(t.hasKerb(at:347,side:-1))
        XCTAssertFalse(t.hasKerb(at:374,side:1))
        XCTAssertTrue(t.hasKerb(at:410,side:1))
        for reverse in [false,true] {
            let track = Circuit(kartLayout:.monartoD,anticlockwise:reverse)
            let lap = Lap(track,.two)
            func cross(_ s: Float) -> Float {
                let station = reverse ? track.length-s : s
                let section = track.section(station)
                var pose = lap.pose(at:station)
                pose.forward = section.forward
                pose.point = section.across((reverse ? -1 : 1)*(track.width/2+0.3-0.68))
                var drive = Drive(lap,start:pose,speed:8)
                drive.advance(0.05,Controls(),digital:false)
                return drive.kerb
            }
            XCTAssertGreaterThan(cross(347),0.1)
            XCTAssertEqual(cross(374),0)
            XCTAssertGreaterThan(cross(410),0.1)
        }
    }

    func testAerialEndpointsAndBothEdges() throws {
        let t = Circuit(world:.nuriootpa), back = t.reversed()
        let site = try XCTUnwrap(t.siteFrame)
        var runs = 0, worst: Float = 0
        for side: Float in [-1,1] {
            for i in t.road.indices {
                let a = t.station(i), end = t.station(i+1)
                let on = t.hasKerb(at:a,side:side)
                XCTAssertEqual(on,t.hasKerb(at:(a+end)*0.5,side:side))
                XCTAssertEqual(on,back.hasKerb(at:t.length-(a+end)*0.5,side:-side))
                let previous = t.hasKerb(at:t.station(t.index(i-1)),side:side)
                if on && !previous { runs += 1 }
                if on != previous {
                    let boundary = t.road[i].across(side*t.width(at:a)/2)
                    let error = RobinsonPark.kerbs.map { distance(boundary,site.point(on ? $0.entry : $0.exit)) }.min()!
                    worst = max(worst,error)
                }
            }
        }
        print("Robinson · strip runs",runs,"largest endpoint residual m",worst)
        XCTAssertEqual(runs,19)
        XCTAssertLessThan(worst,2.0)
        XCTAssertFalse(t.hasKerb(at:0))
        XCTAssertTrue(t.hasKerb(at:68,side:-1))
        XCTAssertFalse(t.hasKerb(at:68,side:1))
        XCTAssertTrue(t.hasKerb(at:80,side:1))
        XCTAssertFalse(t.hasKerb(at:80,side:-1))
    }

    func testWheelAndMeshAgreeOnOutboardStrip() {
        let t = Circuit(world:.nuriootpa), lap = Lap(t,.two)
        func pass(_ s: Float, _ offset:Float) -> Drive {
            var p = lap.pose(at:s)
            let q = t.section(s)
            p.point = q.across(-(t.width(at:s)/2-0.68+offset))
            p.forward = q.forward
            var drive = Drive(lap,start:p,speed:6)
            drive.advance(0.08,Controls(),digital:false)
            return drive
        }
        let bare = pass(32,0.38), crown = pass(68,0.38), ramp = pass(68,0.08)
        XCTAssertEqual(bare.kerb,0)
        XCTAssertGreaterThan(bare.verge,crown.verge)
        XCTAssertGreaterThan(crown.kerbBySide.y,0.65)
        XCTAssertEqual(crown.kerbBySide.x,0)
        XCTAssertGreaterThan(crown.kerb,ramp.kerb)
        let mesh = Mesh()
        mesh.ripple(t,Int(68/t.step),-1,white)
        XCTAssertEqual(mesh.vertices.map { $0.position.z }.max()!,t.rippleProfile.height(fraction:0.7),accuracy:0.00001)
    }
}
