import RacingCore
import XCTest
import simd
@testable import Apex

final class TrafficSoundTests: XCTestCase {
    private func source(_ frequency: Float, _ pan: Float) -> RivalSound {
        var s = RivalSound()
        s.pan = pan
        s.strength = 0.8
        s.frequency = frequency
        s.throttle = 1
        return s
    }

    func testEachSeatRetainsItsOwnPhaseAcrossPassesAndDisconnects() {
        var mix = TrafficMixer(), leftOnly = TrafficMixer(), rightOnly = TrafficMixer()
        var error: Float = 0, remaining: Float = 0
        for frame in 0..<70 {
            var a = TrafficSound(), b = TrafficSound(), together = TrafficSound()
            var first = source(175,-1), second = source(240,1)
            first.strength = max(0,0.9-0.025*Float(frame))
            second.strength = min(0.8,0.3+0.025*Float(frame))
            if frame >= 30 { first.strength = 0 }
            a.set(first,number:27)
            b.set(second,number:34)
            if frame.isMultiple(of:2) {
                together.set(first,number:27)
                together.set(second,number:34)
            } else {
                together.set(second,number:34)
                together.set(first,number:27)
            }
            for _ in 0..<400 {
                let out = mix.sample(together,vehicle:.two,level:1)
                let reference = leftOnly.sample(a,vehicle:.two,level:1)+rightOnly.sample(b,vehicle:.two,level:1)
                error = max(error,length(out-reference))
                if frame >= 65 {
                    XCTAssertEqual(out.x,0)
                    remaining += abs(out.y)
                }
            }
        }
        XCTAssertEqual(error,0)
        XCTAssertGreaterThan(remaining,5)
    }

    func testDirectPathAtAnnexAndOverpasses() throws {
        let p1 = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        let hall = try XCTUnwrap(p1.acoustics)
        var ear = p1.lap.pose(at:0), kart = ear
        ear.point = V(-22,-12)
        kart.point = V(-9,5)
        kart.speed = 8
        XCTAssertTrue(RivalSound(listener:ear,rival:kart,vehicle:.electric,screen:hall.screen).screened)
        kart.point = V(-22,5)
        XCTAssertFalse(RivalSound(listener:ear,rival:kart,vehicle:.electric,screen:hall.screen).screened)

        var count = 0
        for route in DeckRoute.allCases {
            let site = Circuit(deckRoute:route)
            let screen = AcousticScreen(site:site,walls:[],height:12)
            for s in site.overpasses {
                let p = site.section(s).point, h = site.height(at:p,station:s)
                let upper = ground(p,h+0.4), lower = ground(p,h-1)
                XCTAssertTrue(screen.blocked(from:upper,to:lower))
                XCTAssertTrue(screen.blocked(from:lower,to:upper))
                XCTAssertFalse(screen.blocked(from:upper,to:ground(p,h+0.85)))
                count += 1
            }
        }
        XCTAssertGreaterThan(count,0)
    }

    func testObstructionCutsHighFrequenciesMoreThanLowOnes() {
        func response(_ hz: Float, masked: Bool) -> Float {
            var sound = source(hz,0), field = TrafficSound(), mixer = TrafficMixer()
            sound.screened = masked
            field.set(sound,number:3)
            var sum: Float = 0
            for i in 0..<12000 {
                let value = mixer.sample(field,vehicle:.electric,level:1).x
                if i >= 6000 { sum += value*value }
            }
            return sum
        }
        let low = response(100,masked:true)/response(100,masked:false)
        let high = response(1600,masked:true)/response(1600,masked:false)
        XCTAssertGreaterThan(low,0.05)
        XCTAssertLessThan(low,0.16)
        XCTAssertLessThan(high,0.25*low)
    }
}
