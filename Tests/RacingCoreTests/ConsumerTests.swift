import XCTest
@testable import Apex
import RacingCore

final class ConsumerTests: XCTestCase {
    func testKitPreviewCancelEditAndPersistence() throws {
        let old = try JSONDecoder().decode(DriverLook.self,from:Data(#"{"name":"Jess","number":43,"body":"blue","helmet":"red","stripe":"white","suit":"graphite"}"#.utf8))
        XCTAssertNil(old.shell)
        for kit in TeamKit.allCases {
            var flow = StudioFlow(draft:old,part:18)
            flow.preview(TeamKit.allCases.firstIndex(of:kit)!)
            let look = flow.draft
            XCTAssertEqual(look.teamKit,kit)
            XCTAssertEqual(look.number,43)
            XCTAssertEqual(look.name,"Jess")
            XCTAssertEqual(look.validated(count:0,owned:false),look)
            XCTAssertEqual(try JSONDecoder().decode(DriverLook.self,from:JSONEncoder().encode(look)),look)
            flow.draft.gloves = .white
            XCTAssertNil(flow.draft.teamKit)
            flow.undo()
            XCTAssertEqual(flow.draft,old)
        }
    }

    func testStudioRestoresPartAndValidatesWrapRegions() throws {
        var flow = StudioFlow(draft:DriverLook())
        flow.send(.part(1),count:0,owned:false)
        flow.send(.group(1),count:0,owned:false)
        XCTAssertEqual(flow.part,4)
        flow.send(.group(-1),count:0,owned:false)
        XCTAssertEqual(flow.part,1)
        let look = DriverLook(secondary:.gold,pin:.mint,finish:.matte,board:.black)
        XCTAssertEqual(look.validated(count:0,owned:false),DriverLook(finish:.matte,board:.black))
        XCTAssertEqual(look.validated(count:2,owned:true),look)
        XCTAssertEqual(try JSONDecoder().decode(DriverLook.self,from:JSONEncoder().encode(look)),look)
        let cache = KartShellCache()
        for fleet in [false,true] {
            func shell(_ l: DriverLook) -> Mesh {
                cache.body(.electric,paint:l.body.paint,braking:false,number:27,fleet:fleet,wrap:l.vinyl)
            }
            let a = shell(look), b = shell(DriverLook(finish:.gloss))
            XCTAssertFalse(a === b)
            XCTAssertEqual(a.vertices.map { $0.position },b.vertices.map { $0.position })
            XCTAssertNotEqual(a.vertices.map { $0.normal.w },b.vertices.map { $0.normal.w })
            XCTAssertNotEqual(a.vertices.map { $0.color },b.vertices.map { $0.color })
        }
    }

    func testCustomLiverySurvivesSaveAndSeparatesShells() throws {
        let look = DriverLook(body:.red,wrap:.sunset,decal:.surf,glow:.ice,rim:.flat)
        let decoded = try JSONDecoder().decode(DriverLook.self,from:JSONEncoder().encode(look))
        XCTAssertEqual(decoded.validated(count:0,owned:false),look)
        let legacy = DriverLook()
        XCTAssertNil(try JSONDecoder().decode(DriverLook.self,from:JSONEncoder().encode(legacy)).rim)
        XCTAssertNil(try JSONDecoder().decode(DriverLook.self,from:JSONEncoder().encode(legacy)).glow)
        let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        let cache = course.kartShells
        for fleet in [true,false] {
            let base = cache.body(.electric,paint:look.body.paint,braking:false,number:27,fleet:fleet)
            let custom = cache.body(.electric,paint:look.body.paint,braking:false,number:27,fleet:fleet,wrap:.sunset,decal:.surf)
            XCTAssertFalse(base === custom)
            XCTAssertNotEqual(base.vertices.map { $0.color },custom.vertices.map { $0.color })
        }
    }

    func testPresentationUsesPreviousDisplayedRecordOnly() {
        XCTAssertNil(TimeTrial.gainMS(15.001,over:nil,clean:true))
        XCTAssertNil(TimeTrial.gainMS(15.0011,over:15.0013,clean:true))
        XCTAssertNil(TimeTrial.gainMS(14,over:15,clean:false))
        XCTAssertNil(TimeTrial.gainMS(15.001,over:15,clean:true))
        XCTAssertEqual(TimeTrial.gainMS(14.9994,over:15.0017,clean:true),3)
    }

    func testAdvertisedPaintMatchesAwardsAndLegacyCredit() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        XCTAssertEqual(Mastery.milestones,[.orange,.mint,.orchid])
        for (index,name) in GameFeatures.candidates.sorted().enumerated() {
            XCTAssertEqual(Mastery.record(name,store:store),Mastery.milestones.first { $0.target == index+1 })
        }
        let all = GameFeatures.candidates
        let progress = Mastery.progress(all.union(GameFeatures.legacyRoutes.prefix(1)))
        XCTAssertEqual(progress,Mastery.progress(all)+"   +1 legacy")
    }

    func testCollectionGatesAndRefund() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        XCTAssertNil(Mastery.record("Unknown",store:store))
        XCTAssertEqual(Mastery.record("P1 Hindmarsh",store:store),.orange)
        XCTAssertNil(Mastery.record("P1 Hindmarsh",store:store))
        XCTAssertEqual(Mastery.routes(store),["P1 Hindmarsh"])
        let look = DriverLook(name:"Alice",number:12,body:.orange,helmet:.gold,stripe:.lagoon,suit:.mint)
        store.set(try JSONEncoder().encode(look),forKey:DriverLook.key)
        XCTAssertEqual(DriverLook.read(store),look)
        let limited = look.validated(count:1,owned:false)
        XCTAssertEqual(limited.body,.orange)
        XCTAssertEqual(limited.suit,.graphite)
        XCTAssertEqual(limited.helmet,.white)
        XCTAssertEqual(limited.stripe,.lime)
        XCTAssertEqual(limited.number,12)
        XCTAssertEqual(look.validated(count:3,owned:true),look)
        XCTAssertEqual(look.validated(count:3,owned:false).helmet,.white)
        XCTAssertFalse(ClubColour.orchid.unlocked(2,owned:true))
        XCTAssertTrue(ClubColour.orchid.unlocked(3,owned:false))
        store.set(Data([255]),forKey:DriverLook.key)
        XCTAssertEqual(DriverLook.read(store),DriverLook())
    }

    func testStudioConsumesPadEdges() {
        let session = Session.mainMenu(storage:nil,features:.shipping)
        var events = [String]()
        session.studioCommand = { events.append(String(describing:$0)) }
        var input = PadState()
        input.x = -1
        for i in 0...4 { session.handlePad(input,time:Double(i)*0.016,dt:0.016) }
        input.back = true
        session.handlePad(input,time:6,dt:0.016)
        XCTAssertEqual(events,["move(-1, 0)","cancel"])
        XCTAssertEqual(session.menu.last,.home)
    }

    func testImpactMaterialsAndRetrigger() {
        var first = ImpactVoice(), second = ImpactVoice()
        first.trigger(.init(strength:0.7,surface:.plastic))
        second.trigger(.init(strength:0.7,surface:.tyres))
        var reference = first
        var difference:Float = 0
        for i in 0..<15000 {
            if i == 88 { first.trigger(.init(strength:0.2)) }
            let x = first.sample()
            XCTAssertEqual(x,reference.sample())
            XCTAssertLessThan(abs(x),0.9)
            difference += abs(x-second.sample())
        }
        XCTAssertGreaterThan(difference,10)
        XCTAssertFalse(first.active)
    }
}

extension ConsumerTests {
    func testShippingRoadCamerasAndPreferences() {
        let key = UUID().uuidString
        let store = UserDefaults(suiteName:key)!
        defer { store.removePersistentDomain(forName:key) }
        store.set(Camera.map.rawValue,forKey:"apex.camera")
        let session = Session.mainMenu(storage:store,features:.shipping)
        XCTAssertEqual(session.camera,.chase)
        session.steadyView = true
        session.showMinimap = false
        session.chooseCamera(.balance)
        XCTAssertEqual(session.camera,.chase)
        session.changeCamera()
        XCTAssertEqual(session.camera,.driver)
        let next = Session.mainMenu(storage:store,features:.shipping)
        next.chooseMode(.race)
        next.pickTrack(.kart(.hindmarsh))
        next.enterGarage()
        next.startEvent()
        XCTAssertEqual(next.drivingScene.camera,.driver)
        XCTAssertTrue(next.drivingScene.steadyView)
        XCTAssertFalse(next.showMinimap)
        next.restartEvent()
        XCTAssertEqual(next.drivingScene.camera,.driver)
        next.changeCamera()
        XCTAssertEqual(next.camera,.chase)
    }
    func testDisplayNamesAndUnits() {
        XCTAssertEqual(SpeedDisplay.metric.label(20),"72 km/h")
        XCTAssertEqual(SpeedDisplay.imperial.label(20),"45 mph")
        XCTAssertEqual(SpeedDisplay.imperial.reading(26.8224),60)
        XCTAssertEqual(EventTrack.kart(.hindmarsh).consumerTitle,"Hindmarsh")
        XCTAssertEqual(EventTrack.kart(.auscarts).consumerTitle,"Port Melbourne")
        XCTAssertEqual(EventTrack.world(.powerKart).consumerTitle,"Canberra")
        XCTAssertEqual(EventTrack.world(.nuriootpa).consumerTitle,"Nuriootpa")
        XCTAssertEqual(Set(GameFeatures.candidates.map(EventTrack.publicLabel)).count,5)
        XCTAssertEqual(EventTrack.kart(.hindmarsh).name,"P1 Hindmarsh")
    }
}

extension ConsumerTests {
    func testLegacyTrimAndRevokedGloves() throws {
        var saved = DriverLook(body:.blue)
        let legacy = try JSONEncoder().encode(saved)
        XCTAssertFalse(String(decoding:legacy,as:UTF8.self).contains("gloveOverride"))
        XCTAssertEqual(try JSONDecoder().decode(DriverLook.self,from:legacy).gloves,.blue)
        saved.gloves = .gold
        XCTAssertEqual(saved.validated(count:7,owned:true).gloves,.gold)
        XCTAssertEqual(saved.validated(count:7,owned:false).gloves,.blue)
        XCTAssertNotEqual(ContentGrant.coast.rawValue,"apex.cosmetics.coast.v1")
    }
    func testSlidingContactsUseUnattenuatedRetriggerThreshold() {
        var sound = ImpactVoice()
        sound.trigger(ImpactSound(strength:0.5,glance:1))
        var reference = sound
        for i in 0..<1200 {
            if i == 400 { sound.trigger(ImpactSound(strength:0.56,glance:1)) }
            XCTAssertEqual(sound.sample(),reference.sample())
        }
    }
}
