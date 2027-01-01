import XCTest
import CoreAudio
import os
import simd
@testable import RacingCore
@testable import Apex

private final class AudioRecorder: GameAudioOutput {
    var cues: [SoundCue] = []
    var state = SoundState()
    var volume: Float = 0
    func update(_ state: SoundState) { self.state = state }
    func play(_ cue: SoundCue,strength: Float) { cues.append(cue) }
    func setVolume(_ volume: Float) { self.volume = volume }
}

private final class SimulatedAudioRoute: AudioOutputRoute {
    private let notification = OSAllocatedUnfairLock<(() -> Void)?>(initialState:nil)
    private let open: (Int) throws -> String
    private let close: () -> Void
    private var attempts = 0

    init(open: @escaping (Int) throws -> String, close: @escaping () -> Void = {}) {
        self.open = open
        self.close = close
    }

    func observeChanges(_ changed: @escaping () -> Void) {
        XCTAssertFalse(Thread.isMainThread)
        notification.withLock { $0 = changed }
    }

    func changed() { notification.withLock { $0 }?() }

    func connect() throws -> String {
        XCTAssertFalse(Thread.isMainThread)
        attempts += 1
        return try open(attempts)
    }

    func stop() {
        XCTAssertFalse(Thread.isMainThread)
        notification.withLock { $0 = nil }
        close()
    }
}

final class SoundEffectsTests: XCTestCase {
    @MainActor func testCatalogueConfirmationReusesCourseAndNeverStartsStalePreview() {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        let recorder = AudioRecorder()
        s.audio = recorder
        s.chooseMode(.trial)
        let first = EventTrack.kart(.hindmarsh)
        s.pickTrack(first)
        let ready = Course(track:s.previewCircuit,.electric,versus:.formula)
        s.acceptCatalogueCourse(ready)
        recorder.cues = []
        s.selectCatalogueCircuit(first)
        XCTAssertEqual(recorder.cues,[.confirm])
        XCTAssertEqual(s.menu.last,.vehicles)
        XCTAssertTrue(s.course === ready)
        XCTAssertFalse(s.awaitingCatalogueCourse)
        s.menuBack()
        let next = EventTrack.kart(.auscarts)
        recorder.cues = []
        s.selectCatalogueCircuit(next)
        s.acceptCatalogueCourse(ready)
        XCTAssertTrue(s.awaitingCatalogueCourse)
        XCTAssertEqual(recorder.cues,[.confirm])
        s.menuBack()
        XCTAssertFalse(s.awaitingCatalogueCourse)
        s.selectCatalogueCircuit(next)
        s.startEvent()
        XCTAssertEqual(EventTrack.model(s.track),next)
        XCTAssertFalse(s.awaitingCatalogueCourse)
    }

    func testLGStartFailureTriesOnePathPerAttemptAndFollowsTheCurrentOutput() throws {
        let failure = PlaybackFailure(device:"LG TV SSCR2",operation:"Start playback",status:1937010544)
        XCTAssertEqual(failure.status,kAudioHardwareNotRunningError)
        XCTAssertTrue(failure.detail.contains("'stop'"))
        var selection = MacAudioOutput.PlaybackSelection()
        var paths = [String]()
        func queueFailure() throws { paths.append("queue"); throw failure }
        func unitFailure() throws { paths.append("system"); throw PlaybackFailure(device:"TV",operation:"Start system output",status:failure.status) }
        XCTAssertThrowsError(try selection.start(device:1,queue:queueFailure,systemOutput:unitFailure))
        XCTAssertEqual(paths,["queue"])
        XCTAssertThrowsError(try selection.start(device:1,queue:queueFailure,systemOutput:unitFailure))
        XCTAssertEqual(paths,["queue","system"])
        XCTAssertThrowsError(try selection.start(device:1,queue:queueFailure,systemOutput:unitFailure))
        try selection.start(device:2,queue:{ paths.append("speakers") },systemOutput:unitFailure)
        XCTAssertEqual(paths,["queue","system","queue","speakers"])
    }

    @MainActor func testRepeatedTestsDuringStartupShareOneConnectionAndOneTone() {
        let entered = expectation(description:"System opening output")
        let ready = expectation(description:"Playback ready")
        let heard = expectation(description:"One pending tone")
        let release = DispatchSemaphore(value:0)
        let route = SimulatedAudioRoute(open:{ calls in
            XCTAssertEqual(calls,1)
            entered.fulfill()
            XCTAssertEqual(release.wait(timeout:.now()+2),.success)
            return "TV"
        })
        let recovery = AudioOutputRecovery(route:route)
        recovery.start { _,error in XCTAssertTrue(error.isEmpty); ready.fulfill() }
        wait(for:[entered],timeout:2)
        for _ in 0..<5 { recovery.test { heard.fulfill() } }
        release.signal()
        wait(for:[ready,heard],timeout:2)
        recovery.stop()
    }

    @MainActor func testOutputChangeCoalescesNotificationsAndRetriesWhenTVIsReady() {
        let first = expectation(description:"Speakers active")
        let transient = expectation(description:"TV is negotiating its format")
        let ready = expectation(description:"TV active")
        let closed = expectation(description:"Listener removed and engine closed")
        let route = SimulatedAudioRoute(open:{ attempt in
            switch attempt {
            case 1: return "Speakers"
            case 2: throw NSError(domain:"HDMI",code:1)
            case 3: return "TV"
            default: XCTFail("Unexpected reconnect"); return ""
            }
        },close:{ closed.fulfill() })
        var sound: GameSound? = GameSound(route:route)
        sound?.outputChanged = { name,error in
            XCTAssertTrue(Thread.isMainThread)
            switch name {
            case "Speakers": first.fulfill()
            case "TV": ready.fulfill()
            default: XCTAssertFalse(error.isEmpty); transient.fulfill()
            }
        }
        sound?.start()
        wait(for:[first],timeout:2)
        route.changed(); route.changed()
        wait(for:[transient,ready],timeout:2,enforceOrder:true)
        route.changed()
        sound = nil
        wait(for:[closed],timeout:2)
        RunLoop.main.run(until:Date(timeIntervalSinceNow:0.2))
    }

    @MainActor func testStalledHDMISwitchLeavesGameLoopTestButtonAndMuteResponsive() {
        let initial = expectation(description:"Speakers active")
        let switching = expectation(description:"HDMI call entered")
        let stopped = expectation(description:"Old output closed")
        let release = DispatchSemaphore(value:0)
        let route = SimulatedAudioRoute(open:{ attempt in
            if attempt == 1 { return "Speakers" }
            XCTAssertEqual(attempt,2,"A queued test must be discarded when the player switches sound off")
            switching.fulfill()
            XCTAssertEqual(release.wait(timeout:.now()+3),.success,"The game must keep servicing its main queue")
            return "TV"
        },close:{ stopped.fulfill() })
        let session = Session.mainMenu(storage:nil)
        var sound: GameSound? = GameSound(route:route)
        weak var original = sound
        session.audio = sound
        sound?.outputChanged = { name,_ in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(name,"Speakers","Superseded output must not overwrite the new status")
            initial.fulfill()
        }
        sound?.start()
        wait(for:[initial],timeout:2)
        route.changed()
        wait(for:[switching],timeout:2)
        sound = nil
        session.tick(1,pollPad:false)
        session.testSoundOutput()
        session.toggleSound()
        XCTAssertFalse(session.soundEnabled)
        XCTAssertNil(original)
        DispatchQueue.main.async { release.signal() }
        wait(for:[stopped],timeout:2)
    }

    @MainActor func testSoundTestChecksCurrentOutputBeforePlayingTone() {
        let first = expectation(description:"TV selected")
        let reopened = expectation(description:"Same TV reopened")
        let route = SimulatedAudioRoute(open:{ _ in "TV" })
        let sound = GameSound(route:route)
        var connections = 0
        sound.outputChanged = { name,error in
            XCTAssertEqual(name,"TV")
            XCTAssertTrue(error.isEmpty)
            connections += 1
            (connections == 1 ? first : reopened).fulfill()
        }
        sound.start()
        wait(for:[first],timeout:2)
        sound.testOutput()
        wait(for:[reopened],timeout:2)
        let render = sound.stereoRenderer
        var samples = [Float](repeating:0,count:4096)
        let deadline = Date(timeIntervalSinceNow:1)
        repeat {
            _ = samples.withUnsafeMutableBufferPointer { render($0.baseAddress!,2048) }
            if samples.contains(where:{ abs($0) > 0.001 }) { return }
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.005))
        } while Date() < deadline
        XCTFail("No test tone reached the reopened output")
    }

    func testGameOutputDeliversInterleavedStereoToTheHardwareQueue() {
        let output = GameSound(), render = output.stereoRenderer
        let format = MacAudioOutput.stereoFormat
        XCTAssertEqual(format.mSampleRate,48_000)
        XCTAssertEqual(format.mChannelsPerFrame,2)
        XCTAssertEqual(format.mBytesPerFrame,2*UInt32(MemoryLayout<Float>.stride))
        var state = SoundState(vehicle:.electric,level:1)
        var source = RivalSound()
        source.strength = 0.9
        source.frequency = 700
        source.pan = 1
        state.traffic.set(source,number:1)
        output.update(state)
        output.play(.green)
        var energy = SIMD2<Float>.zero
        var samples = [Float](repeating:.nan,count:1025)
        for _ in 0..<48 {
            let peak = samples.withUnsafeMutableBufferPointer { render($0.baseAddress!,512) }
            var measured = SIMD2<Float>.zero
            for i in 0..<512 {
                let frame = SIMD2(samples[2*i],samples[2*i+1])
                energy += frame*frame
                measured = simd_max(measured,abs(frame))
            }
            XCTAssertEqual(peak,measured)
        }
        XCTAssertTrue(samples[1024].isNaN)
        XCTAssertGreaterThan(energy.x,1)
        XCTAssertGreaterThan(energy.y,energy.x+3)
    }

    func testEveryMenuTimingAndMechanicalCueRendersAndDecays() {
        for cue in SoundCue.allCases {
            var mixer = EffectsMixer()
            mixer.trigger(cue)
            var energy: Float = 0, peak: Float = 0
            for _ in 0..<32000 {
                let frame = mixer.sample(SoundState(),volume:1)
                peak = max(peak,abs(frame.x),abs(frame.y))
                energy += length_squared(frame)
            }
            XCTAssertGreaterThan(energy,0.01,"\(cue)")
            XCTAssertLessThan(peak,1)
            XCTAssertEqual(mixer.sample(SoundState(),volume:1),.zero)
        }
        var soft = EffectVoice(), hard = EffectVoice()
        soft.trigger(.impact,strength:0.2); hard.trigger(.impact,strength:1)
        var softEnergy: Float = 0, hardEnergy: Float = 0, colourDifference: Float = 0
        for _ in 0..<5000 {
            let s = soft.sample(), h = hard.sample()
            softEnergy += s*s; hardEnergy += h*h
            colourDifference += abs(s-0.2*h)
        }
        XCTAssertGreaterThan(hardEnergy,softEnergy*8)
        XCTAssertGreaterThan(colourDifference,1)
    }

    func testAudioMixPersistsAndSeparatesMenusTimingAndKart() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { store.removePersistentDomain(forName:suite) }
        let mix = RaceMix(kart:0,opponents:0.25,raceCues:1,menu:0)
        mix.save(store)
        XCTAssertEqual(RaceMix.load(store),mix)
        RaceMix(menu:8).save(store)
        XCTAssertEqual(RaceMix.load(store),RaceMix())
        var mixer = EffectsMixer()
        mixer.mix = mix
        let driving = SoundState(vehicle:.electric,speed:8,throttle:1,level:1)
        mixer.trigger(.confirm)
        for _ in 0..<4096 { XCTAssertEqual(mixer.sample(driving,volume:1),.zero) }
        mixer.trigger(.green)
        XCTAssertTrue((0..<4096).contains { _ in mixer.sample(driving,volume:1) != .zero })
    }

    func testRivalPassHasCorrectStereoPositionDistanceAndDoppler() {
        let lap = Lap(Circuit(.outdoor),.four)
        var driver = lap.pose(at:0), other = driver
        driver.forward = V(1,0); driver.speed = 0
        other.point = driver.point+V(0,-4); other.forward = V(0,1); other.speed = 12
        let approaching = RivalSound(listener:driver,rival:other,vehicle:.four)
        other.forward = -other.forward
        let departing = RivalSound(listener:driver,rival:other,vehicle:.four)
        XCTAssertGreaterThan(approaching.frequency,departing.frequency)
        XCTAssertEqual(approaching.pan,1,accuracy:0.001)
        other.point = driver.point+V(0,14)
        let distant = RivalSound(listener:driver,rival:other,vehicle:.four)
        XCTAssertLessThan(distant.pan,0)
        XCTAssertLessThan(distant.strength,approaching.strength)
        var state = SoundState(vehicle:.electric,level:1)
        state.traffic.set(approaching,number:1)
        var mixer = EffectsMixer(), levels = SIMD2<Float>.zero
        for _ in 0..<6000 {
            let sample = mixer.sample(state,volume:1)
            levels += sample*sample
        }
        XCTAssertGreaterThan(levels.y,4*levels.x)
        state.level = 0
        for _ in 0..<20000 { _ = mixer.sample(state,volume:1) }
        XCTAssertEqual(mixer.sample(state,volume:1),.zero)
    }

    func testIndependentRoadSoundsIndoorReflectionsAndSilenceAtRest() {
        let baseline = SoundState(vehicle:.electric,speed:13,throttle:0.5,level:1)
        for change: (inout SoundState) -> Void in [
            { $0.kerb = 1 }, { $0.slide = 1 }, { $0.wetness = 1 },
            { $0.verge = 1 }, { $0.scraping = 1 }, { $0.indoor = true }
        ] {
            var modified = baseline
            change(&modified)
            var a = EffectsMixer(), b = EffectsMixer(), energy: Float = 0
            for _ in 0..<6000 {
                let difference = a.sample(modified,volume:1)-b.sample(baseline,volume:1)
                energy += length_squared(difference)
            }
            XCTAssertGreaterThan(energy,0.005)
        }
        var rain = EngineVoice(), rainEnergy: Float = 0
        let parkedInRain = SoundState(vehicle:.electric,level:1,rainfall:0.86)
        for _ in 0..<6000 {
            let sample = rain.sample(parkedInRain)
            rainEnergy += sample*sample
        }
        XCTAssertGreaterThan(rainEnergy,0.005)
        var quiet = EffectsMixer()
        for _ in 0..<1000 { XCTAssertEqual(quiet.sample(SoundState(vehicle:.electric,level:1),volume:1),.zero) }
    }

    func testLiveRaceSendsDistinctStartPauseTimingAndFinishCues() {
        let s = Session.mainMenu(storage:nil), recorder = AudioRecorder()
        s.audio = recorder
        s.soundVolume = 0.4
        XCTAssertEqual(recorder.volume,0.4)
        s.chooseMode(.race); s.enterGarage(); s.startEvent()
        XCTAssertEqual(recorder.cues.last,.countdown)
        for _ in 0..<4 { s.advanceDrive(0.75,Controls(gas:1),digital:false) }
        XCTAssertEqual(recorder.cues.filter { $0 == .countdown }.count,3)
        XCTAssertEqual(recorder.cues.filter { $0 == .green }.count,1)
        s.tick(1,pollPad:false)
        XCTAssertTrue(recorder.state.indoor)
        s.pauseMenu()
        XCTAssertEqual(recorder.cues.last,.pause)
        XCTAssertEqual(recorder.state.level,0)
        s.moveMenuFocus(SIMD2(0,1))
        XCTAssertEqual(recorder.cues.last,.browse)
        s.resumeEvent()
        let lap = s.course.lap
        for _ in 0..<10000 {
            let p = s.pose
            let to = lap.pose(at:p.station+3.6).point-p.point
            let steer = -atan(2*lap.vehicle.wheelbase*dot(to,left(p.forward))/max(1,length_squared(to)))/0.46
            let error = lap.pose(at:p.station+p.speed*0.15).speed*0.9-p.speed
            s.advanceDrive(1/60,Controls(steering:steer,gas:clamp(0.2+error),brake:clamp(-error-0.22)),digital:false)
            if s.menu.last == .finish { break }
        }
        XCTAssertEqual(recorder.cues.filter { $0 == .sector || $0 == .splitGain }.count,6)
        XCTAssertEqual(recorder.cues.filter { $0 == .lap || $0 == .bestLap }.count,2)
        XCTAssertEqual(recorder.cues.last,.finish)
        XCTAssertEqual(recorder.state.level,0)
    }
}

extension SoundEffectsTests {
    func testRetriggerAtWavePeakHasNoStep() {
        var voice = EffectVoice()
        voice.trigger(.countdown)
        var previous: Float = 0
        for _ in 0..<2100 {
            previous = voice.sample()
            if previous>0.09 { break }
        }
        XCTAssertGreaterThan(previous,0.09)
        voice.trigger(.sector)
        XCTAssertEqual(voice.sample(),previous,accuracy:0.0001)
        var energy: Float = 0
        for _ in 0..<600 { let v = voice.sample(); energy += v*v }
        XCTAssertGreaterThan(energy,0.2)
    }
}

extension SoundEffectsTests {
    func testP1WarehouseEchoUsesWallDistanceAndTurnsWithDriver() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var pose = lap.pose(at:0)
        pose.point = .zero; pose.forward = V(1,0)
        let forward = WallReflections(p1:pose)
        XCTAssertEqual(forward.samples.y,2*3.9/343*48000,accuracy:1)
        XCTAssertLessThan(forward.samples.y,forward.samples.x)
        XCTAssertGreaterThan(forward.gain.y,forward.gain.x)
        pose.forward = -pose.forward
        XCTAssertEqual(WallReflections(p1:pose).samples.x,forward.samples.y,accuracy:1)
        pose.point.x = -32
        XCTAssertEqual(WallReflections(p1:pose).samples.x,2*29.0/343*48000,accuracy:1)
    }
}

extension SoundEffectsTests {
    func testIndoorElectricCruiseKeepsTheMotorAboveRollingAndLightScrubNoise() {
        // At 400 Hz the motor waveform repeats every 120 samples. Comparing
        // consecutive periods measures the other sounds independently of gain.
        let speed: Float = (400-80)/26.0
        for (slide, maxResidual) in [(Float(0),Float(0.002)), (0.15,0.006)] {
            let state = SoundState(vehicle:.electric,speed:speed,throttle:0.4,slide:slide,level:1,indoor:true)
            var voice = EngineVoice()
            for _ in 0..<48000 { _ = voice.sample(state) }
            var previous = (0..<120).map { _ in voice.sample(state) }
            var signalPower: Float = 0, residualPower: Float = 0
            for _ in 0..<200 {
                for i in previous.indices {
                    let sample = voice.sample(state)
                    let difference = sample-previous[i]
                    signalPower += sample*sample
                    residualPower += 0.5*difference*difference
                    previous[i] = sample
                }
            }
            XCTAssertGreaterThan(signalPower,1)
            XCTAssertLessThan(residualPower/signalPower,maxResidual,"Indoor scrub input \(slide)")
        }
    }

    func testP1OrdinaryBrakingLockupAndReleaseSendDifferentAudio() {
        let session = Session.mainMenu(storage:nil)
        session.chooseMode(.trial); session.enterGarage(); session.startEvent()
        let recorder = AudioRecorder()
        session.audio = recorder
        let lap = session.course.lap
        let station = lap.track.length-14, straight = lap.track.section(station)
        var pose = lap.pose(at:station)
        pose.point = straight.point; pose.forward = straight.forward
        let entry = Drive(lap,start:pose,speed:12.5)
        for brake: Float in [0.40,1] {
            session.drive = entry
            session.drive.startClock()
            var highest: Float = 0, partial = false
            for _ in 0..<105 {
                session.advanceDrive(1/120,Controls(brake:brake),digital:false)
                session.tick(0,pollPad:false)
                let state = recorder.state
                XCTAssertTrue(state.indoor)
                XCTAssertEqual(state.skid,session.drive.brakingSkid)
                XCTAssertEqual(state.slide,0,accuracy:0.005)
                XCTAssertEqual(state.scraping,0)
                highest = max(highest,state.skid)
                partial = partial || (0.01..<0.92).contains(state.skid)
            }
            if brake < 1 {
                XCTAssertEqual(highest,0)
            } else {
                XCTAssertTrue(partial)
                XCTAssertGreaterThan(highest,0.94)
            }
            session.advanceDrive(0.15,Controls(),digital:false)
            session.tick(0,pollPad:false)
            XCTAssertEqual(recorder.state.skid,0)
        }
    }

    func testSlidingRearHasItsOwnLowerFrequencySound() {
        let base = SoundState(vehicle:.electric,speed:10.5,level:1,indoor:true)
        func difference(_ change: (inout SoundState) -> Void) -> (energy: Float, variation: Float) {
            var state = base; change(&state)
            var a = EngineVoice(), b = EngineVoice(), previous: Float = 0
            var energy: Float = 0, changeEnergy: Float = 0
            for i in 0..<24000 {
                let sample = a.sample(state)-b.sample(base)
                if i >= 8000 {
                    energy += sample*sample
                    let step = sample-previous
                    changeEnergy += step*step
                }
                previous = sample
            }
            return (energy,changeEnergy/max(energy,0.000001))
        }
        let skid = difference { $0.skid = 1 }, corner = difference { $0.slide = 1 }
        XCTAssertGreaterThan(skid.energy,0.1)
        XCTAssertGreaterThan(corner.energy,0.1)
        XCTAssertLessThan(skid.variation,corner.variation)
    }

    func testJumpToAnotherWarehouseWallCrossfadesWithoutPitchSweep() {
        let hz: Float = 900, step = 2*Float.pi*hz/48000
        var ring = [Float](repeating:0,count:8192), tap = WallTap(160), last: Float = 0
        var largestJump: Float = 0
        for i in 0..<12000 {
            let cursor = i & (ring.count-1)
            let output = tap.sample(ring,cursor:cursor,target:i < 9000 ? 160 : 4600)
            ring[cursor] = sin(Float(i)*step)
            if i >= 9000 { largestJump = max(largestJump,abs(output-last)) }
            if i >= 10000 { XCTAssertEqual(output,sin(Float(i-4600)*step),accuracy:0.0002) }
            last = output
        }
        XCTAssertLessThan(largestJump,step+0.003)
    }
}
