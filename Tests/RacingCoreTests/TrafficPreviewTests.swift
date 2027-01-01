import simd
import RacingCore
import XCTest
@testable import Apex

final class TrafficPreviewTests: XCTestCase {
    func testHindmarshStrandedKartClearsWithoutHoldingTheQueue() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        for corner in [6,7] {
            let apex = lap.track.corners[corner].apex
            for angle: Float in [.pi,1.57,-1.57,2.5,-2.5] {
                var group = SprintRace.traffic(.busy,lap:lap,difficulty:.pro,release:0)!
                var player = Drive(lap)
                for i in group.entrants.indices {
                    let station = apex-Float(i)*2.45
                    let d = Drive(lab:lap,station:station,offset:0,heading:i == 0 ? angle : 0,speed:0,fourContact:false)
                    group.entrants[i].sync(d)
                    group.entrants[i].distance = station
                }
                for _ in 0..<1440 {
                    group.advance(1/120)
                    group.resolveContacts(with:&player,playerActive:false)
                }
                for car in group.entrants {
                    XCTAssertGreaterThan(car.distance-apex,8,"T\(corner+1) heading \(angle) car \(car.number)")
                }
            }
        }
    }

    func testMarshalWaitsForClearSpaceAndNeverGainsDistance() {
        let lap = Lap(.provingGround(narrow:true),.electric)
        var race = SprintRace(lap,opponents:1)
        let d = Drive(lab:lap,station:40,offset:0,heading:.pi,speed:0)
        race.entrants[0].sync(d)
        race.entrants[0].distance = 40
        let road = lap.track.section(40)
        var traffic = (0...6).map { n -> SprintRace.TrafficKart in
            let other = Drive(lab:lap,station:Float(34-n*5),offset:0,heading:0,speed:0)
            return SprintRace.TrafficKart(number:n+2,pose:other.pose,velocity:.zero)
        }
        let approaching = Drive(lab:lap,station:32,offset:0,heading:0,speed:12)
        traffic.append(.init(number:0,pose:approaching.pose,velocity:approaching.velocity))
        for _ in 0..<600 { race.clearStrandedKart(1/120,field:&traffic) }
        XCTAssertEqual(race.entrants[0].pose.forward,d.pose.forward)
        XCTAssertTrue(race.entrants[0].obstructs(approaching.pose,on:lap.track))
        XCTAssertFalse(race.entrants[0].obstructs(lap.pose(at:43),on:lap.track))
        XCTAssertFalse(race.entrants[0].obstructs(lap.pose(at:110),on:lap.track))
        traffic.removeAll()
        for _ in 0..<60 { race.clearStrandedKart(1/120,field:&traffic) }
        XCTAssertFalse(race.entrants[0].obstructs(approaching.pose,on:lap.track))
        XCTAssertEqual(race.entrants[0].pose.forward,road.forward)
        XCTAssertEqual(race.entrants[0].distance,40)
        XCTAssertEqual(race.entrants[0].gate,1)
        XCTAssertNil(race.entrants[0].finish)
        var waiting = RivalRecovery()
        let queued = Drive(lab:lap,station:35,offset:0,heading:0,speed:0)
        for _ in 0..<1200 { XCTAssertFalse(waiting.needsHelp(queued,distance:35,dt:1/120)) }
    }

    func testPoorakaProClearsLinkedBendsInDryAndWet() {
        for weather in [TrackWeather.dry,.wet] {
            var track = Circuit(world:.pooraka)
            track.conditions = TrackConditions(weather,tyres:weather.recommendedTyres)
            let lap = Lap(track,.four)
            var race = SprintRace(lap,format:.laps(3),difficulty:.pro,seed:78)
            var dummy = Drive(lap)
            var visits = 0
            var inSection = false
            for _ in 0..<24000 {
                let previous = race.entrants[0].dynamics!.impactCount
                race.advance(1/120)
                let driver = race.entrants[0]
                let inside = (225...270).contains(driver.pose.station)
                if inside {
                    if !inSection { visits += 1 }
                    // Inspect wall response before kart-to-kart impulses.
                    XCTAssertEqual(driver.dynamics!.impactCount,previous,"\(weather) at \(driver.pose.station)")
                }
                inSection = inside
                race.resolveContacts(with:&dummy,playerActive:false)
                if race.entrants.allSatisfy({ $0.finish != nil }) { break }
            }
            XCTAssertEqual(visits,3)
            XCTAssertTrue(race.entrants.allSatisfy { $0.finish != nil })
        }
    }

    func testSprintFieldBrakesForTheOpeningCornerOnParallelLanes() {
        for weather in [TrackWeather.dry,.wet] {
            var track = Circuit(world:.nuriootpa)
            track.conditions = TrackConditions(weather,tyres:weather.recommendedTyres)
            let lap = Lap(track,.two)
            for level in RaceDifficulty.allCases {
                for seed in [UInt64(1),78] {
                    var race = SprintRace(lap,format:.laps(1),difficulty:level,seed:seed)
                    var dummy = Drive(lap)
                    for _ in 0..<9600 {
                        race.advance(1/120)
                        race.resolveContacts(with:&dummy,playerActive:false)
                        if race.entrants.allSatisfy({ $0.finish != nil }) { break }
                    }
                    for car in race.entrants {
                        let context = "\(weather) \(level) seed \(seed) kart \(car.number)"
                        XCTAssertNotNil(car.finish,context)
                        XCTAssertEqual(car.dynamics?.impactCount,0,context)
                    }
                }
            }
        }
    }

    func testProFieldNegotiatesLinkedDockBendsWithoutWallStrikes() {
        let lap = Lap(Circuit(.indoor),.electric)
        for seed in [UInt64(1),78] {
            var race = SprintRace(lap,format:.laps(1),difficulty:.pro,seed:seed)
            var dummy = Drive(lap)
            for _ in 0..<5400 {
                race.advance(1/120)
                race.resolveContacts(with:&dummy,playerActive:false)
                if race.entrants.allSatisfy({ $0.finish != nil }) { break }
            }
            for car in race.entrants {
                XCTAssertNotNil(car.finish)
                XCTAssertEqual(car.dynamics?.impactCount,0)
            }
        }
    }
}

extension TrafficPreviewTests {
    func testPassCanCrossOurBumperBeforeTheEndOfThePreview() {
        let lap = Lap(.provingGround(narrow:true),.electric)
        let race = SprintRace(lap)
        let station: Float = 50
        let normal = left(lap.track.section(station).forward)
        func plan(_ closing: Float, separation: Float = 1.9) -> Float {
            var car = race.entrants[0]
            car.gridBox = nil
            car.sync(Drive(lab:lap,station:station,offset:-separation/2,heading:0,speed:6))
            let passer = Drive(lab:lap,station:station+1.48,offset:separation/2,heading:0,speed:9)
            let neighbour = SprintRace.TrafficKart(number:0,pose:passer.pose,velocity:passer.velocity-normal*closing)
            return race.trafficPlan(&car,field:[neighbour],aimStation:station+4,desiredSpeed:12,dt:1/120).speed
        }
        // At 580 ms the passer is 3.22 m ahead. The rapid lane change
        // crosses our nose before then, the late merge leaves enough room.
        XCTAssertLessThan(plan(2.3),6)
        XCTAssertEqual(plan(0),12,accuracy:0.01)
        XCTAssertEqual(plan(-2.3),12,accuracy:0.01)
        XCTAssertEqual(plan(1,separation:2.15),12,accuracy:0.01)
    }

    func testConvergingKartDrawsAResponseWithoutSlowingParallelLanes() {
        let lap = Lap(.provingGround(narrow:true),.two)
        let race = SprintRace(lap)
        let station: Float = 50
        let road = lap.track.section(station)
        func plan(_ toward: Float) -> Float {
            var car = race.entrants[0]
            car.gridBox = nil
            let drive = Drive(lab:lap,station:station,offset:-1.05,heading:0,speed:12)
            car.sync(drive)
            let other = Drive(lab:lap,station:station+0.15,offset:1.05,heading:0,speed:12.5)
            let neighbour = SprintRace.TrafficKart(number:0,pose:other.pose,velocity:other.velocity-left(road.forward)*toward)
            return race.trafficPlan(&car,field:[neighbour],aimStation:station+4,desiredSpeed:14,dt:1/120).speed
        }
        XCTAssertEqual(plan(0),14,accuracy:0.01)
        XCTAssertEqual(plan(-1),14,accuracy:0.01)
        XCTAssertLessThan(plan(1.5),12)
    }

    func testElectricRivalLiftsAndFollowsTravelAfterSideImpact() {
        let lap = Lap(.provingGround(narrow:true),.electric)
        for sign: Float in [-1,1] {
            var drive = Drive(lab:lap,station:40,offset:0,heading:0,speed:10)
            drive.carContact(displacement:.zero,impulse:left(drive.pose.forward)*sign*3,closing:3)
            XCTAssertGreaterThan(abs(drive.sideslip),0.22)
            var car = SprintRace(lap).entrants[0]
            car.sync(drive)
            car.driveToward(lap.track.section(43).point,speed:13,dt:1/120)
            XCTAssertLessThan(car.pose.input.gas,0.01)
            XCTAssertLessThan(car.pose.input.steering*sign,0)
            for _ in 0..<240 {
                car.driveToward(lap.track.section(car.pose.station+3.2).point,speed:10,dt:1/120)
            }
            XCTAssertLessThan(abs(car.dynamics!.sideslip),0.03)
            XCTAssertGreaterThan(car.speed,8)
            XCTAssertEqual(car.dynamics!.impactCount,drive.impactCount)
        }
    }

    func testSprintDriverCatchesRearSlideOnAContestedBrakingLine() {
        let lap = Lap(.provingGround(narrow:true),.two)
        for sign: Float in [-1,1] {
            for ticks in [30,32,34,36] {
                var drive = Drive(lab:lap,station:40,offset:0,heading:0,speed:24)
                for _ in 0..<ticks {
                    drive.advance(1/120,Controls(steering:sign*0.26,brake:0.98),digital:false)
                }
                XCTAssertGreaterThan(drive.rearCorneringDemand,1.5)
                XCTAssertLessThan(drive.sideslip*drive.yawRate,0)
                var car = SprintRace(lap).entrants[0]
                car.sync(drive)
                var peak: Float = 0, excursion: Float = 0
                for _ in 0..<120 {
                    let target = lap.track.section(car.pose.station+6).across(-1.7*sign)
                    car.driveToward(target,speed:16,dt:1/120)
                    let axis = lap.track.section(car.pose.station)
                    peak = max(peak,abs(car.dynamics!.sideslip))
                    excursion = max(excursion,distance(car.pose.point,axis.point))
                }
                XCTAssertLessThan(peak,0.13)
                XCTAssertLessThan(excursion,2.4)
                XCTAssertLessThan(abs(car.dynamics!.sideslip),0.01)
                XCTAssertLessThan(abs(car.dynamics!.yawRate),0.10)
                XCTAssertGreaterThan(car.speed,14)
            }
        }
    }

    func testRivalFacingAwayLiftsInsteadOfAcceleratingIntoRunoff() {
        let lap = Lap(.provingGround(narrow:true),.two)
        var car = SprintRace(lap).entrants[0]
        car.sync(Drive(lab:lap,station:40,offset:0,heading:2.6,speed:7))
        let target = lap.track.section(44).point
        for _ in 0..<15 { car.driveToward(target,speed:15,dt:1/120) }
        XCTAssertLessThan(car.speed,7)
        XCTAssertLessThan(car.pose.input.gas,0.01)
        XCTAssertGreaterThan(car.pose.input.brake,0.05)
    }
}

extension TrafficPreviewTests {
    func testRecoveryChecksBehindThenUsesPlayerReverseSequence() {
        let lap = Lap(.provingGround(narrow:true),.two)
        var d = Drive(lab:lap,station:40,offset:0,heading:2.7,speed:0,fourContact:false)
        var recovery = RivalRecovery()
        let target = lap.track.section(44).point
        var blocked = d.pose
        blocked.point -= d.pose.forward*1.9
        let neighbour = SprintRace.TrafficKart(number:0,pose:blocked,velocity:.zero)
        for _ in 0..<90 {
            d.carContact(displacement:.zero,impulse:.zero,closing:0)
            let command = recovery.command(d,aim:target,number:1,field:[neighbour],dt:1/120)
            d.advance(1/120,command ?? Controls(),digital:false)
            XCTAssertFalse(d.inReverse)
        }
        let origin = d.pose.point
        var reversed = false
        for _ in 0..<600 {
            guard let command = recovery.command(d,aim:target,number:1,field:[],dt:1/120) else { break }
            let prior = d.pose.point
            d.advance(1/120,command,digital:false)
            XCTAssertLessThan(simd_distance(prior,d.pose.point),0.035)
            reversed = reversed || d.inReverse
        }
        XCTAssertTrue(reversed)
        XCTAssertFalse(d.inReverse)
        XCTAssertGreaterThan(simd_distance(origin,d.pose.point),0.6)
        XCTAssertLessThan(simd_distance(origin,d.pose.point),3.0)
    }
}

extension TrafficPreviewTests {
    func testRejoiningDriverLiftsForTheRequiredArcButKeepsStraightLinePace() {
        for vehicle in [Vehicle.electric, .two] {
            let lap = Lap(.provingGround(narrow:true),vehicle)
            let race = SprintRace(lap)
            let station: Float = 50
            let road = lap.track.section(station)
            let guide = dot(lap.pose(at:station).point-road.point,left(road.forward))
            func plan(_ error: Float) -> Float {
                var car = race.entrants[0]
                car.gridBox = nil
                car.trafficLane = 0
                car.sync(Drive(lab:lap,station:station,offset:guide+error,heading:0,speed:12))
                return race.trafficPlan(&car,field:[],aimStation:station+3.6,desiredSpeed:15,dt:1/120).speed
            }
            XCTAssertEqual(plan(0),15,accuracy:0.01)
            for side: Float in [-1,1] {
                let catchSpeed = plan(3*side)
                XCTAssertLessThan(catchSpeed,12)
                XCTAssertGreaterThan(catchSpeed,11)
                XCTAssertGreaterThan(plan(2.2*side),catchSpeed)
                XCTAssertLessThan(plan(2.2*side),plan(0))
            }
        }
    }
}

extension TrafficPreviewTests {
    func testClosingDriverLeavesRoomForARecoveringSlideButCanStillPassCleanly() {
        let lap = Lap(.provingGround(narrow:true),.two)
        let race = SprintRace(lap)
        let axis = lap.track.section(50).forward
        func speed(_ yaw: Float, _ sign: Float) -> Float {
            var car = race.entrants[0]
            car.gridBox = nil
            car.sync(Drive(lab:lap,station:50,offset:-1.22*sign,heading:0,speed:15))
            // Hold the passing lane. The proving ground guide itself
            // diverges from the centreline as it sets up for the turn.
            let road = lap.track.section(58)
            car.trafficLane = -1.22*sign-dot(lap.pose(at:58).point-road.point,left(road.forward))
            let other = Drive(lab:lap,station:58,offset:1.22*sign,heading:yaw*sign,speed:8)
            let neighbour = SprintRace.TrafficKart(number:0,pose:other.pose,velocity:axis*8)
            return race.trafficPlan(&car,field:[neighbour],aimStation:55,desiredSpeed:16,dt:1/120).speed
        }
        for side: Float in [-1,1] {
            let clean = speed(0,side)
            XCTAssertGreaterThan(clean,15)
            XCTAssertEqual(speed(0.08,side),clean,accuracy:0.01)
            XCTAssertLessThan(speed(0.36,side),12)
        }
    }
}

extension TrafficPreviewTests {
    func testClosingOnABrakingLeaderWhileTheLanesConverge() {
        let lap = Lap(.provingGround(narrow:false),.two)
        let race = SprintRace(lap)
        func requested(_ deceleration: Float, separating: Bool = false) -> Float {
            var car = race.entrants[0]
            car.gridBox = nil
            car.sync(Drive(lab:lap,station:50,offset:-1,heading:0,speed:17))
            let other = Drive(lab:lap,station:55.6,offset:0.6,heading:0,speed:13)
            let cross = left(lap.track.section(55.6).forward)*(separating ? 1.5 : -1.5)
            let leader = SprintRace.TrafficKart(number:3,pose:other.pose,velocity:other.velocity+cross,
                                               deceleration:deceleration)
            return race.trafficPlan(&car,field:[leader],aimStation:55,desiredSpeed:19,dt:1/120).speed
        }
        XCTAssertLessThan(requested(4),requested(0))
        XCTAssertEqual(requested(4,separating:true),requested(0,separating:true))
    }
}

extension TrafficPreviewTests {
    func testElectricGridAnticipatesAnOvertakeBeforeTheNosesAreLevel() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let race = SprintRace(lap)
        for side: Float in [-1,1] {
            func response(_ lateral: Float, _ speed: Float) -> Float {
                var entry = race.entrants[0]
                entry.gridBox = nil
                entry.sync(Drive(lab:lap,station:1,offset:side*1.32,heading:0,speed:8))
                let other = Drive(lab:lap,station:0.6,offset:-side*1.32,heading:0,speed:speed)
                let motion = other.velocity+left(other.pose.forward)*side*lateral
                let neighbour = SprintRace.TrafficKart(number:0,pose:other.pose,velocity:motion)
                return race.trafficPlan(&entry,field:[neighbour],aimStation:3.6,desiredSpeed:12,dt:1/120).speed
            }
            // The pass crosses the safety buffer after 733 ms. It starts
            // behind, moves ahead and still has overlapping bodywork.
            XCTAssertLessThan(response(1.2,9),8)
            XCTAssertGreaterThan(response(0,9),8)
            XCTAssertGreaterThan(response(-1.2,9),8)
            XCTAssertGreaterThan(response(1.2,7),8)
            XCTAssertGreaterThan(response(1.2,13),8)
        }
    }

    func testQueueBehindSkewedKartCannotLatchItInReverseWait() {
        let lap = Lap(.provingGround(narrow:true),.electric)
        var d = Drive(lab:lap,station:40,offset:0,heading:0.8,speed:0)
        let road = lap.track.section(40)
        let aim = d.pose.point+road.forward*2-left(road.forward)*3
        var recovery = RivalRecovery()
        var behind = d.pose, ahead = d.pose
        behind.point -= road.forward*2.25
        ahead.point += road.forward*3
        let follower = SprintRace.TrafficKart(number:2,pose:behind,velocity:.zero)
        let queue = SprintRace.TrafficKart(number:3,pose:ahead,velocity:.zero)
        for i in 0..<150 {
            if i < 60 { d.carContact(displacement:.zero,impulse:.zero,closing:0) }
            let input = recovery.command(d,aim:aim,number:1,field:[follower,queue],dt:1/120)
            if i > 60 { XCTAssertNotNil(input) }
            d.advance(1/120,input ?? Controls(),digital:false)
            XCTAssertFalse(d.inReverse)
        }
        // Resume normal pursuit when the front clears, keeping the
        // stationary kart behind us protected throughout.
        XCTAssertNil(recovery.command(d,aim:aim,number:1,field:[follower],dt:1/120))
    }
}

extension TrafficPreviewTests {
    func testExchangedLanesAfterADeflectionReplaceTheStalePassSide() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let race = SprintRace(lap)
        for side: Float in [-1,1] {
            var entry = race.entrants[0]
            entry.gridBox = nil
            entry.alongsideSides = [0:-side]
            entry.alongsideLane = -side*1.3
            func observe(_ offset: Float) {
                entry.sync(Drive(lab:lap,station:1,offset:side*offset,heading:0,speed:6))
                let other = Drive(lab:lap,station:1,offset:-side*offset,heading:0,speed:6)
                let neighbour = SprintRace.TrafficKart(number:0,pose:other.pose,velocity:other.velocity)
                _ = race.trafficPlan(&entry,field:[neighbour],aimStation:3.6,desiredSpeed:8,dt:1/120)
            }
            // Ignore noise near the centre of a pass, then accept a full
            // lane exchange. A fixed side would steer back into the passer.
            observe(0.08)
            XCTAssertEqual(entry.alongsideSides[0],-side)
            observe(1.2)
            XCTAssertEqual(entry.alongsideSides[0],side)
            XCTAssertGreaterThan(side*(entry.alongsideLane ?? 0),1)
        }
    }
}

extension TrafficPreviewTests {
    func testElectricReservationCanUnwindOnlyAfterThePassIsClear() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let race = SprintRace(lap)
        let road = lap.track.section(273)
        for side: Float in [-1,1] {
            func target(gap: Float, followerSpeed: Float, heading: Float) -> Float {
                var entry = race.entrants[0]
                entry.gridBox = nil
                entry.sync(Drive(lab:lap,station:273,offset:0,heading:side*heading,speed:9.5))
                entry.alongsideSides = [0:side]
                entry.alongsideLane = side*0.1
                let other = Drive(lab:lap,station:273+gap,offset:-side*0.9,heading:0,speed:followerSpeed)
                let velocity = other.velocity+left(road.forward)*side*2.5
                let kart = SprintRace.TrafficKart(number:0,pose:other.pose,velocity:velocity)
                let plan = race.trafficPlan(&entry,field:[kart],aimStation:276,desiredSpeed:12,dt:1/120)
                XCTAssertEqual(entry.alongsideSides[0],side)
                return side*dot(plan.aim-road.point,left(road.forward))
            }
            let parallel = target(gap:-2.6,followerSpeed:8,heading:0)
            let clear = target(gap:-2.6,followerSpeed:8,heading:0.32)
            XCTAssertGreaterThan(clear,0)
            XCTAssertLessThan(clear,parallel-0.4)
            XCTAssertEqual(target(gap:-1.8,followerSpeed:8,heading:0.32),parallel,accuracy:0.01)
            XCTAssertEqual(target(gap:-2.6,followerSpeed:12,heading:0.32),parallel,accuracy:0.01)
        }
    }
}

extension TrafficPreviewTests {
    func testPoorakaFollowingDoesNotReserveASecondLaneOnTheSameGuide() {
        var track = Circuit(world:.pooraka)
        track.conditions = TrackConditions(.wet,tyres:.rain)
        let lap = Lap(track,.four)
        let race = SprintRace(lap,format:.laps(1),difficulty:.pro,seed:1)
        var candidates = 0
        for s in stride(from:Float(0),to:track.length-4,by:0.25) {
            var car = race.entrants[0]
            car.dynamics = nil
            car.pose = lap.pose(at:s)
            car.pose.point = lap.linePoint(at:s)
            car.pose.forward = track.section(s).forward
            car.speed = 6
            let t = s+3
            let section = track.section(t)
            var ahead = lap.pose(at:t)
            ahead.point = lap.linePoint(at:t)
            let lane = dot(car.pose.point-track.section(s).point,left(car.pose.forward))
            let otherLane = dot(ahead.point-section.point,left(section.forward))
            guard abs(lane-otherLane) >= lap.vehicle.clearance else { continue }
            let bend = atan2(dot(left(car.pose.forward),section.forward),dot(car.pose.forward,section.forward))
            guard (lane+otherLane)*bend/2 < 0.8 else { continue }
            candidates += 1
            let other = SprintRace.TrafficKart(number:0,pose:ahead,velocity:section.forward*4)
            _ = race.trafficPlan(&car,field:[other],aimStation:t,desiredSpeed:8,dt:1/120)
            XCTAssertNil(car.alongsideSides[0])
        }
        XCTAssertGreaterThan(candidates,0)
    }
}
