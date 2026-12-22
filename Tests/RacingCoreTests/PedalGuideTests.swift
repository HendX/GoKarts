import XCTest
import RacingCore
@testable import Apex

final class PedalGuideTests: XCTestCase {
    func testThreeChoicesAtTheSameP1ApproachPoint() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let station = lap.track.corners[3].apex-15
        for (kmh,expected): (Float,PedalAction) in [(32,.accelerate),(47.65,.coast),(50,.brake)] {
            let speed = kmh/3.6
            let pedals = lap.pedalGuide.pedals(at:station,speed:speed)
            let paint = lap.pedalGuide.forecast(at:station,speed:speed)
            XCTAssertEqual(PedalAction(pedals),expected)
            XCTAssertEqual(paint.actions.first,expected)
            XCTAssertEqual(paint.pedals.gas,pedals.gas)
            XCTAssertEqual(paint.pedals.brake,pedals.brake)
            XCTAssertEqual(pedals.gas*pedals.brake,0)
        }
    }

    func testPaintBlendsBeforeBrakeMarkerAndAcrossFrames() throws {
        let plan = FormulaPlan(FormulaSetup())
        let guide = plan.lap.pedalGuide
        let start = plan.turnIn-100
        let slow = guide.forecast(at:start,speed:220/3.6)
        let brake = try XCTUnwrap(slow.actions.firstIndex(of:.brake))
        XCTAssertGreaterThan(brake,2)
        XCTAssertLessThan(slow.paintDemand[brake-1],0)
        let fast = guide.forecast(at:start,speed:300/3.6)
        var blended = fast
        blended.blendPaint(from:slow,segments:plan.lap.track.count,dt:1/60)
        XCTAssertGreaterThan(blended.paintDemand[0],fast.paintDemand[0])
        XCTAssertLessThan(blended.paintDemand[0],slow.paintDemand[0])
        XCTAssertEqual(blended.pedals.brake,fast.pedals.brake)
    }

    func testFoundryBrakeZoneMovesWithEntrySpeed() throws {
        let plan = FormulaPlan(FormulaSetup())
        let point = plan.turnIn-100
        let fast = plan.lap.pedalGuide.forecast(at:point,speed:300/3.6)
        let slow = plan.lap.pedalGuide.forecast(at:point,speed:220/3.6)
        XCTAssertEqual(fast.actions.first,.brake)
        XCTAssertEqual(slow.actions.first,.accelerate)
        let slowBrake = try XCTUnwrap(slow.actions.firstIndex(of:.brake))
        XCTAssertGreaterThan(slowBrake,5)
        XCTAssertLessThan(Float(slowBrake)*plan.lap.track.step,100)
    }

    func testFasterExitCanKeepAcceleratingDownTheStraight() {
        let plan = FormulaPlan(FormulaSetup()), station = plan.exit+25
        let speed = plan.lap.pose(at:station).speed+6
        XCTAssertEqual(plan.lap.pedalGuide.pedals(at:station,speed:speed).gas,1)
    }

    func testFollowingLivePedalsCompletesFoundry() {
        let plan = FormulaPlan(FormulaSetup())
        var run = FormulaRun(plan)
        while !run.ended {
            let p = run.drive.pose
            let pedals = plan.lap.pedalGuide.pedals(at:p.station,speed:p.speed)
            let steering = run.target.steering
            run.step(Controls(steering:steering,gas:pedals.gas,brake:pedals.brake),keyboard:false)
        }
        XCTAssertTrue(run.result.clean)
        XCTAssertNotNil(run.result.finish)
    }

    func testCueAcrossTimingBeamAndFromStandingStart() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let guide = lap.pedalGuide, end = lap.track.length
        XCTAssertEqual(guide.pedals(at:0,speed:0).gas,1)
        let before = guide.forecast(at:end-0.25,speed:12)
        let wrapped = guide.forecast(at:-0.25,speed:12)
        XCTAssertEqual(before.firstSegment,lap.samples.count-1)
        XCTAssertGreaterThan(before.actions.count,1)
        XCTAssertEqual(before.actions,wrapped.actions)
    }

    func testGuideToggleAndDemoKeepSeparateInputsAndGeometry() throws {
        let s = Session.onGrid()
        let line = s.course.line, pose = s.drive.pose
        let start = s.scene
        let forecast = try XCTUnwrap(start.livePedals)
        XCTAssertEqual(start.pedalColours[1],UInt32(forecast.firstSegment))
        XCTAssertEqual(start.pedalColours[3],0x56f048)
        XCTAssertEqual(line.vertices[forecast.firstSegment*6].normal.w,-2)
        s.guide = false
        XCTAssertNil(s.scene.livePedals)
        XCTAssertEqual(s.drive.pose.input.gas,pose.input.gas)
        XCTAssertEqual(s.drive.pose.input.brake,pose.input.brake)
        XCTAssertTrue(s.course.line === line)

        let lab = FormulaLab(store:nil)
        lab.start()
        XCTAssertNotNil(lab.scene.livePedals)
        lab.guided = false
        XCTAssertNil(lab.scene.livePedals)
        lab.guided = true
        lab.start(.reference)
        XCTAssertNil(lab.scene.livePedals)
    }
}
