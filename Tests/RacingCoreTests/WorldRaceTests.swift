import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class WorldRaceTests: XCTestCase {
    func testLocalRaceLengthControlsAndFlag() {
        XCTAssertEqual(RaceFormat.laps(1).adjusted(by:-1),.laps(1))
        XCTAssertEqual(RaceFormat.minutes(99).adjusted(by:1),.minutes(99))
        XCTAssertEqual(RaceFormat.laps(13).selecting(timed:false),.laps(13))
        XCTAssertEqual(RaceFormat.laps(13).selecting(timed:true),.minutes(5))
        XCTAssertEqual(RaceFormat.minutes(5).selecting(timed:false),.laps(3))
        for n in RaceFormat.lengths {
            let format = RaceFormat.local(timed:true,amount:n)
            XCTAssertFalse(format.takesFlag(laps:5,crossing:Float(n*60)-0.01))
            XCTAssertTrue(format.takesFlag(laps:5,crossing:Float(n*60)))
            XCTAssertEqual(RaceFormat.local(timed:false,amount:n),.laps(n))
        }
    }

    @MainActor func testMooreParkVariantsStayAtOneSiteWithIndependentRecords() {
        let game = Session.mainMenu(storage:nil,features:.shipping)
        game.chooseMode(.trial)
        let site = EventTrack.world(.moorePark)
        XCTAssertEqual(game.trackSites.filter { $0.isMoorePark },[site])
        XCTAssertEqual(site.routeCount,3)
        var keys = Set<String>()
        for layout in WorldCircuit.moorePark.localRoutes {
            let choice = EventTrack.world(layout)
            XCTAssertTrue(GameFeatures.shipping.admitsOffline(choice))
            XCTAssertNil(EventTrack.onlineChoice(choice.name,reverse:false))
            XCTAssertEqual(choice.australianState,"NSW")
            game.pickTrack(choice)
            game.browseSite(.kart(.hindmarsh))
            game.browseSite(site)
            XCTAssertEqual(game.eventTrack,choice)
            XCTAssertEqual(game.previewCircuit.worldCircuit,layout)
            keys.insert(Lap(game.previewCircuit,.electric).timingCombo)
        }
        XCTAssertEqual(keys.count,3)
    }

    func testPortElliotSurveyRegistrationAndRegionalTerrain() throws {
        let circuit = EventTrack.world(.portElliot).circuit(reverse:false,terrain:nil)
        let site = try XCTUnwrap(circuit.siteFrame)
        let corners = PortElliotSurvey.shed.map(site.portElliotPoint)
        let north = (corners[0]+corners[3])/2
        XCTAssertLessThan(distance(north,site.point(V(444,1088))),0.02)
        XCTAssertEqual(distance(corners[0],corners[1]),23.26,accuracy:0.04)
        XCTAssertEqual(distance(corners[0],corners[3]),6.67,accuracy:0.03)
        let shop = try XCTUnwrap(PortElliotSurvey.buildings.first { $0.id == PortElliotSurvey.shopID })
        XCTAssertTrue(shop.outline.allSatisfy { $0.y < -175 && $0.x > 45 })
        XCTAssertTrue(circuit.hasElevation)
        // Independent local HGT samples at these two points differ by about 4.4 m.
        let upland = site.portElliotPoint(V(0,100)), lowland = site.portElliotPoint(V(150,20))
        XCTAssertEqual(circuit.height(at:upland)-circuit.height(at:lowland),4.4,accuracy:0.6)
        let heights = circuit.road.map { circuit.height(at:$0.point) }
        XCTAssertEqual(heights.max()!-heights.min()!,2.9,accuracy:0.5)
        XCTAssertNotEqual(circuit.timingLayout,circuit.name)
        let reverse = circuit.reversed()
        for i in stride(from:0,to:circuit.count,by:11) {
            let backwards = reverse.road[reverse.index(-i)].point
            XCTAssertEqual(reverse.height(at:backwards),heights[i],accuracy:0.001)
        }
    }

    func testCatalogueReversesTheSameSurfaceAtTheSameBeam() {
        for item in EventTrack.all {
            let a = item.circuit(reverse:false,terrain:nil), b = item.circuit(reverse:true,terrain:nil)
            if !item.allowsReverse {
                XCTAssertFalse(b.isReversed)
                XCTAssertEqual(a.timingLayout,b.timingLayout)
                continue
            }
            XCTAssertNotEqual(a.timingLayout,b.timingLayout,item.name)
            XCTAssertEqual(a.count,b.count,item.name)
            XCTAssertEqual(a.length,b.length,accuracy:0.001,item.name)
            let basis: Float = item.isMonarto ? -1 : 1 // Monarto stores each direction in its own grid frame.
            for i in stride(from:0,to:a.count,by:5) {
                let j = b.index(-i), p = a.road[i], q = b.road[j]
                XCTAssertLessThan(distance(p.point,q.point*basis),0.015,item.name)
                XCTAssertLessThan(distance(p.forward,-q.forward*basis),0.007,item.name)
                let s = a.station(i), t = b.station(j)
                XCTAssertEqual(a.width(at:s),b.width(at:t),accuracy:0.002,item.name)
                XCTAssertEqual(a.height(at:p.across(0.8),station:s),b.height(at:q.across(-0.8),station:t),accuracy:0.002,item.name)
            }
            for (c,d) in zip(a.corners,b.corners.reversed()) {
                XCTAssertEqual(c.sign,-d.sign,item.name)
                XCTAssertEqual(c.apex,b.length-d.apex,accuracy:0.002,item.name)
            }
        }
    }

    func testInternationalLayoutsCanBeDrivenCleanInBothDirections() throws {
        let weights = [WorldCircuit.volt:Float(352),.genk:550,.dubai:620,.algarve:1531,.suzuka:1264.58,.kranji:960,
                       .lonato:1200,.leMans:1384,.wackersdorf:1190,.asum:1234,.bahrain:1414,.trackhouse:1126.54,
                       .canary:600,.queenstown:293,.granja:1015,.killarney:1000,.nuriootpa:502,.portElliot:430,
                       .pooraka:393,.kartmania:600,.ozEkarts:188,.bolivar:982,.bolivarClassic:760,
                       .xkarts:350,.xkartsJunior:220,.mallala:790,.powerKart:320,.kingston:250,.oxley:285,.moorePark:410,.mooreInfield:395,.mooreSprint:280,.thomastown:330,.bayswater:610]
        XCTAssertEqual(Set(weights.keys),Set(WorldCircuit.allCases))
        for (site,expected) in weights {
            for reverse in [false,true] {
                let item = EventTrack.world(site)
                let track = item.circuit(reverse:reverse,terrain:nil)
                let sampled = track.road.indices.reduce(Float.zero) { $0+distance(track.road[$1].point,track.road[track.index($1+1)].point) }
                XCTAssertEqual(sampled,expected,accuracy:0.15,track.name)
                let laps = P1Benchmark(Lap(track,site.kart)).drivenLaps()
                XCTAssertEqual(laps.count,3,track.name)
                XCTAssertTrue(try XCTUnwrap(laps.last).clean,track.name)
                XCTAssertEqual(laps.last?.apexTimes.count,track.corners.count,track.name)
                XCTAssertEqual(item.environment,site == .kartmania ? "Hybrid" : track.venue.label)
                XCTAssertEqual(item.fleet,[.volt,.canary,.queenstown,.ozEkarts,.xkartsJunior,.powerKart,.kingston,.oxley,.moorePark,.mooreInfield,.mooreSprint,.thomastown].contains(site) ? "Electric" : "Petrol")
            }
        }
    }

    func testLineComparisonReplaysEventPhysicsAndRequiresTwoCleanFlyingLaps() throws {
        let guide = Lap(Circuit(.hindmarsh),.electric)
        let audit = LineComparison(guide)
        let actual = P1Benchmark(guide).drivenLaps().dropFirst().map(\.time)
        XCTAssertEqual(audit.results.first?.flyingTimes,actual)
        XCTAssertEqual(audit.best?.name,"Displayed guide")
        XCTAssertNil(LineComparison.Result(name:"One clean lap",flyingTimes:[20]).mean)
        var outdoor = Circuit(world:.lonato)
        let dry = LineComparison(Lap(outdoor,.two))
        outdoor.conditions = TrackConditions(.wet,tyres:.rain)
        let wet = LineComparison(Lap(outdoor,.two))
        XCTAssertGreaterThan(try XCTUnwrap(wet.best?.mean),try XCTUnwrap(dry.best?.mean))
        XCTAssertThrowsError(try LineComparison.report(["P1 Hindmarsh","Electric","Wet","Wets"]))
    }

    func testWorldRoadWidthsFitBetweenIndependentSections() {
        for site in WorldCircuit.allCases {
            let t = Circuit(world:site)
            var closest = Float.infinity
            let indices = Array(stride(from:0,to:t.count,by:2))
            for (k,i) in indices.enumerated() {
                for j in indices.dropFirst(k+1) {
                    let gap = t.station(j-i)
                    if min(gap,t.length-gap) > t.width*2.5 {
                        closest = min(closest,distance(t.road[i].point,t.road[j].point))
                    }
                }
            }
            XCTAssertGreaterThanOrEqual(closest,t.width,site.rawValue)
        }
    }

    func testReverseFormulaGarageKeepsDirectionAndTerrain() throws {
        let terrain = try XCTUnwrap(TerrainGrid(side:65,spacing:24,heights:(0..<(65*65)).map { Float($0/65)*0.8 }))
        for item: EventTrack in [.gp(.adelaide),.gp(.adelaideMoto),.layout(.bendChallenge),.layout(.monartoA)] {
            let a = item.circuit(reverse:false,terrain:terrain), b = item.circuit(reverse:true,terrain:terrain)
            for i in stride(from:0,to:a.count,by:13) {
                let j = b.index(-i)
                XCTAssertEqual(a.height(at:a.road[i].point),b.height(at:b.road[j].point),accuracy:0.01,item.name)
            }
        }
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race); s.pickTrack(.layout(.bendGP)); s.reverseGrid = true
        s.enterGarage(); s.startEvent()
        XCTAssertEqual(s.track.kartLayout,.bendGP)
        XCTAssertTrue(s.track.isReversed)
        XCTAssertEqual(s.drive.pose.forward,s.track.section(s.drive.pose.station).forward)
    }

    func testPublishedGeometryBeyondTotalLength() {
        let asum = Circuit(world:.asum)
        XCTAssertEqual(asum.corners.count,14)
        XCTAssertEqual(asum.length-asum.corners.last!.end+asum.corners[0].start,170,accuracy:1)
        for (venue,count) in [(WorldCircuit.canary,15),(.bahrain,14),(.trackhouse,11)] {
            XCTAssertEqual(Circuit(world:venue).corners.count,count)
        }
        let suzuka = Circuit(world:.suzuka)
        XCTAssertEqual(suzuka.length-suzuka.corners.last!.end+suzuka.corners[0].start,190,accuracy:1)
        XCTAssertEqual(suzuka.corners[2].start-suzuka.corners[1].end,157,accuracy:1)
        XCTAssertEqual(suzuka.corners.map(\.radius).min()!,10,accuracy:1)
        let algarve = Circuit(world:.algarve)
        XCTAssertEqual(algarve.corners.count,17)
        XCTAssertEqual(algarve.corners.filter { $0.sign > 0 }.count,7)
        XCTAssertEqual(algarve.corners.prefix(2).map(\.sign),[-1,1])
        let hairpin = algarve.corners[7]
        XCTAssertEqual(hairpin.sign,1)
        XCTAssertGreaterThan((hairpin.end-hairpin.start)/hairpin.radius,2.7)
        // Measure the continuous straight through the timing line from the
        // sampled tangents, independently of the polygon's authored units.
        let forward = algarve.road[0].forward
        var straight: Float = 0
        for sign in [-1,1] {
            for i in 1..<algarve.count {
                if dot(forward,algarve.road[algarve.index(sign*i)].forward)<0.999999 { break }
                straight += algarve.step
            }
        }
        XCTAssertEqual(straight,160,accuracy:2)
    }

    func testPoleAndSignedGridDistancesAcrossTheStartLine() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race); s.reverseGrid = true; s.enterGarage(); s.startEvent()
        let race = try XCTUnwrap(s.raceEvent)
        XCTAssertTrue(s.track.isReversed)
        XCTAssertEqual(race.entrants.map(\.distance),[2,1,0].map { s.track.gridBox($0).station })
        XCTAssertEqual(s.playerDistance,s.track.gridBox(3).station,accuracy:0.001)
        XCTAssertEqual(race.position(playerDistance:s.playerDistance),4)
        for car in race.entrants {
            XCTAssertEqual(s.track.delta(0,car.pose.station),car.distance,accuracy:0.001)
            XCTAssertEqual(s.track.section(car.distance).forward,car.pose.forward)
        }
        s.advanceDrive(3,Controls(gas:1),digital:false)
        XCTAssertEqual(s.playerDistance,s.track.gridBox(3).station,accuracy:0.001)
        for _ in 0..<200 { s.advanceDrive(1/60,Controls(gas:1),digital:false) }
        XCTAssertGreaterThan(s.playerDistance,0)
        XCTAssertEqual(s.drive.laps,0)
        XCTAssertNil(s.raceEvent?.playerFinish)
    }

    @MainActor func testFiveMinuteRaceDoesNotEndAfterFiveLaps() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race)
        s.raceFormat = .minutes(5)
        s.quickGrid = .eight
        s.enterGarage()
        s.startEvent()
        s.advanceDrive(3,Controls(),digital:false)
        for _ in 0..<21600 where s.menu.isEmpty {
            s.advanceDrive(1/60,steer(s.drive),digital:false)
            if s.drive.laps == 5 { XCTAssertNil(s.raceEvent?.playerFinish) }
        }
        XCTAssertGreaterThan(s.drive.laps,5)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(s.raceEvent?.playerFinish),300)
        XCTAssertEqual(s.menu,[.finish])
    }

    func testVisibleTowerAndMeasuredIntervals() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var race = SprintRace(lap,opponents:7)
        race.time = 10
        for i in race.entrants.indices { race.entrants[i].distance = Float(7-i)*10 }
        XCTAssertEqual(race.tower(playerDistance:35).map(\.rank),[3,4,5,6,7])
        XCTAssertEqual(race.tower(playerDistance:35)[2].id,27)
        XCTAssertEqual(race.tower(playerDistance:90).map(\.rank),[1,2,3,4,5])
        XCTAssertEqual(race.tower(playerDistance:0).map(\.rank),[4,5,6,7,8])
        XCTAssertEqual(SprintRace(lap).tower(playerDistance:0).count,4)
        var a = PassageTimes(), b = PassageTimes()
        a.record(from:9,to:11,time:5.1,dt:0.2)
        b.record(from:9,to:11,time:6.1,dt:0.2)
        XCTAssertEqual(b.interval(behind:a),1)
        b.record(from:9,to:11,time:7.1,dt:0.2)
        XCTAssertEqual(b.interval(behind:a),1)
    }

    private func steer(_ drive: Drive) -> Controls {
        let p = drive.pose, lap = drive.lap
        let diff = lap.pose(at:p.station+3.6).point-p.point
        let angle = atan(2*lap.vehicle.wheelbase*dot(diff,left(p.forward))/max(1,length_squared(diff)))
        let error = lap.pose(at:p.station+p.speed*0.15).speed*0.9-p.speed
        return Controls(steering:-angle/0.46,gas:clamp(0.2+error),brake:clamp(-error-0.22))
    }

    func testRaceProgressFollowsTheClockAndEachDriversFinish() {
        func progress(_ format: RaceFormat, _ time: Float, _ laps: Int,
                      finished: Bool = false, retired: Bool = false) -> RaceProgress {
            RaceProgress(format:format,elapsed:time,completed:laps,finished:finished,retired:retired)
        }
        XCTAssertEqual(progress(.minutes(5),179.9,5).readout,
                       .init(caption:"Time remaining",value:"2:01",detail:"LAP 6"))
        XCTAssertEqual(progress(.minutes(5),300,9).readout,.init(caption:"Lap 10",finalLap:true))
        XCTAssertEqual(progress(.laps(3),64,2).readout,.init(finalLap:true,value:"3 / 3"))
        XCTAssertEqual(progress(.minutes(5),0,0),.timed(seconds:300,lap:1))
        XCTAssertEqual(progress(.minutes(5),179.9,5),.timed(seconds:121,lap:6))
        XCTAssertEqual(progress(.minutes(5),299.99,9),.timed(seconds:1,lap:10))
        XCTAssertEqual(progress(.minutes(5),300,9),.finishThisLap(10))
        XCTAssertEqual(progress(.minutes(5),307,10,finished:true),.finished)
        XCTAssertEqual(progress(.minutes(5),307,8),.finishThisLap(9))
        XCTAssertEqual(progress(.laps(3),35,1),.laps(2,3))
        XCTAssertEqual(progress(.laps(3),64,2),.laps(3,3))
        XCTAssertEqual(progress(.laps(3),80,2,retired:true),.retired)
    }

    func testTimedChequeredFlagWaitsForStripeAndCooldownKeepsRunning() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race); s.raceFormat = .minutes(1); s.enterGarage(); s.startEvent()
        s.advanceDrive(3,Controls(),digital:false)
        while (s.raceEvent?.time ?? 0) < 60.02 { s.advanceDrive(1/60,steer(s.drive),digital:false) }
        XCTAssertTrue(s.menu.isEmpty)
        let lapsAtExpiry = s.drive.laps
        for _ in 0..<3600 where s.menu.isEmpty { s.advanceDrive(1/60,steer(s.drive),digital:false) }
        XCTAssertEqual(s.menu,[.finish])
        XCTAssertEqual(s.drive.laps,lapsAtExpiry+1)
        let finish = try XCTUnwrap(s.raceEvent?.playerFinish)
        XCTAssertGreaterThanOrEqual(finish,60)
        let cooldownStart = try XCTUnwrap(s.raceEvent?.time)
        let pose = s.pose, distance = s.playerDistance, records = s.trial.records.fastest.count
        var now = ProcessInfo.processInfo.systemUptime
        for _ in 0..<600 {
            now += 1/60
            s.tick(now,pollPad:false)
        }
        XCTAssertGreaterThan(try XCTUnwrap(s.raceEvent?.time)-cooldownStart,9.9)
        XCTAssertGreaterThan(abs(s.track.delta(pose.station,s.pose.station)),10)
        XCTAssertEqual(s.playerDistance,distance)
        XCTAssertEqual(s.raceEvent?.playerFinish,finish)
        XCTAssertEqual(s.trial.records.fastest.count,records)
        XCTAssertEqual(s.drivingScene.pose.point,s.pose.point)
        XCTAssertEqual(s.drivingScene.camera,.chase)
        for car in try XCTUnwrap(s.raceEvent).entrants where car.finish != nil {
            XCTAssertGreaterThan(car.speed,1)
            XCTAssertEqual(car.distance.truncatingRemainder(dividingBy:s.track.length),0,accuracy:0.01)
        }
        s.restartEvent()
        XCTAssertNil(s.raceEvent?.playerCooldown)
        XCTAssertEqual(s.raceEvent?.format,.minutes(1))
        XCTAssertEqual(s.raceEvent?.time,0)
    }

    func testTwoPlayerFinishHandsOffOnlyTheKartThatCrossed() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.duel); s.padCount = 2; s.raceFormat = .laps(1); s.enterGarage(); s.startEvent()
        s.advanceDrive(3,Controls(),digital:false)
        for _ in 0..<3600 where s.raceEvent?.playerFinish == nil { s.advanceDrive(1/60,steer(s.drive),digital:false) }
        let first = try XCTUnwrap(s.raceEvent?.playerFinish), initial = s.pose
        XCTAssertTrue(s.menu.isEmpty)
        for _ in 0..<3600 where s.menu.isEmpty {
            s.secondInput = steer(try XCTUnwrap(s.second).drive)
            s.advanceDrive(1/60,Controls(steering:1,brake:1),digital:false)
        }
        let second = try XCTUnwrap(s.second)
        XCTAssertEqual(s.menu,[.finish])
        XCTAssertNotNil(second.cooldown)
        XCTAssertGreaterThan(try XCTUnwrap(second.finish),first)
        XCTAssertGreaterThan(distance(initial.point,s.pose.point),1)
        XCTAssertEqual(s.racingField.first?.pose.point,second.visiblePose.point)
        XCTAssertEqual(s.secondScene(second).racers.first?.pose.point,s.pose.point)
    }
}

extension WorldRaceTests {
    func testInternationalProfilesCloseAndRemainInPlaceInReverse() throws {
        for (site,relief): (WorldCircuit,Float) in [(.bahrain,4.8),(.wackersdorf,5),(.leMans,1.4),(.granja,6)] {
            let track = Circuit(world:site), reverse = track.reversed()
            let h = track.road.enumerated().map { track.height(at:$0.element.point,station:track.station($0.offset)) }
            XCTAssertEqual(try XCTUnwrap(h.max())-(try XCTUnwrap(h.min())),relief,accuracy:0.05)
            for i in stride(from:0,to:track.count,by:8) {
                XCTAssertEqual(reverse.height(at:track.road[i].point,station:track.length-track.station(i)),h[i],accuracy:0.01)
            }
            if site == .bahrain {
                func height(_ turn: Int) -> Float {
                    let s = track.corners[turn-1].apex
                    return track.height(at:track.section(s).point,station:s)
                }
                XCTAssertGreaterThan(height(5),height(2))
                XCTAssertGreaterThan(height(5),height(6))
            }
        }
    }
}
