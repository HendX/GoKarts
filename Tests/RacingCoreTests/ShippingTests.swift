import XCTest
@testable import Apex

final class ShippingTests: XCTestCase {
    @MainActor func testPowerPlayPreviewRoutes() {
        let s = Session.mainMenu(storage:nil,features:GameFeatures(edition:.circuitPreview))
        for track in [EventTrack.deck(.bibraLake),.deck(.joondalup),.deck(.malaga),.deck(.braybrook),.deck(.campbellfield),.deck(.moorabbin)] {
            XCTAssertFalse(GameFeatures.shipping.admitsOffline(track))
            XCTAssertNil(EventTrack.onlineChoice(track.name,reverse:false))
            XCTAssertFalse(s.features.admitsOffline(track,reverse:true))
            XCTAssertEqual(track.australianState,track.isPerth ? "WA" : "VIC")
            XCTAssertEqual(track.directionName(reverse:false),track == .deck(.campbellfield) ? "Clockwise" : "Anticlockwise")
            for mode in [GameMode.trial,.race] {
                s.chooseMode(mode)
                XCTAssertTrue(s.trackSites.contains(track))
                s.pickTrack(track)
                s.enterGarage()
                XCTAssertEqual(s.previewCircuit.name,track.name)
                XCTAssertEqual(s.selectedVehicle,.electric)
                s.menuBack()
                s.menuBack()
            }
        }
    }

    @MainActor func testOxleyIsAnOfflinePreviewOnly() {
        let route = EventTrack.world(.oxley)
        XCTAssertFalse(GameFeatures.shipping.admitsOffline(route))
        XCTAssertNil(EventTrack.onlineChoice(route.name,reverse:false))
        let s = Session.mainMenu(storage:nil,features:GameFeatures(edition:.circuitPreview))
        XCTAssertFalse(s.features.admitsOffline(route,reverse:true))
        for mode in [GameMode.race,.trial] {
            s.chooseMode(mode)
            XCTAssertTrue(s.trackSites.contains(route))
            s.pickTrack(route)
            s.enterGarage()
            XCTAssertEqual(s.eventTrack,route)
            XCTAssertEqual(s.selectedVehicle,.electric)
            XCTAssertEqual(s.previewCircuit.worldCircuit,.oxley)
            s.menuBack()
            s.menuBack()
        }
    }

    func testShowroomChangesWithoutJumping() {
        let start = Date()
        var move = ShowroomMove(origin:HomeShot.trial.camera,target:.trial,began:start)
        for shot in HomeShot.allCases.dropFirst() {
            let next = move.began.addingTimeInterval(0.3)
            let current = move.camera(at:next)
            move.select(shot,at:next)
            XCTAssertEqual(move.camera(at:next),current)
            XCTAssertNotEqual(move.camera(at:next.addingTimeInterval(0.2)),current)
            XCTAssertEqual(move.camera(at:next.addingTimeInterval(1)).x,shot.camera.x,accuracy:0.00001)
        }
    }

    @MainActor func testIndoorGarageAndHeldButtons() {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.chooseMeeting()
        XCTAssertEqual(s.trackSites.count,6)
        for site in s.trackSites {
            XCTAssertEqual(site.environment,"Indoor")
            s.pickTrack(site)
            s.enterGarage()
            XCTAssertEqual(s.selectedVehicle,.electric)
            s.prepareVehicle(.four)
            XCTAssertEqual(s.vehicle,.electric)
            s.menu.append(.kartPicker)
            s.menuBack()
            XCTAssertEqual(s.menu.last,.vehicles)
            s.menuBack()
        }
        s.enterGarage()
        s.raceFormat = .minutes(3)
        s.raceDifficulty = .club
        var pad = PadState()
        pad.right = true
        for i in 0..<5 { s.handlePad(pad,time:Double(i),dt:1/60) }
        XCTAssertEqual(s.raceFormat.amount,4)
        XCTAssertTrue(s.raceFormat.timed)
        pad.right = false
        pad.rt = true
        for i in 5..<10 { s.handlePad(pad,time:Double(i),dt:1/60) }
        XCTAssertEqual(s.raceDifficulty,.sport)
    }

    @MainActor func testShippingRoutes() async {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        XCTAssertEqual(GameMode.allCases.filter(GameFeatures.shipping.allows),[.trial,.race])
        for mode in [GameMode.online,.duel,.practice] {
            s.chooseMode(mode)
            XCTAssertNil(s.eventMode)
            XCTAssertEqual(s.menu,[.home])
        }
        s.openOnlineMenu()
        s.startPractice()
        s.openPanel(.tools)
        XCTAssertNil(s.practice)
        XCTAssertNil(s.panel)
        s.connectOnline(host:true,server:"")
        XCTAssertEqual(s.online.phase,.idle)
        XCTAssertEqual(s.menu,[.home])
        s.chooseMode(.race)
        XCTAssertEqual(s.menu,[.home,.tracks])
    }
}

@testable import RacingCore

extension ShippingTests {
    func testNightColoursFollowVenueAndSessionClock() {
        var palettes = Set<SIMD4<Float>>()
        for site in EventTrack.all where GameFeatures.shipping.admitsOffline(site) {
            let track = site.circuit(reverse:false,terrain:nil)
            let course = Course(track:track,.electric,versus:.electric,previewOnly:true)
            var scene = Scene(course:course,pose:course.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
            let day = scene.frame(1.6)
            XCTAssertEqual(day.railLeft,.zero)
            XCTAssertEqual(day.glow.1,.zero)
            scene.nightLighting = true
            let night = scene.frame(1.6)
            XCTAssertTrue(palettes.insert(night.railLeft).inserted)
            XCTAssertNotEqual(night.railRight,night.railLeft)
            XCTAssertGreaterThan(night.glow.1.w,0)
            scene.weatherTime = 9.5
            let shifted = scene.frame(1.6)
            XCTAssertNotEqual(shifted.railLeft,night.railLeft)
            XCTAssertNotEqual(shifted.railRight,night.railRight)
            XCTAssertEqual(shifted.glow.1,night.glow.1)
            scene.weatherTime = 19
            XCTAssertEqual(scene.frame(1.6).railLeft.x,night.railLeft.x,accuracy:0.00001)
        }
        XCTAssertEqual(palettes.count,6)
    }

    func testPortableRaceCountdownAndFrameRates() {
        let course = Course(track:Circuit(world:.powerKart),.electric,versus:.electric)
        func run(_ hz: Int) -> SoloRun {
            let game = SoloRun(course:course,racing:true,laps:3,difficulty:.club,storage:nil)
            XCTAssertEqual(game.field?.entrants.count,3)
            let start = game.drive.pose.point
            for _ in 0..<(hz*3) { game.advance(1/Float(hz),input:Controls(gas:1)) }
            XCTAssertEqual(game.drive.pose.point,start)
            for _ in 0..<(hz*2) { game.advance(1/Float(hz),input:Controls(gas:1)) }
            XCTAssertGreaterThan(game.drive.pose.speed,1)
            XCTAssertEqual(game.scene.racers.count,3)
            XCTAssertTrue(game.sound.indoor)
            return game
        }
        let slow = run(30), fast = run(120)
        XCTAssertEqual(slow.drive.pose.point,fast.drive.pose.point)
        XCTAssertEqual(slow.field?.greenTicks,240)
        XCTAssertEqual(fast.field?.greenTicks,240)
    }

    func testPortableTrialRollingStart() {
        let game = SoloRun(course:Course(track:Circuit(world:.nuriootpa),.two,versus:.two),
                           racing:false,laps:1,difficulty:.club,storage:nil)
        XCTAssertNil(game.field)
        XCTAssertEqual(game.lights,3)
        for _ in 0..<240 { game.advance(1/60,input:Controls(gas:0.5)) }
        XCTAssertNil(game.approach)
        XCTAssertTrue(game.drive.pose.speed.isFinite)
        XCTAssertGreaterThan(game.drive.pose.speed,0)
        XCTAssertFalse(game.sound.indoor)
        XCTAssertTrue(game.scene.racers.isEmpty)
    }
}

extension ShippingTests {
    func testRemoteRunoffCannotProjectThroughTimingGate() {
        let track = Circuit(world:.nuriootpa)
        let p = SIMD2<Float>(111.29958,188.35739), next = SIMD2<Float>(111.30301,188.43436)
        let station = track.projectDrive(next,from:377.70956,travel:0.08)
        XCTAssertLessThanOrEqual(abs(station-377.70956),2*track.step+0.001)
        XCTAssertFalse(track.reachesTimingGate(from:p,to:next))
        let gate = track.section(0)
        XCTAssertTrue(track.reachesTimingGate(from:gate.point-gate.forward*0.1,to:gate.point+gate.forward*0.1))
        let outside = gate.across(15)
        XCTAssertFalse(track.reachesTimingGate(from:outside-gate.forward*0.1,to:outside+gate.forward*0.1))
    }
}

extension ShippingTests {
    @MainActor func testPublicLibraryMatchesTopologyGateAndRejectsSavedBypasses() async throws {
        struct Registry: Decodable {
            struct Site: Decodable {
                struct Route: Decodable { let game: String?; let topology_supported: Bool }
                let routes: [Route]
            }
            let sites: [Site]
        }
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf:root.appendingPathComponent("Validation/Circuits/coverage.json"))
        let evidence = try JSONDecoder().decode(Registry.self,from:data)
        let eligible = Set(evidence.sites.flatMap(\.routes).filter(\.topology_supported).compactMap(\.game))
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        let session = Session.mainMenu(storage:nil,features:.shipping)
        session.circuitLab = true
        let study = EventTrack.deck(.driftCity)
        XCTAssertEqual(Set(EventTrack.all.filter { session.permitsTrack($0) }.map(\.name)),GameFeatures.candidates.union([study.name]))
        XCTAssertFalse(GameFeatures.shipping.admits(study))
        XCTAssertFalse(GameFeatures.shipping.admitsOffline(study,reverse:true))
        XCTAssertNil(EventTrack.onlineChoice(study.name,reverse:false))
        XCTAssertFalse(GameFeatures(edition:.venue).admitsOffline(study))
        XCTAssertTrue(GameFeatures.candidates.isSubset(of:eligible))
        XCTAssertEqual(GameFeatures.candidates.count,5)
        XCTAssertFalse(EventTrack.all.contains { GameFeatures.shipping.admits($0,reverse:true) })
        for (name,reverse) in [("Monarto · B Track",false),("P1 Hindmarsh",true),("Auscarts Port Melbourne",true),("Pro Karts Pooraka",false),("Drift City · Onboard study",false)] {
            let saved = SavedKartEvent(mode:.race,circuitName:name,vehicle:.electric,reversed:reverse,
                conditions:session.eventConditions,power:session.electricPower,format:.laps(3),difficulty:.club)
            store.set(try PropertyListEncoder().encode(saved),forKey:SavedKartEvent.key)
            let loaded = Session.mainMenu(storage:store,features:.shipping)
            XCTAssertNil(loaded.lastKartEvent)
            loaded.lastKartEvent = saved
            loaded.driveAgain()
            XCTAssertEqual(loaded.menu,[.home])
        }
    }

    func testTouchTravelAndPressureFallback() {
        for profile in TouchSteering.allCases {
            for w: Float in [150,210,240] {
                XCTAssertEqual(profile.value(translation:0,width:w),0)
                XCTAssertEqual(profile.value(translation:w/2,width:w),1)
                XCTAssertEqual(profile.value(translation:-w/2,width:w),-1)
                let samples = (-120...120).map { profile.value(translation:Float($0),width:w) }
                XCTAssertEqual(samples,samples.sorted())
            }
        }
        XCTAssertLessThan(TouchSteering.precision.value(translation:20,width:200),TouchSteering.standard.value(translation:20,width:200))
        for choice in MobileGraphics.allCases {
            XCTAssertEqual(choice.effective(constrained:true),.economy)
            XCTAssertEqual(choice.effective(constrained:false),choice)
        }
    }
}

extension ShippingTests {
    func testExcursionVoidsRecordsWithoutInventingAnObstacle() {
        let track = Circuit(world:.nuriootpa)
        let course = Course(track:track,EventTrack.world(.nuriootpa).recommended,versus:.electric)
        var car = Drive(course.lap)
        car.gridLane(2000,station:83)
        XCTAssertTrue(car.outsideVenue)
        let point = car.pose.point
        car.startClock()
        car.advance(1/120,Controls(),digital:false)
        XCTAssertTrue(car.outsideVenue)
        XCTAssertFalse(car.contactSectors.isEmpty)
        XCTAssertLessThan(abs(car.pose.point.x-point.x)+abs(car.pose.point.y-point.y),0.1)
        let fresh = Drive(course.lap)
        XCTAssertFalse(fresh.outsideVenue)
        XCTAssertTrue(fresh.contactSectors.isEmpty)
    }
}
