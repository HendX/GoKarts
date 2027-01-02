import XCTest
import simd
import ImageIO
import UniformTypeIdentifiers
@testable import RacingCore
@testable import Apex

final class DrivingEventTests: XCTestCase {
    func testQualifyingQueueHandoffAndMissedDeadline() throws {
        for reversed in [false,true] {
            let base = Circuit(.hindmarsh)
            let lap = Lap(reversed ? base.reversed() : base,.electric)
            let event = RaceMeeting.make(.grandPrix,opponents:7)
            var race = SprintRace(lap,format:.laps(2),grid:event.grid,qualifying:true)
            let pits = try XCTUnwrap(race.pits)
            race.entrants.removeAll() // Isolate each slot from stationary queue members.
            for i in 0..<8 {
                var d = Drive(lap)
                d.stageInPit(pits.slot(i))
                d.startClock(awaitBeam:true)
                d.thumbstickSteering = true
                race.time = 14
                for _ in 0..<1800 {
                    race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false)
                    if !d.inPitLane && lap.track.delta(pits.exit,d.pose.station) > 4 { break }
                }
                XCTAssertFalse(d.inPitLane)
                XCTAssertTrue(d.thumbstickSteering)
                XCTAssertTrue(d.awaitingTimingLine)
                XCTAssertNil(d.best)
                XCTAssertEqual(d.impactCount,0)
                XCTAssertGreaterThan(lap.track.delta(pits.exit,d.pose.station),4)
            }
            var abandoned = SprintRace(lap,format:.minutes(5),grid:event.grid,qualifying:true)
            var held = Drive(lap)
            abandoned.preparePlayer(&held)
            abandoned.time = 300+pits.grace
            abandoned.recordPlayer(from:0,distance:0,drive:held,dt:1/120)
            XCTAssertTrue(abandoned.missedReturn)
            XCTAssertNotNil(abandoned.playerFinish)
        }
    }

    func testMappedPitDepartureAndReturn() throws {
        let circuits = [Circuit(world:.portElliot),Circuit(world:.nuriootpa)] +
            Venue.monarto.kartLayouts.map { Circuit(kartLayout:$0) }
        for base in circuits {
            for reverse in [false,true] {
                let track = reverse ? base.reversed() : base
                let lap = Lap(track,track.worldCircuit == .portElliot ? .electric : .two)
                if base.worldCircuit == .nuriootpa && reverse {
                    XCTAssertNil(QualifyingPits(lap))
                    continue
                }
                var race = SprintRace(lap,withRivals:false,qualifying:true)
                let pits = try XCTUnwrap(race.pits)
                for slot in 0..<8 {
                    var d = Drive(lap)
                    d.stageInPit(pits.slot(slot))
                    d.startClock(awaitBeam:true)
                    d.thumbstickSteering = true
                    XCTAssertTrue(d.inPitLane)
                    for _ in 0..<1800 {
                        race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false)
                        if !d.inPitLane && track.delta(pits.exit,d.pose.station)>5 { break }
                    }
                    XCTAssertFalse(d.inPitLane)
                    XCTAssertGreaterThan(track.delta(pits.exit,d.pose.station),5)
                    XCTAssertEqual(d.impactCount,0)
                    XCTAssertTrue(d.thumbstickSteering)
                    XCTAssertNil(d.best)
                }
                var arrival = Drive(trialApproach:lap,at:pits.entry-14,speed:7)
                for _ in 0..<900 {
                    guard let input = pits.approach(arrival) else { break }
                    arrival.advance(1/120,input,digital:false)
                    if pits.returned(arrival) { break }
                }
                XCTAssertTrue(pits.returned(arrival))
                XCTAssertEqual(arrival.impactCount,0)
            }
        }
    }

    func testPortElliotQueueStraddlesTimingLine() throws {
        let lap = Lap(Circuit(world:.portElliot),.electric)
        var race = SprintRace(lap,format:.laps(2),grid:[27,1,2,3,4,5,6,7],qualifying:true)
        for _ in 0..<120*25 { race.advance(1/120) }
        for car in race.entrants {
            let drive = try XCTUnwrap(car.dynamics)
            XCTAssertFalse(drive.inPitLane)
            XCTAssertTrue(drive.awaitingTimingLine)
            XCTAssertLessThan(car.distance,0)
            XCTAssertEqual(car.gate,1)
        }
    }

    func testQueueBeyondExitAndBriefOpening() throws {
        let lap = Lap(Circuit(world:.portElliot),.four)
        var race = SprintRace(lap,grid:[27,1],qualifying:true)
        let pits = try XCTUnwrap(race.pits)
        var d = Drive(lap)
        race.preparePlayer(&d)
        func tick(_ gap: Float,_ count: Int) {
            race.entrants[0].sync(Drive(trialApproach:lap,at:pits.exit+gap,speed:0))
            for _ in 0..<count { race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false) }
        }
        tick(7,120)
        XCTAssertTrue(race.waitingForTraffic)
        tick(14,30)
        XCTAssertTrue(race.waitingForTraffic)
        tick(3,120)
        XCTAssertEqual(d.pose.speed,0)
        tick(14,55)
        XCTAssertFalse(race.waitingForTraffic)
        XCTAssertGreaterThan(d.pose.speed,0)
    }

    func testQualifyingSettlementAllowsAnInLapAndRemainsBounded() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var race = SprintRace(lap,qualifying:true)
        race.time = 26
        XCTAssertFalse(race.settled(since:0))
        race.time = race.settlementLimit+1
        XCTAssertTrue(race.settled(since:0))
        XCTAssertFalse(race.entrants.contains { $0.returned })
        var ordinary = SprintRace(lap)
        ordinary.time = 25
        XCTAssertTrue(ordinary.settled(since:0))
    }

    func testLongQualifyingWithoutPitReturnHasTimeForTheField() {
        let lap = Lap(Circuit(world:.leMans),.two)
        var race = SprintRace(lap,qualifying:true)
        XCTAssertNil(race.returnProgress)
        race.time = 25
        XCTAssertFalse(race.settled(since:0))
        XCTAssertEqual(race.settlementLimit,min(120,lap.duration))
        race.time = 120
        XCTAssertTrue(race.settled(since:0))
        XCTAssertEqual(SprintRace(lap).settlementLimit,25)
    }

    func testMergeHoldAndRelease() throws {
        let lap = Lap(Circuit(world:.portElliot),.electric)
        var race = SprintRace(lap,grid:[27,1],qualifying:true)
        let pits = try XCTUnwrap(race.pits)
        var d = Drive(lap)
        race.preparePlayer(&d)
        let approaching = Drive(rolling:lap,at:pits.exit-9)
        race.entrants[0].sync(approaching)
        for _ in 0..<240 { race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false) }
        XCTAssertTrue(race.waitingForTraffic)
        XCTAssertTrue(d.inPitLane)
        XCTAssertFalse(d.inReverse)
        race.entrants[0].sync(Drive(rolling:lap,at:pits.exit+12))
        for _ in 0..<600 {
            race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false)
            if !d.inPitLane { break }
        }
        XCTAssertFalse(race.waitingForTraffic)
        XCTAssertFalse(d.inPitLane)
        XCTAssertEqual(d.impactCount,0)
    }

    func testPitDropSurvivesSaveButDoesNotRewriteQualifyingTimes() throws {
        let rules = RaceMeeting.Rules(qualifier:.five)
        var event = RaceMeeting.make(.custom,rules:rules)
        XCTAssertTrue(event.recordQualifying(round:0,best:[27:20,1:21,2:22],pitDrop:3))
        XCTAssertEqual(event.grid,[1,2,3,27])
        XCTAssertEqual(event.report?.rows.last?.finish,1)
        XCTAssertEqual(event.report?.rows.last?.next,4)
        let saved = try XCTUnwrap(MobileMeetingSave(event,track:.kart(.hindmarsh),difficulty:.club,laps:3,night:false))
        let copy = try PropertyListDecoder().decode(MobileMeetingSave.self,from:PropertyListEncoder().encode(saved))
        XCTAssertEqual(copy.restore(for:.kart(.hindmarsh)),event)
        XCTAssertTrue(event.record(round:1,finishers:[27,1,2,3]))
        XCTAssertEqual(event.grid,[1,27,2,3])
        XCTAssertEqual(event.report?.pitDrop,0)
    }

    func testCornerCheckFollowsYaw() {
        for sign: Float in [-1,1] {
            var d = Drive(Lap(Circuit(.hindmarsh),.electric))
            d.advance(0.55,Controls(steering:sign,gas:1),digital:false)
            XCTAssertEqual(d.checkSide,-sign)
        }
    }

    func testTimedQualifyingDoesNotConsumeRaceDistanceOrScoreTheRelease() {
        let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        for (rule,minutes) in [(RaceMeeting.Rules.Qualifier.five,5),(.ten,10),(.fifteen,15)] {
            var event = RaceMeeting.make(.custom,rules:.init(qualifier:rule))
            XCTAssertEqual(RaceFormat.laps(3).session(event),.minutes(minutes))
            let run = SoloRun(course:course,racing:true,laps:minutes,difficulty:.club,storage:nil,
                              grid:event.grid,timed:true,qualifying:true)
            let field = run.field!
            XCTAssertEqual(field.entrants.map(\.reaction).sorted(),[0,1.5,3])
            XCTAssertEqual(field.launch(Controls(gas:1)).gas,0)
            XCTAssertTrue(run.drive.inPitLane)
            XCTAssertTrue(field.entrants.allSatisfy { $0.dynamics?.inPitLane == true })
            XCTAssertTrue(run.drive.awaitingTimingLine)
            for _ in 0..<360 { run.advance(1/60,input:Controls(gas:1)) }
            XCTAssertEqual(run.drive.elapsed,0)
            XCTAssertEqual(run.drive.pose.speed,0)
            XCTAssertNil(run.drive.best)
            XCTAssertTrue(event.recordQualifying(round:0,best:[1:22,27:21]))
            XCTAssertEqual(RaceFormat.laps(3).session(event),.laps(3))
            XCTAssertEqual(event.grid.first,27)
        }
    }

    func testPadDrivesMenusPausesAndRestoresCameraOnRelease() throws {
        let s = Session.mainMenu(storage:nil)
        var pad = PadState()
        func input(_ dt: Float = 0.016) { s.handlePad(pad,time:42,dt:dt) }
        var selections = 0
        let first = PadTarget(id:UUID(),rect:CGRect(x:0,y:0,width:100,height:30),preferred:true) { selections += 1 }
        let second = PadTarget(id:UUID(),rect:CGRect(x:0,y:50,width:100,height:30),preferred:false) { s.chooseMode(.race) }
        s.nav.install([first,second])
        pad.y = -1; input()
        XCTAssertEqual(s.nav.focus,second.id)
        pad.confirm = true; input(); input()
        XCTAssertEqual(s.source,.gamepad)
        XCTAssertEqual(s.menu,[.home,.tracks])
        XCTAssertEqual(selections,0)
        s.enterGarage(); s.startEvent()
        pad = PadState(); input()
        let camera = s.camera
        pad.view = true; input(); input()
        XCTAssertNotEqual(camera,s.camera)
        let selected = s.camera
        pad.back = true; input()
        XCTAssertTrue(s.lookingBack)
        s.advanceDrive(0.04,Controls(),digital:false)
        XCTAssertEqual(s.drivingScene.rearTurn,0.25,accuracy:0.001)
        // Release mid-turn should retrace the sweep without snapping.
        pad.back = false; input()
        s.advanceDrive(0.02,Controls(),digital:false)
        XCTAssertEqual(s.drivingScene.rearTurn,0.125,accuracy:0.001)
        pad.back = true; input()
        for _ in 0..<4 { s.advanceDrive(0.04,Controls(),digital:false) }
        XCTAssertTrue(s.drivingScene.lookingBack)
        let rear = s.drivingScene.frame(1).ahead
        // A rival can be alongside on this grid. Check the live bearing
        // and verify the straight-back fallback independently.
        let aim = s.rearAim
        let facing = -s.pose.forward*cos(aim)+left(s.pose.forward)*sin(aim)
        XCTAssertGreaterThan(dot(V(rear.x,rear.y),facing),0.98)
        var clear = s.drivingScene
        clear.racers = []
        clear.rearAim = 0
        let straight = clear.frame(1).ahead
        XCTAssertLessThan(dot(V(straight.x,straight.y),s.pose.forward),-0.98)
        pad.back = false; input()
        XCTAssertFalse(s.lookingBack)
        for _ in 0..<4 { s.advanceDrive(0.04,Controls(),digital:false) }
        XCTAssertEqual(s.drivingScene.rearTurn,0)
        XCTAssertEqual(s.camera,selected)
        pad.left = true; input(0.175)
        XCTAssertEqual(s.liveLean,-0.25,accuracy:0.001)
        pad.right = true; input()
        XCTAssertEqual(s.liveLean,0)
        pad.left = false; input(0.35)
        XCTAssertEqual(s.liveLean,0.5,accuracy:0.001)
        s.advanceDrive(s.raceEvent!.countdown-1,Controls(gas:1),digital:false)
        pad.menu = true; input()
        XCTAssertEqual(s.menu,[.pause]); XCTAssertEqual(s.liveLean,0)
        s.advanceDrive(3,Controls(gas:1),digital:false)
        XCTAssertEqual(s.raceEvent?.countdown,1)
        XCTAssertEqual(s.drive.elapsed,0)
        pad = PadState(); input()
        s.menu.append(.settings)
        pad.menu = true; input()
        XCTAssertTrue(s.running); XCTAssertTrue(s.menu.isEmpty)
        s.advanceDrive(1.25,Controls(gas:0.6),digital:false)
        XCTAssertEqual(s.raceEvent?.time,0.25)
        // Pausing with the throttle held during red lights must not clear the launch penalty.
        XCTAssertEqual(s.raceEvent?.launchMessage,"Early throttle")
        XCTAssertEqual(s.drive.pose.input.gas,0.6 * 0.36,accuracy:0.001)
        s.restartEvent()
        XCTAssertEqual(s.raceEvent?.countdown,3)
        XCTAssertEqual(s.raceEvent?.entrants.count,3)
        XCTAssertEqual(s.drive.elapsed,0)
    }

    func testHighlightPreviewsWithoutConfirmingOrRebuildingTheCourse() {
        let s = Session.mainMenu(storage:nil)
        var confirmed = 0
        let home = PadTarget(id:UUID(),rect:.zero,preferred:true) { confirmed += 1 }
        s.nav.install([home])
        XCTAssertEqual(s.nav.focus,home.id)
        XCTAssertFalse(s.nav.showPadHints)
        s.chooseMode(.trial)
        let course = s.course
        let row = CGRect(x:12,y:10,width:150,height:40)
        let first = PadTarget(id:UUID(),rect:row,preferred:true) {}
        let site = PadTarget(id:UUID(),rect:row.offsetBy(dx:0,dy:48),preferred:false,
                             highlight:{ s.browseSite(.layout(.bendGP)) }) { s.enterGarage() }
        s.nav.install([first,site])
        s.nav.step(SIMD2(0,1))
        XCTAssertEqual(s.eventTrack,.layout(.bendGP))
        XCTAssertEqual(s.menu.last,.tracks)
        s.pickTrack(.layout(.bendSprint))
        s.nav.point(at:first.id)
        s.nav.point(at:site.id)
        XCTAssertEqual(s.eventTrack,.layout(.bendSprint))
        XCTAssertTrue(s.course === course)
        s.nav.activate()
        XCTAssertEqual(s.menu.last,.vehicles)
        let garage = s.course
        let kart = PadTarget(id:UUID(),rect:row.offsetBy(dx:0,dy:48),preferred:false,
                             highlight:{ s.selectedVehicle = .two }) { s.startEvent() }
        s.nav.install([first,kart])
        s.nav.point(at:kart.id)
        s.nav.install([first,kart])
        XCTAssertEqual(s.selectedVehicle,.two)
        XCTAssertTrue(s.course === garage)
        XCTAssertFalse(s.running)
        s.nav.activate()
        XCTAssertEqual(s.track.kartLayout,.bendSprint)
        XCTAssertEqual(s.vehicle,.two)
        XCTAssertTrue(s.running)
        XCTAssertEqual(confirmed,0)
    }

    func testCockpitKeepsItsHeadingAndFieldOfViewOnSteeringInput() {
        let track = Circuit(.hindmarsh)
        for v in [Vehicle.electric,.rt8,.formula] {
            let lap = Lap(track,v)
            var p = lap.pose(at:15)
            p.speed = 1
            func cockpit(_ motion: Motion) -> Frame {
                Frame(.driver,p,v,track,1.6,motion,Driver(motion,v,.neutral),framing:CircuitFraming(track))
            }
            let steady = cockpit(Motion())
            var m = Motion()
            m.look = 0.58; m.lateral = 14; m.braking = 12; m.roll = 0.13; m.vibration = 0.02
            m.roadAngle = -0.24
            p.speed = v == .formula ? 77 : 18
            let turning = cockpit(m)
            XCTAssertEqual(steady.eye,turning.eye)
            XCTAssertEqual(steady.right,turning.right)
            XCTAssertEqual(steady.above,turning.above)
            XCTAssertEqual(steady.ahead,turning.ahead)
            m.torsoShift = 1
            let lean = cockpit(m)
            XCTAssertEqual(distance(steady.eye,lean.eye),v == .formula ? 0 : 0.035,accuracy:0.0001)
            XCTAssertLessThan(distance(steady.ahead,lean.ahead),0.00001)
        }
    }

    func testMapHoldsBothRoadEdgesInsideItsOwnViewport() {
        let elevation = TerrainGrid(side:3,spacing:130,heights:[0,0,0,9,12,15,12,16,20])
        for choice in EventTrack.all {
            let track = choice.circuit(reverse:choice.isMonarto,terrain:elevation)
            let bounds = CircuitFraming(track)
            let pose = Lap(track,choice.recommended).pose(at:0)
            let rider = Driver(Motion(),choice.recommended,.neutral)
            for aspect: Float in [0.75,1.42,1.85,3.4] {
                let frame = Frame(.map,pose,choice.recommended,track,aspect,Motion(),rider,framing:bounds)
                var maxCoordinate: Float = 0
                for section in track.road {
                    for side: Float in [-1,1] {
                        let edge = section.across(side*(track.width/2+track.kerbWidth))
                        let ray = Q(edge.x-frame.eye.x,edge.y-frame.eye.y,track.height(at:edge)-frame.eye.z,0)
                        let scale = frame.eye.w/dot(ray,frame.ahead)
                        maxCoordinate = max(maxCoordinate,abs(dot(ray,frame.right)*scale/aspect),abs(dot(ray,frame.above)*scale))
                    }
                }
                XCTAssertLessThan(maxCoordinate,0.96,"\(choice.name), aspect \(aspect)")
                XCTAssertGreaterThan(maxCoordinate,0.45,"\(choice.name), aspect \(aspect)")
            }
        }
    }

    func testStickPresetsAndHandwheelTravelAcrossSpeed() throws {
        let responses = StickResponse.allCases
        for response in responses {
            XCTAssertEqual(response.demand(0.07),0)
            XCTAssertEqual(response.demand(-0.61),-response.demand(0.61))
            XCTAssertEqual(response.demand(1),1,accuracy:0.00001)
            var steering: Float = 1
            for _ in 0..<35 { steering = response.steering(-0.45,from:steering,dt:1/120) }
            XCTAssertEqual(steering,response.demand(-0.45),accuracy:abs(response.demand(-0.45))*0.03)
            for _ in 0..<32 { steering = response.steering(0,from:steering,dt:1/120) }
            XCTAssertEqual(steering,0,accuracy:0.004)
        }
        for (a,b) in zip(responses,responses.dropFirst()) {
            XCTAssertLessThan(a.demand(0.5),b.demand(0.5))
        }
        for vehicle in [Vehicle.electric,.formula] {
            let lap = Lap(Circuit(.outdoor),vehicle)
            var rack = [Float](), wheel = [Float]()
            for speed: Float in [4,vehicle == .formula ? 70 : 15] {
                var d = Drive(lap,start:lap.pose(at:0),speed:speed)
                d.thumbstickSteering = true
                d.advance(0.3,Controls(steering:0.8),digital:false)
                rack.append(abs(d.motion.roadAngle))
                wheel.append(vehicle.handwheelAngle(input:d.pose.input.steering))
            }
            XCTAssertLessThan(rack[1],rack[0]*0.55)
            XCTAssertGreaterThan(wheel[1],0.78)
            XCTAssertEqual(wheel[0],wheel[1],accuracy:0.002)
        }
        let name = "apex.pad.test."+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { storage.removePersistentDomain(forName:name) }
        let s = Session.mainMenu(storage:storage)
        XCTAssertEqual(s.stickResponse,.low)
        s.stickResponse = .veryLow
        XCTAssertEqual(Session.mainMenu(storage:storage).stickResponse,.veryLow)
        let plan = FormulaPlan(FormulaSetup())
        var player = FormulaRun(plan), demo = FormulaRun(plan,strategy:.early)
        player.options(aero:false,boost:false,sensitivity:1,stick:.veryLow)
        demo.options(aero:false,boost:false,sensitivity:1,stick:.veryLow)
        XCTAssertTrue(player.drive.thumbstickSteering)
        XCTAssertEqual(player.drive.stickResponse,.veryLow)
        XCTAssertFalse(demo.drive.thumbstickSteering)
    }

    func testCleanLapHistorySurvivesRacesAndRelaunch() throws {
        let name = "apex.events.test."+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { storage.removePersistentDomain(forName:name) }
        let s = Session.mainMenu(storage:storage)
        func run(_ mode: GameMode, laps: Int) {
            s.chooseMode(mode); s.enterGarage(); s.startEvent()
            let lap = s.course.lap
            for _ in 0..<(60*50*laps+300) {
                let p = s.drive.pose
                let d = lap.pose(at:p.station+3.6).point-p.point
                let angle = atan(2*lap.vehicle.wheelbase*dot(d,left(p.forward))/max(1,length_squared(d)))
                let target = lap.pose(at:p.station+p.speed*0.15).speed*0.9
                let error = target-p.speed
                s.advanceDrive(1/60,Controls(steering:-angle/0.46,gas:clamp(0.2+error),brake:clamp(-error-0.22)),digital:false)
                if s.drive.laps == laps { break }
            }
            XCTAssertEqual(s.drive.laps,laps)
        }
        run(.trial,laps:1)
        let best = try XCTUnwrap(s.trial.records.fastest.first)
        XCTAssertEqual(s.trial.lastColours,[.purple,.purple,.purple])
        XCTAssertEqual(s.trial.lapColour,.purple)
        for i in 0..<3 {
            let showing = try XCTUnwrap(s.trial.displayedSector(i,elapsed:3.9))
            XCTAssertEqual(showing.0,best.sectors[i],accuracy:0.001)
            XCTAssertNil(s.trial.displayedSector(i,elapsed:4.01))
        }
        XCTAssertEqual(best.sectors.reduce(0,+),best.time,accuracy:0.002)
        s.leaveEvent()
        run(.race,laps:3)
        XCTAssertEqual(s.menu,[.finish])
        XCTAssertFalse(s.playing)
        XCTAssertNotNil(s.raceEvent?.playerFinish)
        let history = s.trial.records.fastest.map(\.time)
        XCTAssertTrue(history.contains(best.time))
        XCTAssertEqual(history.count,1+s.trial.sessionBests.fastest.count)
        s.leaveEvent()
        s.chooseMode(.trial); s.enterGarage(); s.startEvent(); s.pauseMenu()
        XCTAssertEqual(s.trial.records.fastest.map(\.time),history)
        let relaunched = Session.mainMenu(storage:try XCTUnwrap(UserDefaults(suiteName:name)))
        relaunched.chooseMode(.trial); relaunched.enterGarage(); relaunched.startEvent()
        XCTAssertEqual(relaunched.trial.records.fastest.map(\.time),history)
    }

    func testFirstCleanSectorPersistsBeforeTheLapAndStaysWithItsCombination() throws {
        let domain = "apex.sectors."+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:domain))
        defer { storage.removePersistentDomain(forName:domain) }
        let s = Session.mainMenu(storage:storage)
        s.chooseMode(.trial); s.enterGarage(); s.startEvent()
        let lap = s.course.lap
        for _ in 0..<4000 where s.trial.splits.isEmpty {
            let p = s.drive.pose
            let d = lap.pose(at:p.station+3.6).point-p.point
            let angle = atan(2*lap.vehicle.wheelbase*dot(d,left(p.forward))/max(1,length_squared(d)))
            let error = lap.pose(at:p.station+p.speed*0.15).speed*0.88-p.speed
            s.advanceDrive(1/60,Controls(steering:-angle/0.46,gas:clamp(0.2+error),brake:clamp(-error-0.22)),digital:false)
        }
        XCTAssertEqual(s.trial.sectorColours,[.purple,nil,nil])
        let saved = TimeTrial(Drive(lap),storage:storage)
        XCTAssertEqual(saved.records.sectorBests[0],try XCTUnwrap(s.trial.splits.first))
        XCTAssertTrue(saved.records.fastest.isEmpty)
        for other in [Lap(lap.track.reversed(),lap.vehicle),Lap(lap.track,.four),Lap(Circuit(world:.canary),lap.vehicle)] {
            XCTAssertEqual(TimeTrial(Drive(other),storage:storage).records.sectorBests,[nil,nil,nil])
        }
    }

    func testTopTenAndSectorClassification() {
        var records = LapRecords()
        for i in 1...13 {
            let t = Float(25+i)
            records.insert(TimedLap(time:t,sectors:[8,8,t-16]))
        }
        records.insert(TimedLap(time:19,sectors:[2,3,4]))
        XCTAssertEqual(records.fastest.map(\.time),Array(26...35).map(Float.init))
        XCTAssertEqual(records.sectorBests,[8,8,10])
        XCTAssertEqual(SplitColour.compare(8,personal:10,overall:9),.purple)
        XCTAssertEqual(SplitColour.compare(9.4,personal:10,overall:9),.green)
        XCTAssertEqual(SplitColour.compare(10.0002,personal:10,overall:9),.yellow)
        XCTAssertEqual(SplitColour.compare(8,personal:10,overall:9,valid:false),.invalid)
    }

    func testChaseFiltersRapidCorrectionsAndWraps() throws {
        var m = Motion()
        m.followChase(unit(0),dt:1/120)
        for _ in 0..<8 { m.followChase(unit(0.24),dt:1/120) }
        XCTAssertLessThan(abs(try XCTUnwrap(m.chaseDirection).y),0.035)
        for _ in 0..<180 { m.followChase(unit(.pi/2),dt:1/120) }
        XCTAssertGreaterThan(dot(try XCTUnwrap(m.chaseDirection),unit(.pi/2)),0.999)
        var seam = Motion()
        seam.followChase(unit(.pi-0.03),dt:1/120)
        for _ in 0..<80 {
            seam.followChase(unit(-.pi+0.03),dt:1/120)
            XCTAssertLessThan(try XCTUnwrap(seam.chaseDirection).x,-0.99)
        }
    }

    func testPadKartAtLowSpeedAndThroughFirstLeft() {
        let track = Circuit(.hindmarsh), lap = Lap(track,.electric), turn = track.corners[0]
        let approach = lap.pose(at:turn.start-19), limit = track.speedLimit(.electric)
        for gas: Float in [0.9,1,0] {
            var d = Drive(lap,start:approach,speed:limit)
            d.thumbstickSteering = true
            var cleared = false, minimum = limit
            for _ in 0..<550 {
                let station = d.pose.station
                if track.delta(turn.end,station) > 3 { cleared = true; break }
                let delta = lap.pose(at:station+5).point-d.pose.point
                let curve = 2*dot(left(d.pose.forward),delta)/length_squared(delta)
                let steering = clamp(-1.06*curve*d.pose.speed*d.pose.speed/(lap.vehicle.lateral(d.pose.speed)*track.venue.grip),-1,1)
                let zone = track.delta(turn.start-8,station)
                let throttle = zone > 0 && zone < (gas == 0 ? 7 : 45) ? gas : 1
                d.advance(1/120,Controls(steering:steering,gas:throttle),digital:false)
                minimum = min(minimum,d.pose.speed)
            }
            XCTAssertTrue(cleared); XCTAssertFalse(d.touchedWall)
            XCTAssertGreaterThan(minimum*3.6,gas == 0 ? 45 : 48)
            XCTAssertLessThan(d.pose.input.brake,0.001)
        }
        var stick = Drive(lap,start:approach,speed:5.5)
        stick.thumbstickSteering = true
        var rack = Drive(lap,start:approach,speed:5.5)
        let input = Controls(steering:0.8,gas:0.5)
        stick.advance(0.26,input,digital:false); rack.advance(0.26,input,digital:false)
        XCTAssertLessThan(abs(stick.frontTyres.slip),abs(rack.frontTyres.slip)*0.75)
        XCTAssertGreaterThan(abs(stick.yawRate),0.25)
        XCTAssertLessThan(abs(stick.sideslip),0.09)
        var drift = Drive(lap,start:approach,speed:4)
        drift.thumbstickSteering = true
        drift.advance(0.35,Controls(steering:0.04),digital:false)
        XCTAssertEqual(drift.motion.roadAngle,0)
    }

    func testTerrariumOrientationAndGravityInBothDirections() throws {
        // Encode a synthetic north-rising DEM using the public Terrarium format.
        var bytes = [UInt8]()
        for y in 0..<256 {
            for _ in 0..<256 { bytes += [128,UInt8(255-y),64,255] }
        }
        let provider = try XCTUnwrap(CGDataProvider(data:Data(bytes) as CFData))
        let image = try XCTUnwrap(CGImage(width:256,height:256,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:1024,
             space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
             provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent))
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data,UTType.png.identifier as CFString,1,nil))
        CGImageDestinationAddImage(dest,image,nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        let grid = try XCTUnwrap(CircuitTerrainStore.decode(data as Data,site:.monarto))
        XCTAssertNil(CircuitTerrainStore.decode(Data(),site:.monarto))
        for site in [CircuitTerrainStore.Site.bend,.adelaide] {
            let terrain = try XCTUnwrap(CircuitTerrainStore.decode(data as Data,site:site))
            XCTAssertEqual(terrain.height(V(0,48)),1.54,accuracy:0.05)
            XCTAssertEqual(terrain.height(V(48,0)),0,accuracy:0.001)
        }
        var speeds = [Float]()
        for reverse in [false,true] {
            var track = Circuit(kartLayout:.monartoA,anticlockwise:reverse)
            track.terrain = grid
            let straight = track.section(0)
            let grade = dot(track.gradient(at:straight.point),straight.forward)
            XCTAssertEqual(grade,reverse ? -0.032 : 0.032,accuracy:0.002)
            let lap = Lap(track,.four)
            var p = lap.pose(at:0); p.point = straight.point; p.forward = straight.forward
            var d = Drive(lap,start:p,speed:10)
            d.advance(0.5,Controls(),digital:false)
            speeds.append(d.pose.speed)
        }
        XCTAssertGreaterThan(speeds[1]-speeds[0],0.27)
    }

    func testLinePaletteAndTachometer() {
        XCTAssertEqual(pedalTint(0),coastTint)
        XCTAssertGreaterThan(coastTint.y,coastTint.x)
        XCTAssertGreaterThan(coastTint.z,0.85)
        XCTAssertGreaterThan(pedalTint(0.25).x,pedalTint(0.9).x)
        XCTAssertGreaterThan(pedalTint(-0.12).x,pedalTint(-0.12).y)
        XCTAssertGreaterThan(pedalTint(-0.2).y,pedalTint(-1).y)
        XCTAssertNil(Vehicle.electric.kartRPM(speed:10,throttle:1))
        XCTAssertGreaterThan(Vehicle.rt8.kartRPM(speed:17,throttle:1)!,Vehicle.rt8.kartRPM(speed:6,throttle:1)!)
    }
}

extension DrivingEventTests {
    func testRainSessionKeepsLapGhostAndSplitsWithMatchingConditionsOnRelaunch() throws {
        let domain = "apex.rain-records."+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:domain))
        defer { storage.removePersistentDomain(forName:domain) }
        var track = Circuit(.saltpan)
        track.conditions = .init(.wet,tyres:.rain,timeOfDay:.morning)
        let lap = Lap(track,.electric)
        var car = Drive(lap)
        let trial = TimeTrial(car,pace:.solo,storage:storage)
        for _ in 0..<12000 {
            let p = car.pose, aim = lap.pose(at:p.station+3.2).point-p.point
            let steer = -atan(2*lap.vehicle.wheelbase*dot(aim,left(p.forward))/max(1,length_squared(aim)))/0.46
            let err = lap.pose(at:p.station+2).speed*0.80-p.speed
            let n = car.laps
            car.advance(1/60,Controls(steering:steer,gas:clamp(0.2+err),brake:clamp(-err-0.2)),digital:false)
            trial.update(car,finished:car.laps>n)
            if car.laps==2 { break }
        }
        let best = try XCTUnwrap(trial.records.fastest.first)
        let reopened = try XCTUnwrap(UserDefaults(suiteName:domain))
        func saved(_ track: Circuit,_ model: Vehicle = .electric) -> TimeTrial {
            TimeTrial(Drive(Lap(track,model)),storage:reopened)
        }
        let again = saved(track)
        XCTAssertEqual(again.records.fastest.first?.time,best.time)
        XCTAssertEqual(again.records.sectorBests,trial.records.sectorBests)
        XCTAssertNotNil(again.best)
        XCTAssertEqual(again.latest?.duration,car.lastTime)
        again.choose(.last)
        XCTAssertEqual(again.opponent?.duration,car.lastTime)
        again.choose(.personal)
        XCTAssertEqual(again.opponent?.duration,best.time)
        XCTAssertNotNil(again.ghost(1))
        XCTAssertTrue(saved(track,.four).records.fastest.isEmpty)
        for conditions in [TrackConditions(),.init(.wet,tyres:.slick,timeOfDay:.morning),.init(.wet,tyres:.rain,timeOfDay:.dusk)] {
            track.conditions = conditions
            let other = saved(track)
            XCTAssertTrue(other.records.fastest.isEmpty)
            XCTAssertEqual(other.records.sectorBests,[nil,nil,nil])
            XCTAssertNil(other.best)
        }
    }
}

extension DrivingEventTests {
    func testCachedKartBodyworkMatchesTheArticulatedRender() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        let p = lap.pose(at:27), motion = lap.motion(at:27)
        let rider = Driver(motion,.electric,.neutral)
        let live = Mesh(), cached = Mesh(), cache = KartShellCache()
        live.buildVehicle(p,.electric,.driver,motion,.neutral,rider)
        cached.buildVehicle(p,.electric,.driver,motion,.neutral,rider,shells:cache)
        XCTAssertEqual(live.vertices.count,cached.vertices.count)
        for i in stride(from:0,to:live.vertices.count,by:31) {
            let a = live.vertices[i], b = cached.vertices[i]
            XCTAssertLessThan(distance(P(a.position.x,a.position.y,a.position.z),P(b.position.x,b.position.y,b.position.z)),0.00002)
            XCTAssertLessThan(distance(a.normal,b.normal),0.00002)
            XCTAssertEqual(a.color,b.color)
        }
        let body = cache.body(.electric,paint:lime,braking:false,number:27)
        XCTAssertTrue(body === cache.body(.electric,paint:lime,braking:false,number:27))
        XCTAssertFalse(body === cache.body(.four,paint:lime,braking:false,number:27))
    }

    func testBarrierShadowFallsAwayFromTheLightAndTyreBoreIsOpen() {
        let track = Circuit(.hindmarsh), lap = Lap(track,.electric), p = lap.pose(at:0)
        let m = Motion(), rider = Driver(m,.electric,.neutral)
        let frame = Frame(.driver,p,.electric,track,1.6,m,rider,framing:CircuitFraming(track))
        let wall = Mesh()
        wall.box(P(0,0,1),P(0.4,1.8,2),graphite)
        let shadow = PreviewShadow(frame,casters:[wall])
        XCTAssertGreaterThan(shadow.coverage(P(0.43,0.30,0)),0.9)
        XCTAssertLessThan(shadow.coverage(P(-0.45,-0.3,0)),0.1)
        let tyre = Mesh()
        tyre.barrierTyre(.zero,axle:up,radius:0.34,halfWidth:0.18)
        XCTAssertTrue(tyre.vertices.allSatisfy { length(V($0.position.x,$0.position.y))>=0.34*0.52 })
    }
}

extension DrivingEventTests {
    func testSurfaceMaterialsShipAndFilterToNeutralAtDistance() throws {
        let atlas = try XCTUnwrap(SurfaceAtlas.shared)
        XCTAssertEqual(atlas.levels.count,9)
        for layer in 0..<SurfaceAtlas.slices {
            let uv = V(0.123,0.781)
            XCTAssertEqual(atlas.sample(uv,slice:layer,lod:0),atlas.sample(uv+V(-2,3),slice:layer,lod:0))
            let far = atlas.sample(uv,slice:layer,lod:8)
            XCTAssertEqual(far.y,0.5,accuracy:0.03)
            XCTAssertEqual(far.z,0.5,accuracy:0.03)
        }
        XCTAssertNotEqual(atlas.sample(.zero,slice:0,lod:0),atlas.sample(.zero,slice:1,lod:0))
    }
}

extension DrivingEventTests {
    func testIndoorReflectionFollowsFiniteEmitterGridInBothDirections() {
        for track in [Circuit(.hindmarsh),Circuit(deckRoute:.wandsworth),Circuit(world:.dubai),Circuit(.indoor)] {
            let hall = HallLighting(track), reverse = HallLighting(track.reversed())
            XCTAssertEqual(hall.grid,reverse.grid)
            XCTAssertEqual(hall.fixtures,reverse.fixtures)
            let center = P(hall.grid.x,hall.grid.y,0)
            let gap = center+P(hall.grid.z/2,hall.grid.w/2,0)
            XCTAssertGreaterThan(hall.irradiance(center),hall.irradiance(gap)+0.20)
            XCTAssertGreaterThan(hall.reflection(center,up,blur:0.022),0.5)
            XCTAssertLessThan(hall.reflection(gap,up,blur:0.022),0.02)
            XCTAssertEqual(hall.reflection(center,-up,blur:0.022),0)
            XCTAssertLessThan(hall.irradiance(center-P(60,0,0)),0.05)
            let mesh = Mesh()
            mesh.ceilingLights(hall)
            XCTAssertTrue(mesh.vertices.contains { $0.color.w==15 && abs($0.position.z-hall.fixtures.z)<0.025 })
        }
    }
}


extension DrivingEventTests {
    func testInvalidFlagPersistsAfterNoticeAndNextLapRearmsIt() throws {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var drive = Drive(lap)
        let trial = TimeTrial(drive), race = TimeTrial(drive,race:true)
        for _ in 0..<8000 {
            let pose = drive.pose
            let aim = lap.pose(at:pose.station+2.4).point-pose.point
            let steer = -atan(2*lap.vehicle.wheelbase*dot(aim,left(pose.forward))/max(1,length_squared(aim)))/0.46
            drive.advance(1/60,Controls(steering:steer,gas:pose.speed < 6 ? 1 : 0),digital:false)
            trial.update(drive,finished:false)
            race.update(drive,finished:false)
            if drive.distanceRun > lap.track.length-0.19 { break }
        }
        XCTAssertTrue(drive.contactSectors.isEmpty)
        drive.carContact(displacement:.zero,impulse:.zero,closing:1)
        XCTAssertEqual(drive.invalidNoticeRemaining,2)
        drive.advance(0.05,Controls(),digital:false)
        // A late infringement stays readable over the stripe, but the new lap is clean.
        XCTAssertEqual(drive.laps,1)
        XCTAssertTrue(drive.contactSectors.isEmpty)
        XCTAssertFalse(drive.lastWasClean)
        trial.update(drive,finished:true)
        race.update(drive,finished:true)
        let trialSplit = try XCTUnwrap(trial.displayedSector(2,elapsed:drive.elapsed))
        let raceSplit = try XCTUnwrap(race.displayedSector(2,elapsed:drive.elapsed))
        XCTAssertEqual(trialSplit.0,raceSplit.0)
        XCTAssertEqual(trialSplit.1,.invalid)
        XCTAssertNil(raceSplit.1)
        XCTAssertTrue(race.records.fastest.isEmpty)
        XCTAssertFalse(TimingScreenData(drive,trial).lastValid)
        XCTAssertTrue(TimingScreenData(drive,race).lastValid)
        XCTAssertGreaterThan(drive.invalidNoticeRemaining,1.9)
        drive.carContact(displacement:.zero,impulse:.zero,closing:1)
        XCTAssertEqual(drive.invalidNoticeRemaining,2)
        drive.advance(0.3,Controls(brake:1),digital:false)
        let remaining = drive.invalidNoticeRemaining
        drive.carContact(displacement:.zero,impulse:.zero,closing:1)
        XCTAssertEqual(drive.invalidNoticeRemaining,remaining)
        drive.advance(2,Controls(brake:1),digital:false)
        XCTAssertEqual(drive.invalidNoticeRemaining,0)
        XCTAssertFalse(drive.contactSectors.isEmpty)
    }

    func testTheoreticalRowUsesDisplayedCleanSectorsAndMillisecondPrecision() throws {
        var records = LapRecords()
        XCTAssertNil(records.theoreticalCleanLap)
        records.sectorBests = [1,1,1]
        let a: [Float] = [8.0004,11,11], b: [Float] = [12,9.0004,9.0004]
        for splits in [a,b] { records.insert(TimedLap(time:splits.reduce(0,+),sectors:splits)) }
        let ideal = try XCTUnwrap(records.theoreticalCleanLap)
        XCTAssertEqual(ideal.sectors,[a[0],b[1],b[2]])
        XCTAssertEqual(ideal.time,26,accuracy:0.00001)
        XCTAssertEqual(records.fastest.count,2)
    }

    func testGamepadNoiseDoesNotCutAStandingLaunchAndFullBrakeStillInterlocks() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var drive = Drive(lap)
        drive.advance(1,Controls(gas:Session.pedalTravel(1),brake:Session.pedalTravel(0.012)),digital:false)
        XCTAssertGreaterThan(drive.pose.speed,2)
        XCTAssertGreaterThan(drive.pose.input.gas,0.99)
        drive.advance(0.1,Controls(gas:1,brake:Session.pedalTravel(0.55)),digital:false)
        XCTAssertGreaterThan(drive.pose.input.gas,0.99)
        XCTAssertEqual(drive.pose.input.driveThrottle(for:.electric),0)
        XCTAssertEqual(Session.pedalTravel(1),1)
    }

    func testKartGearingForceRevCounterAndSpeedCapAgree() throws {
        let short = Circuit(.hindmarsh), long = Circuit(world:.suzuka)
        let edmonton = Circuit(.edmonton)
        XCTAssertEqual(edmonton.speedLimit(.four)*3.6,72.42,accuracy:0.05)
        for track in [short,long,Circuit(world:.genk),edmonton,Circuit(.auscarts)] {
            let speed = track.speedLimit(.four)
            XCTAssertEqual(try XCTUnwrap(track.kartRPM(.four,speed:speed,throttle:1)),3600,accuracy:1)
            XCTAssertNotNil(KartPerformance(track:track,vehicle:.four).to30)
            XCTAssertLessThanOrEqual(try XCTUnwrap(KartPerformance(track:track,vehicle:.four).speedAt100m),speed*3.6+0.001)
        }
        XCTAssertGreaterThan(short.power(.two,at:3),long.power(.two,at:3))
        XCTAssertLessThan(short.speedLimit(.two),long.speedLimit(.two))
        XCTAssertEqual(short.kartRPM(.two,speed:short.speedLimit(.two),throttle:1),
                       long.kartRPM(.two,speed:long.speedLimit(.two),throttle:1))
    }
}

extension DrivingEventTests {
    func testElizabethHeldStickUnderPower() {
        let lap = Lap(Circuit(.driftCity),.electric)
        for axis: Float in [-1,1] {
            var drive = Drive(lab:lap,station:0,offset:0,heading:0,speed:13)
            drive.thumbstickSteering = true
            for frame in 1...60 {
                drive.advance(1/120,Controls(steering:axis,gas:1),digital:false)
                if frame >= 42 {
                    XCTAssertGreaterThan(abs(drive.yawRate),0.85)
                    XCTAssertGreaterThan(drive.pose.speed,12.9)
                }
            }
            XCTAssertEqual(drive.impactCount,0)
        }
    }

    func testSealedElectricStickResponseKeepsOtherInputsAndPeakSlipLimit() {
        for venue in [Venue.hindmarsh,.driftCity,.indoor] {
            let lap = Lap(Circuit(venue),.electric)
            func sample(_ speed: Float,_ axis: Float,virtual: Bool = false,frames: Int = 42) -> Drive {
                var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:speed)
                d.thumbstickSteering = true
                d.virtualSteering = virtual
                for _ in 0..<frames {
                    d.advance(0.35/Float(frames),Controls(steering:axis,gas:1),digital:false)
                }
                return d
            }
            for sign: Float in [-1,1] {
                let slow = sample(3,sign*0.8)
                XCTAssertEqual(slow.motion.roadAngle,sample(3,sign*0.8,virtual:true).motion.roadAngle)
                let pad = sample(13,sign*0.8)
                let original = sample(13,sign*0.8,virtual:true)
                XCTAssertEqual(pad.yawRate,sample(13,sign*0.8,frames:21).yawRate,accuracy:0.0001)
                if venue != .indoor {
                    XCTAssertEqual(pad.yawRate,original.yawRate)
                    let lock = sample(13,sign)
                    XCTAssertEqual(lap.track.speedLimit(.electric),50/3.6,accuracy:0.001)
                    XCTAssertGreaterThan(abs(lock.yawRate),0.85)
                    XCTAssertEqual(lock.impactCount,0)
                    XCTAssertLessThanOrEqual(abs(lock.frontTyres.slip),TyreState.peakDemand/Chassis.kartStiffness+0.002)
                } else {
                    XCTAssertGreaterThan(abs(pad.yawRate),abs(original.yawRate)*1.15)
                    let lock = sample(13,sign)
                    XCTAssertGreaterThan(abs(lock.yawRate),abs(pad.yawRate))
                    XCTAssertLessThanOrEqual(abs(lock.frontTyres.slip),TyreState.peakDemand/Chassis.kartStiffness+0.002)
                }
            }
        }
    }
}
