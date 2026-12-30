import XCTest
import RacingCore
import simd
@testable import Apex

final class DriverLensTests: XCTestCase {
    func testDriverFOVAndPauseContinuity() {
        let suite = "DriverLensTests."+UUID().uuidString
        let store = UserDefaults(suiteName:suite)!
        defer { store.removePersistentDomain(forName:suite) }
        let s = Session(learn:true,storage:store)
        XCTAssertEqual(s.driverLens,.original)
        s.camera = .driver
        s.driverLens = .open
        XCTAssertEqual(Session(learn:true,storage:store).driverLens,.open)
        let original = s.drivingScene
        var motion = Motion()
        XCTAssertEqual(original.driverLens,.open)
        motion.lateral = 10
        motion.braking = 8
        motion.vibration = 0.012
        var scene = Scene(course:s.course,pose:s.pose,camera:.driver,guide:false,compare:false,motion:motion,running:true,driverLens:.open)
        let frame = scene.frame(16/9)
        scene.running = false
        XCTAssertEqual(scene.frame(16/9).eye,frame.eye)
        for lens in DriverLens.allCases {
            scene.driverLens = lens
            let view = scene.frame(21/9)
            XCTAssertEqual(view.eye.w,lens.zoom(1.21),accuracy:0.0001)
            XCTAssertEqual(view.right.z,0,accuracy:0.0001)
            XCTAssertEqual(-view.eye.w*view.ahead.z/view.above.z,1.21*3.05/8,accuracy:0.0001)
            if lens != .original {
                XCTAssertEqual(atan(1/view.eye.w)*360/Float.pi,Float(lens.rawValue),accuracy:0.001)
            }
        }
        s.camera = .chase
        scene = s.drivingScene
        XCTAssertEqual(scene.frame(16/9).eye.w,1.82)
    }
}

extension DriverLensTests {
    func testFractionalRenderMovesWithoutAdvancingScoring() {
        let session = Session.onGrid()
        session.playing = true
        session.camera = .driver
        let gas = Controls(gas:1)
        for _ in 0..<120 { session.advanceDrive(1/120,gas,digital:false) }
        let base = session.drivingScene.pose.point
        let clock = session.drive.elapsed
        session.advanceDrive(1/240,gas,digital:false)
        let partial = session.drivingScene
        XCTAssertEqual(session.drive.pose.point,base)
        XCTAssertEqual(session.drive.elapsed,clock)
        XCTAssertGreaterThan(distance(partial.pose.point,base),0.01)
        session.pause()
        XCTAssertEqual(session.drivingScene.pose.point,partial.pose.point)
        session.playing = true
        session.advanceDrive(1/240,gas,digital:false)
        XCTAssertLessThan(distance(partial.pose.point,(base+session.drive.pose.point)/2),0.00001)
    }

    func testTwoWindowsPresentTheSameFractionalTick() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.duel)
        s.padCount = 2
        s.enterGarage()
        s.startEvent()
        s.advanceDrive(3,Controls(),digital:false)
        for _ in 0..<241 {
            s.secondInput = Controls(gas:1)
            s.advanceDrive(1/240,Controls(gas:1),digital:false)
        }
        let driver = try XCTUnwrap(s.second)
        let first = s.drivingScene, second = s.secondScene(driver)
        XCTAssertGreaterThan(distance(first.pose.point,s.drive.pose.point),0.01)
        XCTAssertGreaterThan(distance(second.pose.point,driver.drive.pose.point),0.01)
        XCTAssertEqual(first.racers.first?.pose.point,second.pose.point)
        XCTAssertEqual(second.racers.first?.pose.point,first.pose.point)
    }
}
