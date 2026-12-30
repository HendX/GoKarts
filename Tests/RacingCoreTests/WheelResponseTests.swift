import XCTest
@testable import RacingCore
@testable import Apex

final class WheelResponseTests: XCTestCase {
    func testDirectPedalResponseAndRelease() {
        let lap = Lap(.provingGround(narrow:false),.electric)
        var a = Drive(lap), b = a
        a.directPedals = true
        let step = Controls(gas:0.8,brake:0.65)
        a.advance(1/120,step,digital:false)
        b.advance(1/120,step,digital:false)
        XCTAssertEqual(a.pose.input.gas,0.8)
        XCTAssertEqual(a.pose.input.brake,0.65)
        XCTAssertEqual(a.pose.input.driveThrottle(for:.electric),0)
        XCTAssertLessThan(b.pose.input.gas,0.2)
        XCTAssertLessThan(b.pose.input.brake,0.2)
        a.advance(1/120,Controls(gas:0.8),digital:false)
        XCTAssertEqual(a.pose.input.driveThrottle(for:.electric),0.8)
        a.advance(1/120,Controls(),digital:false)
        XCTAssertEqual(a.pose.input.gas,0)
    }

    func testRotationMappingRelaunchAndSensorFailure() throws {
        let id = UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:id))
        defer { storage.removePersistentDomain(forName:id) }
        let s = Session(storage:storage)
        s.wheelRange = 1080
        s.wheelDeadZone = 0.03
        s.gain = s.wheelResponse.gainForLock(fraction:360/1080)
        let reopened = Session(storage:storage)
        let response = reopened.wheelResponse
        XCTAssertEqual(response.lockFraction*reopened.wheelRange,360,accuracy:0.01)
        for sign: Float in [-1,1] {
            XCTAssertEqual(response.apply(Controls(steering:sign/3)).steering,sign,accuracy:0.00001)
            XCTAssertEqual(response.apply(Controls(steering:0.02*sign)).steering,0)
        }
        XCTAssertEqual(response.apply(Controls(steering:.nan,gas:1)).gas,0)
        XCTAssertEqual(response.apply(Controls(gas:.infinity)).gas,0)
    }

    func testHubTorqueMirrorsAndResets() {
        let lap = Lap(.provingGround(narrow:false),.electric)
        var samples = [Float]()
        for sign: Float in [-1,1] {
            var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:11)
            var f = SteeringFeedback()
            for _ in 0..<40 {
                d.advance(1/120,Controls(steering:sign*0.12),digital:false)
                let output = f.update(drive:d,wheel:sign*0.12,strength:0.25,dt:1/120)
                XCTAssertLessThanOrEqual(abs(output),0.25)
            }
            let torque = SteeringFeedback.contactTorque(d)
            XCTAssertLessThan(sign*torque,-0.1)
            samples.append(torque)
            XCTAssertEqual(f.update(drive:d,wheel:0,strength:0.25,dt:0.2),0)
        }
        XCTAssertEqual(samples[0],-samples[1],accuracy:0.0001)
    }
}
