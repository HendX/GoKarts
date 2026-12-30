import Foundation
import XCTest
@testable import Apex
@testable import RacingCore

final class R3WheelTests: XCTestCase {
    // Physical PC-mode R3, 346E:0005, captured through Apex on an M3 Mac.
    private let captured = """
    05010904A1018501A10005010930093109320933093409350937093616008026FF7F7510950881020501093915002507
    3500463B01651475049501814205091901298015002501958075018102950175048103C00600FF0900A10185AF090115
    0026040075089501B1020902090375209502B102090475409501B10285AF090115002604007508950191020902090375
    2095029102090475409501910285AF09011500260400750895018102090209037520950281020904754095018102C005
    0F0992A102850209221501250A3501450A750895018102099F09A009A409A60994150025013500450175019505810295
    038103C00921A102850109221501250A3501450A7508950191020925A102092609270930093109320933093409400941
    09420943250B15013501450B750895019100C009500954095109A7150026FF7F350046FF7F66031055FD751095049102
    55006600000952150026FF003500461027750895019102095315012508350145087508950191020955A1020501093009
    3115002501750195029102C0050F095695019102950591030957A1020B01000A000B02000A00661400150027A08C0000
    350047A08C00006600007510950291025500660000C0050F0958A1020B01000A000B02000A0026FD7F751095029102C0
    C0095AA102850209221501250A3501450A750895019102095B095D16000026FF7F36000046FF7F751095029102095C09
    5E66031055FD27FF7F000047FF7F0000752091026600005500C0095FA102850309221501250A3501450A750895019102
    092315002503350045037504950191020958A1020B01000A000B02000A00750295029102C016008026FF7F36008046FF
    7F096075109501910236008046FF7F096109629502910216000026FF7F36000046FF7F09630964751095029102096546
    FF7F95019102C0096EA102850409221501250A3501450A750895019102097016000026FF7F36000026FF7F7510950191
    02096F16008026FF7F36008046FF7F950175109102097166140055FE1500279F8C00003500479F8C0000751095019102
    0972150127FF7F0000350147FF7F000066031055FD7520950191026600005500C00973A102850509221501250A350145
    0A750895019102097016008026FF7F36008046FF7F751095019102C00974A102850609221501250A3501450A75089501
    91020975097616008026FF7F36008046FF7F751095029102C0050F0977A102850A09221501250A3501450A7508950191
    020978A1020979097A097B15012503750895019100C0097C150026FF00350046FF009102C00990A102850B0922250A15
    013501450A750895019102C00995A102850C0996A102099709980999099A099B099C15012506750195089102C0C0097D
    A102850D097E150026FF003500461027750895019102C009ABA10285110925A102092609270930093109320933093409
    40094109420943250B15013501450B75089501B100C00501093B150026FF01350046FF01750A9501B1027506B101C005
    0F0989A10285120922250A15013501450A75089501B102098BA102098C098D098E250315013501450375089501B100C0
    09AC150027FFFF0000350047FFFF000075109501B100C0097FA10285130980751095011500350027FFFF000047FFFF00
    00B102098326FF0046FF0075089501B10209A909AA750195021500250135004501B10275069501B103C0C0
    """

    func testReportedDescriptorCanConfigurePulseAndReleaseItsSlot() throws {
        let hex = Array(captured.filter { !$0.isWhitespace }.utf8)
        let bytes = try stride(from:0,to:hex.count,by:2).map {
            try XCTUnwrap(UInt8(String(decoding:hex[$0...$0+1],as:UTF8.self),radix:16))
        }
        let pid = try WheelPID(descriptor:bytes)
        XCTAssertEqual(try pid.enable(),[12,1])
        XCTAssertEqual(try pid.request(),[17,1,0,0])
        let slot = try pid.block(from:[18,4,1,0,0])
        XCTAssertEqual(try pid.configure(slot,positive:true),
                       [1,4,1,70,0,0,0,0,0,0,0,255,0,4,0x28,0x23,0,0,0,0,0,0])
        XCTAssertEqual(try pid.magnitude(slot,0.03),[5,4,0xd7,3])
        XCTAssertEqual(try pid.play(slot,true),[10,4,1,1])
        XCTAssertEqual(try pid.play(slot,false),[10,4,3,1])
        XCTAssertEqual(try pid.release(slot),[11,4])
    }

    func testR3HatAndButtonsOperateThePauseMenu() {
        let s = Session.mainMenu(storage:nil)
        s.source = .usb
        s.chooseMode(.race); s.enterGarage(); s.startEvent()
        let input = s.usb.menuButtons
        input.use(vendor:0x346e,product:5,storage:nil)
        var time = 0.0
        func send(_ page: UInt32,_ usage: UInt32,_ value: Int) {
            input.receive(page:page,usage:usage,value:value,minimum:0,maximum:page == 1 ? 7 : 1)
            time += 0.03
            s.handlePad(input.state,time:time,dt:0.03)
        }
        send(9,37,1); send(9,37,0)
        XCTAssertEqual(s.menu.last,.pause)
        send(1,0x39,4); send(1,0x39,8)
        XCTAssertEqual(s.selectedEventAction,.settings)
        send(9,1,1); send(9,1,0)
        XCTAssertEqual(s.menu.last,.settings)
        send(9,2,1); send(9,2,0)
        XCTAssertEqual(s.menu.last,.pause)
        send(9,37,1); send(9,37,0)
        XCTAssertTrue(s.menu.isEmpty)
        XCTAssertEqual(s.source,.usb)
        let initial = s.camera
        send(1,0x39,0)
        XCTAssertNotEqual(s.camera,initial)
        let next = s.camera
        send(1,0x39,0)
        XCTAssertEqual(s.camera,next)
        send(1,0x39,8); send(1,0x39,0); send(1,0x39,8)
        XCTAssertNotEqual(s.camera,next)
        send(1,0x39,7)
        XCTAssertEqual(input.state.x,-1); XCTAssertEqual(input.state.y,1)
        send(1,0x39,15)
        XCTAssertEqual(input.state.x,0); XCTAssertEqual(input.state.y,0)
        send(9,7,1); XCTAssertEqual(input.state.y,-1)
        send(9,7,0); XCTAssertEqual(input.state.y,0)
    }

    func testMenuMappingIsSavedOnlyAfterSevenDistinctReleasedInputs() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        let input = WheelMenuInput()
        func connect() { input.use(vendor:0x346e,product:5,storage:storage) }
        func button(_ id: UInt32,_ value: Int) { input.receive(page:9,usage:id,value:value,minimum:0,maximum:1) }
        connect()
        button(1,1)
        input.startMapping(); button(1,0)
        for id: UInt32 in 100...106 {
            button(id,1); button(id,1)
            XCTAssertFalse(input.state.menu)
            XCTAssertEqual(input.state.y,0)
            button(id,0)
        }
        XCTAssertNil(input.prompt)
        connect()
        button(100,1); XCTAssertEqual(input.state.y,1); button(100,0)
        button(104,1); XCTAssertTrue(input.state.confirm); button(104,0)
        input.startMapping(); button(3,1); button(3,0); input.cancelMapping()
        button(106,1); XCTAssertTrue(input.state.menu); button(106,0)
        button(1,1); XCTAssertFalse(input.state.confirm)
    }

    func testBrakeTravelAndHUDHeightSurviveRelaunch() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        let s = Session(storage:storage)
        XCTAssertEqual(s.hudHeight,.low)
        s.source = .usb
        XCTAssertEqual(s.hudHeight,.raised)
        s.settings = true
        s.wheelDeadZone = 0
        s.wheelCurve = 0
        let press = Controls(steering:-0.4,gas:0.2,brake:0.43)
        XCTAssertEqual(s.calibratedWheelControls(press).brake,0.295195,accuracy:0.00001)
        s.setFullBrakeTravel(s.rawWheelBrake)
        let full = s.calibratedWheelControls(press)
        XCTAssertEqual(full.brake,1); XCTAssertEqual(full.steering,press.steering); XCTAssertEqual(full.gas,press.gas)
        XCTAssertEqual(s.rawWheelBrake,0.43)
        XCTAssertEqual(s.calibratedWheelControls(Controls(brake:0.215)).brake,0.3625,accuracy:0.0001)
        XCTAssertEqual(s.calibratedWheelControls(Controls(brake:1)).brake,1)
        XCTAssertEqual(s.calibratedWheelControls(Controls()).brake,0)
        s.progressiveWheelBrake = false
        XCTAssertEqual(s.calibratedWheelControls(Controls(brake:0.215)).brake,0.5,accuracy:0.0001)
        s.hudHeight = .high
        s.hudSize = .large
        s.gain = 2.3
        s.wheelCurve = 0.8
        s.wheelDeadZone = 0.04
        XCTAssertEqual(s.usb.feedback.allSpeedBoost,0.50)
        XCTAssertEqual(s.usb.feedback.lowSpeedBoost,0.30)
        s.usb.feedback.allSpeedBoost = 0.70
        s.usb.feedback.lowSpeedBoost = 1.15
        s.usb.feedback.centreWeight = 0.85
        s.usb.feedback.strength = 0.24
        let reopened = Session(storage:storage)
        XCTAssertFalse(reopened.progressiveWheelBrake)
        XCTAssertEqual(reopened.fullBrakeTravel,0.43)
        XCTAssertEqual(reopened.hudHeight,.high)
        XCTAssertEqual(reopened.hudSize,.large)
        XCTAssertEqual(reopened.gain,2.3)
        XCTAssertEqual(reopened.wheelDeadZone,0.04)
        XCTAssertEqual(reopened.wheelCurve,0.8)
        XCTAssertEqual(reopened.usb.feedback.centreWeight,0.85)
        XCTAssertEqual(reopened.usb.feedback.allSpeedBoost,0.70)
        XCTAssertEqual(reopened.usb.feedback.lowSpeedBoost,1.15)
        for sign: Float in [-1,1] {
            XCTAssertEqual(reopened.calibratedWheelControls(Controls(steering:sign*0.1)).steering,sign*0.04528125,accuracy:0.0001)
            XCTAssertEqual(reopened.calibratedWheelControls(Controls(steering:sign)).steering,sign)
        }
        XCTAssertEqual(reopened.usb.feedback.strength,0.24)
        XCTAssertEqual(reopened.usb.feedback.state,.unavailable)
    }

    func testCalmSteeringIsContinuousOutsideTheDeadZoneAndKeepsFullLock() throws {
        let suite = UUID().uuidString, store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        store.set(true,forKey:"apex.softWheelCentre")
        store.set(1.04,forKey:"apex.wheelSteeringGain")
        let session = Session(storage:store)
        XCTAssertEqual(session.wheelCurve,0.28)
        XCTAssertEqual(session.gain,1.04)
        session.useCalmSteering()
        let reopened = Session(storage:store)
        reopened.settings = true
        for sign: Float in [-1,1] {
            var previous: Float = 0
            for n in 0...1000 {
                let raw = sign*Float(n)/1000
                let input = Controls(steering:raw,gas:0.3)
                let response = reopened.calibratedWheelControls(input)
                XCTAssertEqual(reopened.rawWheelSteering,raw)
                XCTAssertEqual(response.gas,input.gas)
                let magnitude = sign*response.steering
                XCTAssertGreaterThanOrEqual(magnitude,previous)
                XCTAssertLessThanOrEqual(magnitude-previous,0.002)
                if n <= 10 { XCTAssertEqual(magnitude,0) }
                if n == 100 { XCTAssertEqual(magnitude,0.062,accuracy:0.0001) }
                if n == 1000 { XCTAssertEqual(magnitude,1) }
                previous = magnitude
            }
        }
        reopened.wheelCurve = 0
        reopened.wheelDeadZone = 0
        let binding = AxisBinding(index:0,rest:0.5,direction:1)
        let small = binding.read(0.505,steering:true,gain:1)
        XCTAssertEqual(reopened.calibratedWheelControls(Controls(steering:small)).steering,0.01,accuracy:0.00001)
    }

    func testRestoresAllThreeAxesFromDuplicatedR3InventoryWithoutRemapping() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        let original = [48,49,50,51,52,53,55,54].map {
            WheelAxisID(vendor:0x346e,product:5,serial:nil,location:15,page:1,usage:$0,cookie:$0+11,minimum:-32768,maximum:32767,reportID:1)
        }
        let duplicate = original + original
        var prior = WheelAxisProfile(storage)
        prior.assign(.turn,binding:AxisBinding(index:8,rest:0.518,direction:1),in:duplicate)
        prior.assign(.gas,binding:AxisBinding(index:10,rest:0,direction:1),in:duplicate)
        prior.assign(.brake,binding:AxisBinding(index:13,rest:0,direction:1),in:duplicate)
        let stored = storage.data(forKey:"apex.usbAxes.v1")
        let loaded = WheelAxisProfile(storage)
        XCTAssertTrue(loaded.resolve(in:duplicate).isEmpty)
        let discovered = WheelAxisID.distinctOnDevice(Array(duplicate.reversed()),cookie:{ $0.cookie })
        XCTAssertEqual(discovered.count,8)
        let restored = loaded.resolve(in:discovered)
        XCTAssertEqual(restored.count,3)
        for (axis,usage) in [(USB.Axis.turn,48),(.gas,50),(.brake,53)] {
            let binding = try XCTUnwrap(restored[axis])
            XCTAssertEqual(discovered[binding.index].usage,usage)
            XCTAssertTrue(loaded.status(axis,available:discovered).contains("matched cookie"))
        }
        let steering = try XCTUnwrap(restored[.turn])
        XCTAssertEqual(steering.rest,0.518)
        XCTAssertEqual(steering.read(1,steering:true,gain:1),1)
        XCTAssertEqual(steering.read(0,steering:true,gain:1),-1)
        XCTAssertEqual(storage.data(forKey:"apex.usbAxes.v1"),stored)
    }

    func testLegacyAxesRestoreAfterLateConnectionAndChangedUSBMetadata() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        // Original on-disk format predates report IDs.
        let legacy = Data(#"{"Steer right":{"id":{"vendor":13422,"product":5,"page":1,"usage":48,"cookie":17,"minimum":-32768,"maximum":32767,"serial":"fixture-private","location":917},"rest":0.49,"direction":1},"Brake":{"id":{"vendor":13422,"product":6,"page":1,"usage":50,"cookie":18,"minimum":0,"maximum":1023},"rest":1,"direction":-1},"Throttle":{"id":{"vendor":13422,"product":6,"page":1,"usage":49,"cookie":19,"minimum":0,"maximum":1023},"rest":0,"direction":1}}"#.utf8)
        storage.set(legacy,forKey:"apex.usbAxes.v1")
        let profile = WheelAxisProfile(storage)
        func wheel(_ port: Int,serial: String? = nil) -> WheelAxisID {
            WheelAxisID(vendor:0x346e,product:5,serial:serial,location:port,page:1,usage:48,cookie:440,minimum:0,maximum:65535,reportID:1)
        }
        let turn = wheel(39)
        let pedals = [49,50].map { WheelAxisID(vendor:0x346e,product:6,serial:nil,location:31,page:1,usage:$0,cookie:$0,minimum:0,maximum:65535,reportID:2) }
        XCTAssertEqual(profile.savedCount,3)
        XCTAssertTrue(profile.resolve(in:[]).isEmpty)
        XCTAssertTrue(profile.status(.turn,available:[]).contains("waiting"))
        XCTAssertEqual(profile.resolve(in:pedals).count,2)
        let restored = profile.resolve(in:pedals+[turn])
        XCTAssertEqual(restored.count,3)
        XCTAssertEqual(try XCTUnwrap(restored[.turn]).read(0.745,steering:true,gain:1),0.5,accuracy:0.001)
        XCTAssertEqual(try XCTUnwrap(restored[.brake]).read(0.25,steering:false,gain:1),0.75)
        XCTAssertEqual(profile.resolve(in:[turn]).count,1)
        XCTAssertEqual(WheelAxisProfile(storage).resolve(in:[turn]+pedals).count,3)
        XCTAssertNil(profile.resolve(in:[wheel(917,serial:"different")])[.turn])
        let ambiguous = profile.status(.turn,available:[turn,wheel(45)])
        XCTAssertTrue(ambiguous.contains("multiple"))
        XCTAssertFalse(ambiguous.contains("fixture-private"))
        XCTAssertFalse(ambiguous.contains("917"))
        XCTAssertEqual(storage.data(forKey:"apex.usbAxes.v1"),legacy)
        let launch = Session.mainMenu(storage:storage)
        XCTAssertEqual(launch.source,.usb)
        XCTAssertTrue(launch.usb.hasSavedBindings)
        launch.chooseInput(.keyboard)
        XCTAssertEqual(Session.mainMenu(storage:storage).source,.keyboard)
        XCTAssertEqual(storage.data(forKey:"apex.usbAxes.v1"),legacy)
    }

    func testAxisAssignmentsSurviveReorderingAndSeparatePedals() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        func id(_ product: Int,_ location: Int,_ usage: Int,_ cookie: Int) -> WheelAxisID {
            WheelAxisID(vendor:0x346e,product:product,serial:nil,location:location,page:1,
                        usage:usage,cookie:cookie,minimum:-32768,maximum:32767)
        }
        let turn = id(5,15,48,40), gas = id(6,17,49,41), brake = id(6,17,50,42)
        let old = [turn,gas,brake]
        var profile = WheelAxisProfile(storage)
        profile.assign(.turn,binding:AxisBinding(index:0,rest:0.51,direction:-1),in:old)
        profile.assign(.gas,binding:AxisBinding(index:1,rest:0.03,direction:1),in:old)
        profile.assign(.brake,binding:AxisBinding(index:2,rest:0.98,direction:-1),in:old)
        profile = WheelAxisProfile(storage)
        let new = [brake,id(5,20,48,54),gas]
        let restored = profile.resolve(in:new)
        XCTAssertEqual(restored[.turn]?.index,1)
        XCTAssertEqual(restored[.turn]?.rest,0.51)
        XCTAssertEqual(restored[.turn]?.direction,-1)
        XCTAssertEqual(restored[.brake]?.index,0)
        XCTAssertEqual(restored[.brake]?.direction,-1)
        XCTAssertEqual(restored[.gas]?.index,2)
        let onlyWheel = profile.resolve(in:[turn])
        XCTAssertEqual(onlyWheel.count,1)
        XCTAssertNil(profile.resolve(in:[id(5,30,48,40),id(5,32,48,40)])[.turn])
        profile.assign(.brake,binding:AxisBinding(index:2,rest:0.04,direction:1),in:new)
        XCTAssertNil(WheelAxisProfile(storage).resolve(in:new)[.gas])
    }
}

extension R3WheelTests {
    func testSubframeTapsKeepTheirEdgesAndExpireAcrossStalls() {
        let input = WheelMenuInput()
        input.use(vendor:0x346e,product:5,storage:nil)
        func send(_ value: Int, _ time: Double) {
            input.receive(page:9,usage:1,value:value,minimum:0,maximum:1,now:time)
        }
        send(1,0); send(1,0.001); send(0,0.003)
        send(1,0.013); send(0,0.014)
        XCTAssertFalse(input.state.confirm)
        for (frame, expected) in [true,false,true,false,false].enumerated() {
            XCTAssertEqual(input.nextFrame(now:Double(frame+1)/60).confirm,expected)
        }
        send(1,1); send(0,1.022)
        XCTAssertFalse(input.nextFrame(now:1.3).confirm)
        send(1,2)
        XCTAssertTrue(input.nextFrame(now:2.01).confirm)
        XCTAssertTrue(input.nextFrame(now:2.2).confirm)
        input.discardPending()
        XCTAssertFalse(input.nextFrame(now:2.21).confirm)
        send(0,2.22); send(1,2.23); send(0,2.24)
        input.startMapping()
        XCTAssertFalse(input.nextFrame(now:2.25).confirm)
        input.cancelMapping()
        send(1,3)
        input.use(vendor:0x346e,product:5,storage:nil)
        XCTAssertFalse(input.nextFrame(now:3.04).confirm)
    }

    @MainActor func testQuickWheelHatChangesCameraOnceBetweenTicks() {
        let s = Session.mainMenu(storage:nil)
        s.source = .usb
        s.chooseMode(.race)
        s.enterGarage()
        s.startEvent()
        let input = s.usb.menuButtons
        input.use(vendor:0x346e,product:5,storage:nil)
        let old = s.camera
        for value in [0,8] { input.receive(page:1,usage:0x39,value:value,minimum:0,maximum:7,now:1) }
        s.handlePad(input.nextFrame(now:1.025),time:1.025,dt:0.025)
        let new = s.camera
        XCTAssertNotEqual(old,new)
        s.handlePad(input.nextFrame(now:1.05),time:1.05,dt:0.025)
        XCTAssertEqual(s.camera,new)
    }
}
