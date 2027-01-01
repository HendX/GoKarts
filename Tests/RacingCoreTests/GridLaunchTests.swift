import Combine
import SwiftUI
import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class GridLaunchTests: XCTestCase {
    private final class FrameClock: ObservableObject {
        let objectWillChange = ObservableObjectPublisher()
    }

    private struct HandheldHUD: View {
        @ObservedObject var clock: FrameClock
        let run: SoloRun
        var body: some View {
            GeometryReader { _ in
                SoloHeader(clock:clock,run:run).scaledRaceHUD(0.84)
            }
        }
    }

    // Keep the same view and SoloRun alive between ticks. Rendering a new
    // view per sample would mask SwiftUI reusing the initial light state.
    @MainActor func testHandheldLightsCountDownAndClearOnRelease() throws {
        _ = NSApplication.shared
        let course = Course(track:Circuit(world:.powerKart),.electric,versus:.electric)
        for racing in [false,true] {
            let run = SoloRun(course:course,racing:racing,laps:3,difficulty:.club,storage:nil)
            let clock = FrameClock()
            let host = NSHostingView(rootView:HandheldHUD(clock:clock,run:run).foregroundStyle(.white))
            host.frame = CGRect(x:0,y:0,width:844,height:120)
            let window = NSWindow(contentRect:host.frame,styleMask:.borderless,backing:.buffered,defer:false)
            window.contentView = host
            defer { window.contentView = nil }
            for expected in [3,2,1,0,0] {
                clock.objectWillChange.send()
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until:Date(timeIntervalSinceNow:0.035))
                host.layoutSubtreeIfNeeded()
                let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in:host.bounds))
                host.cacheDisplay(in:host.bounds,to:bitmap)
                let scale = CGFloat(bitmap.pixelsWide) / host.bounds.width
                var lamps = 0
                var red = false
                for x in Int(350*scale)..<Int(494*scale) {
                    let pixel = try XCTUnwrap(bitmap.colorAt(x:x,y:Int(21*scale))?.usingColorSpace(.sRGB))
                    let lit = pixel.redComponent > 0.65 && pixel.greenComponent < 0.55 && pixel.blueComponent < 0.5
                    if lit && !red { lamps += 1 }
                    red = lit
                }
                XCTAssertEqual(lamps,expected,"racing = \(racing), simulation lights = \(String(describing:run.lights))")
                for _ in 0..<60 { run.advance(1/60,input:Controls()) }
            }
        }
    }

    func testThreeRedLightsReleaseBothRaceFormatsOnTheSameTick() throws {
        for mode in [GameMode.race,.duel] {
            let s = Session.mainMenu(storage:nil)
            s.padCount = 2
            s.chooseMode(mode); s.enterGarage(); s.startEvent()
            s.secondInput = Controls(gas:1)
            let centres = s.racingField.map(\.pose.point) + [s.pose.point]
            for lit in 1...3 {
                XCTAssertEqual(s.raceEvent?.startLights,lit)
                s.advanceDrive(0.75,Controls(gas:1),digital:false)
                XCTAssertEqual(s.raceEvent?.startLights,lit)
                XCTAssertEqual(s.raceEvent?.time,0)
                XCTAssertEqual(s.racingField.map(\.pose.point) + [s.pose.point],centres)
                s.advanceDrive(0.25,Controls(gas:1),digital:false)
            }
            XCTAssertEqual(s.raceEvent?.startLights,0)
            XCTAssertEqual(s.raceEvent?.time,0)
            s.advanceDrive(0.25,Controls(gas:1),digital:false)
            XCTAssertEqual(s.raceEvent?.time,0.25)
            XCTAssertGreaterThan(s.pose.speed,0)
            XCTAssertTrue(s.racingField.allSatisfy { $0.pose.speed > 0 })
            s.advanceDrive(0.5,Controls(gas:1),digital:false)
            XCTAssertNil(s.raceEvent?.startLights)
            s.restartEvent()
            XCTAssertEqual(s.raceEvent?.startLights,1)
        }
    }

    func testRivalsLaunchFromThePaintAndStayInLaneAtWalkingPace() throws {
        for track in [Circuit(.hindmarsh),Circuit(.hindmarsh).reversed(),Circuit(.auscarts),Circuit(world:.ozEkarts)] {
            let lap = Lap(track,.electric)
            var race = SprintRace(lap,seed:17)
            let boxes = [2,1,0].map(track.gridBox)
            for (car,box) in zip(race.entrants,boxes) {
                XCTAssertEqual(car.pose.point,box.section.point)
                XCTAssertEqual(car.pose.forward,box.section.forward)
            }
            let dt: Float = 1/120
            for _ in 0..<120 {
                let previous = race.entrants.map(\.pose)
                race.advance(dt)
                for (i,car) in race.entrants.enumerated() {
                    let delta = car.pose.point-previous[i].point
                    XCTAssertLessThanOrEqual(length(delta),max(car.speed,previous[i].speed)*dt+0.001)
                    let road = track.section(car.pose.station)
                    if car.distance-boxes[i].station < 2 {
                        XCTAssertEqual(dot(car.pose.point-road.point,left(road.forward)),boxes[i].lane,accuracy:0.08)
                    }
                    XCTAssertEqual(car.pose.point,try XCTUnwrap(car.dynamics).pose.point)
                }
            }
            XCTAssertTrue(race.entrants.allSatisfy { $0.speed > 1 })
        }
    }

    func testFieldDrawsAreRepeatableAndUseEventConditions() throws {
        var track = Circuit(.outdoor)
        track.conditions = TrackConditions(.wet,tyres:.rain)
        track.electricPower = .training
        let lap = Lap(track,.electric)
        let club = SprintRace(lap,difficulty:.club,seed:984), pro = SprintRace(lap,difficulty:.pro,seed:984)
        let other = SprintRace(lap,difficulty:.club,seed:321)
        XCTAssertNotEqual(club.entrants.map(\.aggression),other.entrants.map(\.aggression))
        XCTAssertEqual(Set(club.entrants.map(\.aggression)).count,3)
        for (a,b) in zip(club.entrants,pro.entrants) {
            let d = try XCTUnwrap(a.dynamics)
            XCTAssertEqual(d.driverMass,b.dynamics?.driverMass)
            XCTAssertGreaterThan(b.aggression,a.aggression)
            XCTAssertGreaterThan(b.pace,a.pace)
            XCTAssertEqual(d.lap.track.conditions,track.conditions)
            XCTAssertEqual(d.lap.track.electricPower,.training)
            XCTAssertEqual(d.frontTread.temperature,Drive(lap).frontTread.temperature)
        }
        var light = Drive(lap), heavy = Drive(lap)
        light.driverMass = 60; heavy.driverMass = 92
        for _ in 0..<120 {
            light.advance(1/120,Controls(gas:1),digital:false)
            heavy.advance(1/120,Controls(gas:1),digital:false)
        }
        XCTAssertGreaterThan(light.pose.speed,heavy.pose.speed)
    }

    func testUnequalDriverMassConservesLinearMomentumOnImpact() throws {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var a = lap.pose(at:0), b = a
        a.forward = V(1,0); b.forward = a.forward
        b.point = a.point+a.forward*1.95
        let c = try XCTUnwrap(CarContact(a,velocity:V(7,0),b,velocity:.zero,vehicle:.electric,massA:232,massB:264))
        XCTAssertLessThan(length(232*c.impulse+264*c.impulseB),0.001)
        XCTAssertGreaterThan(length(c.impulse),length(c.impulseB))
    }

    func testOverheadTimingIsAheadOfTheStripeAndFacesApproachingTraffic() throws {
        for t in [Circuit(.hindmarsh),Circuit(.hindmarsh).reversed()] {
            let screen = try XCTUnwrap(TrackTimingScreen(track:t))
            XCTAssertTrue(screen.overhead)
            XCTAssertEqual(screen.point,t.section(12).point)
            let approach = normalize(screen.point-t.section(0).point)
            XCTAssertGreaterThan(dot(screen.forward,approach),0.95)
        }
    }
}

extension GridLaunchTests {
    func testRaceCountdownAndFieldRemainOnOneClock() {
        var reference: [Float]?
        for rate in [30,60,90,120,144,165,240] {
            let s = Session.mainMenu(storage:nil)
            s.chooseMode(.race)
            s.enterGarage()
            s.startEvent()
            s.raceEvent = SprintRace(s.course.lap,seed:17)
            for frame in 1...(rate*18) {
                s.advanceDrive(1/Float(rate),Controls(),digital:false)
                if frame == rate*3 { XCTAssertEqual(s.raceEvent?.startLights,0) }
            }
            XCTAssertEqual(s.raceEvent?.time,15)
            let result = s.racingField.flatMap { [$0.pose.station,$0.pose.point.x,$0.pose.point.y,$0.speed] }
            if let reference { XCTAssertEqual(result,reference,"at \(rate) Hz") }
            else { reference = result }
        }
    }
}
