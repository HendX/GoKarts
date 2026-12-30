import XCTest
import RacingCore
@testable import Apex

final class RaceMeetingTests: XCTestCase {
    func testSavedScoringAndCountback() throws {
        let legacy = Data(#"{"qualifier":"2 laps","second":"Flip 2","finale":"Normal"}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(RaceMeeting.Rules.self,from:legacy),.init())
        for scoring in RaceMeeting.Rules.Scoring.allCases {
            let rules = RaceMeeting.Rules(finale:.double,scoring:scoring)
            let saved = try JSONEncoder().encode(rules)
            let restored = try JSONDecoder().decode(RaceMeeting.Rules.self,from:saved)
            XCTAssertEqual(restored,rules)
            var event = RaceMeeting.make(.custom,rules:restored)
            XCTAssertTrue(event.recordQualifying(round:0,best:[1:12]))
            XCTAssertTrue(event.record(round:1,finishers:[1,27,3]))
            XCTAssertEqual(event.grid,[27,1,3,2])
            XCTAssertTrue(event.record(round:2,finishers:[27,1,3]))
            XCTAssertEqual(event.grid,[27,1,3,2])
            XCTAssertNil(event.winner)
            XCTAssertTrue(event.record(round:3,finishers:[1,27]))
            XCTAssertEqual(event.scores[1],3*scoring.awards[0]+scoring.awards[1])
            XCTAssertEqual(event.scores[2],0)
            XCTAssertEqual(event.winner,1)
        }
        var gp = RaceMeeting.make(.grandPrix)
        gp.recordQualifying(round:0,best:[27:14])
        gp.record(round:1,finishers:[])
        XCTAssertNil(gp.winner)
    }

    func testWinWeightingChangesTitleAndBreaksTieByLatestFinish() {
        for scoring in RaceMeeting.Rules.Scoring.allCases {
            var event = RaceMeeting.make(.custom,rules:.init(qualifier:.off,finale:.off,scoring:scoring))
            XCTAssertTrue(event.record(round:0,finishers:[1,2,3,27]))
            XCTAssertTrue(event.record(round:1,finishers:[27,2,3,1]))
            XCTAssertEqual(event.scores[1],event.scores[27])
            XCTAssertEqual(event.winner,scoring == .wins ? 27 : 2)
        }
    }

    func testGrandPrixGridAndRetry() {
        var meeting = RaceMeeting.make(.grandPrix)
        XCTAssertTrue(meeting.qualifying)
        XCTAssertFalse(meeting.record(round:0,finishers:[27]))
        XCTAssertFalse(meeting.recordQualifying(round:0,best:[99:2]))
        var preview = meeting
        XCTAssertTrue(preview.recordQualifying(round:0,best:[27:20,2:20,1:.nan,3:0]))
        XCTAssertEqual(preview.grid,[2,27,3,1])
        XCTAssertEqual(preview.results,[[2,27]])
        XCTAssertEqual(preview.scores.values.reduce(0,+),0)
        XCTAssertFalse(preview.recordQualifying(round:0,best:[:]))
        XCTAssertTrue(meeting.recordQualifying(round:0,best:[27:19,1:.infinity]))
        XCTAssertEqual(meeting.grid,[27,3,2,1])
        XCTAssertTrue(meeting.record(round:1,finishers:[1,2]))
        XCTAssertEqual(meeting.standings,[1,2,3,27])
        XCTAssertTrue(meeting.complete)
        var empty = RaceMeeting.make(.grandPrix)
        XCTAssertTrue(empty.recordQualifying(round:0,best:[:]))
        XCTAssertEqual(empty.grid,empty.drivers)
    }

    func testRestoreOnlyAcceptedRounds() throws {
        let track = EventTrack.kart(.hindmarsh)
        for preset in RaceMeeting.Preset.allCases {
            var m = RaceMeeting.make(preset,rules:.init(finale:.double,scoring:.close))
            XCTAssertNil(MobileMeetingSave(m,track:track,difficulty:.club,laps:3,night:true))
            while !m.complete {
                if m.qualifying { XCTAssertTrue(m.recordQualifying(round:m.index,best:[27:21,1:22])) }
                else { XCTAssertTrue(m.record(round:m.index,finishers:[1,27,2])) }
                let saved = MobileMeetingSave(m,track:track,difficulty:.club,laps:3,night:true)
                if m.complete { XCTAssertNil(saved); break }
                let bytes = try PropertyListEncoder().encode(XCTUnwrap(saved))
                let restored = try PropertyListDecoder().decode(MobileMeetingSave.self,from:bytes)
                XCTAssertEqual(restored.restore(for:track),m)
                XCTAssertNil(restored.restore(for:.world(.powerKart)))
                XCTAssertNil(MobileMeetingSave(m,track:track,difficulty:.club,laps:0,night:true)?.restore(for:track))
            }
        }
    }

    func testAllCustomOrdersAndRecovery() throws {
        for q in RaceMeeting.Rules.Qualifier.allCases {
            for grid in RaceMeeting.Rules.SecondGrid.allCases {
                for final in RaceMeeting.Rules.Finale.allCases {
                    for scoring in RaceMeeting.Rules.Scoring.allCases {
                        let rules = RaceMeeting.Rules(qualifier:q,second:grid,finale:final,scoring:scoring)
                        var m = RaceMeeting.make(.custom,rules:rules)
                        XCTAssertEqual(m.qualifyingLaps,q.laps)
                        if q != .off {
                            XCTAssertTrue(m.recordQualifying(round:0,best:[27:21,3:22]))
                            XCTAssertEqual(m.grid,[27,3,2,1])
                        }
                        XCTAssertEqual(m.rounds[m.index].kind,.heat)
                        XCTAssertTrue(m.record(round:m.index,finishers:[1,2,27]))
                        XCTAssertEqual(m.grid,grid == .previous ? [1,2,27,3] : grid == .pair ? [2,1,27,3] : [27,2,1,3])
                        let save = try XCTUnwrap(MobileMeetingSave(m,track:.kart(.hindmarsh),difficulty:.club,laps:3,night:false,timed:true))
                        XCTAssertEqual(save.timed,true)
                        let bytes = try PropertyListEncoder().encode(save)
                        XCTAssertEqual(try PropertyListDecoder().decode(MobileMeetingSave.self,from:bytes).restore(for:.kart(.hindmarsh)),m)
                        XCTAssertTrue(m.record(round:m.index,finishers:[2,1,27,3]))
                        if final != .off {
                            XCTAssertEqual(m.grid,[2,1,27,3])
                            XCTAssertTrue(m.record(round:m.index,finishers:[27,3,2,1]))
                        }
                        XCTAssertTrue(m.complete)
                        let multiplier = final == .off ? 0 : final == .double ? 2 : 1
                        XCTAssertEqual(m.scores[27],2*scoring.awards[2]+multiplier*scoring.awards[0])
                        XCTAssertEqual(m.standings.first,final == .double ? 27 : 2)
                    }
                }
            }
        }
    }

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
