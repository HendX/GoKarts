import XCTest
import simd
@testable import RacingCore

final class HandlingTests: XCTestCase {
    func testStripIsDriveableOnBothSides() {
        for venue in Venue.allCases {
            let track = Circuit(venue), lap = Lap(track,.four)
            for side: Float in [-1,1] {
                // The filmed stripe is already curving. Run the unsteered
                // test along the upper straight in its own local frame.
                // Centre the 7.2 m run on each short rental straight.
                // Starting 3 m past the stripe runs into the first bend.
                let s: Float
                if venue == .driftCity { s = 75 }
                else if track.deckRoute?.isPowerPlay == true {
                    s = venue == .braybrook ? -1.5 : -4
                } else { s = 3 }
                let road = track.section(s)
                var p = lap.pose(at:s)
                let offset = side*(track.hasKerb(at:s) ? track.kerbStart+min(track.kerbWidth*0.64,0.33)-0.68 : track.kerbStart-0.81)
                p.point = road.across(offset)
                p.forward = venue == .driftCity ? normalize(track.section(s+7.2).point-road.point) : V(1,0)
                var d = Drive(lap,start:p,speed:12)
                d.advance(0.6,Controls(),digital:true)
                XCTAssertEqual(d.contact,0,venue.rawValue)
                if !track.hasKerb(at:s) { XCTAssertEqual(d.kerb,0) }
                else { XCTAssertGreaterThan(d.kerb,0.9) }
                if venue == .driftCity {
                    XCTAssertEqual(dot(d.pose.point-p.point,left(p.forward)),0,accuracy:0.001)
                    XCTAssertGreaterThan(dot(d.pose.point-p.point,p.forward),6.6)
                } else {
                    XCTAssertEqual(d.pose.point.y,offset,accuracy:0.001)
                }
                XCTAssertGreaterThan(d.pose.speed,11)
                XCTAssertLessThan(abs(d.motion.vibration),0.017)
            }
        }
    }

    func testGlancingWallContactPreservesMomentumAndSteering() {
        let track = Circuit(.indoor), lap = Lap(track,.electric)
        for side: Float in [-1,1] {
            var p = lap.pose(at:4)
            p.point = track.section(4).across(side*(track.wallOffset-0.82))
            p.forward = unit(side*0.14)
            var d = Drive(lap,start:p,speed:12)
            for _ in 0..<18 {
                let old = d.pose
                d.advance(1/60,Controls(),digital:true)
                XCTAssertGreaterThan(dot(old.forward,d.pose.forward),0.995)
                XCTAssertLessThan(distance(old.point,d.pose.point),0.22)
            }
            XCTAssertGreaterThan(d.contact,0)
            XCTAssertGreaterThan(d.pose.speed,10)
            XCTAssertGreaterThan(abs(d.pose.point.y),3)
            let scrape = abs(d.pose.point.y)
            d.advance(0.7,Controls(steering:side),digital:true)
            XCTAssertLessThan(abs(d.pose.point.y),scrape-0.5)
            XCTAssertEqual(d.contact,0)
        }
    }

    func testMotionMirrorsAndDependsOnPosture() {
        for sign: Float in [-1,1] {
            var m = Motion()
            m.lateral = 8*sign
            m.roadAngle = -0.07*sign
            let a = m.rightRearShare(.four,.outside), b = m.rightRearShare(.four,.inside)
            XCTAssertGreaterThan((a-b)*sign,0.05)
            XCTAssertGreaterThan(m.lean(.four,.outside)*sign,0.1)
            XCTAssertEqual(m.rightRearShare(.formula,.inside),m.rightRearShare(.formula,.outside))
        }
    }

    func testSmoothMotionOverLapBoundary() {
        for venue in Venue.allCases {
            for vehicle in Vehicle.allCases {
                let lap = Lap(Circuit(venue),vehicle)
                let a = lap.motion(at:0), b = lap.motion(at:lap.track.length-0.002)
                XCTAssertEqual(a.lateral,b.lateral,accuracy:0.1)
                XCTAssertEqual(a.look,b.look,accuracy:0.01)
                XCTAssertEqual(a.braking,b.braking,accuracy:0.1)
            }
        }
    }
}

extension HandlingTests {
    // Start centred to isolate steering and governor response from the wall.
    private func straightStart(_ lap: Lap) -> Pose {
        var start = lap.pose(at:0)
        let road = lap.track.section(0)
        start.point = road.point
        start.forward = road.forward
        return start
    }

    func testP1LimiterRemovesDriveForceAndFrontLoadRecovers() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let limit = lap.track.speedLimit(.electric)
        for digital in [false,true] {
            var d = Drive(lap,start:straightStart(lap),speed:limit-0.8)
            d.advance(0.24,Controls(gas:1),digital:digital)
            XCTAssertGreaterThan(d.rearTyres.longitudinal,1)
            XCTAssertLessThan(d.frontTyres.load,0.42)
            d.advance(0.65,Controls(gas:1),digital:digital)
            XCTAssertEqual(d.pose.speed,limit,accuracy:0.001)
            XCTAssertGreaterThan(d.pose.input.gas,0.99)
            XCTAssertFalse(d.touchedWall)
            XCTAssertEqual(d.kerb,0)
            XCTAssertEqual(d.rearTyres.longitudinal,0,accuracy:0.01)
            XCTAssertEqual(d.frontTyres.load,0.44,accuracy:0.002)
        }
    }

    func testKartsRespondToShortSteeringPressesUnderPower() {
        for vehicle in [Vehicle.electric,.four,.two] {
            let lap = Lap(Circuit(.hindmarsh),vehicle)
            let start = straightStart(lap)
            for speed: Float in [7,10,50/3.6] {
                var base = Drive(lap,start:start,speed:speed)
                base.advance(0.3,Controls(gas:1),digital:true)
                for side: Float in [-1,1] {
                    var d = base
                    let held = Controls(steering:side,gas:1)
                    let normal = left(base.pose.forward)
                    d.advance(0.15,held,digital:true)
                    XCTAssertGreaterThan(-side*dot(d.pose.forward,normal),0.021)
                    d.advance(0.15,held,digital:true)
                    XCTAssertGreaterThan(-side*dot(d.pose.forward,normal),0.09)
                    XCTAssertGreaterThan(d.pose.input.gas,0.99)
                    XCTAssertGreaterThan(d.frontTyres.usage,0.7)
                    XCTAssertLessThan(abs(d.frontTyres.slip),0.054)
                    XCTAssertFalse(d.touchedWall)
                    d.advance(0.20,Controls(gas:1),digital:true)
                    XCTAssertLessThan(abs(d.pose.input.steering),0.1)
                }
            }
        }
    }

    func testKartAnalogueLockDoesNotDependOnPowerOrKeyboardResponse() {
        let lap = Lap(Circuit(.indoor),.four)
        for throttle: Float in [0,0.5,1] {
            var d = Drive(lap,start:lap.pose(at:0),speed:11)
            d.sensitivity = 0.55
            d.advance(0.32,Controls(steering:0.6,gas:throttle),digital:false)
            XCTAssertEqual(d.pose.input.gas,throttle,accuracy:0.001)
            XCTAssertEqual(d.motion.roadAngle,0.6*0.46,accuracy:0.001)
        }
    }
}
