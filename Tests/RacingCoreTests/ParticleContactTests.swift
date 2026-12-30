import XCTest
import RacingCore
import simd
@testable import Apex

final class ParticleContactTests: XCTestCase {
    func testDryOpponentScrubUsesSimulatedMotion() {
        let course = Course(track:Circuit(world:.nuriootpa),.two,versus:.two,previewOnly:true)
        var car = Drive(rolling:course.lap,at:0)
        var rival = SprintRace(course.lap).entrants[0]
        var particles = TrackParticles()
        var count = 0
        for frame in 0...60 {
            car.advance(1/120,Controls(steering:0.45,gas:0,brake:1),digital:false)
            rival.sync(car)
            let scene = Scene(course:course,pose:course.lap.pose(at:0),camera:.chase,guide:false,compare:false,
                              motion:Motion(),running:true,racers:[rival],weatherTime:Float(frame)/120)
            let sprites = particles.update(scene,frame:scene.frame(1.7))
            count = max(count,sprites.count)
            XCTAssertTrue(sprites.allSatisfy { $0.centerRadius.x.isFinite && $0.tint.w > 0 })
        }
        XCTAssertGreaterThan(count,0)
        XCTAssertLessThanOrEqual(count,420)
    }

    func testIndependentContactsCannotSmokeAtRestOrWithoutLoad() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var car = Drive(lap)
        car.useExperimentalContacts()
        car.startClock()
        car.advance(1/120,Controls(),digital:false)
        XCTAssertEqual(WheelEmission(car).rear,.zero)
        var peak: Float = 0
        for tick in 0..<510 {
            let throttle = tick < 375
            car.advance(1/120,Controls(steering:throttle ? 0 : 0.65,gas:throttle ? 1 : 0,brake:throttle ? 0 : 1),digital:false)
            let source = WheelEmission(car)
            let heat = [source.front.x,source.front.y,source.rear.x,source.rear.y]
            peak = max(peak,heat.max()!)
            for (value,patch) in zip(heat,car.tyreContacts) {
                XCTAssertTrue((0...1).contains(value))
                if patch.normal == 0 { XCTAssertEqual(value,0) }
            }
        }
        XCTAssertGreaterThan(peak,0.01)
    }
}
