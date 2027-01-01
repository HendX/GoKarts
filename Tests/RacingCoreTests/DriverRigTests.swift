import XCTest
@testable import RacingCore
import simd
@testable import Apex

final class DriverRigTests: XCTestCase {
    func testShouldersFollowHandsWithoutReleasingTheWheel() {
        func held(_ rate: Int) -> Motion {
            var motion = Motion()
            motion.roadAngle = 0.23
            for _ in 0..<(rate/2) { motion.followDriverLoads(1/Float(rate),moving:1) }
            return motion
        }
        var motion = held(120)
        XCTAssertEqual(motion.shoulderSteer ?? 0,held(60).shoulderSteer ?? 1,accuracy:0.0001)
        XCTAssertLessThan(motion.gazeLead,-0.09)
        motion.roadAngle = 0
        motion.followDriverLoads(1/120,moving:1)
        let rider = Driver(motion,.electric,.neutral)
        XCTAssertGreaterThan(abs(rider.spine.columns.0.y),0.05)
        let wheel = KartSteeringPose(angle:0)
        for side: Float in [-1,1] {
            let arm = rider.kartArm(side,wheel:wheel)
            XCTAssertEqual(arm.grip,wheel.grip(side))
            XCTAssertEqual(distance(arm.shoulder,arm.elbow),0.277,accuracy:0.001)
        }
        for _ in 0..<120 { motion.followDriverLoads(1/120,moving:0) }
        XCTAssertEqual(motion.shoulderSteer ?? 1,0,accuracy:0.001)
        XCTAssertEqual(motion.gazeLead,0,accuracy:0.001)
    }

    func testDriverBracesThenReleasesWithoutMovingSeat() {
        var state = DriverAttention()
        func step(_ n: Int,_ load: Float) {
            for _ in 0..<n {
                let previous = state.brace
                state.advance(1/120,road:load*0.4,speed:12,braking:1,overlap:nil,lateral:0,
                              aggression:0.7,contacts:0,impulse:0,pan:0,lateralG:load,brakingG:max(0,load))
                XCTAssertLessThan(abs(state.brace-previous),0.012)
                XCTAssertLessThan(abs(state.brace),0.13)
            }
        }
        step(1,1)
        XCTAssertLessThan(abs(state.neckRoll),abs(state.brace))
        step(90,1)
        XCTAssertLessThan(state.brace,-0.10)
        XCTAssertGreaterThan(state.dive,0.06)
        var motion = Motion()
        motion.lateral = 9.81
        let left = Driver(motion,.electric,.neutral,attention:state)
        step(90,-1)
        motion.lateral = -9.81
        let right = Driver(motion,.electric,.neutral,attention:state)
        XCTAssertEqual(left.pivot,right.pivot)
        XCTAssertLessThan(left.head.x,right.head.x-0.04)
        step(120,0)
        XCTAssertEqual(state.brace,0,accuracy:0.001)
        XCTAssertEqual(state.neckRoll,0,accuracy:0.001)
        XCTAssertEqual(state.dive,0,accuracy:0.001)
    }

    func testPassingKartIsCheckedAfterBrakeRelease() {
        var gaze = DriverAttention()
        func run(_ ticks: Int, brake: Float) {
            for _ in 0..<ticks {
                gaze.advance(1/120,road:0,speed:9,braking:brake,overlap:3,lateral:1.4,
                             aggression:0.5,contacts:0,impulse:0,pan:0)
            }
        }
        run(45,brake:0.9)
        XCTAssertEqual(gaze.yaw,0)
        run(22,brake:0)
        XCTAssertGreaterThan(gaze.yaw,0.24)
        run(300,brake:0)
        XCTAssertEqual(gaze.yaw,0,accuracy:0.001)
    }

    func testPortableHelmetFrameMatchesOriginalRotationOrder() {
        for yaw: Float in [-0.6,0,0.45] {
            for lean: Float in [-0.15,0,0.22] {
                let frame = HelmetFrame(gaze:yaw,lean:lean,support:0,pitch:0.1,attention:nil)
                let turn = simd_quatf(angle:yaw,axis:up)
                let bank = simd_quatf(angle:lean*0.26-yaw*0.14,axis:along)
                let nod = simd_quatf(angle:-0.06,axis:across)
                let expected = turn*bank*nod
                for (axis,result) in [(across,frame.right),(along,frame.forward),(up,frame.up)] {
                    XCTAssertLessThan(distance(expected.act(axis),result),0.000001)
                }
            }
        }
    }

    func testCornerAttentionOverlapAndRecovery() {
        var gaze = DriverAttention()
        func step(_ frames:Int,_ angle:Float,_ peer:Int?,_ brake:Float = 0,_ hits:Int = 0) {
            for _ in 0..<frames {
                gaze.advance(1/120,road:angle,speed:10,braking:brake,overlap:peer,lateral:-1.3,
                             aggression:0.65,contacts:hits,impulse:8,pan:-1)
                XCTAssertLessThanOrEqual(abs(gaze.velocity),2.7)
                XCTAssertLessThanOrEqual(abs(gaze.yaw),0.6)
            }
        }
        step(80,0.65,1)
        XCTAssertGreaterThan(gaze.yaw,0.4)
        XCTAssertGreaterThan(gaze.shoulder,0.04)
        step(100,0,nil)
        step(22,0,2)
        XCTAssertLessThan(gaze.yaw,-0.24)
        XCTAssertEqual(gaze.shoulder,0,accuracy:0.001)
        step(300,0,2)
        XCTAssertEqual(gaze.yaw,0,accuracy:0.001)
        step(20,0,3,0.8)
        XCTAssertGreaterThan(gaze.dive,0.025)
        XCTAssertEqual(gaze.yaw,0,accuracy:0.001)
        step(1,0,nil,0,1)
        XCTAssertLessThan(gaze.kick,0.05)
        XCTAssertGreaterThan(gaze.kick,0)
        step(5,0,nil,0,1)
        XCTAssertLessThan(gaze.bank,-0.08)
        step(80,0,nil,0,1)
        XCTAssertLessThan(gaze.kick,0.001)
        XCTAssertEqual(gaze.dive,0,accuracy:0.001)
    }

    func testInstrumentFaceStaysRigidInWheelSpaceThroughLock() {
        var reference = [P]()
        for rim in KartRim.allCases {
            for steering: Float in [0,-1,-0.5,0.5,1] {
                let driver = Driver(Motion(),.electric,.neutral,steering:steering)
                let mesh = Mesh()
                mesh.kartWheel(driver.handwheel,driver,P(repeating:0.3),P(repeating:0.6),
                               detailed:true,rim:rim,speed:12,elapsed:24.82)
                let digits = mesh.vertices.filter { $0.color.w == 22 }.map { P($0.position.x,$0.position.y,$0.position.z) }
                XCTAssertFalse(digits.isEmpty)
                let inverse = KartSteeringPose(angle:driver.handwheel,rim:rim).axes.transpose
                let local = digits.map { inverse * ($0 - KartSteeringPose.hub) }
                if reference.isEmpty { reference = local }
                XCTAssertEqual(local.count,reference.count)
                XCTAssertLessThan(zip(local,reference).map { distance($0,$1) }.max() ?? 1,0.00001)
                XCTAssertTrue(local.allSatisfy { abs($0.x) < 0.076 })
            }
        }
    }

    func testFingerContactMatchesAllRimProfiles() {
        for rim in KartRim.allCases {
            for i in -6...6 {
                let p = rim.outline(i,segments:96)
                if abs(p.z) < 0.068 {
                    XCTAssertEqual(p.x,rim.gripX(at:p.z),accuracy:0.0001)
                }
            }
        }
    }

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
                    for rim in KartRim.allCases {
                        for side: Float in [-1,1] {
                            var last: KartArm?, lastRoll: Float?
                            for i in -240...240 {
                                let t = Float(i)/240
                                let driver = Driver(m,.rt8,.neutral,seatOffset:seat,steering:t)
                                let wheel = KartSteeringPose(angle:Vehicle.rt8.handwheelAngle(input:t),rim:rim)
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
                                                  abs(length(palm)-0.077),distance(contact,wheel.rim.contact(side)))
                                if let last {
                                    jump = max(jump,distance(last.elbow,arm.elbow),distance(last.wrist,arm.wrist))
                                }
                                last = arm
                            }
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
