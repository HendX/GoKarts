import XCTest
import simd
@testable import RacingCore

final class PitLaneTests: XCTestCase {
    func testCanDriveThroughBothGatesInEitherCircuitDirection() throws {
        for reversed in [false,true] {
            let layout = Circuit(.hindmarsh)
            let lap = Lap(reversed ? layout.reversed() : layout,.electric)
            let pit = try XCTUnwrap(lap.pitLane)
            var route = pit.path.map(\.point)
            if reversed { route.reverse() }
            // Start on the actual approach. Spawning at the pit mouth
            // would miss a detached entrance or a rail across the fork.
            let apex = try XCTUnwrap(layout.corners.last).apex
            let fork = layout.section(apex).point
            let merge = V(HindmarshPitLane.exitX,-0.8)
            let entry = reversed ? merge : fork, exit = reversed ? fork : merge
            route.append(exit)
            var pose = lap.pose(at:reversed ? -merge.x : apex)
            pose.point = entry
            pose.forward = V(0,-1)
            var car = Drive(lap,start:pose,speed:3)
            var waypoint = 0, limited = false, maxPitSpeed: Float = 0
            for _ in 0..<4800 {
                let delta = route[waypoint]-car.pose.point
                if length(delta) < 1.6 && waypoint < route.count-1 { waypoint += 1 }
                let look = route[waypoint]-car.pose.point
                let steer = -atan(2*lap.vehicle.wheelbase*dot(look,left(car.pose.forward))/max(0.1,length_squared(look)))/0.46
                car.advance(1/120,Controls(steering:steer,gas:car.pose.point.y < -6 ? 1 : 0.15),digital:false)
                if car.inPitLane && car.pose.point.y < -6 {
                    maxPitSpeed = max(maxPitSpeed,car.pose.speed)
                    limited = true
                }
                if waypoint == route.count-1 && car.pose.point.y >= exit.y-0.15 { break }
            }
            XCTAssertTrue(limited)
            XCTAssertEqual(maxPitSpeed,Float(HindmarshPitLane.speedLimitKmh)/3.6,accuracy:0.06)
            XCTAssertLessThan(distance(car.pose.point,exit),0.9,"Rejoin: \(car.pose.point)")
            XCTAssertFalse(car.inPitLane)
            XCTAssertFalse(car.wrongWay)
            XCTAssertFalse(car.touchedWall)
            XCTAssertEqual(car.laps,0)
            XCTAssertEqual(car.distanceRun,layout.length-apex+merge.x,accuracy:0.6)
            XCTAssertFalse(car.contactSectors.isEmpty)
            XCTAssertGreaterThan(car.elapsed,10)
        }
    }

    func testEveryPitRailMeetsARetainedFace() throws {
        let site = Circuit(.hindmarsh)
        for track in [site,site.reversed()] {
            let pit = try XCTUnwrap(Lap(track,.electric).pitLane)
            var wall = Set<V>()
            let side: Float = track.isReversed ? 1 : -1
            for i in track.road.indices {
                let a = track.barrierPoint(index:i,side:side)
                let b = track.barrierPoint(index:i+1,side:side)
                if !pit.opensFace(a,b,track:track,station:track.station(i)) {
                    wall.insert(a)
                    wall.insert(b)
                }
            }
            let joins = try pit.rails.flatMap { [try XCTUnwrap($0.first),try XCTUnwrap($0.last)] }
            XCTAssertEqual(Set(joins).count,4)
            XCTAssertTrue(Set(joins).isSubset(of:wall))
        }
    }

    func testMonartoLimitsFollowTheCabinInBothDirections() throws {
        for reversed in [false,true] {
            let track = Circuit(kartLayout:.monartoA,anticlockwise:reversed)
            let lap = Lap(track,.two), pit = try XCTUnwrap(lap.pitLane)
            let lane = pit.path.filter { pit.contains($0.point) }
            let cabin = try XCTUnwrap(track.siteFrame).point(V(283,545))
            let besideCabin = try XCTUnwrap(lane.min { distance_squared($0.point,cabin) < distance_squared($1.point,cabin) })
            XCTAssertEqual(pit.speedZone(at:besideCabin.point),.grid)
            XCTAssertEqual(lane.first.map { pit.speedZone(at:$0.point) },.access)
            XCTAssertEqual(lane.last.map { pit.speedZone(at:$0.point) },.access)
            var runs = [PitSpeedZone]()
            for section in lane {
                let zone = pit.speedZone(at:section.point)
                if zone != runs.last { runs.append(zone) }
            }
            XCTAssertEqual(runs,[.access,.grid,.access])
            for zone in [PitSpeedZone.access,.grid] {
                let sections = lane.filter { pit.speedZone(at:$0.point) == zone }
                let section = zone == .access ? sections[sections.count/4] : besideCabin
                var pose = lap.pose(at:pit.gridStation(section.point,track:track))
                pose.point = section.point
                pose.forward = section.forward
                var car = Drive(lap,start:pose,speed:30/3.6)
                car.advance(1/60,Controls(gas:1),digital:false)
                XCTAssertEqual(car.pitSpeedZone,zone)
                XCTAssertGreaterThan(car.pose.speed*3.6,29)
                for _ in 0..<120 {
                    car.advance(1/60,Controls(gas:1),digital:false)
                }
                XCTAssertEqual(car.pitSpeedZone,zone)
                XCTAssertEqual(car.pose.speed*3.6,Float(zone.limitKmh),accuracy:0.2)
                XCTAssertEqual(car.impactCount,0)
            }
        }
    }

    func testIslandAndMainWallBetweenOpeningsRetainContactFaces() throws {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let edges = lap.edges
        let entry = HindmarshPitLane.entryX, island = HindmarshPitLane.islandX
        let bend = lap.track.section(lap.track.corners.last!.apex)
        XCTAssertEqual(bend.point.x,entry,accuracy:0.05)
        XCTAssertNil(edges.hit(from:bend.point,to:V(entry,-5),before:bend.forward,after:bend.forward,radius:0.7,halfLength:1.02))
        for x: Float in [HindmarshPitLane.entryX,HindmarshPitLane.exitX] {
            XCTAssertNil(edges.hit(from:V(x,-2),to:V(x,-3.5),before:V(0,-1),after:V(0,-1),radius:0.7,halfLength:1.02))
        }
        XCTAssertNotNil(edges.hit(from:V(island,-1.5),to:V(island,-3),before:V(0,-1),after:V(0,-1),radius:0.7,halfLength:1.02))
        XCTAssertNotNil(edges.hit(from:V(entry,-11),to:V(entry+2.3,-11),before:V(1,0),after:V(1,0),radius:0.7,halfLength:1.02))
        XCTAssertNotNil(Lap(Circuit(.outdoor),.four).pitLane)
    }
}
