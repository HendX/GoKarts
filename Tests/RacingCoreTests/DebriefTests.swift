import XCTest
@testable import Apex
import RacingCore

final class DebriefTests: XCTestCase {
    @MainActor func testLocalResultsAndTower() throws {
        let s = Session.mainMenu(storage:nil)
        var race = SprintRace(s.course.lap,opponents:7)
        race.time = 10
        let retired = try XCTUnwrap(race.tower(playerDistance:100,playerRetired:true).last)
        XCTAssertEqual(retired.id,27)
        XCTAssertEqual(retired.rank,8)
        XCTAssertEqual(retired.interval,"DNF")
        race.playerFinish = 10
        let order = RaceOrder(race:race,drive:s.drive)
        XCTAssertTrue(order.provisional)
        let provisional = order.headline(qualifying:false,event:false,pending:true)
        XCTAssertEqual(provisional.status,"Provisional")
        XCTAssertFalse(provisional.won)
        XCTAssertEqual(order.rows.map(\.number),RaceOrder(s,race:race).rows.map(\.number))
        race.time = 34.9
        XCTAssertTrue(RaceOrder(race:race,drive:s.drive).provisional)
        race.time = 35
        let closed = RaceOrder(race:race,drive:s.drive)
        XCTAssertFalse(closed.provisional)
        XCTAssertTrue(closed.headline(qualifying:false,event:false,pending:false).won)
        let qualifying = closed.headline(qualifying:true,event:true,pending:false)
        XCTAssertEqual(qualifying.place,"Q")
        XCTAssertFalse(qualifying.won)
        XCTAssertFalse(closed.headline(qualifying:false,event:false,pending:false,eligible:false).won)
        XCTAssertEqual(closed.rows.count,8)
        XCTAssertEqual(closed.gap(try XCTUnwrap(closed.rows.first(where: \.pending))),"—")
    }

    @MainActor func testTimedClassificationKeepsPendingGapBlankAndUsesWholeLaps() throws {
        let s = Session.mainMenu(storage:nil)
        s.eventMode = .online
        s.online.seats = Array(0..<8)
        s.online.seat = 4
        var race = SprintRace(s.course.lap,withRivals:false,format:.minutes(1))
        race.time = 89
        s.raceEvent = race
        let length = s.track.length
        for i in 0..<7 {
            let time: Float? = i == 6 ? nil : i < 2 ? 86.0004 : 86.0006
            s.online.results[i] = OnlineFinish(distance:length*(i < 4 ? 3 : 2),time:time)
        }
        let provisional = RaceOrder(s,race:race)
        XCTAssertTrue(provisional.provisional)
        let pending = try XCTUnwrap(provisional.rows.first(where:{ $0.pending }))
        XCTAssertEqual(provisional.gap(pending),"—")
        s.online.results[7] = OnlineFinish(distance:length,time:89)
        let order = RaceOrder(s,race:race)
        XCTAssertFalse(order.provisional)
        XCTAssertEqual(order.viewerRank,5)
        XCTAssertEqual(order.rows.map(order.gap),["Leader","+0.000","+0.001","+0.001","+1 lap","+1 lap","+2 laps","—"])
        XCTAssertTrue(try XCTUnwrap(order.rows.last).retired)
    }

    @MainActor func testSetupRetainsRaceChoicesAndReplayStartsFresh() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race)
        s.pickTrack(.world(.nuriootpa))
        s.enterGarage()
        s.chooseWeather(.wet)
        s.raceFormat = .minutes(5)
        s.startEvent()
        s.menu = [.finish]
        s.moveMenuFocus(SIMD2(0,1))
        s.activateMenuItem()
        XCTAssertEqual(s.menu,[.home,.tracks,.vehicles])
        XCTAssertEqual(s.eventTrack,.world(.nuriootpa))
        XCTAssertEqual(s.eventConditions.weather,.wet)
        XCTAssertEqual(s.raceFormat,.minutes(5))
        s.startEvent()
        s.raceEvent?.time = 90
        s.menu = [.finish]
        s.activateMenuItem()
        XCTAssertEqual(s.raceEvent?.time,0)
        XCTAssertTrue(s.playing)
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertTrue(s.trial.raceLaps.isEmpty)
    }
}
