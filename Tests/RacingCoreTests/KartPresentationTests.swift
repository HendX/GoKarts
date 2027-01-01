import XCTest
import simd
@testable import Apex
@testable import RacingCore

final class KartPresentationTests: XCTestCase {
    func testCornerSupportAndBrakingThroughReversals() {
        var m = Motion()
        var maxError: Float = 0, maxStep: Float = 0, excursion: Float = 0
        for rim in KartRim.allCases {
            for side: Float in [-1,1] {
                m = Motion()
                var previous: KartArm?
                for i in 0..<600 {
                    let steer = i < 480 ? sin(Float(i)*Float.pi/120) : 0
                    m.lateral = -steer*10
                    m.braking = (110..<156).contains(i%240) && i < 480 ? 9 : 0
                    m.followDriverLoads(1/120,moving:1)
                    let driver = Driver(m,.electric,.neutral,steering:steer)
                    let wheel = KartSteeringPose(angle:driver.handwheel,rim:rim)
                    let arm = driver.kartArm(side,wheel:wheel)
                    let rest = Driver(Motion(),.electric,.neutral,steering:steer).kartArm(side,wheel:wheel)
                    excursion = max(excursion,distance(arm.elbow,rest.elbow))
                    maxError = max(maxError,distance(arm.grip,wheel.grip(side)),
                                   abs(distance(arm.elbow,arm.shoulder)-0.277),
                                   abs(distance(arm.elbow,arm.wrist)-0.262))
                    if let previous { maxStep = max(maxStep,distance(arm.elbow,previous.elbow)) }
                    previous = arm
                }
                XCTAssertEqual(m.cornerSupport,0,accuracy:0.001)
                XCTAssertEqual(m.brakeSupport,0,accuracy:0.001)
            }
        }
        print("Cockpit reversal · peak elbow displacement",excursion,"step",maxStep,"error",maxError)
        XCTAssertGreaterThan(excursion,0.01)
        XCTAssertLessThan(maxError,0.00001)
        XCTAssertLessThan(maxStep,0.015)
    }

    func testMirrorWrapAndHelmetCuts() {
        for style in KartWrap.allCases.suffix(4) {
            let art = KartVinyl(style:style).artwork(ClubColour.blue.paint)
            XCTAssertEqual(art.ends.sorted(),art.ends)
            XCTAssertEqual(art.inks.count,art.ends.count+1)
            for i in 0...60 {
                let x = Float(i)*0.01
                XCTAssertEqual(art.sample(P(x,0.7,0.2)),art.sample(P(-x,0.7,0.2)))
            }
        }
        for style in HelmetGraphic.allCases.suffix(4) {
            let sweep = style.sweep(primary:ClubColour.blue.paint,paint:ClubColour.gold.paint)!
            XCTAssertEqual(sweep.cuts.sorted(),sweep.cuts)
            XCTAssertEqual(sweep.inks.count,sweep.cuts.count+1)
        }
    }

    func testMapGatePositionsMatchDrivingDirectionAndFitBothWindows() {
        let forward = Circuit(kartLayout:.monartoA)
        let auscarts = Circuit(.auscarts)
        for track in [auscarts,auscarts.reversed(),forward,forward.reversed(),Circuit(.hindmarsh)] {
            let plan = CircuitMapPlan(track)
            XCTAssertEqual(plan.timingGates.count,3)
            XCTAssertEqual(plan.sectorPaths.count,3)
            for (index,gate) in plan.timingGates.enumerated() {
                let station = track.length*Float(index)/3
                XCTAssertLessThan(distance(gate.position,track.section(station).point),0.001)
                XCTAssertGreaterThan(dot(gate.forward,track.section(station+0.2).forward),0.98)
                let path = plan.sectorPaths[index]
                var first: CGPoint?
                path.forEach { element in
                    if case .move(to:let point) = element { first = point }
                }
                XCTAssertEqual(first,plan.project(gate.position))
                XCTAssertEqual(path.currentPoint,plan.project(plan.timingGates[(index+1)%3].position))
                for size in [CGSize(width:126,height:78),CGSize(width:196,height:128)] {
                    let pixel = plan.project(gate.position).applying(plan.transform(size))
                    XCTAssertTrue(CGRect(origin:.zero,size:size).insetBy(dx:8,dy:8).contains(pixel))
                }
            }
        }
    }

    func testDriveAgainRestoresTheActualKartSessionAfterRelaunch() throws {
        let suite = "KartPresentationTests."+UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        let first = Session.mainMenu(storage:store)
        XCTAssertNil(first.lastKartEvent)
        first.chooseMode(.race)
        first.filterCircuits(.indoor)
        XCTAssertTrue(first.trackSites.allSatisfy { $0.environment == "Indoor" || $0 == .world(.kartmania) })
        first.filterCircuits(.outdoor)
        XCTAssertTrue(first.trackSites.allSatisfy { $0.environment == "Outdoor" || $0 == .world(.kartmania) })
        XCTAssertEqual(first.eventTrack.environment,"Outdoor")
        first.pickTrack(.layout(.monartoB))
        first.reverseGrid = true
        first.raceFormat = .minutes(5)
        first.raceDifficulty = .pro
        first.eventConditions = TrackConditions(.wet,tyres:.rain,timeOfDay:.dusk)
        first.enterGarage()
        first.prepareVehicle(.rt8)
        first.startEvent()
        XCTAssertTrue(first.menu.isEmpty)
        let again = Session.mainMenu(storage:store)
        again.driveAgain()
        XCTAssertTrue(again.menu.isEmpty)
        XCTAssertTrue(again.driving)
        XCTAssertEqual(again.eventTrack,.layout(.monartoB))
        XCTAssertTrue(again.reverseGrid)
        XCTAssertEqual(again.vehicle,.rt8)
        XCTAssertEqual(again.track.conditions,first.track.conditions)
        XCTAssertEqual(again.raceEvent?.format,.minutes(5))
        XCTAssertEqual(again.raceDifficulty,.pro)
    }

    func testMonartoTwoStrokeLaunchAndSoundFollowTheCrankBeforeLockup() throws {
        let track = Circuit(kartLayout:.monartoA), lap = Lap(track,.two)
        var drive = Drive(lap), index = 0
        let gates: [Float] = [10,20,30,40]
        var engineRPM = [Float]()
        for tick in 1...720 {
            let p = drive.pose, aim = lap.pose(at:p.station+4).point-p.point
            let steer = -atan(2*lap.vehicle.wheelbase*dot(aim,left(p.forward))/max(1,length_squared(aim)))/0.46
            drive.advance(1/120,Controls(steering:steer,gas:1),digital:false)
            if drive.pose.speed*3.6 >= gates[index] {
                engineRPM.append(drive.motion.engineRPM)
                index += 1
                if index == gates.count {
                    XCTAssertTrue((3.8...4.4).contains(Float(tick)/120))
                    break
                }
            }
        }
        XCTAssertEqual(index,4)
        for (low,high) in zip(engineRPM,engineRPM.dropFirst()) { XCTAssertGreaterThan(high-low,80) }
        guard let low = engineRPM.first, let high = engineRPM.last else { return }
        // Compare the actual mixed waveform one firing period apart. A 4-stroke
        // note or the old fixed-pitch launch will miss the expected period.
        for rpm in [low,high] {
            var voice = EngineVoice(), state = SoundState(), buffer = [Float]()
            state.vehicle = .two; state.rpm = rpm; state.throttle = 1; state.level = 1
            for i in 0..<16000 {
                let value = voice.sample(state)
                if i >= 11000 { buffer.append(value) }
            }
            let period = Int((48000*60/rpm).rounded())
            func error(_ lag: Int) -> Float {
                (0..<3000).reduce(0) { sum,i in
                    let delta = buffer[i]-buffer[i+lag]
                    return sum+delta*delta
                }
            }
            XCTAssertLessThan(error(period),0.12*error(period/2))
            XCTAssertLessThan(buffer.map(abs).max() ?? 1,0.5)
        }
    }

    func testRoadReflectionMatchesTheLocalSlopeAndSurface() {
        var outdoor = Circuit(kartLayout:.monartoA)
        outdoor.conditions = TrackConditions(.wet,tyres:.rain)
        let course = Course(track:outdoor,.two,versus:.four,previewOnly:true)
        let scene = Scene(course:course,pose:course.lap.pose(at:23),camera:.driver,guide:false,compare:false,motion:Motion())
        var frame = scene.frame(1.5)
        frame.surface = Q(0.05,-0.12,4,1)
        let wet = RoadReflection(frame:frame,track:outdoor,camera:.driver)
        for x: Float in [-4,0,4] {
            let y: Float = 1.5
            let p = Q(frame.contact.x+x,frame.contact.y+y,4+x*0.05-y*0.12,1)
            XCTAssertEqual(dot(wet.plane,p),0,accuracy:0.0001)
        }
        XCTAssertGreaterThan(wet.finish.x,0.5)
        frame.surface.w = 0
        XCTAssertEqual(RoadReflection(frame:frame,track:outdoor,camera:.driver).finish.x,0)
        XCTAssertGreaterThan(RoadReflection(frame:frame,track:Circuit(.hindmarsh),camera:.driver).finish.x,0)
        XCTAssertEqual(RoadReflection(frame:frame,track:Circuit(.hindmarsh),camera:.map).finish.x,0)
    }
}

extension KartPresentationTests {
    @MainActor func testLayoutBrowsingKeepsDirectionAndStartsSelectedTimedRoute() {
        for route in KartLayout.allCases {
            let session = Session.mainMenu(storage:nil)
            session.chooseMode(.trial)
            session.pickTrack(.layout(route.venue == .monarto ? .monartoA : .bendGP))
            session.reverseGrid = true
            session.pickTrack(.layout(route))
            XCTAssertTrue(session.reverseGrid)
            let preview = session.previewCircuit
            XCTAssertEqual(preview.kartLayout,route)
            XCTAssertEqual(preview.anticlockwise,route.venue == .monarto)
            XCTAssertEqual(preview.isReversed,route.venue == .theBend)
            session.enterGarage()
            session.startEvent()
            XCTAssertEqual(session.track.name,preview.name)
            XCTAssertEqual(session.track.section(0).forward,preview.section(0).forward)
            XCTAssertEqual(session.track.length,Float(route.metres))
            session.leaveEvent()
            session.pickTrack(.world(.nuriootpa))
            XCTAssertFalse(session.reverseGrid)
            XCTAssertFalse(session.previewCircuit.isReversed)
        }
    }
}
