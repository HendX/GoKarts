import XCTest
import simd
import AppKit
import SwiftUI
@testable import RacingCore
@testable import Apex

final class TrackRaceTests: XCTestCase {
    private func centred(_ lap: Lap, at station: Float, offset: Float = 0, angle: Float = 0) -> Pose {
        let road = lap.track.section(station)
        var pose = lap.pose(at:station)
        pose.point = road.across(offset)
        pose.forward = unit(atan2(road.forward.y,road.forward.x)+angle)
        return pose
    }

    func testProposedAdelaideLayoutAndSharedGeographicHeight() throws {
        var historic = Circuit(grandPrix:.adelaide), modern = Circuit(grandPrix:.adelaideMoto)
        XCTAssertEqual(modern.length,4130)
        XCTAssertEqual(modern.corners.count,15)
        XCTAssertEqual(modern.corners[9].name,"Stag Corner")
        XCTAssertEqual(modern.corners[10].name,"Brewery Bend")
        XCTAssertGreaterThan(modern.corners[11].start-modern.corners[10].end,750)
        XCTAssertGreaterThan(dot(modern.road[0].forward,V(1,0)),0.999)
        XCTAssertLessThan(distance(modern.road.last!.point,modern.road[0].point),modern.step*1.01)
        let size = 93
        let grid = try XCTUnwrap(TerrainGrid(side:size,spacing:24,heights:(0..<size*size).map { i in Float(i/size)*0.48 }))
        historic.terrain = grid; modern.terrain = grid
        let a = historic.corners.first { $0.name == "Stag Corner" }!
        XCTAssertEqual(historic.height(at:historic.section(a.apex).point),modern.height(at:modern.section(modern.corners[9].apex).point),accuracy:0.6)
        for track in [historic,modern] {
            let h = track.road.map { track.height(at:$0.point) }
            XCTAssertGreaterThan(h.max()!-h.min()!,18)
            XCTAssertEqual(length(track.gradient(at:.zero)),0.02,accuracy:0.001)
        }
        let sitePoint = V(495,405)
        var common: Float?
        for route in [KartLayout.bendGP,.bendChallenge,.bendSprint] {
            var circuit = Circuit(kartLayout:route)
            circuit.terrain = grid
            let height = circuit.height(at:circuit.siteFrame!.point(sitePoint))
            if let common { XCTAssertEqual(height,common,accuracy:0.0001) }
            common = height
        }
    }

    func testAdelaideCoursesShareRoadsAndDivergeInTheParklands() throws {
        let old = Circuit(grandPrix:.adelaide), proposed = Circuit(grandPrix:.adelaideMoto)
        let historic = old.road.compactMap { old.adelaideDiagramPoint($0.point) }
        func separation(at station: Float) throws -> Float {
            let p = try XCTUnwrap(proposed.adelaideDiagramPoint(proposed.section(station).point))
            return sqrt(historic.map { distance_squared($0,p) }.min()!)
        }
        for (i, fractions) in [(9,[0.2,0.5,0.8]),(10,[0.3,0.5,0.8])] {
            let start = proposed.corners[i].end, end = proposed.corners[i+1].start
            for t in fractions { XCTAssertLessThan(try separation(at:lerp(start,end,Float(t))),2) }
        }
        XCTAssertGreaterThan(try separation(at:proposed.corners[0].apex),180)
        XCTAssertGreaterThan(try separation(at:proposed.corners[6].apex),45)
        XCTAssertGreaterThan(proposed.corners[0].start,310)
        XCTAssertLessThan(proposed.corners[0].start,400)
        XCTAssertEqual(proposed.corners.map { Int($0.sign) },[-1,-1,1,1,-1,1,-1,1,-1,-1,-1,-1,1,-1,1])
        XCTAssertNotEqual(proposed.timingLayout,proposed.name)
    }

    func testBendHairpinsMaintainClearanceAndAvoidSteeringSpikes() {
        for layout in [KartLayout.bendGP,.bendChallenge] {
            let track = Circuit(kartLayout:layout), lap = Lap(track,.rt8)
            for corner in track.corners where ["Return","Switchback"].contains(corner.name) {
                for i in Int(corner.start/track.step)...Int(corner.end/track.step) {
                    let a = lap.samples[i-2], b = lap.samples[i+2]
                    let curvature = atan2(dot(left(a.forward),b.forward),dot(a.forward,b.forward))/distance(a.point,b.point)
                    XCTAssertLessThan(abs(curvature),0.18)
                    XCTAssertLessThanOrEqual(distance(lap.samples[i].point,track.road[i].point),track.width/2-Vehicle.rt8.clearance)
                }
            }
        }
    }

    func testGravelSlowsKartUnderPowerWhileRunoffAsphaltRemainsPaved() {
        let track = Circuit(kartLayout:.bendGP), lap = Lap(track,.rt8)
        var paved = Drive(lap,start:centred(lap,at:12),speed:14)
        var gravel = Drive(lap,start:centred(lap,at:12,offset:-8),speed:14)
        for _ in 0..<60 {
            paved.advance(1/120,Controls(gas:1),digital:false)
            gravel.advance(1/120,Controls(gas:1),digital:false)
        }
        XCTAssertGreaterThan(gravel.verge,0.95)
        XCTAssertLessThan(gravel.pose.speed,13)
        XCTAssertGreaterThan(paved.pose.speed,14)
        XCTAssertFalse(gravel.touchedWall)
        XCTAssertTrue(lap.edges.onPavement(track.siteFrame!.point(V(450,566))))
    }

    func testBarrierSweepAndArcadeOrSimulationDamageAtSpeed() {
        let lap = Lap(Circuit(grandPrix:.adelaide),.formula), t = lap.track
        let start = centred(lap,at:30,angle:.pi/2)
        for realism in [false,true] {
            var car = Drive(lap,start:start,speed:41)
            car.realisticDamage = realism
            car.advance(0.4,Controls(gas:1),digital:false)
            XCTAssertTrue(car.touchedWall)
            XCTAssertEqual(car.retired,realism)
            XCTAssertLessThan(car.pose.point.y,t.wallOffset)
            if realism { XCTAssertEqual(car.pose.speed,0) }
            else { XCTAssertLessThan(car.pose.speed,9) }
        }
        let mapped = Circuit(kartLayout:.bendChallenge), edges = TrackEdges(mapped)
        for side: Float in [-1,1] {
            let i = Int(mapped.corners[2].apex/mapped.step)
            let a = mapped.barrierPoint(index:i,side:side), b = mapped.barrierPoint(index:i+1,side:side)
            let along = normalize(b-a), n = left(along), mid = (a+b)/2
            let hit = edges.hit(from:mid+n*1.2,to:mid-n*0.4,before:along,after:along,radius:0.7,halfLength:0.7)
            XCTAssertNotNil(hit)
            if let hit { XCTAssertGreaterThan(dot(hit.inward,n),0.8); XCTAssertGreaterThan(hit.depth,1) }
        }
    }

    func testBrakeReleaseReverseAndForwardRecoveryOnBothVehicles() {
        for (track,vehicle) in [(Circuit(.hindmarsh),Vehicle.electric),(Circuit(grandPrix:.adelaide),.formula)] {
            let lap = Lap(track,vehicle)
            var d = Drive(lap,start:centred(lap,at:7),speed:4)
            d.advance(2,Controls(brake:1),digital:false)
            XCTAssertFalse(d.inReverse)
            let stopped = d.pose.point
            d.advance(0.12,Controls(),digital:false)
            d.advance(0.9,Controls(steering:0.25,brake:1),digital:false)
            XCTAssertTrue(d.inReverse)
            XCTAssertGreaterThan(dot(stopped-d.pose.point,track.section(7).forward),0.42)
            XCTAssertGreaterThan(dot(d.pose.forward,left(track.section(7).forward)),0.012)
            d.advance(1.3,Controls(gas:1),digital:false)
            XCTAssertFalse(d.inReverse)
            XCTAssertGreaterThan(dot(d.velocity,track.section(7).forward),1)
        }
    }

    func testTailFirstRollBrakesToRestBeforeReverseCanEngage() {
        for (track,vehicle) in [(Circuit(kartLayout:.monartoA),Vehicle.two),(Circuit(.hindmarsh),.electric),
                                (Circuit(grandPrix:.adelaide),.formula)] {
            let lap = Lap(track,vehicle)
            var braking = Drive(lap)
            braking.gridLane(0,station:15)
            braking.carContact(displacement:.zero,impulse:-8*braking.pose.forward,closing:0)
            var coasting = braking
            coasting.advance(0.3,Controls(),digital:false)
            braking.advance(0.3,Controls(brake:0.75),digital:false)
            XCTAssertLessThan(braking.pose.speed,coasting.pose.speed-0.6)
            XCTAssertLessThan(dot(braking.velocity,braking.pose.forward),-1)
            braking.advance(2,Controls(brake:0.75),digital:false)
            XCTAssertEqual(braking.pose.speed,0,accuracy:0.001)
            XCTAssertFalse(braking.inReverse)
            let stopped = braking.pose.point
            braking.advance(0.6,Controls(brake:0.75),digital:false)
            XCTAssertLessThan(distance(stopped,braking.pose.point),0.005)
            var ahead = braking
            ahead.advance(0.8,Controls(gas:1),digital:false)
            XCTAssertGreaterThan(dot(ahead.velocity,ahead.pose.forward),0.2)
            braking.advance(0.12,Controls(),digital:false)
            braking.advance(0.6,Controls(brake:0.75),digital:false)
            XCTAssertTrue(braking.inReverse)
            XCTAssertLessThan(dot(braking.velocity,braking.pose.forward),-0.3)
        }
    }

    func testNearStopWhileRollingBackwardsDoesNotSelectReverse() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let start = centred(lap,at:15)
        var kart = Drive(lap,start:start,speed:0)
        kart.advance(0.1,Controls(),digital:false)
        kart.carContact(displacement:.zero,impulse:-0.10*start.forward,closing:0)
        kart.advance(1/120,Controls(),digital:false)
        XCTAssertLessThan(dot(kart.velocity,kart.pose.forward),0)
        kart.advance(0.6,Controls(brake:1),digital:false)
        XCTAssertEqual(kart.pose.speed,0)
        XCTAssertFalse(kart.inReverse)
    }

    func testPetrolPedalsApplyOpposingForcesAndKeepBothReadings() {
        let lap = Lap(Circuit(kartLayout:.monartoA),.two)
        let kart = Drive(lap,start:centred(lap,at:12),speed:9)
        var braking = kart, throttle = kart, overlap = kart
        braking.advance(0.25,Controls(brake:0.4),digital:false)
        throttle.advance(0.25,Controls(gas:0.85),digital:false)
        overlap.advance(0.25,Controls(gas:0.85,brake:0.4),digital:false)
        XCTAssertEqual(overlap.pose.input.gas,0.85,accuracy:0.002)
        XCTAssertEqual(overlap.pose.input.brake,0.4,accuracy:0.002)
        XCTAssertGreaterThan(overlap.pose.speed,braking.pose.speed+0.15)
        XCTAssertLessThan(overlap.pose.speed,throttle.pose.speed-0.15)
    }

    func testWrongWayRequiresSustainedTravel() {
        let lap = Lap(Circuit(grandPrix:.adelaide),.formula)
        var backwards = Drive(lap,start:centred(lap,at:50,angle:.pi),speed:10)
        backwards.advance(0.22,Controls(),digital:false)
        XCTAssertFalse(backwards.wrongWay)
        backwards.advance(0.7,Controls(),digital:false)
        XCTAssertTrue(backwards.wrongWay)
        backwards.advance(2,Controls(brake:1),digital:false)
        XCTAssertFalse(backwards.wrongWay)
    }

    func testAdelaidePoweredSteeringRecoversWithoutCountersteer() {
        let t = Circuit(grandPrix:.adelaide), lap = Lap(t,.formula)
        for sign: Float in [-1,1] {
            var d = Drive(lap,start:centred(lap,at:40),speed:40)
            d.formula = FormulaSystem(FormulaSetup(),t.corners[0],standing:true,tyreTemperature:90)
            d.thumbstickSteering = true
            var peak: Float = 0
            for i in 0..<120 {
                d.advance(1/120,Controls(steering:i < 84 ? sign*0.95 : 0,gas:1),digital:false)
                peak = max(peak,abs(d.sideslip))
            }
            XCTAssertLessThan(peak,0.045)
            XCTAssertLessThan(abs(d.yawRate),0.08)
            XCTAssertGreaterThan(abs(d.pose.point.y),2)
            XCTAssertFalse(d.touchedWall)
        }
    }
}

extension TrackRaceTests {
    func testControllersKeepTheirSeatsAndDriveSeparateCameras() throws {
        var seats = ControllerSeats<String>()
        seats.update(["A","B"]); seats.update(["B","A"])
        XCTAssertEqual(seats.seats,["A","B"])
        seats.update(["B"]); XCTAssertEqual(seats.seats,[nil,"B"])
        seats.update(["B","C"]); XCTAssertEqual(seats.seats,["C","B"])

        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.duel); s.enterGarage(); s.startEvent()
        XCTAssertNil(s.second)
        s.padCount = 2; s.startEvent()
        XCTAssertEqual(s.source,.gamepad)
        XCTAssertTrue(s.raceEvent?.entrants.isEmpty == true)
        s.secondInput = Controls(gas:0.8)
        s.advanceDrive(3,Controls(),digital:false)
        XCTAssertEqual(s.duelPosition,1)
        s.advanceDrive(0.75,Controls(),digital:false)
        XCTAssertEqual(s.duelPosition,2) // P1 has a side-by-side front row.
        s.advanceDrive(1.5,Controls(),digital:false)
        let second = try XCTUnwrap(s.second)
        XCTAssertEqual(s.drive.pose.speed,0)
        XCTAssertGreaterThan(second.drive.pose.speed,1)
        XCTAssertEqual(s.duelPosition,2)
        XCTAssertTrue(s.drivingScene.course === s.secondScene(second).course)
        XCTAssertEqual(s.drivingScene.racers.map(\.number),[28])
        XCTAssertEqual(s.secondScene(second).racers.map(\.number),[27])
        XCTAssertEqual(s.secondScene(second).pose.point,second.drive.pose.point)
        s.second?.camera = .map
        XCTAssertNotEqual(s.camera,s.second?.camera)
        s.pauseMenu(); let point = s.second?.drive.pose.point
        s.advanceDrive(1,Controls(gas:1),digital:false)
        XCTAssertEqual(s.second?.drive.pose.point,point)
        s.padCount = 1; s.resumeEvent(); XCTAssertFalse(s.playing)
        s.padCount = 2; s.resumeEvent(); XCTAssertTrue(s.playing)
        s.restartEvent()
        XCTAssertEqual(s.raceEvent?.countdown,3)
        XCTAssertEqual(s.second?.drive.elapsed,0)
        s.leaveEvent(); XCTAssertNil(s.second)
    }

    func testPlayerAndRivalBodiesTransferMomentumAndSeparate() throws {
        for (t,v) in [(Circuit(kartLayout:.monartoA),Vehicle.two),(Circuit(grandPrix:.adelaide),.formula)] {
            let lap = Lap(t,v)
            let long: Float = v == .formula ? 2.25 : 1.02
            var a = Drive(lap,start:centred(lap,at:25),speed:15)
            var b = Drive(lap,start:centred(lap,at:25+2*long-0.15),speed:8)
            let hit = try XCTUnwrap(CarContact(a.pose,velocity:a.velocity,b.pose,velocity:b.velocity,vehicle:v))
            let sum = a.velocity+b.velocity
            a.carContact(displacement:hit.separation,impulse:hit.impulse,closing:hit.closing)
            b.carContact(displacement:-hit.separation,impulse:-hit.impulse,closing:hit.closing)
            XCTAssertTrue(a.touchedWall && b.touchedWall)
            XCTAssertLessThan(a.pose.speed,13)
            XCTAssertGreaterThan(b.pose.speed,10)
            XCTAssertLessThan(length(a.velocity+b.velocity-sum),0.001)
            XCTAssertNil(CarContact(a.pose,velocity:a.velocity,b.pose,velocity:b.velocity,vehicle:v))

            var race = SprintRace(lap)
            XCTAssertEqual(Set(race.entrants.map(\.number)+[27]).count,4)
            let target = race.entrants[0].pose
            var p = target
            p.point -= p.forward*(2*long-0.1)
            var driver = Drive(lap,start:p,speed:16)
            race.resolveContacts(with:&driver)
            XCTAssertTrue(driver.touchedWall)
            XCTAssertGreaterThan(race.entrants[0].speed,0)
            XCTAssertGreaterThan(distance(race.entrants[0].pose.point,target.point),0.01)
        }
    }

    func testSurfaceAudioHasHeadroomAndSoftTransitions() {
        var voice = EngineVoice(), baseline = EngineVoice()
        var peak: Float = 0, step: Float = 0, energy: Float = 0, previous: Float = 0
        for i in 0..<24000 {
            var state = SoundState(vehicle:.electric,speed:16,throttle:0.7,level:1)
            let clean = baseline.sample(state)
            if (2400..<9000).contains(i) { state.kerb = 1 }
            if (9000..<21000).contains(i) { state.verge = 1; state.scraping = 0.5 }
            let sample = voice.sample(state), residue = sample-clean
            peak = max(peak,abs(sample)); step = max(step,abs(residue-previous))
            previous = residue; energy += residue*residue
        }
        XCTAssertGreaterThan(energy,1)
        XCTAssertLessThan(peak,0.35)
        XCTAssertLessThan(step,0.019)
    }

    @MainActor func testPlayerTwoHasADistinctMovableResizableWindow() throws {
        let s = Session.mainMenu(storage:nil)
        s.padCount = 2; s.chooseMode(.duel); s.enterGarage(); s.startEvent()
        _ = NSApplication.shared
        guard !NSScreen.screens.isEmpty else { throw XCTSkip("A window server is required.") }
        let manager = SecondPlayerWindow()
        defer { manager.dismiss() }
        manager.present(s)
        let w = try XCTUnwrap(manager.window)
        XCTAssertTrue(w.isVisible && w.isMovable && w.styleMask.contains(.resizable))
        XCTAssertNotNil(w.contentView)
        manager.present(s)
        XCTAssertTrue(w === manager.window)
        w.close()
        XCTAssertEqual(s.menu,[.pause])
        s.resumeEvent(); manager.present(s)
        XCTAssertNotNil(manager.window)
        s.leaveEvent(); manager.present(s)
        XCTAssertNil(manager.window)
    }
}

extension TrackRaceTests {
    @MainActor func testReverseKeepsInstrumentSize() throws {
        let pose = Lap(Circuit(.hindmarsh),.electric).pose(at:0)
        for compact in [true,false] {
            func size(_ reverse: Bool) throws -> CGSize {
                let hud = DrivingInstruments(pose:pose,vehicle:.electric,formula:nil,showBattery:false,compact:compact,reverse:reverse)
                let image = try XCTUnwrap(ImageRenderer(content:hud).cgImage)
                return CGSize(width:image.width,height:image.height)
            }
            XCTAssertEqual(try size(false),try size(true))
        }
    }

    @MainActor func testThreeDigitHUDAndIndependentSecondViewRenderOffscreen() throws {
        let s = Session.mainMenu(storage:nil)
        s.padCount = 2
        s.circuitLab = true
        s.chooseMode(.duel); s.pickTrack(.layout(.bendGP)); s.enterGarage(); s.startEvent()
        let player = try XCTUnwrap(s.second)
        for compact in [true,false] {
            func render(_ kmh: Float) throws -> CGImage {
                var pose = player.drive.pose
                pose.speed = kmh/3.6
                let hud = DrivingInstruments(pose:pose,vehicle:.formula,formula:player.drive.formula,
                                             showBattery:true,compact:compact)
                return try XCTUnwrap(ImageRenderer(content:hud).cgImage)
            }
            let below = try render(99), above = try render(300)
            XCTAssertEqual(below.height,above.height,"The velocity row must not gain a line at three digits")
        }
        let hud = SecondPlayerView(s:s,preview:true).frame(width:720,height:470)
        let rendered = try XCTUnwrap(ImageRenderer(content:hud).cgImage)
        XCTAssertEqual(rendered.width,720)
        XCTAssertEqual(rendered.height,470)
        let bounds = CGRect(x:0,y:0,width:120,height:78)
        let plan = s.course.mapPlan
        let transform = plan.transform(bounds.size)
        for point in [s.drive.pose.point,player.drive.pose.point] + s.track.road.map(\.point) {
            XCTAssertTrue(bounds.contains(plan.project(point).applying(transform)))
        }
    }

    @MainActor func testCoincidentMapDotsStayUnderThePlayer() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race); s.enterGarage(); s.startEvent()
        let point = s.pose.point
        let count = try XCTUnwrap(s.raceEvent?.entrants.count)
        XCTAssertGreaterThan(count,1)
        for i in 0..<count { s.raceEvent?.entrants[i].pose.point = point }
        func render() throws -> NSBitmapImageRep {
            let map = TrackMap(s:s).frame(width:126,height:78).background(Color.black)
            return try NSBitmapImageRep(cgImage:XCTUnwrap(ImageRenderer(content:map).cgImage))
        }
        let pack = try render()
        s.raceEvent?.entrants.removeAll()
        let solo = try render()
        for y in 0..<solo.pixelsHigh {
            for x in 0..<solo.pixelsWide {
                let a = try XCTUnwrap(pack.colorAt(x:x,y:y)), b = try XCTUnwrap(solo.colorAt(x:x,y:y))
                if max(abs(a.redComponent-b.redComponent),abs(a.greenComponent-b.greenComponent),
                       abs(a.blueComponent-b.blueComponent)) > 0.05 {
                    return XCTFail("A coincident rival displaced or obscured the player's marker at \(x), \(y)")
                }
            }
        }
    }

    func testObliqueBarrierScrapeDoesNotGainSpeedOrSnapHeading() {
        let t = Circuit(grandPrix:.adelaide)
        let straight = t.corners.first { $0.name == "Brewery Bend" }!.end+120
        let lap = Lap(t,.formula)
        let start = centred(lap,at:straight,offset:t.wallOffset-1.4,angle:0.09)
        var car = Drive(lap,start:start,speed:55)
        car.formula = FormulaSystem(FormulaSetup(),t.corners[0],standing:true,tyreTemperature:90)
        car.thumbstickSteering = true
        for _ in 0..<90 {
            let prev = car.pose
            car.advance(1/120,Controls(steering:-1,gas:1),digital:false)
            let yaw = atan2(dot(left(prev.forward),car.pose.forward),dot(prev.forward,car.pose.forward))
            XCTAssertLessThan(abs(yaw),0.025)
            XCTAssertLessThan(distance(prev.point,car.pose.point),0.49)
        }
        XCTAssertTrue(car.touchedWall)
        XCTAssertGreaterThan(car.pose.speed,8)
        XCTAssertLessThan(car.pose.speed,54)
    }
}

extension TrackRaceTests {
    func testOffsetBumperStrikeTurnsKartsAndPreservesMomentum() throws {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let base = lap.track.section(-13)
        var a = lap.pose(at:-13)
        a.point = base.point; a.forward = base.forward
        var b = a
        b.point += b.forward*1.99
        let straight = try XCTUnwrap(CarContact(a,velocity:a.forward*8,b,velocity:.zero,vehicle:.electric))
        XCTAssertEqual(straight.angularImpulseA,0,accuracy:0.001)
        for side: Float in [-1,1] {
            var offset = b
            offset.point += left(b.forward)*side*0.8
            let hit = try XCTUnwrap(CarContact(a,velocity:a.forward*8,offset,velocity:.zero,vehicle:.electric))
            var driver = Drive(lap,start:a,speed:8)
            driver.carContact(displacement:hit.separation,impulse:hit.impulse,closing:hit.closing,angularImpulse:hit.angularImpulseA)
            XCTAssertGreaterThan(driver.yawRate*side,0.5)
            XCTAssertEqual(hit.angularImpulseA,hit.angularImpulseB,accuracy:0.001)
            let finalEnergy = length_squared(driver.velocity)+length_squared(hit.impulse)
                + (1.02*1.02+0.70*0.70)/3*(hit.angularImpulseA*hit.angularImpulseA+hit.angularImpulseB*hit.angularImpulseB)
            XCTAssertLessThan(finalEnergy,64)
        }
    }

    func testRivalBrakesForBlockedStraightAndRestartsWhenClear() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var race = SprintRace(lap)
        let wallStation: Float = -11
        let gate = lap.track.section(wallStation)
        var player = lap.pose(at:wallStation)
        player.point = gate.across(1.12); player.forward = gate.forward; player.speed = 0
        var parked = player
        parked.point = gate.across(-1.12)
        let start = lap.track.section(-25)
        var follower = race.entrants[0]
        follower.distance = -25
        follower.speed = 7
        follower.pose = lap.pose(at:-25)
        follower.pose.speed = 7; follower.pose.point = start.point; follower.gridBox = nil
        follower.sync(Drive(lap,start:follower.pose,speed:7))
        let ref = lap.pose(at:wallStation)
        let offset = dot(parked.point-ref.point,left(gate.forward))
        let leader = RaceEntry(number:10,name:"Stopped",paint:0,pace:0,lane:offset,
                               distance:wallStation,speed:0,pose:parked,trafficLane:offset)
        race.entrants = [follower,leader]
        for _ in 0..<720 { race.advance(1/120,player:player) }
        XCTAssertLessThan(race.entrants[0].distance,wallStation-2)
        XCTAssertLessThan(race.entrants[0].speed,0.12)
        race.entrants.removeLast()
        for _ in 0..<480 { race.advance(1/120) }
        XCTAssertGreaterThan(race.entrants[0].distance,wallStation+2)
    }

    func testRivalLeavesAnOverlappingKartRoomThroughP1Corners() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        for turn in lap.track.corners {
            for playerSide in [turn.sign,-turn.sign] {
                var race = SprintRace(lap)
                var car = race.entrants[0]
                let start = turn.start-14, offset = playerSide*1.15
                car.distance = start
                car.gridBox = nil
                let pose = centred(lap,at:start,offset:-offset)
                car.sync(Drive(lap,start:pose,speed:8))
                let normal = left(lap.track.section(start).forward)
                car.trafficLane = dot(pose.point-lap.pose(at:start).point,normal)
                race.entrants = [car]
                // Keep the player's front axle alongside the rival's seat,
                // holding a fixed road-relative lane from entry through exit.
                func alongside(_ rival: RaceEntry) -> Pose {
                    var p = centred(lap,at:rival.pose.station-0.7,offset:offset)
                    p.speed = rival.speed
                    return p
                }
                for _ in 0..<1200 {
                    race.advance(1/120,player:alongside(race.entrants[0]))
                    let rival = race.entrants[0], player = alongside(rival)
                    if CarContact(rival.pose,velocity:rival.dynamics!.velocity,player,
                                  velocity:player.forward*player.speed,vehicle:.electric) != nil {
                        XCTFail("Closed the door at "+turn.code+" (player side \(playerSide), station \(rival.pose.station))")
                        break
                    }
                    if rival.distance >= turn.end+2 { break }
                }
                XCTAssertGreaterThanOrEqual(race.entrants[0].distance,turn.end+2,turn.code)
                // Once the opponent has cleared the corner, work back to the guide.
                let prior = race.entrants[0].trafficLane
                var clear = centred(lap,at:turn.end+29,offset:offset)
                clear.speed = 11
                race.advance(1/120,player:clear)
                XCTAssertNil(race.entrants[0].alongsideLane)
                XCTAssertEqual(race.entrants[0].trafficLane,prior,accuracy:2.1/120+0.001)
                for _ in 0..<280 { race.advance(1/120) }
                XCTAssertEqual(race.entrants[0].trafficLane,car.lane,accuracy:0.03)
            }
        }
    }

    func testRivalPassesStoppedPlayerWithoutBumperOverlap() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var race = SprintRace(lap)
        var car = race.entrants[0]
        car.distance = -22
        car.pose = lap.pose(at:car.distance)
        car.pose.point += left(lap.track.section(car.distance).forward)*car.lane
        car.gridBox = nil
        car.trafficLane = car.lane
        car.sync(Drive(lap,start:car.pose,speed:7))
        car.speed = 7; car.pose.speed = 7
        race.entrants = [car]
        var stopped = lap.pose(at:-11)
        stopped.point += left(lap.track.section(-11).forward)*car.lane
        stopped.speed = 0
        var flank: Float = 0
        for _ in 0..<720 {
            race.advance(1/120,player:stopped)
            let rival = race.entrants[0]
            if abs(rival.distance+11) < 1 { flank = max(flank,distance(stopped.point,rival.pose.point)) }
            if CarContact(rival.pose,velocity:rival.pose.forward*rival.speed,stopped,velocity:.zero,vehicle:.electric) != nil {
                XCTFail("Rival hit the stopped kart at station \(rival.distance), offset \(rival.trafficLane), position \(rival.pose.point) vs \(stopped.point)")
                break
            }
        }
        XCTAssertGreaterThan(race.entrants[0].distance,-5)
        XCTAssertGreaterThan(flank,1.4)
    }
}
