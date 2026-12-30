import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class AdelaideRentalTests: XCTestCase {
    private let courses: [EventTrack] = [.world(.pooraka),.world(.kartmania),.deck(.driftCity)]

    func testRentalLapsAndGatesInBothDirections() throws {
        for event in courses {
            for reverse in [false,true] where !reverse || event.allowsReverse {
                let site = event.circuit(reverse:reverse,terrain:nil)
                let lap = Lap(site,event.recommended)
                var impacts = 0
                let runs = P1Benchmark(lap).drivenLaps { impacts = $0.impactCount }
                XCTAssertEqual(runs.count,3,site.name)
                XCTAssertEqual(impacts,0,site.name)
                for run in runs {
                    XCTAssertTrue(run.clean && run.stayedOnRoad,site.name)
                    XCTAssertEqual(run.apexTimes.count,site.corners.count,site.name)
                }
                if event == .deck(.driftCity) {
                    XCTAssertNil(lap.pitLane)
                    XCTAssertEqual(site.corners.map { $0.sign > 0 ? "L" : "R" }.joined(),"RRRRLR")
                    let arc = site.corners[4].apex
                    let upper = try XCTUnwrap(site.overpasses.first)
                    XCTAssertLessThan(distance(site.section(arc).point,site.section(upper).point),site.width)
                    XCTAssertEqual(site.height(at:site.section(arc).point,station:arc),0,accuracy:0.01)
                    XCTAssertGreaterThan(site.height(at:site.section(upper).point,station:upper),2.5)
                    continue
                }
                let lane = try XCTUnwrap(lap.pitLane)
                for (p,q) in zip(lane.path,lane.path.dropFirst()) {
                    let s = lane.gridStation(p.point,track:site)
                    XCTAssertNil(lap.edges.hit(from:p.point,to:q.point,before:p.forward,after:q.forward,
                                                 radius:0.68,halfLength:0.9,elevation:site.height(at:p.point,station:s)),site.name)
                }
            }
        }
    }

    func testCatalogueFramesUseTheLowerRoadAndFaceTheOpening() throws {
        for event: EventTrack in [.world(.kartmania),.deck(.driftCity)] {
            for reverse in [false,true] where !reverse || event.allowsReverse {
                let track = event.circuit(reverse:reverse,terrain:nil)
                let frame = try XCTUnwrap(track.rentalEntrance)
                let road = track.section(frame.station)
                XCTAssertEqual(track.height(at:road.point,station:frame.station),0,accuracy:0.01)
                XCTAssertGreaterThan(dot(road.point-V(frame.eye.x,frame.eye.y),road.forward),5)
                if let hall = RentalHall(track) {
                    XCTAssertTrue(hall.doors[1].contains(road.point.y))
                    XCTAssertEqual(road.point.x,hall.front+(reverse ? -4 : 4),accuracy:0.05)
                }
            }
        }
    }

    func testOnboardStripeEndsOnTheLastTravelSample() throws {
        let lap = Lap(Circuit(.driftCity),.electric)
        let last = try XCTUnwrap(lap.track.corners.last)
        XCTAssertEqual(last.end,lap.track.length)
        let split = CornerStudy(lap,last)
        XCTAssertEqual(split.cornerTime,lap.duration-lap.time(at:last.start),accuracy:0.0001)
        XCTAssertGreaterThan(split.cornerDistance,0)
        XCTAssertLessThan(split.cornerDistance,lap.track.length/10)
        for c in lap.track.corners {
            let study = CornerStudy(lap,c)
            XCTAssertGreaterThan(study.cornerTime,0)
            XCTAssertGreaterThan(study.cornerDistance,0)
        }
    }

    func testMixedRouteBankAndPortals() throws {
        let track = Circuit(world:.kartmania)
        let hall = try XCTUnwrap(RentalHall(track))
        let room = HallAcoustics(site:track,hall:hall)
        let lap = Lap(track,.four)
        XCTAssertEqual(track.corners.count,14)
        let q = track.section(track.corners[0].apex)
        let rise = track.height(at:q.across(-3))-track.height(at:q.across(3))
        XCTAssertEqual(rise,0.48,accuracy:0.025)
        XCTAssertEqual(track.height(at:.zero),0)
        let edges = zip(track.road,track.road.dropFirst()+[track.road[0]])
        var openings = 0
        for (a,b) in edges where (a.point.x<hall.front) != (b.point.x<hall.front) {
            openings += 1
            let y = a.point.y
            XCTAssertTrue(hall.doors.contains { $0.contains(y-track.wallOffset) && $0.contains(y+track.wallOffset) })
            XCTAssertFalse(room.screen.blocked(from:ground(a.point,0.85),to:ground(b.point,0.4)))
        }
        XCTAssertEqual(openings,2)
        for p in try XCTUnwrap(lap.pitLane).path where abs(p.point.x-hall.front)<2 {
            XCTAssertLessThan(p.point.y,-track.width/2)
            XCTAssertGreaterThan(p.point.y-2,hall.doors[0].lowerBound)
        }
        XCTAssertTrue(room.screen.blocked(from:P(-11,30,1),to:P(-7,30,1)))
        XCTAssertEqual(room.returns(at:lap.pose(at:0)).enclosure,0)
        XCTAssertEqual(room.returns(at:lap.pose(at:400)).enclosure,1)
        XCTAssertEqual(hall.enclosure(V(hall.front-1,0)),0.5,accuracy:0.0001)
    }

    @MainActor func testDiscoverStartRestartAndReopen() throws {
        for event in courses {
            let session = Session.mainMenu(storage:nil)
            session.circuitLab = !event.admission.released
            session.chooseMode(.race)
            session.filterCircuits(.australia)
            XCTAssertTrue(session.trackSites.contains(event))
            XCTAssertEqual(CircuitFilter.indoor.includes(event),event != .world(.pooraka))
            XCTAssertEqual(CircuitFilter.outdoor.includes(event),event != .deck(.driftCity))
            session.browseSite(event)
            session.eventConditions = TrackConditions(.wet,tyres:.rain,timeOfDay:.morning)
            session.enterGarage()
            XCTAssertEqual(session.selectedVehicle,event.recommended)
            session.startEvent()
            XCTAssertEqual(session.track.name,event.name)
            XCTAssertEqual(session.track.conditions.weather,event == .world(.pooraka) ? .wet : .dry)
            XCTAssertEqual(session.track.conditions.tyres,event == .world(.pooraka) ? .rain : .slick)
            if event == .world(.kartmania) { XCTAssertEqual(session.track.conditions.timeOfDay,.morning) }
            XCTAssertEqual(session.raceEvent?.entrants.count,3)
            session.restartEvent()
            session.leaveEvent()
            if !event.admission.released {
                XCTAssertNil(session.lastKartEvent)
                session.chooseMode(.race)
                session.pickTrack(event)
                session.enterGarage()
                session.startEvent()
                XCTAssertEqual(session.prototypeOnDisplay,event.admission == .prototype)
            } else {
                session.driveAgain()
            }
            XCTAssertEqual(session.track.name,event.name)
            XCTAssertEqual(session.vehicle,event.recommended)
            XCTAssertTrue(session.driving)
            session.leaveEvent()
        }
    }
}
