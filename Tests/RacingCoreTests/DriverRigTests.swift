import XCTest
import RacingCore
import simd
@testable import Apex

final class DriverRigTests: XCTestCase {
    func testPedalReachKeepsBothBonesRigid() {
        for side: Float in [-1,1] {
            for seat: Float in [-0.06,0,0.06] {
                let driver = Driver(Motion(),.rt8,.neutral,seatOffset:seat)
                var previous: P?
                for i in 0...100 {
                    let pedal = KartPedalPose(side:side,pressure:Float(i)/100)
                    let leg = driver.kartLeg(side,ankle:pedal.ankle)
                    XCTAssertEqual(distance(leg.hip,leg.knee),0.380,accuracy:0.00001)
                    XCTAssertEqual(distance(leg.knee,pedal.ankle),0.384,accuracy:0.00001)
                    XCTAssertEqual(distance(pedal.toe,pedal.heel),0.272,accuracy:0.00001)
                    XCTAssertLessThan(leg.knee.x*side,0.35)
                    if let previous { XCTAssertLessThan(distance(leg.knee,previous),0.002) }
                    previous = leg.knee
                }
            }
        }
    }

    func testSeatStopsShareReachWithoutElbowFlare() {
        let wheel = KartSteeringPose(angle:0)
        for seat: Float in [-0.06,0,0.06] {
            let driver = Driver(Motion(),.rt8,.neutral,seatOffset:seat)
            let a = driver.kartArm(1,wheel:wheel)
            let b = driver.kartArm(-1,wheel:wheel)
            XCTAssertLessThan(a.elbow.x-a.shoulder.x,0.10)
            XCTAssertGreaterThan(a.shoulder.z-a.elbow.z,0.125)
            XCTAssertGreaterThan(a.wrist.z-a.elbow.z,0.045)
            XCTAssertLessThan(distance(a.elbow*P(-1,1,1),b.elbow),0.0001)
            XCTAssertLessThan(distance(a.grip,wheel.grip(1)),0.00001)
        }
    }

    func testRelaxedReachAndGripThroughLock() {
        // The previous rest pose passed the knee test with elbows almost as
        // high as the shoulders, and each elbow 175 mm outside the socket.
        let neutral = Driver(Motion(),.two,.neutral).kartArm(1,wheel:KartSteeringPose(angle:0))
        XCTAssertLessThan(neutral.elbow.x-neutral.shoulder.x,0.11)
        XCTAssertGreaterThan(neutral.shoulder.z-neutral.elbow.z,0.125)
        XCTAssertLessThan(neutral.elbow.z,neutral.wrist.z)
        var jump: Float = 0, bend: Float = 0, minAngle: Float = 180, maxAngle: Float = 0
        var protraction: Float = 0, lengthError: Float = 0
        for seat: Float in [-0.06,0,0.06] {
            for load: Float in [-1,0,1] {
                for brake: Float in [-6,0,10] {
                    var m = Motion()
                    m.lateral = 10*load
                    m.torsoShift = load
                    m.braking = brake
                    for side: Float in [-1,1] {
                        var last: KartArm?, lastRoll: Float?
                        for i in -240...240 {
                            let t = Float(i)/240
                            let driver = Driver(m,.rt8,.neutral,seatOffset:seat,steering:t)
                            let wheel = KartSteeringPose(angle:Vehicle.rt8.handwheelAngle(input:t))
                            let arm = driver.kartArm(side,wheel:wheel)
                            let root = driver.pivot+driver.spine*P(side*0.023,0.015,0.363)
                            XCTAssertEqual(distance(root,arm.shoulder),length(P(0.159,-0.042,0.008)),accuracy:0.00001)
                            let roll = arm.cuffRoll(side,wheel:wheel)
                            XCTAssertLessThan(abs(roll),1.32)
                            if let lastRoll { XCTAssertLessThan(abs(lastRoll-roll),0.035) }
                            lastRoll = roll
                            let contact = wheel.axes.transpose*(arm.grip-KartSteeringPose.hub)
                            let upper = arm.shoulder-arm.elbow, lower = arm.wrist-arm.elbow
                            let palm = arm.grip-arm.wrist
                            let degrees: Float = 180 / .pi
                            let angle = acos(clamp(dot(normalize(upper),normalize(lower)),-1,1))*degrees
                            let wrist = acos(clamp(dot(normalize(palm),normalize(lower)),-1,1))*degrees
                            XCTAssertTrue(angle.isFinite && wrist.isFinite)
                            minAngle = min(minAngle,angle)
                            maxAngle = max(maxAngle,angle)
                            bend = max(bend,wrist)
                            let rest = driver.pivot+driver.spine*P(side*0.182,-0.027,0.371)
                            protraction = max(protraction,distance(rest,arm.shoulder))
                            lengthError = max(lengthError,abs(length(upper)-0.277),abs(length(lower)-0.262),
                                              abs(length(palm)-0.077),distance(contact,P(side*0.162,0,0.022)))
                            if let last {
                                jump = max(jump,distance(last.elbow,arm.elbow),distance(last.wrist,arm.wrist))
                            }
                            last = arm
                        }
                    }
                }
            }
        }
        print("Rig sweep · max step m",jump,"elbow degrees",minAngle,maxAngle,"wrist",bend,
              "shoulder travel m",protraction,"length error m",lengthError)
        XCTAssertLessThan(lengthError,0.00001)
        XCTAssertLessThan(jump,0.005)
        XCTAssertLessThan(protraction,0.045)
        XCTAssertLessThan(bend,17)
        XCTAssertGreaterThan(minAngle,65)
        XCTAssertLessThan(maxAngle,155)
    }
}
