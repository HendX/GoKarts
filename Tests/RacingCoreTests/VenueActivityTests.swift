import XCTest
import RacingCore
import Optics
import simd
@testable import Apex

final class VenueActivityTests: XCTestCase {
    func testRotorAndWindAreBoundedAndRepeatable() {
        let point = V(0.6,0.27)
        for t in stride(from:Float(0),through:30,by:0.2) {
            let p = fanBlade(point,V(12,6),t)
            XCTAssertEqual(length(p),length(point),accuracy:0.00001)
            XCTAssertEqual(p,fanBlade(point,V(12,6),t))
            XCTAssertNotEqual(p,fanBlade(point,V(4,3),t))
            let tree = P(10,4,6)
            XCTAssertLessThan(distance(tree,movingLeaf(tree,41,.zero,t)),0.095)
            XCTAssertEqual(movingLeaf(tree,41,Q(110,0,0,0),t),tree)
        }
    }
    func testSignalFollowsRaceAndClearsAtRelease() {
        var data = TimingScreenData()
        XCTAssertEqual(data.phase,.trial)
        data.session(lights:2,position:3,qualifying:false,finished:false)
        XCTAssertEqual(data.phase,.grid(2))
        data.session(lights:0,position:3,qualifying:false,finished:false)
        XCTAssertEqual(data.phase,.racing(3))
        data.session(lights:nil,position:3,qualifying:true,finished:false)
        XCTAssertEqual(data.phase,.qualifying)
        data.session(lights:nil,position:3,qualifying:true,finished:true)
        XCTAssertEqual(data.phase,.finish)
    }
    func testTrackBoardFollowsRaceClockAndUsesSessionTimes() throws {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let driver = Drive(lap)
        var race = SprintRace(lap,format:.minutes(1))
        var data = TimingScreenData()
        data.best = 10
        data.update(race,position:4,qualifying:false,driver:driver)
        XCTAssertNil(data.best)
        XCTAssertEqual(data.phase,.grid(1))
        race.countdown = 0
        race.time = 59.9
        race.bestLap = 28.5
        data.update(race,position:3,qualifying:false,driver:driver)
        XCTAssertEqual(data.phase,.racing(3))
        XCTAssertEqual(data.best,28.5)
        race.time = 60
        data.update(race,position:2,qualifying:false,driver:driver)
        XCTAssertEqual(data.phase,.finalLap(2))
        race.playerFinish = 63
        data.update(race,position:2,qualifying:false,driver:driver)
        XCTAssertEqual(data.phase,.finish)
        var sprint = SprintRace(lap,format:.laps(1))
        sprint.countdown = 0
        data.update(sprint,position:1,qualifying:true,driver:driver)
        XCTAssertEqual(data.phase,.qualifying)
        data.update(sprint,position:1,qualifying:false,driver:driver)
        XCTAssertEqual(data.phase,.finalLap(1))
    }

    func testVentilationTracksListenerAndFadesToSilence() throws {
        let c = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        let fan = try XCTUnwrap(c.ventilators.first)
        var pose = c.lap.pose(at:0)
        pose.point = V(fan.x-4,fan.y)
        pose.forward = V(0,1)
        let a = c.ventilation(at:pose)
        pose.forward = -pose.forward
        let b = c.ventilation(at:pose)
        XCTAssertEqual(a.x,b.y,accuracy:0.0001)
        XCTAssertGreaterThan(a.y,a.x)
        pose.point += V(1000,0)
        XCTAssertEqual(c.ventilation(at:pose),.zero)
        var air = AirReturn(), peak: Float = 0
        for _ in 0..<48000 { peak = max(peak,abs(air.sample(a).y)) }
        XCTAssertGreaterThan(peak,0.001)
        XCTAssertLessThan(peak,0.03)
        for _ in 0..<24000 { _ = air.sample(.zero) }
        XCTAssertEqual(air.sample(.zero),.zero)
    }
}
