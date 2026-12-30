import XCTest
import simd
@testable import RacingCore

final class ComplianceTests: XCTestCase {
    func testRigidAndFlexibleRollLimits() {
        let rigid = KartCompliance(frontRate:75000,rearRate:100000,torsionPerRadian:.infinity,
                                   track:1.14,frontShare:0.42)
        XCTAssertEqual(rigid.rearRollShare,4/7,accuracy:0.00001)
        XCTAssertEqual(rigid.diagonalRate,42857.14,accuracy:0.1)
        let flexible = KartCompliance(frontRate:75000,rearRate:100000,torsionPerRadian:0.01,
                                      track:1.14,frontShare:0.42)
        XCTAssertEqual(flexible.rearRollShare,0.58,accuracy:0.00001)
        XCTAssertLessThan(flexible.diagonalRate,0.02)
        XCTAssertLessThan(KartCompliance.sprint.diagonalRate,rigid.diagonalRate)
        XCTAssertGreaterThan(KartCompliance.sprint.diagonalRate,flexible.diagonalRate)
    }

    private func sample(_ angle: Float, mass: Float = 165, lateral: Float = 0, pitch: Float = 0,
                        kerb: V = .zero) -> KartContacts {
        var c = Chassis()
        c.kart.lateral = lateral
        c.transfer = pitch
        let free = Powertrain(lateral:14,drive:0,brake:0,drag:0,brakeLimit:8,driveLimit:10)
        _ = c.solveKart(.two,mass:mass,speed:12,beta:0,delta:angle,power:free,dt:1/120,
                        lean:0,frontGrip:.one,rearGrip:.one,frontKerb:kerb,rearKerb:.zero,
                        frontLoss:.zero,rearLoss:.zero)
        return c.kart
    }

    func testJackForceChangesSignButNotNewtonsWithBallast() {
        let left = sample(0.2), right = sample(-0.2), heavy = sample(0.2,mass:190)
        XCTAssertLessThan(left.rl.tyre.load,left.rr.tyre.load)
        XCTAssertEqual(left.rl.tyre.load,right.rr.tyre.load,accuracy:0.000001)
        XCTAssertEqual(left.fl.tyre.load,right.fr.tyre.load,accuracy:0.000001)
        XCTAssertEqual(165*(left.rr.tyre.load-left.rl.tyre.load),
                       190*(heavy.rr.tyre.load-heavy.rl.tyre.load),accuracy:0.0001)
        XCTAssertEqual(left.rearClearance,.zero)
    }

    func testCornerWithBrakingAndKerbOpensOneContactWithoutPullingOnRoad() {
        // Apply a known simultaneous braking, roll and kerb load. Test both
        // sides of the unilateral constraint, independently of the pilot.
        for sign: Float in [-1,1] {
            let bump = sign > 0 ? V(1,0) : V(0,1)
            let k = sample(sign*0.35,lateral:sign*15.5,pitch:0.19,kerb:bump)
            let inside = sign > 0 ? k.rl : k.rr
            XCTAssertGreaterThan(k.rearClearance[sign > 0 ? 0 : 1],0)
            XCTAssertEqual(k.rearClearance[sign > 0 ? 1 : 0],0)
            XCTAssertEqual(inside.tyre.load,0)
            XCTAssertEqual(inside.tyre.lateral,0)
            XCTAssertEqual(inside.tyre.longitudinal,0)
            XCTAssertEqual(k.rl.tyre.load+k.rr.tyre.load,0.39,accuracy:0.00001)
            XCTAssertEqual(k.fl.tyre.load+k.fr.tyre.load,0.61,accuracy:0.00001)
            XCTAssertEqual(k.fr.tyre.load+k.rr.tyre.load,0.5+sign*15.5*0.24/(9.81*1.14),accuracy:0.00001)
        }
    }

    func testParkedSteeringCannotGenerateMotion() {
        let pad = Circuit.provingGround(narrow:false)
        for vehicle: Vehicle in [.electric,.rt8,.two,.four] {
            var d = Drive(lab:Lap(pad,vehicle),station:0,offset:0,heading:0,speed:0)
            let start = d.pose.point
            for tick in 0..<360 {
                d.advance(1/120,Controls(steering:tick < 180 ? -1 : 1),digital:false)
                XCTAssertEqual(d.pose.speed,0)
                XCTAssertEqual(d.yawRate,0,accuracy:0.00001)
            }
            XCTAssertEqual(d.pose.point,start)
        }
    }

    func testElectricBreakawayAndLiftOff() {
        let lap = Lap(.provingGround(narrow:false),.electric)
        for steering: Float in [-0.8,0,0.8] {
            var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:0)
            d.directPedals = true
            for _ in 0..<360 {
                d.advance(1/120,Controls(steering:steering,gas:0.17),digital:false)
            }
            XCTAssertGreaterThan(d.pose.speed,0.75)
            XCTAssertLessThan(d.pose.speed,1.6)
            for _ in 0..<720 { d.advance(1/120,Controls(steering:steering),digital:false) }
            XCTAssertEqual(d.pose.speed,0)
            XCTAssertFalse(d.inReverse)
        }
    }
}
