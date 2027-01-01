import XCTest
import simd
@testable import RacingCore

final class WallStrikeTests: XCTestCase {
    func testFirstTickAndCadence() throws {
        let track = Circuit(.indoor), lap = Lap(track,.electric)
        for side: Float in [-1,1] {
            for degrees: Float in [5,15,30,45,90] {
                let a = degrees * .pi/180
                var p = lap.pose(at:4)
                let room = track.wallOffset-ElectricFootprint.lateralExtent(along:cos(a),across:sin(a))
                p.point = track.section(4).across(side*(room-0.002))
                p.forward = unit(side*a)
                var d = Drive(lap,start:p,speed:12)
                d.advance(1/120,Controls(),digital:false)
                let hit = try XCTUnwrap(d.wallStrike)
                XCTAssertLessThan(distance(p.forward,d.pose.forward),0.00001)
                XCTAssertGreaterThan(hit.lostJoules,0)
                XCTAssertLessThan(length(hit.impulse/d.loadedMass-(hit.after-hit.before)),0.00001)
                if degrees == 5 {
                    XCTAssertLessThan(side*d.yawRate,0)
                    XCTAssertGreaterThan(d.pose.speed,11.7)
                }
                if degrees == 90 { XCTAssertEqual(d.yawRate,0,accuracy:0.0001) }
                for _ in 1..<120 { d.advance(1/120,Controls(),digital:false) }
                for fps in [30,60,144] {
                    var replay = Drive(lap,start:p,speed:12)
                    for _ in 0..<fps { replay.advance(1/Float(fps),Controls(),digital:false) }
                    XCTAssertEqual(replay.pose.point,d.pose.point)
                    XCTAssertEqual(replay.yawRate,d.yawRate)
                }
            }
        }
    }

    func testSideShuntIntoBarrierResolvesRearAndSideContacts() throws {
        let track = Circuit(.indoor), lap = Lap(track,.electric)
        for angle: Float in [-0.1, 0] {
            var p = lap.pose(at:4)
            let extent = ElectricFootprint.lateralExtent(along:cos(angle),across:sin(angle))
            p.point = track.section(4).across(track.wallOffset-extent-0.002)
            p.forward = unit(angle)
            var d = Drive(lap,start:p,speed:5)
            d.carContact(displacement:.zero,impulse:V(0,2),closing:2)
            d.advance(1/120,Controls(),digital:false)
            let hit = try XCTUnwrap(d.wallStrike)
            let offset = dot(hit.point-d.pose.point,d.pose.forward)
            if angle < 0 {
                XCTAssertLessThan(offset,-0.7)
                XCTAssertGreaterThan(hit.yawAfter,hit.yawBefore)
            } else {
                XCTAssertEqual(offset,0,accuracy:0.03)
            }
            XCTAssertGreaterThan(hit.lostJoules,0)
            XCTAssertEqual(d.impactCount,1)
            for _ in 0..<120 {
                d.advance(1/120,Controls(),digital:false)
                if let h = d.wallStrike { XCTAssertGreaterThanOrEqual(h.lostJoules,-0.001) }
                XCTAssertTrue(d.pose.speed.isFinite)
            }
        }
    }

    func testBarrierProfilesDissipateEnergy() {
        for material in BarrierResponse.allCases {
            let profile = material.coefficients
            for arm: Float in [-0.78,0,0.78] {
                for speed: Float in [0.02,1,5,20] {
                    for slip: Float in [-12,0,12] {
                        let i = Vehicle.electric.yawInertiaPerMass
                        let j = KartContacts.wallReaction(closing:speed,slip:slip,arm:arm,tangentArm:0.7,
                            inertia:i,friction:profile.friction,restitution:profile.restitution)
                        let yaw = (arm*j.normal+0.7*j.friction)/i
                        let x = speed-j.normal, y = slip-j.friction
                        XCTAssertLessThanOrEqual(x*x+y*y+i*yaw*yaw,speed*speed+slip*slip+0.0001)
                        XCTAssertLessThanOrEqual(x-yaw*arm,0.0001)
                    }
                }
            }
        }
    }

    func testObliquePairExchangesMomentumWithoutAddingEnergy() throws {
        let lap = Lap(Circuit(.indoor),.electric)
        var a = lap.pose(at:4)
        a.forward = V(1,0)
        var b = a
        b.point += V(1.99,0.48)
        let u = V(12,2), v = V(4,-1)
        let c = try XCTUnwrap(CarContact(a,velocity:u,b,velocity:v,vehicle:.electric,massA:220,massB:270))
        XCTAssertLessThan(length(220*c.impulse+270*c.impulseB),0.001)
        XCTAssertNotEqual(c.angularImpulseA,0)
        let r = Vehicle.electric.contactHalfSize
        let i = length_squared(r)/3
        let before = 220*length_squared(u)+270*length_squared(v)
        let after = 220*length_squared(u+c.impulse)+270*length_squared(v+c.impulseB)
        let angular = 220*c.angularImpulseA*c.angularImpulseA+270*c.angularImpulseB*c.angularImpulseB
        XCTAssertLessThan(after+i*angular,before)
    }
}
