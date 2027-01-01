import XCTest
import RacingCore
@testable import Apex

final class CircuitAdmissionTests: XCTestCase {
    func testSurveyUsesTheLocalRoadEdgesAcrossTheTimingSeam() throws {
        let track = Circuit(world:.nuriootpa)
        XCTAssertEqual(track.width,7)
        XCTAssertEqual(track.width(at:0),8)
        let p = track.road[0]
        let report = P1Accuracy(benchmark:P1Benchmark(Lap(track,.two)))
        func check(_ span: Float) throws -> Float {
            let gate = P1Accuracy.Gate(name:"Grid",fromTurn:track.corners.count,throughTurn:1,
                                       left:p.across(span/2),right:p.across(-span/2))
            return try report.spatial([gate],surveyed:true).widthRMS
        }
        XCTAssertEqual(try check(8),0,accuracy:0.001)
        XCTAssertEqual(try check(7),1,accuracy:0.001)
        XCTAssertThrowsError(try P1Accuracy.selection(EventTrack.world(.nuriootpa).name+" · REVERSE"))
    }

    func testEveryModelAuditedAndNormalMenuFailsClosed() {
        let study = EventTrack.deck(.driftCity)
        XCTAssertEqual(study.admission,.study)
        XCTAssertFalse(study.admission.released)
        XCTAssertTrue(study.routeDisclosure.contains("Estimated"))
        XCTAssertNil(EventTrack.onlineChoice("Drift City · Elizabeth South",reverse:false))
        XCTAssertTrue(EventTrack.disputedRoutes.isSubset(of: Set(EventTrack.all.filter { !$0.admission.released }.map(\.name))))
        XCTAssertEqual(Set(EventTrack.all.map(\.name)),Set(EventTrack.researchIndex.keys))
        XCTAssertEqual(EventTrack.all.count,EventTrack.researchIndex.count)
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race)
        s.filterCircuits(.australia)
        XCTAssertEqual(s.trackSites,[.kart(.hindmarsh),.kart(.auscarts),.layout(.bendGP),.layout(.monartoA),
                                     .world(.nuriootpa),.world(.portElliot),.world(.pooraka),study,.world(.ozEkarts),.world(.powerKart),.world(.kingston),.world(.oxley),.deck(.bibraLake),.deck(.joondalup),.deck(.malaga),.deck(.braybrook),.deck(.campbellfield),.deck(.moorabbin),.world(.moorePark),.world(.thomastown),.world(.bayswater)])
        for track in EventTrack.all where track.admission == .prototype {
            s.pickTrack(track)
            s.browseSite(track)
            XCTAssertEqual(s.eventTrack,.kart(.hindmarsh))
            XCTAssertNil(EventTrack.onlineChoice(track.name,reverse:false))
            XCTAssertNil(EventTrack.onlineChoice(track.name,reverse:true))
        }
        XCTAssertNil(EventTrack.onlineChoice("Unreviewed",reverse:false))
        XCTAssertNil(EventTrack.onlineChoice(EventTrack.world(.nuriootpa).name,reverse:true))
        s.chooseWorldCircuit(.kartmania)
        s.select(deck:.nitro)
        XCTAssertTrue(EventTrack.model(s.track).admission.released)
    }

    func testLegacyPrototypeSaveStaysOnDiskAndCannotStartAnEvent() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        let item = EventTrack.deck(.driftCity)
        let old = SavedKartEvent(mode:.race,circuitName:"Drift City · Elizabeth South",vehicle:.electric,reversed:false,
                                 conditions:TrackConditions(),power:.full,format:.laps(3),difficulty:Session.mainMenu(storage:nil).raceDifficulty)
        let data = try PropertyListEncoder().encode(old)
        store.set(data,forKey:SavedKartEvent.key)
        let s = Session.mainMenu(storage:store)
        XCTAssertNil(s.lastKartEvent)
        s.lastKartEvent = old
        s.driveAgain()
        XCTAssertEqual(s.menu,[.home])
        XCTAssertFalse(s.circuitLab)
        XCTAssertFalse(item.allowsReverse)
        XCTAssertFalse(item.circuit(reverse:true,terrain:nil).isReversed)
        XCTAssertNil(EventTrack.onlineChoice(item.name,reverse:false))
        s.chooseMode(.trial)
        s.pickTrack(item)
        s.enterGarage()
        s.startEvent()
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertFalse(s.prototypeOnDisplay)
        XCTAssertEqual(item.consumerTitle,"Elizabeth South")
        XCTAssertEqual(item.directionName(reverse:false),"Forward")
        XCTAssertEqual(s.displayedAdmission,.study)
        XCTAssertEqual(s.track.name,item.name)
        XCTAssertNil(Lap(s.track,.electric).pitLane)
        XCTAssertEqual(store.data(forKey:SavedKartEvent.key),data)
        s.leaveEvent()
        s.chooseMode(.online)
        XCTAssertEqual(s.eventTrack,.kart(.hindmarsh))
        XCTAssertFalse(s.trackSites.contains(item))
        s.pickTrack(item)
        XCTAssertEqual(s.eventTrack,.kart(.hindmarsh))
    }

    func testOlderHostCannotAdvertiseOrStageUnsupportedCourse() throws {
        let s = Session.mainMenu(storage:nil)
        s.openOnlineMenu()
        s.circuitLab = true
        let m = s.online
        m.seat = 1
        m.phase = .lobby
        let grid = OnlineGrid(circuit:EventTrack.deck(.driftCity).name,reverse:false,kart:.electric,
                              format:.laps(3),setup:KartSetup(),conditions:TrackConditions(),power:.full,elevation:nil)
        func send(_ message: RaceMessage) throws {
            let bytes = try JSONEncoder().encode(message)
            s.onlineEvent(.control(0,String(decoding:bytes,as:UTF8.self)),now:1)
        }
        try send(.selection(OnlineSelection(grid)))
        XCTAssertNil(m.selection)
        XCTAssertTrue(m.status.contains("unavailable"))
        s.onlineEvent(.lock([0,1],1),now:2)
        try send(.grid(grid))
        XCTAssertEqual(s.menu.last,.online)
        XCTAssertNotEqual(s.online.phase,.racing)
        XCTAssertEqual(s.eventTrack,.kart(.hindmarsh))
    }
}
