import XCTest
import SwiftUI
@testable import RacingCore
@testable import Apex

// Synthetic USB PID device. The report numbers are deliberately arbitrary.
// These tests never enumerate, open or write to a physical device.
private final class MockWheel: EffectTransport {
    private let lock = NSLock()
    private var packets = [[UInt8]]()
    var writes: [[UInt8]] { lock.withLock { packets } }
    var rejectStart = false
    var magnitudeGate: DispatchSemaphore?
    let blocked = DispatchSemaphore(value:0), played = DispatchSemaphore(value:0)
    var allocationGate: DispatchSemaphore?
    let allocating = DispatchSemaphore(value:0)
    var reply: [UInt8] = [42,4,1]
    func output(_ data: [UInt8]) throws {
        lock.withLock { packets.append(data) }
        if data == [33,4,1,1] { played.signal() }
        if data.first == 32, data != [32,4,0,0], let gate = magnitudeGate {
            magnitudeGate = nil
            blocked.signal()
            _ = gate.wait(timeout:.now()+1)
        }
        if rejectStart && data == [33,4,1,1] { throw FeedbackError("Simulated disconnect") }
    }
    func allocate(_ request: [UInt8], query: [UInt8]) throws -> [UInt8] {
        try output(request)
        allocating.signal()
        _ = allocationGate?.wait(timeout:.now()+1)
        guard query == [42,0,0] else { throw FeedbackError("Bad query") }
        return reply
    }
}

final class FeedbackTests: XCTestCase {
    private func r3Axis(serial: String? = "R3-A", port: Int = 39, cookie: Int = 17) -> WheelAxisID {
        WheelAxisID(vendor:0x346e,product:5,serial:serial,location:port,page:1,usage:0x30,cookie:cookie,
                    minimum:-32768,maximum:32767,reportID:1)
    }

    private func descriptor(exponent: UInt8 = 0x0d, magnitudeID: UInt8 = 32) -> [UInt8] {
        var d: [UInt8] = [5,15]
        func group(_ tag: UInt8, _ id: UInt8) { d += [9,tag,0xa1,2,0x85,id] }
        func field(_ usage: UInt8,_ size: UInt8,_ max: UInt16,_ feature: Bool = false) {
            d += [9,usage,0x15,0,0x26,UInt8(max & 255),UInt8(max>>8),0x75,size,0x95,1,feature ? 0xb1 : 0x91,2]
        }
        func choice(_ tag: UInt8,_ options: [UInt8],_ feature: Bool = false) {
            d += [9,tag,0xa1,2]
            for u in options { d += [9,u] }
            d += [0x15,1,0x25,UInt8(options.count),0x75,8,0x95,1,feature ? 0xb1 : 0x91,0,0xc0]
        }
        group(0x21,31)
        field(0x22,8,40)
        choice(0x25,[0x27,0x26])
        d += [0x66,3,16,0x55,exponent]
        field(0x50,16,65535)
        d += [0x55,0,0x65,0]
        field(0x52,8,255)
        d += [0x75,3,0x95,1,0x91,3] // padding
        field(0x56,1,1)
        d += [0x75,4,0x95,1,0x91,3,9,0x57,0xa1,2,5,1]
        field(0x30,8,255)
        d += [0xc0,0xc0,5,15]
        group(0x73,magnitudeID)
        field(0x22,8,40)
        d += [9,0x70,0x16,0xf0,0xd8,0x26,0x10,0x27,0x75,16,0x95,1,0x91,2,0xc0]
        group(0x77,33)
        field(0x22,8,40)
        choice(0x78,[0x79,0x7a,0x7b])
        field(0x7c,8,255)
        d += [0xc0]
        group(0x90,34)
        field(0x22,8,40)
        d += [0xc0]
        group(0x95,35)
        choice(0x96,[0x97,0x98])
        d += [0xc0]
        group(0xab,41)
        choice(0x25,[0x26,0x27],true)
        d += [0xc0]
        group(0x89,42)
        field(0x22,8,40,true)
        choice(0x8b,[0x8c,0x8d,0x8e],true)
        d += [0xc0]
        return d
    }

    func testReportValidationAndTimeout() throws {
        XCTAssertTrue(WheelPID.isR3(vendor:0x346e,product:0x0005))
        XCTAssertTrue(WheelPID.isR3(vendor:0x346e,product:0x0015))
        XCTAssertFalse(WheelPID.isR3(vendor:0x346e,product:0x0004))
        XCTAssertFalse(WheelPID.isR3(vendor:1,product:5))
        let bytes = descriptor()
        for i in bytes.indices { XCTAssertThrowsError(try WheelPID(descriptor:Array(bytes.prefix(i)))) }
        XCTAssertThrowsError(try WheelPID(descriptor:descriptor(exponent:0)))
        XCTAssertThrowsError(try WheelPID(descriptor:descriptor(magnitudeID:31)))
        let pid = try WheelPID(descriptor:descriptor(magnitudeID:71))
        XCTAssertEqual(try pid.configure(4,positive:true),[31,4,2,70,0,255,8,64])
        XCTAssertEqual(try pid.configure(4,positive:false),[31,4,2,70,0,255,8,192])
        XCTAssertEqual(try pid.magnitude(4,-1),[71,4,0x70,0x17]) // 6000 / 10000
        XCTAssertThrowsError(try pid.magnitude(4,.nan))
        for bad: [UInt8] in [[42,0,1],[42,4,2],[42,4],[43,4,1],[42,55,1]] {
            XCTAssertThrowsError(try pid.block(from:bad))
        }
    }

    func testEffectLifecycleAndStaleSamples() throws {
        let link = MockWheel(), effect = WheelEffect(try WheelPID(descriptor:descriptor()),link)
        try effect.prepare()
        XCTAssertEqual(link.writes,[[41,1],[31,4,2,70,0,255,8,64],[32,4,0,0],[35,1]])
        try effect.apply(0.03) { true }
        XCTAssertEqual(link.writes.suffix(2),[[32,4,44,1],[33,4,1,1]])
        try effect.apply(-0.1) { true }
        XCTAssertEqual(link.writes.suffix(5),[[32,4,0,0],[33,4,3,1],[31,4,2,70,0,255,8,192],[32,4,232,3],[33,4,1,1]])
        var calls = 0
        try effect.apply(-0.1) { calls += 1; return calls == 1 }
        XCTAssertEqual(link.writes.suffix(3),[[32,4,232,3],[32,4,0,0],[33,4,3,1]])
        effect.close()
        effect.close()
        XCTAssertEqual(link.writes.last,[34,4])
        XCTAssertThrowsError(try effect.apply(0.1) { true })
    }

    func testForceUsageIsRelativeToLimitAndExcludesStops() {
        var t = FeedbackTiming()
        for i in 1...19 {
            t.sent(submitted:Double(i),start:Double(i),end:Double(i),output:i <= 10 ? -0.05 : 0.16,limit:0.20)
        }
        t.sent(submitted:20,start:20,end:20,output:0,limit:0.20)
        XCTAssertNil(t.review)
        t.sent(submitted:21,start:21,end:21,output:0.2,limit:0.20)
        XCTAssertEqual(t.review,.init(count:20,typical:25,high:80,nearLimit:5))
        t.interrupt()
        XCTAssertEqual(t.review?.high,80)
    }

    func testStalePlayCompletionUnloadsWithoutWaitingForNextFrame() throws {
        let link = MockWheel(), effect = WheelEffect(try WheelPID(descriptor:descriptor()),link)
        try effect.prepare()
        let value = try effect.apply(0.06) { !link.writes.contains([33,4,1,1]) }
        XCTAssertEqual(value,0)
        XCTAssertEqual(link.writes.suffix(3),[[33,4,1,1],[32,4,0,0],[33,4,3,1]])
        try effect.stop()
        XCTAssertEqual(link.writes.filter { $0 == [33,4,3,1] }.count,1)
        effect.close()
    }

    func testRejectedAllocationCannotStart() throws {
        let link = MockWheel(), effect = WheelEffect(try WheelPID(descriptor:descriptor()),link)
        link.reply = [42,4,2]
        XCTAssertThrowsError(try effect.prepare())
        effect.close()
        XCTAssertEqual(link.writes,[[41,1]])
    }

    @MainActor
    func testPulseRequiresExplicitConfirmationAndStopsOnPause() async throws {
        let s = Session(), link = MockWheel(), f = s.usb.feedback
        f.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
        f.test(atRest:false)
        f.confirm(right:true,atRest:true)
        XCTAssertEqual(f.state,.ready)
        XCTAssertTrue(link.writes.isEmpty)
        f.test(atRest:true)
        for _ in 0..<100 where f.state == .testing { try await Task.sleep(nanoseconds:5_000_000) }
        XCTAssertEqual(f.state,.direction)
        XCTAssertEqual(link.writes.suffix(2),[[32,4,0,0],[33,4,3,1]])
        f.confirm(right:false,atRest:false)
        XCTAssertEqual(f.state,.direction)
        f.confirm(right:false,atRest:true)
        XCTAssertEqual(f.state,.armed)
        let drive = Drive(s.course.lap,start:s.course.lap.pose(at:0),speed:12)
        f.update(drive,steering:0.5,dt:1/60)
        for _ in 0..<100 where f.peakOutputPercent == 0 { try await Task.sleep(nanoseconds:2_000_000) }
        XCTAssertEqual(link.writes.last,[33,4,1,1])
        let sent = try XCTUnwrap(link.writes.last(where:{ $0[0] == 32 }))
        let magnitude = Int(sent[2])+256*Int(sent[3])
        XCTAssertGreaterThan(magnitude,0)
        XCTAssertEqual(f.peakOutputPercent,Int((Double(magnitude)/100).rounded()))
        XCTAssertFalse(link.writes.contains([31,4,2,70,0,255,8,192]))
        s.eventMode = .race
        s.driving = true
        s.playing = true
        s.pauseMenu()
        XCTAssertEqual(s.menu.last,.pause)
        XCTAssertEqual(f.state,.armed)
        XCTAssertGreaterThan(f.peakOutputPercent,0)
        for _ in 0..<100 where link.writes.last != [34,4] { try await Task.sleep(nanoseconds:2_000_000) }
        XCTAssertEqual(link.writes.suffix(3),[[32,4,0,0],[33,4,3,1],[34,4]])
        let pausedCount = link.writes.count
        s.performEventAction(.settings)
        s.menuBack()
        s.resumeEvent()
        XCTAssertTrue(s.playing)
        XCTAssertTrue(s.menu.isEmpty)
        f.update(drive,steering:0.5,dt:1/60)
        for _ in 0..<100 where link.writes.last != [33,4,1,1] { try await Task.sleep(nanoseconds:2_000_000) }
        let resumed = Array(link.writes.dropFirst(pausedCount))
        XCTAssertEqual(resumed.first,[41,1])
        XCTAssertTrue(resumed.contains([35,1]))
        XCTAssertEqual(resumed.last,[33,4,1,1])
        XCTAssertTrue(resumed.contains { $0[0] == 32 && ($0[2] != 0 || $0[3] != 0) })
        s.chooseInput(.keyboard)
        XCTAssertEqual(f.state,.unavailable)
        for _ in 0..<100 where link.writes.last != [34,4] { try await Task.sleep(nanoseconds:2_000_000) }
        XCTAssertEqual(link.writes.last,[34,4])
    }

    @MainActor
    func testConfirmedPullSurvivesQuitAndRebindAndSwitchOffPersists() async throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        let layout = try WheelPID(descriptor:descriptor())
        for right in [false,true] {
            let first = Session.mainMenu(storage:storage), initial = first.usb.feedback
            initial.bind(layout,link:MockWheel(),steering:r3Axis(),direction:1)
            XCTAssertEqual(initial.state,.ready)
            initial.test(atRest:true)
            for _ in 0..<100 where initial.state == .testing { try await Task.sleep(nanoseconds:2_000_000) }
            initial.confirm(right:right,atRest:true)
            XCTAssertEqual(initial.state,.armed)
            initial.strength = 0.32
            initial.suspend("app quitting")
            first.usb.close()

            let reopened = Session.mainMenu(storage:try XCTUnwrap(UserDefaults(suiteName:suite)))
            let restored = reopened.usb.feedback, link = MockWheel()
            restored.bind(layout,link:link,steering:r3Axis(serial:"R3-B"),direction:1)
            XCTAssertEqual(restored.state,.ready)
            restored.bind(layout,link:link,steering:r3Axis(),direction:-1)
            XCTAssertEqual(restored.state,.ready)
            restored.bind(layout,link:link,steering:r3Axis(port:88,cookie:54),direction:1)
            XCTAssertEqual(restored.state,.armed)
            XCTAssertEqual(restored.strength,0.32)
            let lap = reopened.course.lap
            restored.update(Drive(lap),steering:0.5,dt:1/60)
            XCTAssertTrue(link.writes.isEmpty)
            let rolling = Drive(lap,start:lap.pose(at:0),speed:12)
            restored.update(rolling,steering:0.5,dt:1/60)
            for _ in 0..<100 where restored.peakOutputPercent == 0 { try await Task.sleep(nanoseconds:2_000_000) }
            XCTAssertEqual(link.writes.last,[33,4,1,1])
            XCTAssertEqual(link.writes.last(where:{ $0.first == 31 })?.last,right ? 192 : 64)
            restored.disable()
            restored.unbind()
            restored.bind(layout,link:link,steering:r3Axis(),direction:1)
            XCTAssertEqual(restored.state,.ready)
        }
    }

    func testSeriallessWheelFeedbackUsesPortAcrossEnumerationChanges() {
        let key = r3Axis(serial:nil).feedbackPreferenceKey(direction:1)
        XCTAssertEqual(r3Axis(serial:nil,cookie:74).feedbackPreferenceKey(direction:1),key)
        XCTAssertNotEqual(r3Axis(serial:nil,port:72).feedbackPreferenceKey(direction:1),key)
    }

    @MainActor
    func testFailedPulseDisarmsAndFreesSlot() async throws {
        let link = MockWheel(), f = WheelFeedback()
        link.rejectStart = true
        f.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
        f.test(atRest:true)
        for _ in 0..<100 where f.state == .testing { try await Task.sleep(nanoseconds:2_000_000) }
        XCTAssertEqual(f.state,.failed)
        XCTAssertEqual(link.writes.suffix(3),[[32,4,0,0],[33,4,3,1],[34,4]])
        f.confirm(right:true,atRest:true)
        XCTAssertEqual(f.state,.failed)
    }

    @MainActor
    func testCancelDuringAllocationNeverStartsMotor() async throws {
        let link = MockWheel(), f = WheelFeedback()
        let gate = DispatchSemaphore(value:0)
        link.allocationGate = gate
        f.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
        f.test(atRest:true)
        for _ in 0..<100 where link.writes.isEmpty { try await Task.sleep(nanoseconds:2_000_000) }
        f.disable()
        gate.signal()
        for _ in 0..<100 where link.writes.last != [34,4] { try await Task.sleep(nanoseconds:2_000_000) }
        XCTAssertEqual(link.writes,[[41,1],[34,4]])
        XCTAssertEqual(link.writes.last,[34,4])
        XCTAssertEqual(f.state,.ready)
    }

    @MainActor
    func testSetupFitsAndSendsNothingBeforeExplicitTest() throws {
        let s = Session(), link = MockWheel()
        s.source = .usb
        s.settings = true
        s.usb.feedback.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
        let ui = Settings(s:s).fixedSize().background(Color.black)
        let preview = try XCTUnwrap(ImageRenderer(content:ui).cgImage)
        XCTAssertGreaterThan(preview.width,500)
        XCTAssertLessThanOrEqual(preview.height,660)
        XCTAssertTrue(link.writes.isEmpty)
    }

    func testSteeringMirrorsAndUnloadsOnSlip() {
        let lap = Lap(Circuit(.indoor),.electric)
        var feel = SteeringFeedback()
        let stop = Drive(lap)
        XCTAssertEqual(feel.update(drive:stop,wheel:1,strength:1,dt:1/60),0)
        for sign: Float in [-1,1] {
            var d = Drive(lap,start:lap.pose(at:0),speed:10)
            var f = SteeringFeedback()
            for _ in 0..<20 {
                d.advance(1/60,Controls(steering:sign*0.15),digital:false)
                let before = f.torque
                let value = f.update(drive:d,wheel:sign*0.15,strength:2,dt:1/60)
                XCTAssertLessThan(value*sign,0)
                XCTAssertLessThanOrEqual(abs(value),SteeringFeedback.limit)
                XCTAssertLessThanOrEqual(abs(value-before),0.03001)
            }
            let gripped = abs(f.torque)
            for _ in 0..<9 {
                d.advance(1/60,Controls(steering:sign),digital:false)
                _ = f.update(drive:d,wheel:sign,strength:2,dt:1/60)
            }
            XCTAssertTrue(d.sliding)
            XCTAssertLessThan(abs(f.torque),gripped)
            XCTAssertEqual(f.update(drive:d,wheel:sign,strength:1,dt:0.2),0)
            XCTAssertEqual(f.update(drive:d,wheel:.nan,strength:1,dt:1/60),0)
        }
    }

    func testSmoothBendHasProgressiveLoadEvenWithoutKerbs() {
        let lap = Lap(Circuit(.indoor),.electric)
        func command(_ wheel: Float,_ strength: Float) -> Float {
            var drive = Drive(rolling:lap,at:0), feel = SteeringFeedback()
            drive.directWheel = true
            for _ in 0..<20 {
                drive.advance(1/60,Controls(steering:wheel),digital:false)
                _ = feel.update(drive:drive,wheel:wheel,strength:strength,dt:1/60)
            }
            XCTAssertEqual(drive.kerb,0)
            return abs(feel.torque)
        }
        XCTAssertLessThan(command(0,0.4),0.025)
        let light = command(0.03,0.4), gentle = command(0.06,0.4)
        XCTAssertGreaterThan(light,0.025)
        XCTAssertGreaterThan(gentle,light)
        XCTAssertGreaterThan(gentle,0.15)
        XCTAssertGreaterThan(command(0.06,0.15),0.05)
    }

    func testRapidChangeOfLockReversesForceDuringTheSweepAtBothLimits() {
        let lap = Lap(Circuit(kartLayout:.monartoA),.two)
        let road = lap.track.section(0)
        var pose = lap.pose(at:0)
        pose.point = road.point
        pose.forward = road.forward
        for hz in [30,60,120] {
            let dt = 1/Float(hz)
            for sign: Float in [-1,1] {
                for cap: Float in [0.40,0.60] {
                    var drive = Drive(lap,start:pose,speed:15), feel = SteeringFeedback()
                    drive.directWheel = true
                    func sample(_ rim: Float) -> Float {
                        drive.advance(dt,Controls(steering:rim),digital:false)
                        return feel.update(drive:drive,wheel:rim,strength:cap,centreWeight:1,
                                           allSpeedBoost:1,lowSpeedBoost:1.5,dt:dt)
                    }
                    for _ in 0..<(hz/3) { _ = sample(sign*0.18) }
                    XCTAssertLessThan(sign*feel.torque,-cap*0.5)
                    var reversalTime: Float?
                    for i in 1...(hz/5) {
                        let t = Float(i)*dt
                        let output = sample(sign*(0.18-0.36*t/0.20))
                        XCTAssertLessThanOrEqual(abs(output),cap)
                        if reversalTime == nil && sign*output > 0 { reversalTime = t }
                    }
                    XCTAssertLessThan(reversalTime ?? .infinity,0.17)
                    XCTAssertGreaterThan(sign*feel.torque,cap*0.75)
                    XCTAssertEqual(drive.kerb,0)
                }
            }
        }
    }

    func testWheelPulsesOnAKerbWithStraightSteering() {
        let lap = Lap(Circuit(.outdoor),.four), road = lap.track.section(10)
        var pose = lap.pose(at:10)
        pose.point = road.across(lap.track.kerbStart+0.28-0.68)
        pose.forward = road.forward
        var drive = Drive(lap,start:pose,speed:12)
        drive.advance(0.1,Controls(),digital:false)
        XCTAssertGreaterThan(drive.kerb,0.85)
        for hz: Float in [30,60,120] {
            var feel = SteeringFeedback()
            let commands = (0..<Int(hz)).map { _ in feel.update(drive:drive,wheel:0,strength:0.25,dt:1/hz) }
            XCTAssertGreaterThan(commands.max() ?? 0,0.045)
            XCTAssertLessThan(commands.min() ?? 0,-0.045)
        }
    }

    func testCentreWeightLoadsPhysicalWheelEvenInsideKartSteeringDeadZone() {
        let lap = Lap(Circuit(kartLayout:.monartoA),.two)
        let road = lap.track.section(0)
        var pose = lap.pose(at:0)
        pose.point = road.point
        pose.forward = road.forward
        let drive = Drive(lap,start:pose,speed:20)
        func force(_ rim: Float,weight: Float) -> Float {
            var feel = SteeringFeedback()
            for _ in 0..<30 { _ = feel.update(drive:drive,wheel:rim,strength:0.40,centreWeight:weight,dt:1/60) }
            return feel.torque
        }
        for sign: Float in [-1,1] {
            let light = force(sign*0.02,weight:0)
            let firm = force(sign*0.02,weight:0.65)
            XCTAssertGreaterThan(sign*(light-firm),0.03)
            XCTAssertLessThan(sign*force(sign*0.02,weight:1),sign*firm)
            XCTAssertLessThanOrEqual(abs(firm),SteeringFeedback.limit)
        }
        XCTAssertEqual(force(0,weight:1),force(0,weight:0))
    }

    func testAllSpeedWeightAndLowSpeedExtraAtTheRim() {
        let lap = Lap(Circuit(kartLayout:.monartoA),.two)
        let pose = lap.pose(at:0)
        for (speed,expected): (Float,Float) in [(6,1.8),(18,1.8),(36,1.8),(48,1.65),(60,1.50),(85,1.50)] {
            let drive = Drive(lap,start:pose,speed:speed/3.6)
            for rim: Float in [-0.04,0.04] {
                var baseline = SteeringFeedback(), boosted = SteeringFeedback(), global = SteeringFeedback()
                for _ in 0..<30 {
                    _ = baseline.update(drive:drive,wheel:rim,strength:0.4,allSpeedBoost:0,lowSpeedBoost:0,dt:1/60)
                    _ = boosted.update(drive:drive,wheel:rim,strength:0.4,dt:1/60)
                    _ = global.update(drive:drive,wheel:rim,strength:0.4,lowSpeedBoost:0,dt:1/60)
                }
                XCTAssertLessThan(baseline.torque*rim,0)
                XCTAssertEqual(global.torque/baseline.torque,1.50,accuracy:0.001)
                XCTAssertEqual(boosted.torque/baseline.torque,expected,accuracy:0.001,"at \(speed) km/h")
            }
        }
    }

    func testRollingWithoutSteeringHasLightAlternatingRoadTexture() {
        let lap = Lap(Circuit(.indoor),.electric), road = lap.track.section(10)
        var pose = lap.pose(at:10)
        pose.point = road.point; pose.forward = road.forward
        var drive = Drive(lap,start:pose,speed:12), feel = SteeringFeedback()
        let values = (0..<36).map { _ -> Float in
            drive.advance(1/60,Controls(),digital:false)
            XCTAssertEqual(drive.kerb,0)
            XCTAssertEqual(drive.frontTyres.lateral,0,accuracy:0.001)
            return feel.update(drive:drive,wheel:0,strength:0.25,dt:1/60)
        }
        XCTAssertGreaterThan(values.max() ?? 0,0.006)
        XCTAssertLessThan(values.min() ?? 0,-0.006)
        XCTAssertLessThan(values.map(abs).max() ?? 0,0.02)
        XCTAssertEqual(feel.update(drive:Drive(lap),wheel:0,strength:0.25,dt:1/60),0)
    }

    func testSmallCorrectionsAtSpeedOnMonartoLoadTheWheelBothWays() {
        let lap = Lap(Circuit(kartLayout:.monartoA),.two)
        func mean(_ steer: Float) -> Float {
            var pose = lap.pose(at:0)
            let road = lap.track.section(0)
            pose.point = road.point; pose.forward = road.forward
            var drive = Drive(lap,start:pose,speed:22), feel = SteeringFeedback()
            drive.directWheel = true
            var total: Float = 0
            for i in 0..<24 {
                drive.advance(1/60,Controls(steering:steer),digital:false)
                let value = feel.update(drive:drive,wheel:steer,strength:0.25,dt:1/60)
                if i >= 12 { total += value }
                XCTAssertEqual(drive.kerb,0)
            }
            return total/12
        }
        let centre = mean(0)
        XCTAssertLessThan(abs(centre),0.015)
        for sign: Float in [-1,1] {
            let light = (centre-mean(sign*0.02))*sign
            XCTAssertGreaterThan(light,0.015)
            XCTAssertGreaterThan((centre-mean(sign*0.045))*sign,light)
        }
    }

    @MainActor func testDrivingOutputCrossesZeroInBothDirectionsOverRipples() async throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        WheelFeedback(storage:storage).strength = 0.25
        let link = MockWheel(), f = WheelFeedback(storage:storage)
        f.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
        f.test(atRest:true)
        for _ in 0..<100 where f.state == .testing { try await Task.sleep(nanoseconds:2_000_000) }
        f.confirm(right:false,atRest:true)
        XCTAssertEqual(f.state,.armed)
        XCTAssertEqual(f.strength,0.25)
        let lap = Lap(Circuit(.outdoor),.four), road = lap.track.section(10)
        var p = lap.pose(at:10)
        p.point = road.across(lap.track.kerbStart+0.28-0.68)
        p.forward = road.forward
        var drive = Drive(lap,start:p,speed:12)
        drive.advance(0.1,Controls(),digital:false)
        let start = link.writes.count
        for _ in 0..<18 {
            f.update(drive,steering:0,dt:1/60)
            try await Task.sleep(nanoseconds:8_000_000)
        }
        let writes = link.writes.dropFirst(start)
        XCTAssertTrue(writes.contains([31,4,2,70,0,255,8,192]))
        XCTAssertTrue(writes.contains([31,4,2,70,0,255,8,64]))
        XCTAssertGreaterThan(f.peakOutputPercent,4)
        f.disable()
    }
}

extension FeedbackTests {
    private func loadedBend(_ sign: Float = 1) -> Drive {
        let lap = Lap(Circuit(.indoor),.electric)
        var drive = Drive(lap,start:lap.pose(at:0),speed:10)
        drive.directWheel = true
        for _ in 0..<10 { drive.advance(1/120,Controls(steering:sign*0.16),digital:false) }
        return drive
    }

    func testColumnRestoringMomentAndIsolation() {
        for sign: Float in [-1,1] {
            let d = loadedBend(sign)
            var model = ColumnFeedback()
            func sample(_ sources: ColumnFeedback.Sources) -> ColumnFeedback.Sample {
                model.update(d,wheel:sign*0.16,range:900,lock:900,limit:0.4,dt:1/120,enabled:sources)
            }
            let s = sample(.all)
            XCTAssertLessThan(s.mechanical*sign,0)
            XCTAssertLessThan(s.pneumatic*sign,0)
            XCTAssertLessThan(s.output*sign,0)
            let sum = [ColumnFeedback.Sources.caster,.tyre,.jack,.scrub,.friction,.surface]
                .reduce(Float(0)) { $0+sample($1).raw }
            XCTAssertEqual(sum,s.raw,accuracy:0.0001)
            XCTAssertEqual(sample([]).raw,0)
            for _ in 0..<20 { XCTAssertLessThanOrEqual(abs(sample(.all).output),0.4) }
            XCTAssertEqual(model.update(d,wheel:.nan,range:900,lock:900,limit:1,dt:1/120).output,0)
            XCTAssertEqual(model.update(d,wheel:0,range:900,lock:900,limit:1,dt:0.1).output,0)
        }
    }

    func testOscillationCutAndQuietRearming() {
        let d = loadedBend()
        var model = ColumnFeedback()
        func update(_ wheel: Float) -> ColumnFeedback.Sample {
            model.update(d,wheel:wheel,range:900,lock:900,limit:0.25,dt:1/120)
        }
        for i in 0..<16 {
            let s = update(i.isMultiple(of:2) ? 0.02 : -0.02)
            if i < 4 { XCTAssertFalse(s.unstable) }
            if i >= 6 { XCTAssertTrue(s.unstable); XCTAssertEqual(s.output,0) }
        }
        for _ in 0..<45 { XCTAssertEqual(update(0).output,0) }
        for _ in 0..<15 { _ = update(0) }
        XCTAssertLessThan(update(0).output,0)
    }

    @MainActor func testLatestSampleWinsAndSuspendCancelsPending() async throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        storage.set(true,forKey:r3Axis().feedbackPreferenceKey(direction:1))
        let preset = WheelFeedback(storage:storage)
        preset.strength = 0.23
        preset.selectProfile(.column)
        preset.columnGain = 1.2
        let d = loadedBend(), opposite = loadedBend(-1)
        let layout = try WheelPID(descriptor:descriptor())
        for pause in [true,false] {
            let link = MockWheel(), f = WheelFeedback(storage:storage)
            XCTAssertEqual(f.profile,.column)
            XCTAssertEqual(f.columnGain,1.2)
            XCTAssertEqual(f.strength,0.23)
            let gate = DispatchSemaphore(value:0)
            link.allocationGate = gate
            f.bind(layout,link:link,steering:r3Axis(),direction:1)
            f.update(d,steering:0.16,dt:1/60)
            for _ in 0..<100 where link.writes.isEmpty { try await Task.sleep(nanoseconds:2_000_000) }
            for _ in 0..<5 { f.update(opposite,steering:-0.16,dt:1/40) }
            XCTAssertGreaterThan(f.requested,0)
            if pause { f.suspend() }
            try await Task.sleep(nanoseconds:60_000_000)
            if !pause { f.update(opposite,steering:-0.16,dt:1/40) }
            gate.signal()
            if pause {
                for _ in 0..<100 where link.writes.last != [34,4] { try await Task.sleep(nanoseconds:2_000_000) }
                XCTAssertEqual(link.writes,[[41,1],[34,4]])
                XCTAssertEqual(f.lastSent,0)
            } else {
                for _ in 0..<100 where f.lastSent == 0 { try await Task.sleep(nanoseconds:2_000_000) }
                XCTAssertEqual(link.writes.filter { $0 == [33,4,1,1] }.count,1)
                XCTAssertGreaterThan(f.lastSent,0)
                XCTAssertLessThanOrEqual(f.lastSent,0.23)
                XCTAssertTrue(f.diagnosticSummary.contains("expired 1"))
                f.suspend()
            }
        }
    }
}

extension FeedbackTests {
    func testHostTimingStartsAtAxisPollAndSeparatesGameWork() {
        var t = FeedbackTiming()
        let read = FeedbackTiming.Poll(start:2,end:2.002)
        XCTAssertTrue(t.accept(read,at:2.009))
        t.sent(submitted:2.009,start:2.013,end:2.015,output:0.03,limit:0.06,poll:read)
        XCTAssertTrue(t.summary.contains("median 15.00 ms / p95 15.00 ms"))
        XCTAssertTrue(t.summary.contains("axis reads p95 2.00 ms · game work p95 7.00 ms"))
        XCTAssertTrue(t.summary.contains("queue 4.00 ms / USB sequence 2.00 ms"))
        XCTAssertFalse(t.accept(read,at:2.051))
        XCTAssertFalse(t.accept(.init(start:3,end:2),at:3.01))
        XCTAssertFalse(t.accept(.init(start:.nan,end:3),at:3))
        XCTAssertEqual(t.latePolls,3)
    }

    @MainActor func testExpiredPollCannotArmOutputAndFreshInputRecovers() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        storage.set(true,forKey:r3Axis().feedbackPreferenceKey(direction:1))
        let bend = loadedBend()
        for mode in [WheelFeedback.Profile.column,.classic] {
            let f = WheelFeedback(storage:storage), link = MockWheel()
            f.selectProfile(mode)
            f.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
            defer { f.suspend() }
            let stamp = ProcessInfo.processInfo.systemUptime
            let late = FeedbackTiming.Poll(start:stamp-0.075,end:stamp-0.072)
            f.update(bend,steering:0.16,dt:1/120,poll:late)
            XCTAssertEqual(f.requested,0)
            XCTAssertTrue(link.writes.isEmpty)
            XCTAssertTrue(f.transportSummary.contains("1 stale polls"))
            for _ in 0..<2 {
                let now = ProcessInfo.processInfo.systemUptime
                f.update(bend,steering:0.16,dt:1/120,poll:.init(start:now,end:now))
                XCTAssertEqual(link.played.wait(timeout:.now()+1),.success)
                f.update(bend,steering:0.16,dt:1/120,poll:late)
                XCTAssertEqual(f.requested,0)
                XCTAssertEqual(f.state,.armed)
            }
            // The first effect is stopped and returned before re-allocation.
            XCTAssertTrue(link.writes.contains([33,4,3,1]))
        }
    }

    func testFeedbackTimingMeasuresCompletionsAndSeparatesStaleWindows() throws {
        var timing = FeedbackTiming()
        XCTAssertNil(timing.rate)
        for i in 0..<130 {
            let t = Double(i)*0.01
            timing.sent(submitted:t,start:t+0.001,end:t+0.003)
        }
        XCTAssertEqual(try XCTUnwrap(timing.rate),100,accuracy:0.01)
        XCTAssertTrue(timing.summary.contains("120 active writes"))
        timing.sent(submitted:3,start:3.1,end:3.11)
        XCTAssertNil(timing.rate)
    }

    @MainActor func testZeroCrossingCancelsInFlightAllocationAndAllowsANewEffect() async throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        storage.set(true,forKey:r3Axis().feedbackPreferenceKey(direction:1))
        let link = MockWheel(), f = WheelFeedback(storage:storage)
        f.selectProfile(.column)
        f.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
        let d = loadedBend()
        let gate = DispatchSemaphore(value:0)
        link.allocationGate = gate
        f.update(d,steering:0.16,dt:1/60)
        for _ in 0..<100 where link.writes.isEmpty { try await Task.sleep(nanoseconds:2_000_000) }
        f.update(d,steering:0.16,dt:1/60)
        f.update(Drive(d.lap),steering:0,dt:1/60)
        gate.signal()
        for _ in 0..<100 where link.writes.last != [34,4] { try await Task.sleep(nanoseconds:2_000_000) }
        XCTAssertEqual(link.writes,[[41,1],[34,4]])
        XCTAssertEqual(f.state,.armed)
        gate.signal()
        f.update(d,steering:0.16,dt:1/60)
        for _ in 0..<100 where f.lastSent == 0 { try await Task.sleep(nanoseconds:2_000_000) }
        XCTAssertLessThan(f.lastSent,0)
        f.suspend()
    }
}

extension FeedbackTests {
    // Hold a report between magnitude and start, change direction, then
    // block main-thread completion processing as a busy display would.
    @MainActor func testReversalDropsStaleStartAndDrainsWithoutMainThread() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        storage.set(true,forKey:r3Axis().feedbackPreferenceKey(direction:1))
        let f = WheelFeedback(storage:storage), link = MockWheel()
        let layout = try WheelPID(descriptor:descriptor())
        let bend = loadedBend(), opposite = loadedBend(-1)
        let gate = DispatchSemaphore(value:0)
        link.magnitudeGate = gate
        f.selectProfile(.column)
        f.bind(layout,link:link,steering:r3Axis(),direction:1)
        defer { gate.signal(); f.suspend() }
        f.update(bend,steering:0.16,dt:1/60)
        XCTAssertEqual(link.blocked.wait(timeout:.now()+1),.success)
        for _ in 0..<5 { f.update(opposite,steering:-0.16,dt:1/40) }
        let latest = f.requested
        XCTAssertGreaterThan(latest,0)
        gate.signal()
        XCTAssertEqual(link.played.wait(timeout:.now()+0.3),.success)
        let writes = link.writes
        XCTAssertEqual(writes.last(where: { $0.first == 31 }),try layout.configure(4,positive:true))
        XCTAssertEqual(writes.suffix(2),try [layout.magnitude(4,latest),layout.play(4,true)])
        XCTAssertEqual(writes.filter { $0 == [33,4,1,1] }.count,1)
    }
}

extension FeedbackTests {
    func testHostGapReportSeparatesGameStallFromBusyUSBAndExcludesPausedTime() {
        var t = FeedbackTiming()
        func sample(_ time: Double, _ output: Float, work: Double = 0.003) {
            t.request(time)
            t.sent(submitted:time,start:time+0.001,end:time+work,output:output,limit:0.20)
        }
        sample(1,0.191)
        sample(1.016,-0.16,work:0.082)
        XCTAssertEqual(t.producerGaps,0)
        XCTAssertEqual(t.returnGaps,1)
        XCTAssertEqual(t.reversedWrites,1)
        t.interrupt()
        sample(10,0.1)
        XCTAssertNil(t.rate)
        sample(10.5,0.1)
        XCTAssertEqual(t.producerGaps,1)
        XCTAssertEqual(t.returnGaps,2)
        XCTAssertEqual(t.reversedWrites,1)
        XCTAssertTrue(t.summary.contains("near force limit 1 of 4"))
        XCTAssertTrue(t.usage?.contains("25% near the force limit") == true)
        XCTAssertTrue(t.summary.contains("worst request to return 82.00 ms"))
    }
}

extension FeedbackTests {
    func testColumnReleasesOldSideOnTheFirstReversedDemand() {
        for sign: Float in [-1,1] {
            let initial = loadedBend(sign), opposite = loadedBend(-sign)
            for hz: Float in [30,60,120] {
                var model = ColumnFeedback()
                func frame(_ drive: Drive) -> ColumnFeedback.Sample {
                    model.update(drive,wheel:0,range:900,lock:270,limit:0.4,dt:1/hz)
                }
                for _ in 0..<20 { _ = frame(initial) }
                XCTAssertLessThan(model.sample.output*sign,-0.2)
                let reverse = frame(opposite)
                XCTAssertGreaterThan(reverse.filtered*sign,0)
                XCTAssertGreaterThanOrEqual(reverse.output*sign,0)
                let next = frame(opposite)
                XCTAssertGreaterThan(next.output*sign,0)
                XCTAssertLessThanOrEqual(abs(next.output-reverse.output),0.4*18/hz+0.00001)
            }
        }
    }
}

extension FeedbackTests {
    func testColumnReleaseTracksNextOppositeWriteWithoutIncludingPausesOrIdleTime() {
        var t = FeedbackTiming()
        func sample(_ time: Double,_ output: Float) {
            t.request(time)
            t.sent(submitted:time,start:time+0.001,end:time+0.004,output:output,limit:0.3)
        }
        sample(0,0.14)
        t.interrupt(unloadedAt:0.016)
        sample(0.032,-0.13)
        XCTAssertEqual(t.throughNeutral,1)
        XCTAssertEqual(t.reversedWrites,0)
        XCTAssertEqual(t.worstNeutralMS,20,accuracy:0.001)
        XCTAssertTrue(t.summary.contains("includes game tick"))
        t.interrupt(unloadedAt:0.05)
        t.interrupt()
        sample(0.08,0.12)
        t.interrupt(unloadedAt:0.096)
        sample(0.12,0.11)
        t.interrupt(unloadedAt:0.14)
        sample(0.55,-0.14)
        XCTAssertEqual(t.throughNeutral,1)
        XCTAssertEqual(t.returnGaps,0)
    }
}

extension FeedbackTests {
    // Returning to a race re-allocates the PID effect. The driver can build
    // or unwind lock during allocation without ever reversing the torque.
    @MainActor func testAllocationStartsWithNewestSameSideLoad() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        storage.set(true,forKey:r3Axis().feedbackPreferenceKey(direction:1))
        let f = WheelFeedback(storage:storage), link = MockWheel()
        let layout = try WheelPID(descriptor:descriptor())
        let bend = loadedBend()
        let gate = DispatchSemaphore(value:0)
        link.allocationGate = gate
        f.selectProfile(.column)
        f.bind(layout,link:link,steering:r3Axis(),direction:1)
        defer { gate.signal(); f.suspend() }
        f.update(bend,steering:0.16,dt:1/120)
        let initial = f.requested
        XCTAssertEqual(link.allocating.wait(timeout:.now()+1),.success)
        for _ in 0..<4 { f.update(bend,steering:0.16,dt:1/120) }
        let latest = f.requested
        XCTAssertGreaterThan(latest*initial,0)
        XCTAssertGreaterThan(abs(latest-initial),0.005)
        gate.signal()
        XCTAssertEqual(link.played.wait(timeout:.now()+1),.success)
        let first = link.writes.first { $0.first == 32 && $0 != [32,4,0,0] }
        XCTAssertEqual(first,try layout.magnitude(4,latest))
        XCTAssertLessThan(latest,0)
        XCTAssertEqual(link.writes.filter { $0.first == 31 },[try layout.configure(4,positive:false)])
    }
}

extension FeedbackTests {
    func testSteeringDerivativeFollowsReadsAcrossFractionalAndSkippedTicks() throws {
        let bend = loadedBend()
        for hz in [60,75,90,120,144,165,240] {
            var race = SprintRace(bend.lap,withRivals:false)
            race.countdown = 0
            var clock = FeedbackTiming.SampleClock()
            var model = ColumnFeedback()
            var time = 0.0, count = 0
            for i in 0..<hz {
                let step = (i.isMultiple(of:2) ? 0.78 : 1.22)/Double(hz)
                time += step
                let ticks = race.localGreenTime(Float(step))
                if ticks == 0 { continue }
                let poll = FeedbackTiming.Poll(start:time,end:time+step*0.1)
                let dt = try XCTUnwrap(clock.interval(poll,step:ticks))
                let rim = Float(time-0.5)*1.8/(2.5 * .pi)
                let f = model.update(bend,wheel:rim,range:900,lock:900,limit:0.4,dt:dt,surfaceStep:ticks)
                XCTAssertEqual(f.velocity,count == 0 ? 0 : 1.8,accuracy:0.0001)
                XCTAssertFalse(f.unstable)
                count += 1
            }
            XCTAssertGreaterThan(count,50)
        }
    }

    @MainActor func testRepeatedPollParksBothModelsWithoutReusingOldAngle() throws {
        let suite = UUID().uuidString, storage = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { storage.removePersistentDomain(forName:suite) }
        storage.set(true,forKey:r3Axis().feedbackPreferenceKey(direction:1))
        let bend = loadedBend()
        for mode in [WheelFeedback.Profile.column,.classic] {
            let f = WheelFeedback(storage:storage), link = MockWheel()
            f.selectProfile(mode)
            f.bind(try WheelPID(descriptor:descriptor()),link:link,steering:r3Axis(),direction:1)
            defer { f.suspend() }
            let stamp = ProcessInfo.processInfo.systemUptime-0.015
            let read = FeedbackTiming.Poll(start:stamp,end:stamp)
            f.update(bend,steering:0.16,dt:1/120,poll:read)
            let initial = f.requested
            XCTAssertNotEqual(initial,0)
            f.update(bend,steering:-0.2,dt:1/120,poll:read)
            XCTAssertEqual(f.requested,0)
            let now = ProcessInfo.processInfo.systemUptime
            f.update(bend,steering:0.16,dt:1/120,poll:.init(start:now,end:now))
            XCTAssertEqual(f.requested,initial,accuracy:0.00001)
        }
        var clock = FeedbackTiming.SampleClock()
        XCTAssertNotNil(clock.interval(.init(start:1,end:1),step:1/120))
        XCTAssertNil(clock.interval(.init(start:1.09,end:1.09),step:1/120))
        XCTAssertNil(clock.interval(.init(start:0.95,end:0.95),step:1/120))
        XCTAssertNil(clock.interval(nil,step:.nan))
    }
}

extension FeedbackTests {
    func testPickupIncludesAllocationAndSupersededRequestsButExcludesParking() throws {
        var t = FeedbackTiming()
        t.beginPickup(1)
        t.request(1)
        t.request(1.018)
        XCTAssertTrue(t.summary.contains("awaiting host return"))
        XCTAssertNil(t.completePickup(submitted:0.998,end:1.002))
        XCTAssertEqual(try XCTUnwrap(t.completePickup(submitted:1.018,end:1.023)),23,accuracy:0.001)
        XCTAssertNil(t.completePickup(submitted:1.030,end:1.032))
        t.beginPickup(8)
        t.interrupt()
        XCTAssertNil(t.completePickup(submitted:8,end:8.050))
        t.beginPickup(20)
        XCTAssertEqual(try XCTUnwrap(t.completePickup(submitted:20,end:20.004)),4,accuracy:0.001)
        XCTAssertTrue(t.summary.contains("2 confirmed / 1 interrupted"))
    }
}
