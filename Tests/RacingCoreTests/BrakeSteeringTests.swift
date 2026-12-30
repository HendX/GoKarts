import XCTest
import simd
@testable import RacingCore

final class BrakeSteeringTests: XCTestCase {
    // Settle the brakes before applying steering so a small amount of yaw
    // during the pedal ramp cannot disguise a loss of control with brake held.
    func testTurningAfterHoldingFullBrake() {
        for vehicle in Vehicle.allCases {
            let lap = Lap(Circuit(.outdoor),vehicle)
            let speed: Float = vehicle == .formula ? 35 : 13
            var start = lap.pose(at:5)
            start.point = V(5,0)
            start.forward = V(1,0)
            for keyboard in [true,false] {
                var straight = Drive(lap,start:start,speed:speed)
                straight.advance(0.38,Controls(brake:1),digital:keyboard)
                XCTAssertGreaterThan(straight.pose.input.brake,0.99)
                let initial = straight.pose.speed
                for side: Float in [-1,1] {
                    var turning = straight
                    let steering = side*(keyboard ? 1 : 0.17)
                    turning.advance(0.42,Controls(steering:steering,brake:1),digital:keyboard)
                    let label = "\(vehicle) keyboard=\(keyboard) side=\(side)"
                    XCTAssertGreaterThan(-side*turning.pose.forward.y,0.055,label)
                    XCTAssertGreaterThan(-side*turning.pose.point.y,0.06,label)
                    XCTAssertLessThan(turning.pose.speed,initial-0.5,label)
                    if keyboard {
                        XCTAssertTrue((0.15...0.55).contains(turning.pose.input.brake),label)
                    } else {
                        XCTAssertGreaterThan(turning.pose.input.brake,0.99,label)
                    }
                    XCTAssertFalse(turning.touchedWall,label)
                }
            }
        }
    }

    func testLabFullControlAtThresholdWithABS() {
        var setup = FormulaSetup()
        setup.task = .drive
        let plan = FormulaPlan(setup)
        for keyboard in [false,true] {
            var run = FormulaRun(plan)
            for _ in 0..<45 { run.step(Controls(brake:1),keyboard:keyboard) }
            let initial = run.drive.pose
            for _ in 0..<44 {
                run.step(Controls(steering:keyboard ? 1 : 0.05,brake:1),keyboard:keyboard)
            }
            if keyboard {
                XCTAssertTrue((0.6...0.8).contains(run.drive.pose.input.brake))
                XCTAssertGreaterThan(initial.forward.y-run.drive.pose.forward.y,0.06)
            } else {
                XCTAssertGreaterThan(run.drive.pose.input.brake,0.99)
            }
            XCTAssertTrue(run.ownsSteering)
            XCTAssertGreaterThan(initial.forward.y-run.drive.pose.forward.y,0.04)
            XCTAssertLessThan(run.drive.pose.point.y,initial.point.y-0.15)
            XCTAssertLessThan(run.drive.pose.speed,initial.speed-4)
            XCTAssertFalse(run.drive.touchedWall)
        }
    }
}

extension BrakeSteeringTests {
    func testReleaseRestoresGripAndStraightStopsStayStrongest() {
        for vehicle in Vehicle.allCases {
            var previous: Float = 1
            for pressure: Float in [0,0.2,0.5,0.85,1] {
                XCTAssertEqual(vehicle.combinedBrake(pressure,turning:0),pressure)
                let brake = vehicle.combinedBrake(pressure,turning:1)
                let authority = vehicle.turnBudget(brake:brake,acceleration:0)
                XCTAssertLessThanOrEqual(authority,previous)
                XCTAssertGreaterThan(authority,0.35)
                XCTAssertLessThanOrEqual(brake,pressure)
                previous = authority
            }
        }
    }
    func testP1ElectricCanTurnWhileHoldingBrake() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var run = CornerRun(lap,lap.track.corners[0],mode:.manual)
        var drive = run.rollingStart()
        for i in 0..<90 {
            let input = Controls(steering:i >= 36 ? -1 : 0,brake:1)
            drive.advance(1/120,run.controls(input,for:drive,keyboard:true),digital:true)
            run.record(drive,dt:1/120)
        }
        let rotation = dot(drive.pose.forward,left(run.rollingStart().pose.forward))
        XCTAssertGreaterThan(rotation,0.12)
        XCTAssertGreaterThan(drive.motion.lateral,1)
        XCTAssertFalse(run.contact)
        XCTAssertLessThan(drive.pose.speed,run.rollingStart().pose.speed)
    }
}


extension BrakeSteeringTests {
    func testKeyboardTapHoldTurnStraightenAndRelease() {
        let lap = Lap(Circuit(.outdoor),.electric)
        var drive = Drive(lap,start:lap.pose(at:5),speed:14)
        drive.advance(0.08,Controls(brake:1),digital:true)
        // 80 ms contains 9 whole 120 Hz ticks. The remaining 5 ms
        // must be retained so another 4 ms advances exactly one tick.
        XCTAssertEqual(drive.pose.input.brake,9*5.0/120,accuracy:0.00001)
        drive.advance(0.004,Controls(brake:1),digital:true)
        XCTAssertEqual(drive.pose.input.brake,10*5.0/120,accuracy:0.00001)
        drive.advance(0.156,Controls(brake:1),digital:true)
        XCTAssertEqual(drive.pose.input.brake,1)
        var coasting = drive
        var previous = drive.pose.input.brake
        for _ in 0..<24 {
            drive.advance(1/60,Controls(steering:-1,brake:1),digital:true)
            coasting.advance(1/60,Controls(steering:-1),digital:true)
            XCTAssertLessThanOrEqual(drive.pose.input.brake,previous)
            previous = drive.pose.input.brake
        }
        XCTAssertLessThan(previous,0.35)
        XCTAssertGreaterThan(coasting.pose.speed,drive.pose.speed)
        XCTAssertGreaterThan(coasting.motion.lateral,drive.motion.lateral)
        drive.advance(1/60,Controls(brake:1),digital:true)
        XCTAssertGreaterThan(drive.pose.input.brake,previous)
        XCTAssertLessThan(drive.pose.input.brake,previous+0.1)
        drive.advance(0.45,Controls(brake:1),digital:true)
        XCTAssertGreaterThan(drive.pose.input.brake,0.98)
        drive.advance(0.2,Controls(),digital:true)
        XCTAssertLessThan(drive.pose.input.brake,0.01)
    }

    func testLowSpeedBrakingAndAnaloguePedals() {
        let lap = Lap(Circuit(.indoor),.electric)
        var stop = Drive(lap,start:lap.pose(at:5),speed:2)
        stop.advance(0.65,Controls(steering:1,brake:1),digital:true)
        XCTAssertEqual(stop.pose.speed,0)
        XCTAssertEqual(stop.pose.input.brake,1)
        var pedal = Drive(lap,start:lap.pose(at:5),speed:13)
        pedal.advance(0.4,Controls(steering:0.8,brake:0.65),digital:false)
        XCTAssertEqual(pedal.pose.input.brake,0.65,accuracy:0.001)
    }
}
