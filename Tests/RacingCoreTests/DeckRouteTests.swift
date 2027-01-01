import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class DeckRouteTests: XCTestCase {
    func testIndoorRentalTurnIn() {
        func turn(_ track: Circuit) -> Float {
            let lap = Lap(track,.electric)
            var drive = Drive(lab:lap,station:0,offset:0,heading:0,speed:11)
            drive.thumbstickSteering = true
            for _ in 0..<36 {
                drive.advance(1/120,Controls(steering:1),digital:false)
            }
            XCTAssertEqual(drive.impactCount,0,track.name)
            return abs(drive.yawRate)
        }
        let baseline = turn(Circuit(.hindmarsh))
        XCTAssertGreaterThan(baseline,0.3)
        XCTAssertEqual(turn(Circuit(world:.powerKart)),baseline,accuracy:0.03)
        for route in DeckRoute.allCases where route.isPowerPlay {
            let track = Circuit(deckRoute:route)
            XCTAssertEqual(track.grip,Circuit(.hindmarsh).grip)
            XCTAssertEqual(turn(track),baseline,accuracy:0.03,route.name)
            XCTAssertTrue(track.timingLayout.contains(".rental2"))
        }
    }

    func testPowerPlayApronsAndUpperBends() throws {
        for route in DeckRoute.allCases where route.isPowerPlay {
            let track = Circuit(deckRoute:route)
            XCTAssertNil(Lap(track,.electric).pitLane)
            let apron = try XCTUnwrap(PitApron(route))
            let axis = normalize(apron.b-apron.a)
            let span = distance(apron.b,apron.a)
            for i in track.road.indices {
                let point = track.road[i].point
                let relative = point-apron.a
                let along = dot(relative,axis), across = abs(dot(relative,left(axis)))
                let gap = hypot(max(0,-along,along-span),max(0,across-apron.halfWidth))
                XCTAssertGreaterThan(gap,route.width/2+0.30,route.name)
            }
            if route == .malaga {
                XCTAssertTrue(track.timingLayout.contains(".deck2"))
                for bend in track.corners[1...2] {
                    for s in [bend.start,bend.apex,bend.end] {
                        XCTAssertEqual(route.height(s),3.2,accuracy:0.01)
                    }
                }
            }
        }
    }

    func testDimensionsAndClearances() {
        for route in DeckRoute.allCases {
            let track = Circuit(deckRoute:route)
            var measured: Float = 0, rise: Float = 0, elevated: Float = 0
            var crossings = 0
            for i in track.road.indices {
                let s = track.station(i), a = track.road[i], b = track.road[track.index(i+1)]
                let h = track.height(at:a.point,station:s)
                let dz = track.height(at:b.point,station:s+track.step)-h
                measured += hypot(distance(a.point,b.point),dz)
                rise = max(rise,h)
                if h > 0.001 { elevated += track.step }
                XCTAssertLessThan(abs(dz)/track.step,0.23,route.name)
                // Check the whole footprint of intersecting lanes, including
                // where the lower lane first passes under the upper barrier.
                if i.isMultiple(of:3) {
                    for j in stride(from:0,to:i,by:3) {
                        let t = track.station(j)
                        guard abs(track.delta(t,s)) > 16 else { continue }
                        let q = track.road[j]
                        let separation = distance(a.point,q.point)
                        guard separation < (track.width(at:s)+track.width(at:t))*0.5 else { continue }
                        XCTAssertGreaterThan(abs(h-track.height(at:q.point,station:t)),2.5,"\(route) at \(s), \(t)")
                        if separation < 1.4 { crossings += 1 }
                    }
                }
            }
            XCTAssertEqual(measured,route.metres,accuracy:0.15,route.name)
            XCTAssertGreaterThan(crossings,0,route.name)
            XCTAssertEqual(track.overpasses.count,(route == .warrington || route == .combined || route.isPowerPlay) ? 2 : 1,route.name)
            XCTAssertEqual(rise,route == .warrington ? 7 : route == .edmonton ? 3.6 : 3.2,accuracy:0.02)
            let publishedRaised: [DeckRoute:Float] = [.wandsworth:82,.nitro:102,.space:116,.combined:218]
            if let expected = publishedRaised[route] { XCTAssertEqual(elevated,expected,accuracy:1.6,route.name) }
        }
        XCTAssertEqual(Circuit(.edmonton).corners.count,9)
        XCTAssertEqual(Circuit(.warrington).corners.count,22)
    }

    func testSameMapPointCanHoldTwoDriversAndSeparateWalls() throws {
        let track = Circuit(.wandsworth), lap = Lap(track,.electric)
        let a = try XCTUnwrap(track.road.indices.first { i in
            let q = track.road[i], s = track.station(i)
            return track.height(at:q.point,station:s)>3 && abs(q.point.y)<track.step && q.point.x>0
        })
        let upper = track.station(a), q = track.section(upper)
        let lower = try XCTUnwrap(track.road.indices.filter { track.station($0)<20 }.min { distance(track.road[$0].point,q.point)<distance(track.road[$1].point,q.point) })
        let base = track.station(lower)
        var p = lap.pose(at:upper), r = lap.pose(at:base)
        p.point = q.point
        r.point = q.point
        XCTAssertNil(CarContact(p,velocity:.zero,r,velocity:.zero,vehicle:.electric,track:track))
        XCTAssertNotNil(CarContact(p,velocity:.zero,p,velocity:.zero,vehicle:.electric,track:track))
        for s in [upper,base] {
            let road = track.section(s)
            let p = road.across(track.width(at:s)/2-0.3)
            let z = track.height(at:p,station:s)
            XCTAssertNotNil(lap.edges.hit(from:p,to:p,before:road.forward,after:road.forward,radius:0.68,halfLength:0.7,elevation:z))
            XCTAssertNil(lap.edges.hit(from:p,to:p,before:road.forward,after:road.forward,radius:0.68,halfLength:0.7,elevation:20))
        }
    }

    func testRecommendedKartDrivesThreeLapsThroughEveryTimingGate() throws {
        for route in DeckRoute.allCases {
            let track = Circuit(deckRoute:route)
            let lap = Lap(track,EventTrack.deck(route).recommended)
            let runs = P1Benchmark(lap).drivenLaps()
            XCTAssertEqual(runs.count,3,route.name)
            for flying in runs.dropFirst() {
                XCTAssertTrue(flying.clean,route.name)
                XCTAssertEqual(flying.apexTimes.count,track.corners.count,route.name)
            }
        }
    }

    func testEdmontonFirstCornerUsesBrakingAfterThePitStraightAcceleration() throws {
        let track = Circuit(.edmonton)
        let lap = Lap(track,.formula)
        let first = track.corners[0]
        let start = first.apex - (try XCTUnwrap(CornerStudy(lap,first).brakingDistance))
        XCTAssertGreaterThan(start,0)
        XCTAssertLessThan(start,first.start)
        XCTAssertGreaterThan(lap.pose(at:start).speed,45)
    }

    func testGravityActsOnTheDrivenKart() {
        let track = Circuit(.edmonton), lap = Lap(track,.four)
        func coast(at s: Float) -> Float {
            let q = track.section(s)
            var p = lap.pose(at:s)
            p.point = q.point
            p.forward = q.forward
            var drive = Drive(lap,start:p,speed:10)
            drive.advance(0.12,Controls(),digital:false)
            XCTAssertEqual(drive.contact,0)
            return drive.pose.speed
        }
        XCTAssertGreaterThan(coast(at:552)-coast(at:212),0.12)
    }

    func testSuperTrackReusesBothModulesAndTimingKeysAreSeparate() throws {
        let both = Circuit(deckRoute:.combined)
        var keys = Set<String>()
        let session = Session.mainMenu(storage:nil)
        session.circuitLab = true
        for route in DeckRoute.allCases {
            let choice = EventTrack.deck(route)
            session.chooseMode(.trial)
            session.pickTrack(choice)
            session.enterGarage()
            session.startEvent()
            let track = session.track
            XCTAssertTrue(session.menu.isEmpty)
            XCTAssertEqual(track.deckRoute,route)
            XCTAssertEqual(session.vehicle,choice.recommended)
            XCTAssertTrue(EventTrack.all.contains(choice))
            XCTAssertTrue(EventTrack.sites.contains { $0.siteName == choice.siteName })
            XCTAssertTrue(keys.insert(Lap(track,choice.recommended).timingCombo).inserted)
            XCTAssertTrue(track.venue.isIndoor)
        }
        for route in [DeckRoute.nitro,.space] {
            let single = Circuit(deckRoute:route)
            let retained = single.corners.filter { $0.name != "Link hairpin" }
            let corresponding = try XCTUnwrap(both.corners.first { $0.name == retained[0].name && abs($0.radius-retained[0].radius)<0.001 })
            let delta = corresponding.apex-retained[0].apex
            let shift = both.section(corresponding.apex).point-single.section(retained[0].apex).point
            for c in retained {
                let q = single.section(c.apex), p = both.section(c.apex+delta)
                XCTAssertLessThan(distance(q.point+shift,p.point),0.025)
                XCTAssertEqual(single.height(at:q.point,station:c.apex),both.height(at:p.point,station:c.apex+delta),accuracy:0.01)
                XCTAssertEqual(both.width(at:c.apex+delta),single.width,accuracy:0.001)
            }
        }
    }
}
