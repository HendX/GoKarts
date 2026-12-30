import XCTest
import RacingCore
@testable import Apex

final class RaceMeetingTests: XCTestCase {
    func testAdministration() {
        let seed = RaceMeeting.qualifyingGrid([3,2,1,27],validTimes:[1:[.nan,24],27:[25,24],2:[-1]])
        XCTAssertEqual(seed,[1,27,3,2])
        var m = RaceMeeting(drivers:seed,rounds:[.init("A",grid:.previous),.init("B",grid:.reverse(2)),.init("C",grid:.points)])
        XCTAssertFalse(m.record(round:0,finishers:[1,1]))
        XCTAssertFalse(m.record(round:0,finishers:[99]))
        XCTAssertTrue(m.record(round:0,finishers:[1,2,3]))
        XCTAssertEqual(m.grid,[2,1,3,27])
        XCTAssertFalse(m.record(round:0,finishers:[3]))
        XCTAssertEqual(m.scores[27],0)
        XCTAssertTrue(m.record(round:1,finishers:[2,1,27,3]))
        XCTAssertEqual(m.grid,[2,1,3,27])
        XCTAssertTrue(m.record(round:2,finishers:[1,2]))
        XCTAssertEqual(m.standings.first,1)
        XCTAssertEqual(m.scores[1],27)
        XCTAssertTrue(m.complete)
        XCTAssertFalse(m.record(round:3,finishers:[]))
    }

    @MainActor func testMeetingJourney() throws {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.chooseMeeting()
        s.pickTrack(.kart(.hindmarsh))
        s.enterGarage()
        s.startEvent()
        let seed = s.fieldSeed
        for n in 0..<3 {
            let m = try XCTUnwrap(s.meeting)
            XCTAssertEqual(m.index,n)
            let race = try XCTUnwrap(s.raceEvent)
            XCTAssertEqual(race.startingOrder,m.grid)
            XCTAssertEqual(RaceOrder(s,race:race).rows.map(\.number),m.grid)
            XCTAssertEqual(s.fieldSeed,seed)
            for entry in race.entrants {
                let box = s.track.gridBox(try XCTUnwrap(m.grid.firstIndex(of:entry.number)))
                XCTAssertEqual(entry.gridBox?.station,box.station)
                XCTAssertEqual(entry.gridBox?.lane,box.lane)
            }
            s.raceEvent?.time = 80
            s.raceEvent?.playerFinish = 80
            s.flagTime = 80
            s.menu = [.finish]
            XCTAssertNil(s.classifiedMeeting)
            s.performEventAction(.nextRound)
            XCTAssertEqual(s.meeting,m)
            s.raceEvent?.time = 106
            XCTAssertEqual(s.classifiedMeeting?.scores[27],10*(n+1))
            s.performEventAction(.restart)
            XCTAssertEqual(s.meeting,m)
            XCTAssertNil(s.flagTime)
            s.raceEvent?.time = 80
            s.raceEvent?.playerFinish = 80
            s.flagTime = 80
            s.menu = [.finish]
            for i in 0..<3 { s.raceEvent?.entrants[i].finish = 81+Float(i) }
            if n < 2 { s.activateMenuItem() }
            else {
                XCTAssertTrue(try XCTUnwrap(s.classifiedMeeting).complete)
                XCTAssertFalse(s.eventMenuActions.contains(.nextRound))
            }
        }
        s.leaveEvent()
        XCTAssertNil(s.meeting)
        s.chooseMode(.race)
        XCTAssertNil(s.meeting)
    }
}
