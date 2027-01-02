import XCTest
import RacingCore
@testable import Apex

final class ShippingTests: XCTestCase {
    func testPortableCatalogueAndNavigation() throws {
        let path = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Validation/Portable/venues.json")
        let entries = try JSONDecoder().decode([VenueEntry].self,from:Data(contentsOf:path))
        XCTAssertEqual(entries,OfflineCircuits.catalogue)
        XCTAssertEqual(Set(entries.map(\.key)).count,entries.count)
        XCTAssertEqual(Set(entries.flatMap(\.layouts)).count,18)
        var menu = VenueMenu(entries,layout:"unknown",filtering:true)
        XCTAssertEqual(menu.filters,[.state,.setting])
        for row in entries {
            menu.send(.preview(row.key))
            for layout in row.layouts {
                menu.send(.layout(layout))
                XCTAssertEqual(menu.send(.confirm),.select(layout))
            }
        }
        let multi = try XCTUnwrap(entries.first { $0.layouts.count > 1 })
        menu.send(.preview(multi.key))
        menu.send(.layout(multi.layouts[0]))
        menu.send(.move(0,-1))
        menu.send(.move(1,0))
        XCTAssertEqual(menu.layout,multi.layouts[1])
        menu.send(.move(0,-1))
        XCTAssertEqual(menu.filter,.state)
        XCTAssertEqual(menu.send(.back),.stay)
        XCTAssertEqual(menu.send(.back),.exit)
        for filter in menu.filters {
            for _ in 0...menu.options(filter).count {
                menu.send(.cycle(filter,1))
                XCTAssertTrue(menu.visible.contains { $0.key == menu.preview })
            }
            XCTAssertNil(menu.choices[filter])
        }
        XCTAssertNil(VenueMenu([],layout:"").layout)
    }

    func testMalformedMeetingCheckpointRejected() {
        XCTAssertNil(RaceMeeting.resume(.custom,rules:nil,opponents:3,results:[[0]],times:[:]))
        XCTAssertNil(RaceMeeting.resume(.custom,rules:.init(),opponents:3,results:[[0]],times:[0:.nan]))
        XCTAssertNil(RaceMeeting.resume(.custom,rules:.init(),opponents:4,results:[[0]],times:[:]))
    }

    @MainActor func testOfflineLibraryMatchesMacAndRestoresOnEveryPlatform() throws {
        let id = "local.apex.kartlab.indoorpreview"
        let preview = GameFeatures.mobileEdition(identifier:id,review:true)
        let extra = GameFeatures.offlineAdditions
        XCTAssertEqual(OfflineCircuits.library.count,18)
        XCTAssertEqual(OfflineCircuits.sites.count,16)
        for features in [GameFeatures.shipping, preview, GameFeatures.mobile] {
            let session = Session.mainMenu(storage:nil,features:features)
            session.chooseMode(.trial)
            XCTAssertEqual(session.trackSites,OfflineCircuits.sites)
            XCTAssertEqual(EventTrack.all.filter { features.admitsOffline($0) },OfflineCircuits.library)
        }
        XCTAssertEqual(extra.count,12)
        let before = RaceMeeting.make(.grandPrix)
        var scored = before
        XCTAssertTrue(scored.recordQualifying(round:0,best:[27:23,2:20]))
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        for track in extra {
            XCTAssertTrue(track.isVictorianPlan || track.isMoorePark || track == .world(.oxley) || track.isPowerPlay)
            XCTAssertFalse(preview.admitsOffline(track,reverse:true))
            let save = try XCTUnwrap(MobileMeetingSave.classify(scored,after:before,track:track,
                difficulty:.club,laps:3,night:true,timed:false,storage:store,features:preview))
            XCTAssertEqual(save.resumeTrack(features:preview),track)
            XCTAssertEqual(save.restore(for:track,features:preview),scored)
            XCTAssertEqual(save.resumeTrack(),track)
            for (identifier,flag) in [(id,false),("local.apex.kartlab",true),("",true)] {
                let normal = GameFeatures.mobileEdition(identifier:identifier,review:flag)
                XCTAssertTrue(normal.admitsOffline(track))
                XCTAssertEqual(save.restore(for:track,features:normal),scored)
            }
        }
    }

    @MainActor func testPowerPlayOfflineRoutes() {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        for track in [EventTrack.deck(.bibraLake),.deck(.joondalup),.deck(.malaga),.deck(.braybrook),.deck(.campbellfield),.deck(.moorabbin)] {
            XCTAssertTrue(GameFeatures.shipping.admitsOffline(track))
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

    @MainActor func testOxleyIsOfflineOnly() {
        let route = EventTrack.world(.oxley)
        XCTAssertTrue(GameFeatures.shipping.admitsOffline(route))
        XCTAssertNil(EventTrack.onlineChoice(route.name,reverse:false))
        let s = Session.mainMenu(storage:nil,features:.shipping)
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
        XCTAssertEqual(s.trackSites.count,16)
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
        for site in OfflineCircuits.sites {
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
        XCTAssertEqual(palettes.count,16)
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

    func testRemoteTiltAndClickpadFallback() {
        for hz in [30,60] {
            let dt = 1/Float(hz)
            var steering = RemoteSteering()
            var pedals = RemoteDriveInput()
            func tilt(_ x: Float) -> Float {
                steering.axis(gravity:SIMD3(x,0,-sqrt(1-x*x)),touch:-1,click:-1,dt:dt)
            }
            XCTAssertEqual(tilt(0),0)
            for _ in 0..<hz/3 { _ = tilt(0.25) }
            let axis = tilt(0.25)
            XCTAssertEqual(axis,0.5,accuracy:0.001)
            let coast = pedals.sample(axis:axis,coast:true,brake:false,lights:nil,stopped:false,dt:dt)
            XCTAssertEqual(coast.gas,0)
            XCTAssertEqual(coast.steering,axis)
            let stop = pedals.sample(axis:axis,coast:true,brake:true,lights:nil,stopped:false,dt:dt)
            XCTAssertEqual(stop.brake,1)
            XCTAssertEqual(stop.gas,0)
            for _ in 0..<hz/3 { _ = tilt(-0.6) }
            XCTAssertEqual(tilt(-0.6),-1,accuracy:0.001)
            for _ in 0..<hz/3 { _ = tilt(0) }
            XCTAssertEqual(tilt(0),0,accuracy:0.001)
            XCTAssertEqual(steering.axis(gravity:.zero,touch:0.6,click:0,dt:dt),0.6)
            XCTAssertEqual(steering.axis(gravity:nil,touch:-0.25,click:0,dt:dt),-0.25)
            for _ in 0..<hz/10 { _ = steering.axis(gravity:nil,touch:1,click:1,dt:dt) }
            XCTAssertEqual(steering.axis(gravity:nil,touch:1,click:1,dt:0),0.35,accuracy:0.001)
            XCTAssertEqual(steering.axis(gravity:nil,touch:0,click:0,dt:dt),0)
        }
    }

    func testSiriRemoteStartBrakingAndReverse() {
        let course = Course(track:Circuit(world:.powerKart),.electric,versus:.electric)
        for hz in [30,60] {
            let dt = 1/Float(hz)
            var remote = RemoteDriveInput()
            let game = SoloRun(course:course,racing:true,laps:3,difficulty:.club,storage:nil)
            game.drive.directPedals = true
            game.drive.virtualSteering = true
            game.drive.stickResponse = .circuit
            func step(axis: Float = 0, coast: Bool = false, brake: Bool = false) {
                let input = remote.sample(axis:axis,coast:coast,brake:brake,lights:game.lights,
                                          stopped:game.drive.pose.speed <= 0.01,dt:dt)
                game.advance(dt,input:input)
            }
            for _ in 0..<(3*hz) { step() }
            XCTAssertNil(game.field?.launchMessage)
            XCTAssertEqual(game.drive.pose.speed,0)
            for _ in 0..<(hz/3) { step() }
            XCTAssertEqual(game.drive.pose.input.gas,1)
            XCTAssertGreaterThan(game.drive.pose.speed,0)
            step(axis:-0.8,coast:true)
            XCTAssertLessThan(game.drive.pose.input.steering,0)
            XCTAssertEqual(game.drive.pose.input.gas,0)
            for _ in 0..<hz { step(brake:true) }
            XCTAssertEqual(game.drive.pose.speed,0)
            XCTAssertFalse(game.drive.inReverse)
            step()
            XCTAssertEqual(game.drive.pose.input.gas,0)
            step(brake:true)
            XCTAssertTrue(game.drive.inReverse)
        }
    }

    func testTouchInputOnFirstGreenFrame() {
        let course = Course(track:Circuit(world:.powerKart),.electric,versus:.electric)
        for hz in [30,60] {
            let game = SoloRun(course:course,racing:true,laps:3,difficulty:.club,storage:nil)
            let dt: Float = 1/Float(hz)
            for _ in 0..<(hz*3) { game.advance(dt,input:Controls()) }
            game.drive.directPedals = true
            game.drive.virtualSteering = true
            game.drive.stickResponse = TouchSteering.standard.response
            let axis = TouchSteering.standard.value(translation:36,width:240)
            game.advance(dt,input:Controls(steering:axis,gas:1))
            XCTAssertEqual(game.drive.pose.input.gas,1)
            XCTAssertGreaterThan(game.drive.pose.input.steering,0)
            XCTAssertGreaterThan(game.drive.pose.speed,0)
            game.advance(dt,input:Controls())
            XCTAssertEqual(game.drive.pose.input.gas,0)
        }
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
                struct Route: Decodable { let game: String?; let topology_supported: Bool; let playable: Bool }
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
        XCTAssertEqual(Set(EventTrack.all.filter { session.permitsTrack($0) }.map(\.name)),GameFeatures.candidates.union(GameFeatures.offlineAdditions.map(\.name)).union([study.name]))
        XCTAssertFalse(GameFeatures.shipping.admits(study))
        XCTAssertFalse(GameFeatures.shipping.admitsOffline(study,reverse:true))
        XCTAssertNil(EventTrack.onlineChoice(study.name,reverse:false))
        XCTAssertFalse(GameFeatures(edition:.venue).admitsOffline(study))
        // These two provisional loops have mapped paths but no verified
        // running direction. Never count them as direction-supported.
        let custom: Set<EventTrack> = [.world(.oxley), .world(.bayswater)]
        let playable = Set(evidence.sites.flatMap(\.routes).filter(\.playable).compactMap(\.game))
        for track in custom {
            XCTAssertTrue(playable.contains(track.name))
            XCTAssertTrue(track.directionName(reverse:false).hasPrefix("Custom "))
            XCTAssertFalse(track.allowsReverse)
            XCTAssertNil(EventTrack.onlineChoice(track.name,reverse:false))
        }
        let supported = GameFeatures.offlineAdditions.subtracting(custom)
        XCTAssertTrue(GameFeatures.candidates.union(supported.map(\.name)).isSubset(of:eligible))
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

    func testTVSceneResolutionAndRecovery() {
        let output = MobileGraphics.standard.outputWidth(television:true)
        XCTAssertEqual(output,1920)
        XCTAssertEqual(MobileGraphics.standard.outputWidth(television:false),1600)
        var scale = MobileSceneScale(.standard,television:true)
        func checkWidth(_ width: Float) {
            XCTAssertEqual(Float(output)*scale.value,width,accuracy:0.01)
        }
        checkWidth(1440)
        for width: Float in [1600,1760,1920,1920] {
            for _ in 0..<180 { scale.record(seconds:0.008) }
            checkWidth(width)
        }
        for width: Float in [1760,1600,1440,1280,1088,1088] {
            for _ in 0..<30 { scale.record(seconds:0.020) }
            checkWidth(width)
        }
        for _ in 0..<180 { scale.record(seconds:0.008) }
        checkWidth(1280)
        var detail = MobileSceneScale(.detail,television:true)
        XCTAssertEqual(detail.value,1)
        for _ in 0..<30 { detail.record(seconds:0.020) }
        XCTAssertEqual(detail.value,0.88)
        let constrained = MobileGraphics.standard.effective(constrained:true)
        XCTAssertEqual(constrained.outputWidth(television:true),1152)
        XCTAssertEqual(constrained.fps,30)
    }

    func testMobileGPUHeadroomAndSpikes() {
        var scale = MobileSceneScale(.standard)
        for _ in 0..<179 { scale.record(seconds:0.007) }
        XCTAssertEqual(scale.value,0.90)
        scale.record(seconds:0.007)
        XCTAssertEqual(scale.value,1)
        for i in 0..<30 { scale.record(seconds:i == 0 ? 0.030 : 0.007) }
        XCTAssertEqual(scale.value,1)
        for i in 0..<30 { scale.record(seconds:i % 10 == 0 ? 0.018 : 0.011) }
        XCTAssertEqual(scale.value,1)
        for _ in 0..<30 { scale.record(seconds:0.01448) }
        XCTAssertEqual(scale.value,0.90)
        for _ in 0..<60 { scale.record(seconds:0.01448) }
        XCTAssertEqual(scale.value,0.79)
        var detail = MobileSceneScale(.detail)
        for _ in 0..<360 { detail.record(seconds:0.007) }
        XCTAssertEqual(detail.value,1)
    }

    func testMobileSceneBudget() {
        var scale = MobileSceneScale(.standard)
        XCTAssertEqual(scale.value * Float(scale.profile.maxWidth),1440,accuracy:1)
        scale.record(seconds:1)
        for _ in 0..<29 { scale.record(seconds:0.007) }
        XCTAssertEqual(scale.value,0.9)
        for _ in 0..<60 { scale.record(seconds:0.020) }
        XCTAssertEqual(scale.value,0.74)
        for _ in 0..<30 { scale.record(seconds:0.020) }
        XCTAssertEqual(scale.value,0.68)
        for _ in 0..<180 { scale.record(seconds:0.01096) }
        XCTAssertEqual(scale.value,0.74)
        for _ in 0..<60 { scale.record(seconds:0.020,renderedScale:0.68) }
        XCTAssertEqual(scale.value,0.74)
        for _ in 0..<180 { scale.record(seconds:0.01258) }
        XCTAssertEqual(scale.value,0.74)
        for _ in 0..<180 { scale.record(seconds:0.007) }
        XCTAssertEqual(scale.value,0.79)
        var low = MobileSceneScale(.economy)
        for _ in 0..<200 { low.record(seconds:0.004) }
        XCTAssertEqual(low.value,MobileGraphics.economy.quality.scale)
    }

    func testMobileCircuitBrowserRetainsEverySelectableLayout() {
        let library = OfflineCircuits.library
        XCTAssertFalse(library.isEmpty)
        let venues = Set(library.map(\.siteName))
        for track in library {
            let choices = OfflineCircuits.choices(keeping:track)
            XCTAssertEqual(choices.count,venues.count)
            XCTAssertEqual(Set(choices.map(\.siteName)),venues)
            XCTAssertTrue(choices.contains(track))
            XCTAssertEqual(OfflineCircuits.layouts(for:track),library.filter { $0.siteName == track.siteName })
        }
    }

    func testSteeringReanchorsAndPedalsWorkAtTheEdges() {
        for width: Float in [320,422,512,683] {
            var wheel = DrivingFinger(.steering(.standard))
            for x in [width-2, 1, width/2] {
                wheel.sample(x:x,y:8,width:width,height:360)
                XCTAssertEqual(wheel.value,0)
                let delta: Float = x > width/2 ? -36 : 36
                wheel.sample(x:x+delta,y:300,width:width,height:360)
                XCTAssertEqual(wheel.value,delta/70.4,accuracy:0.001)
                for control in [DrivingFinger.Control.gas,.brake] {
                    var pedal = DrivingFinger(control)
                    pedal.sample(x:width/2-1,y:199,width:width/2,height:200)
                    XCTAssertEqual(pedal.value,1)
                    wheel.release()
                    XCTAssertEqual(wheel.value,0)
                    XCTAssertEqual(pedal.value,1)
                    pedal.sample(x:-10,y:245,width:width/2,height:200)
                    XCTAssertEqual(pedal.value,0.5,accuracy:0.001)
                    pedal.release()
                    XCTAssertEqual(pedal.value,0)
                }
            }
        }
    }

    func testUnwindAndFeedThrottle() {
        for response in TouchSteering.allCases {
            for direction: Float in [-1,1] {
                var wheel = DrivingFinger(.steering(response))
                var gas = DrivingFinger(.gas)
                wheel.sample(x:100,y:40,width:200,height:100)
                wheel.sample(x:100+direction*140,y:50,width:200,height:100)
                XCTAssertEqual(wheel.value,direction)
                gas.sample(x:30,y:35.6,width:90,height:100)
                XCTAssertEqual(gas.value,1)
                gas.sample(x:30,y:90,width:90,height:100)
                XCTAssertEqual(gas.value,0.32,accuracy:0.001)
                for step in 1...8 {
                    let old = abs(wheel.value), power = gas.value
                    wheel.sample(x:100+direction*(140-response.travel(200)*Float(step)/8),y:55,width:200,height:100)
                    gas.sample(x:50,y:90-7*Float(step),width:90,height:100)
                    XCTAssertLessThan(abs(wheel.value),old)
                    XCTAssertGreaterThan(gas.value,power)
                }
                XCTAssertEqual(wheel.value,0,accuracy:0.0001)
                XCTAssertEqual(gas.value,1)
                gas.sample(x:50,y:-50,width:90,height:100)
                gas.sample(x:50,y:-42,width:90,height:100)
                XCTAssertEqual(gas.value,0.9,accuracy:0.001)
                wheel.release()
                gas.release()
                XCTAssertEqual(gas.value,0)
                wheel.sample(x:20,y:70,width:200,height:100)
                XCTAssertEqual(wheel.value,0)
                gas.sample(x:30,y:50,width:90,height:100)
                XCTAssertEqual(gas.value,1)
                var brake = DrivingFinger(.brake)
                brake.sample(x:30,y:99,width:90,height:100)
                XCTAssertEqual(brake.value,1)
            }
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
        let normal = TouchSteering.standard
        let command = normal.response.demand(normal.value(translation:36,width:240))
        XCTAssertGreaterThan(command,0.4)
        XCTAssertEqual(normal.value(translation:70,width:240),1)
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
