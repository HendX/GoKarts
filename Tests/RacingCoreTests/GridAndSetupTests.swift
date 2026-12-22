import XCTest
import CoreHaptics
import GameController
import simd
@testable import Apex
@testable import RacingCore

final class GridAndSetupTests: XCTestCase {
    func testFlyingStartReleasesBeforeBeamAndFirstCrossingDoesNotScoreALap() {
        let session = Session.mainMenu(storage:nil)
        session.chooseMode(.trial)
        session.pickTrack(.kart(.hindmarsh))
        session.enterGarage()
        session.startEvent()
        let track = session.track
        let start = session.drive.pose.point
        XCTAssertEqual(session.runInLights,3)
        session.advanceDrive(1,Controls(steering:1,brake:1),digital:false)
        XCTAssertEqual(session.runInLights,2)
        XCTAssertGreaterThan(distance(session.drive.pose.point,start),3)
        XCTAssertEqual(session.drive.elapsed,0)
        session.advanceDrive(1,Controls(steering:1,brake:1),digital:false)
        XCTAssertEqual(session.runInLights,1)
        session.advanceDrive(1,Controls(steering:1,brake:1),digital:false)
        XCTAssertEqual(session.runInLights,0)
        XCTAssertEqual(session.runInRemaining,0,accuracy:0.001)
        let station = session.drive.pose.station
        XCTAssertTrue(session.drive.awaitingTimingLine)
        XCTAssertGreaterThan(track.length-station,3)
        XCTAssertLessThan(abs(track.delta(station,track.corners.last!.end)),0.15)
        XCTAssertGreaterThan(track.length-station,30)
        XCTAssertGreaterThan(dot(session.drive.pose.forward,track.section(station).forward),0.95)
        XCTAssertLessThan(session.drive.pose.speed,track.speedLimit(session.vehicle)*0.6)
        XCTAssertLessThan(session.drive.pose.input.gas,0.6)
        XCTAssertEqual(session.drive.pose.input.brake,0,accuracy:0.01)
        for _ in 0..<360 where session.drive.awaitingTimingLine {
            session.advanceDrive(1/120,Controls(gas:1),digital:false)
        }
        XCTAssertNil(session.runInLights)
        XCTAssertFalse(session.drive.awaitingTimingLine)
        XCTAssertEqual(session.drive.laps,0)
        XCTAssertLessThan(session.drive.elapsed,0.02)
        XCTAssertTrue(session.trial.records.fastest.isEmpty)
        session.restartEvent()
        XCTAssertGreaterThan(session.runInRemaining,2.9)
    }

    func testSprintSetupChangesGearingMassAndBrakeTorque() {
        let track = Circuit(kartLayout:.monartoA)
        var short = track
        short.kartSetup.rearTeethChange = 5
        XCTAssertEqual(short.sprintRearTeeth,84)
        XCTAssertLessThan(short.speedLimit(.two),track.speedLimit(.two))
        XCTAssertGreaterThan(short.power(.two,at:2),track.power(.two,at:2))
        XCTAssertGreaterThan(short.kartRPM(.two,speed:18,throttle:1)!,track.kartRPM(.two,speed:18,throttle:1)!)
        var heavy = track
        heavy.kartSetup.driverKg = 95
        heavy.kartSetup.ballastKg = 10
        heavy.kartSetup.fuelLitres = 8
        let lap = Lap(heavy,.two)
        let car = Drive(lap)
        XCTAssertEqual(car.loadedMass,165+30+2.96,accuracy:0.01)
        XCTAssertLessThan(heavy.power(.two,at:8),track.power(.two,at:8))
        XCTAssertLessThan(heavy.loadGrip(.two),track.loadGrip(.two))
        var soft = track
        soft.kartSetup.brakePercent = 60
        func stoppingSpeed(_ current: Circuit) -> Float {
            let reference = Lap(current,.two)
            var driver = Drive(rolling:reference,at:6)
            driver.advance(0.2,Controls(brake:0.62),digital:false)
            return driver.pose.speed
        }
        XCTAssertGreaterThan(stoppingSpeed(soft),stoppingSpeed(track))
        var electric = track
        electric.kartSetup.fuelLitres = 1
        electric.kartSetup.rearTeethChange = -6
        XCTAssertEqual(electric.power(.electric,at:10),track.power(.electric,at:10))
    }

    func testNativeMotorBlocksDistinguishMonartoRunoffFromPavement() {
        let lap = Lap(Circuit(kartLayout:.monartoA),.electric)
        func energy(_ offset: Float,_ side: GCHapticsLocality,_ strength: RumbleStrength = .normal) -> Double {
            let station: Float = 12, q = lap.track.section(station)
            var pose = lap.pose(at:station)
            pose.point = q.across(offset); pose.forward = q.forward
            var drive = Drive(lap,start:pose,speed:10)
            drive.advance(0.22,Controls(),digital:false)
            let grip = DrivingRumble(drive).grip(side)
            let events = RoadHapticBlock.events(grip,strength:strength,speed:drive.pose.speed,travel:drive.motion.wheelTravel,time:0)
            return events.reduce(0) { energy,event in
                energy+event.duration*Double(event.eventParameters.first(where: { $0.parameterID == .hapticIntensity })?.value ?? 0)
            } / RoadHapticBlock.duration
        }
        let paved = energy(0,.leftHandle)
        XCTAssertGreaterThan(paved,0.10)
        XCTAssertLessThan(paved,0.33)
        XCTAssertGreaterThan(energy(6,.leftHandle),paved*2.5)
        XCTAssertGreaterThan(energy(3.7,.leftHandle),energy(3.7,.rightHandle)+0.10)
        XCTAssertGreaterThan(energy(0,.leftHandle,.strong),paved)
        XCTAssertEqual(energy(6,.leftHandle,.off),0)
    }

    func testMappedPitPathHasOpenGatesAndPavedDriveableCentre() throws {
        for track in [Circuit(kartLayout:.monartoA),Circuit(kartLayout:.monartoB,anticlockwise:true),
                      Circuit(kartLayout:.bendGP),Circuit(world:.nuriootpa),Circuit(world:.nuriootpa).reversed()] {
            let lap = Lap(track,.two), pit = try XCTUnwrap(lap.pitLane)
            let middle = pit.path[pit.path.count/2].point
            XCTAssertTrue(pit.contains(middle),track.name)
            XCTAssertTrue(lap.edges.onPavement(middle))
            for (a,b) in zip(pit.path,pit.path.dropFirst()) {
                let heading = normalize(b.point-a.point)
                XCTAssertNil(lap.edges.hit(from:a.point,to:b.point,before:heading,after:heading,radius:0.68,halfLength:0.9),track.name)
            }
        }
    }

    func testMonartoPitCentrelineMatchesAerialCrossSections() throws {
        let track = Circuit(kartLayout:.monartoA)
        let pit = try XCTUnwrap(Lap(track,.two).pitLane), frame = try XCTUnwrap(track.siteFrame)
        // Midpoints between the visible pavement edges, sampled at image rows
        // distinct from the Bézier anchors in the registered 2330 × 2674 aerial.
        let checkpoints = [V(355,370),V(332,400),V(306,450),V(296,500),V(318,620),
                           V(349,710),V(358,790),V(411,1800),V(439,1830)]
        var squaredError: Float = 0
        for pixel in checkpoints {
            let p = frame.point(V(280,513)+V(pixel.y-1108,548-pixel.x)*0.25)
            let gap = try XCTUnwrap(zip(pit.path,pit.path.dropFirst()).map { a,b -> Float in
                let d = b.point-a.point
                return distance(p,a.point+d*clamp(dot(p-a.point,d)/length_squared(d)))
            }.min())
            XCTAssertLessThan(gap,1)
            squaredError += gap*gap
        }
        XCTAssertLessThan(sqrt(squaredError/Float(checkpoints.count)),0.65)
        XCTAssertGreaterThan(dot(track.section(0).forward,frame.mapUp),0.99)
    }

    func testMonartoPitsCanBeDrivenInBothDirectionsOnEveryLayout() throws {
        for layout in [KartLayout.monartoA,.monartoB,.monartoC,.monartoD] {
            for reverse in [false,true] {
                let track = Circuit(kartLayout:layout,anticlockwise:reverse)
                let lap = Lap(track,.two), pit = try XCTUnwrap(lap.pitLane)
                let path = pit.path, middle = path[path.count/2].point
                let straight = track.section(pit.gridStation(middle,track:track))
                XCTAssertGreaterThan(distance(middle,straight.point),12,track.name)
                XCTAssertLessThan(distance(middle,straight.point),32,track.name)
                driveThroughPit(lap,pit,path:path,minimumTime:40)
            }
        }
    }

    func testPortElliotShedLaneAndMainStraightInBothDirections() throws {
        let item = EventTrack.world(.portElliot)
        XCTAssertTrue(EventTrack.sites.contains(item))
        XCTAssertEqual(item.recommended,.four)
        for reverse in [false,true] {
            let track = item.circuit(reverse:reverse,terrain:nil)
            let site = try XCTUnwrap(track.siteFrame)
            let lap = Lap(track,.four), pit = try XCTUnwrap(lap.pitLane)
            let path = reverse ? Array(pit.path.reversed()) : pit.path
            let staging = site.point(V(522,1220))
            XCTAssertTrue(pit.contains(staging))
            XCTAssertTrue(lap.edges.onPavement(staging))
            let fleet = PortElliot.stagedKarts(in:pit,site:site)
            XCTAssertEqual(fleet.count,6)
            for kart in fleet {
                XCTAssertTrue(pit.contains(kart.point))
                let approach = kart.point-kart.forward*2
                XCTAssertNotNil(lap.edges.hit(from:approach,to:kart.point,before:kart.forward,
                                              after:kart.forward,radius:0.65,halfLength:0.9))
            }
            XCTAssertFalse(pit.contains(site.point(V(467,1210)))) // inside the shed
            let onTrack = track.section(pit.gridStation(staging,track:track))
            XCTAssertGreaterThan(dot(onTrack.forward,site.mapUp)*(reverse ? -1 : 1),0.96)
            XCTAssertFalse(pit.contains(onTrack.point))
            XCTAssertNil(TrackTimingScreen(track:track))
            driveThroughPit(lap,pit,path:path,minimumTime:8)
        }
    }

    private func driveThroughPit(_ lap: Lap,_ pit: CircuitPitLane,path: [Section],minimumTime: Float) {
        let track = lap.track
        var pose = lap.pose(at:pit.gridStation(path[0].point,track:track))
        pose.point = path[0].point
        pose.forward = normalize(path[1].point-path[0].point)
        var drive = Drive(lap,start:pose,speed:3)
        var index = 0, timeInLane: Float = 0
        for _ in 0..<6000 {
            while index+1 < path.count && distance_squared(drive.pose.point,path[index+1].point) <= distance_squared(drive.pose.point,path[index].point) { index += 1 }
            if index == path.count-1 { break }
            var target = index+1
            while target+1 < path.count && distance(path[target].point,path[index].point) < 3.5 { target += 1 }
            let aim = path[target].point-drive.pose.point
            let curvature = 2*dot(aim,left(drive.pose.forward))/max(0.1,length_squared(aim))
            let steer = -atan(curvature*lap.vehicle.wheelbase)/0.46
            let gas = clamp((3.2-drive.pose.speed)*0.7+0.12)
            let brake = clamp((drive.pose.speed-3.3)*0.45)
            drive.advance(1/60,Controls(steering:steer,gas:gas,brake:brake),digital:false)
            if drive.inPitLane { timeInLane += 1/60 }
        }
        XCTAssertGreaterThan(timeInLane,minimumTime,track.name)
        XCTAssertEqual(index,path.count-1,track.name)
        XCTAssertFalse(drive.inPitLane,track.name)
        XCTAssertEqual(drive.impactCount,0,track.name)
    }

    func testRobinsonParkClubDimensionsAndDirection() {
        let item = EventTrack.world(.nuriootpa)
        XCTAssertTrue(EventTrack.all.contains(item))
        let track = item.circuit(reverse:false,terrain:nil)
        XCTAssertEqual(track.length,502,accuracy:0.1)
        XCTAssertEqual(track.width(at:0),8,accuracy:0.01)
        XCTAssertEqual(track.width(at:track.corners[0].apex),7,accuracy:0.01)
        let signedArea = track.road.indices.reduce(Float(0)) { area,i in
            let a = track.road[i].point, b = track.road[track.index(i+1)].point
            return area+a.x*b.y-b.x*a.y
        }
        XCTAssertGreaterThan(signedArea,0)
        XCTAssertEqual(track.corners.count,7)
        XCTAssertEqual(item.recommended,.two)
    }
}
