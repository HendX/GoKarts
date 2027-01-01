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

    func testQualifyingDistanceDoesNotReplaceRaceLength() {
        for preset in RaceMeeting.Preset.allCases {
            var event = RaceMeeting.make(preset,rules:.init(qualifier:.three),opponents:7)
            let length = RaceFormat.minutes(12)
            if event.qualifying {
                XCTAssertEqual(length.session(event),.laps(preset == .custom ? 3 : 2))
                XCTAssertTrue(event.recordQualifying(round:0,best:[27:22,1:21]))
                XCTAssertEqual(event.report?.rows.first?.number,1)
                XCTAssertEqual(event.report?.rows.first?.next,1)
                XCTAssertEqual(event.report?.rows.last?.time,nil)
            }
            XCTAssertEqual(length.session(event),length)
            XCTAssertEqual(RaceFormat.laps(9).session(event),.laps(9))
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

    func testLocalDistanceRestoresLongEventsAndRejectsInvalidAmounts() throws {
        var meeting = RaceMeeting.make(.sprint)
        XCTAssertTrue(meeting.record(round:0,finishers:[1,27,2,3]))
        let track = EventTrack.kart(.hindmarsh)
        for timed in [false,true] {
            for length in [0,1,12,13,99,100] {
                let save = try XCTUnwrap(MobileMeetingSave(meeting,track:track,difficulty:.club,laps:length,night:false,timed:timed))
                XCTAssertEqual(save.restore(for:track),RaceFormat.lengths.contains(length) ? meeting : nil)
            }
        }
    }

    func testMobileClassificationPersistsThroughReopeningAndClearsFinal() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        let track = EventTrack.kart(.hindmarsh)
        func commit(_ score: RaceMeeting, _ before: RaceMeeting, at site: EventTrack) throws {
            _ = try MobileMeetingSave.classify(score,after:before,track:site,difficulty:.club,
                                              laps:4,night:true,timed:true,storage:store)
        }
        for preset in RaceMeeting.Preset.allCases {
            var event = RaceMeeting.make(preset,rules:.init(qualifier:.three,second:.pair,finale:.double))
            while !event.complete {
                let before = event
                if event.qualifying { XCTAssertTrue(event.recordQualifying(round:event.index,best:[27:23,2:20])) }
                else { XCTAssertTrue(event.record(round:event.index,finishers:[1,27,2,3])) }
                if event.complete {
                    // An equal grid and finishing order do not identify the saved weekend.
                    for (laps,timed,night,skill) in [(3,true,true,RaceDifficulty.club),
                                                     (4,false,true,.club),(4,true,false,.club),(4,true,true,.pro)] {
                        _ = try MobileMeetingSave.classify(event,after:before,track:track,difficulty:skill,
                                                          laps:laps,night:night,timed:timed,storage:store)
                        XCTAssertEqual(MobileMeetingSave.load(from:store)?.restore(for:track),before)
                    }
                    try commit(event,before,at:.world(.powerKart))
                    XCTAssertEqual(MobileMeetingSave.load(from:store)?.restore(for:track),before)
                }
                try commit(event,before,at:track)
                let reopened = try XCTUnwrap(UserDefaults(suiteName:suite))
                if event.complete {
                    XCTAssertNil(reopened.data(forKey:MobileMeetingSave.key))
                    break
                }
                XCTAssertThrowsError(try commit(event,event,at:track))
                let save = try XCTUnwrap(MobileMeetingSave.load(from:reopened))
                XCTAssertEqual(save.resumeTrack(),track)
                XCTAssertEqual(save.laps,4)
                XCTAssertEqual(save.timed,true)
                XCTAssertTrue(save.night)
                let restored = try XCTUnwrap(save.restore(for:track))
                XCTAssertEqual(restored,event)
                event = restored
            }
        }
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

extension RaceMeetingTests {
    @MainActor func testRaceEventFieldSizes() throws {
        for size in QuickGrid.allCases {
            let s = Session.mainMenu(storage:nil,features:.shipping)
            s.chooseMeeting()
            s.pickTrack(.kart(.hindmarsh))
            s.enterGarage()
            s.setMeetingGrid(size)
            s.configureMeeting(preset:.cup)
            s.startEvent()
            let roster = Array((1...size.opponents).reversed())+[27]
            for round in 0..<3 {
                let m = try XCTUnwrap(s.meeting)
                let race = try XCTUnwrap(s.raceEvent)
                XCTAssertEqual(m.drivers,roster)
                XCTAssertEqual(m.index,round)
                XCTAssertEqual(race.startingOrder,m.grid)
                XCTAssertEqual(race.entrants.count,size.opponents)
                XCTAssertEqual(race.position(playerDistance:s.playerDistance),round == 1 ? 1 : roster.count)
                XCTAssertEqual(RaceOrder(s,race:race).rows.map(\.number),m.grid)
                XCTAssertEqual(m.grid,round == 1 ? Array(roster.reversed()) : roster)
                s.menu = [.finish]
                s.flagTime = 80
                s.raceEvent?.playerFinish = 89
                s.raceEvent?.time = 89
                for i in race.entrants.indices {
                    s.raceEvent?.entrants[i].finish = Float(80+size.opponents-i)
                    s.raceEvent?.entrants[i].distance = 3*s.track.length
                }
                let classified = try XCTUnwrap(s.classifiedMeeting)
                XCTAssertEqual(classified.results.last,roster)
                XCTAssertTrue(classified.scores.values.allSatisfy { $0 > 0 })
                if round < 2 { s.performEventAction(.nextRound) }
                else { XCTAssertEqual(classified.winner,roster.first) }
            }
        }
    }

    func testLargerMeetingCheckpointsAndReverseGrids() throws {
        for size in [QuickGrid.six,.eight] {
            for preset in RaceMeeting.Preset.allCases {
                var m = RaceMeeting.make(preset,rules:.init(second:.reverse,finale:.double),opponents:size.opponents)
                let ids = m.drivers
                while !m.complete {
                    if m.qualifying {
                        XCTAssertTrue(m.recordQualifying(round:m.index,best:[27:23,1:24]))
                        XCTAssertEqual(m.grid,[27,1]+ids.dropLast(2))
                    } else {
                        let heat = m.rounds[m.index].title == "Heat 1"
                        XCTAssertTrue(m.record(round:m.index,finishers:Array(ids.dropLast())))
                        if heat { XCTAssertEqual(m.grid,Array(ids.dropLast().reversed())+[27]) }
                    }
                    if !m.complete {
                        let save = try XCTUnwrap(MobileMeetingSave(m,track:.kart(.hindmarsh),difficulty:.pro,laps:3,night:true))
                        let copy = try JSONDecoder().decode(MobileMeetingSave.self,from:JSONEncoder().encode(save))
                        XCTAssertEqual(copy.restore(for:.kart(.hindmarsh)),m)
                    }
                }
            }
        }
    }
}

extension RaceMeetingTests {
    func testFieldSizeMigrationAndCorruptRoster() throws {
        var meeting = RaceMeeting.make(.cup)
        XCTAssertTrue(meeting.record(round:0,finishers:[2,27]))
        let save = try XCTUnwrap(MobileMeetingSave(meeting,track:.kart(.hindmarsh),difficulty:.sport,laps:3,night:false))
        var dict = try XCTUnwrap(JSONSerialization.jsonObject(with:JSONEncoder().encode(save)) as? [String:Any])
        func restore() throws -> RaceMeeting? {
            try JSONDecoder().decode(MobileMeetingSave.self,from:JSONSerialization.data(withJSONObject:dict)).restore(for:.kart(.hindmarsh))
        }
        dict.removeValue(forKey:"opponents")
        XCTAssertEqual(try restore(),meeting)
        dict["opponents"] = 99
        XCTAssertNil(try restore())
    }

    @MainActor func testRivalPreferenceIsIndependentOfQuickRace() throws {
        let key = "event.grid."+UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:key))
        defer { store.removePersistentDomain(forName:key) }
        let s = Session.mainMenu(storage:store,features:.shipping)
        s.quickGrid = .six
        s.chooseMeeting()
        s.pickTrack(.kart(.hindmarsh))
        s.enterGarage()
        s.setMeetingGrid(.eight)
        let next = Session.mainMenu(storage:store,features:.shipping)
        next.chooseMeeting()
        XCTAssertEqual(next.meeting?.drivers.count,8)
        XCTAssertEqual(next.quickGrid,.six)
    }
}

extension RaceMeetingTests {
    @MainActor func testPadResultsQueueAndDisconnect() throws {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.chooseInput(.gamepad,persist:false)
        s.chooseMeeting()
        s.pickTrack(.kart(.hindmarsh))
        s.enterGarage()
        s.startEvent()
        func press(_ key: WritableKeyPath<PadState,Bool>) {
            var p = PadState()
            p[keyPath:key] = true
            s.handlePad(p,time:1,dt:1/60)
            s.handlePad(p,time:1.01,dt:1/60)
            s.handlePad(PadState(),time:1.02,dt:1/60)
        }
        s.primaryControllerChanged(lostDriver:true)
        XCTAssertEqual(s.menu,[.pause])
        XCTAssertFalse(s.playing)
        press(\.confirm)
        XCTAssertTrue(s.playing)
        s.pause()
        s.flagTime = 80
        s.raceEvent?.time = 80
        s.raceEvent?.playerFinish = 80
        s.menu = [.finish]
        press(\.confirm)
        XCTAssertTrue(s.nextRoundQueued)
        press(\.back)
        XCTAssertFalse(s.nextRoundQueued)
        XCTAssertEqual(s.selectedEventAction,.nextRound)
        press(\.back)
        XCTAssertEqual(s.selectedEventAction,.exit)
        XCTAssertEqual(s.meeting?.index,0)
        s.moveMenuFocus(.init(0,-1))
        s.moveMenuFocus(.init(0,-1))
        press(\.confirm)
        s.primaryControllerChanged(lostDriver:true)
        XCTAssertFalse(s.nextRoundQueued)
        press(\.confirm)
        s.tick(0,pollPad:false)
        XCTAssertEqual(s.menu,[.finish])
        s.raceEvent?.time = 105
        s.tick(1,pollPad:false)
        XCTAssertEqual(s.meeting?.index,1)
        XCTAssertEqual(s.meeting?.scores[27],10)
        XCTAssertTrue(s.playing)
        XCTAssertFalse(s.nextRoundQueued)
        XCTAssertEqual(s.raceEvent?.startingOrder,s.meeting?.grid)
    }
}

extension RaceMeetingTests {
    func testReportKeepsPointsSeparateFromNextGrid() throws {
        var event = RaceMeeting.make(.custom,rules:.init(qualifier:.two,second:.pair,finale:.double,scoring:.wins))
        XCTAssertNil(event.report)
        XCTAssertTrue(event.recordQualifying(round:0,best:[27:25,1:25,2:26]))
        let grid = try XCTUnwrap(event.report)
        XCTAssertEqual(grid.rows.map(\.number),[1,27,2,3])
        XCTAssertNil(grid.rows.last?.time)
        XCTAssertTrue(grid.rows.allSatisfy { $0.earned == 0 && $0.next == $0.rank })
        XCTAssertTrue(event.record(round:1,finishers:[27,2,1]))
        let heat = try XCTUnwrap(event.report)
        XCTAssertEqual(heat.rows.first?.earned,12)
        XCTAssertEqual(heat.rows.first?.next,2)
        XCTAssertNil(heat.rows.last?.finish)
        XCTAssertNil(heat.rows.first?.time)
        XCTAssertTrue(event.record(round:2,finishers:[2,27]))
        XCTAssertTrue(event.record(round:3,finishers:[27,2]))
        let final = try XCTUnwrap(event.report)
        XCTAssertEqual(final.winner,27)
        XCTAssertNil(final.nextTitle)
        XCTAssertTrue(final.rows.allSatisfy { $0.next == nil })
        XCTAssertEqual(final.rows.first?.earned,24)
        XCTAssertEqual(final.rows.first?.total,42)
        XCTAssertEqual(heat.rows.first?.total,12)
    }
}

extension RaceMeetingTests {
    func testEveryEventOptionRoundTripsWithoutChangingOtherFields() {
        let initial = RaceMeeting.Rules()
        for field in RaceMeeting.Rules.Field.allCases {
            let row = initial.choices(field)
            XCTAssertEqual(row.titles.count,row.drafts.count)
            for draft in row.drafts {
                let forward = draft.choices(field).step(1)
                XCTAssertEqual(forward.choices(field).step(-1),draft)
                for other in RaceMeeting.Rules.Field.allCases where other != field {
                    XCTAssertEqual(initial.choices(other).selected,draft.choices(other).selected)
                }
            }
        }
    }
}
