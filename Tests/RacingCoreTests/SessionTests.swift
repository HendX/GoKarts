import XCTest
import RacingCore
@testable import Apex

final class SessionTests: XCTestCase {
    func testIdleSleepIsSuppressedOnlyDuringPlay() {
        let s = Session.mainMenu(storage:nil), assertion = PlayActivity()
        XCTAssertFalse(s.needsPlayActivity)
        s.chooseMode(.trial); s.enterGarage(); s.startEvent()
        XCTAssertTrue(s.needsPlayActivity)
        assertion.setActive(s.needsPlayActivity); assertion.setActive(true)
        XCTAssertTrue(assertion.active)
        s.pauseMenu()
        XCTAssertFalse(s.needsPlayActivity)
        assertion.setActive(s.needsPlayActivity); assertion.setActive(false)
        XCTAssertFalse(assertion.active)
        s.resumeEvent()
        XCTAssertTrue(s.needsPlayActivity)
        s.leaveEvent()
        XCTAssertFalse(s.needsPlayActivity)

        s.eventMode = .online
        s.online.phase = .racing
        s.resumeEvent()
        XCTAssertTrue(s.needsPlayActivity)
        s.pauseMenu(); s.settings = true
        XCTAssertFalse(s.needsPlayActivity)
        s.settings = false; s.resumeEvent()
        XCTAssertTrue(s.needsPlayActivity)
        s.online.sentFinish = true
        XCTAssertFalse(s.needsPlayActivity)
    }

    func testAllCornerReplays() {
        let session = Session()
        for venue in Venue.allCases {
            session.select(venue)
            for c in session.track.corners {
                session.jump(c)
                XCTAssertEqual(session.corner.number,c.number)
                session.loop()
                XCTAssertEqual(session.repeatCorner?.number,c.number)
                let start = session.pose.station
                session.rate = 0.5
                session.advance(0.2)
                XCTAssertGreaterThan(session.track.delta(start,session.pose.station),0.1)
                session.clock = session.course.lap.time(at:c.end+8.99)
                session.advance(0.05)
                XCTAssertEqual(session.pose.station,start,accuracy:0.01)
                session.loop()
                XCTAssertNil(session.repeatCorner)
            }
        }
    }

    func testSwitchingModeAndComparison() {
        let s = Session()
        s.seek(83)
        s.select(vehicle:.formula)
        XCTAssertEqual(s.other,.four)
        XCTAssertEqual(s.pose.station,83,accuracy:0.01)
        s.setMode(true)
        XCTAssertEqual(s.pose.speed,0)
        s.select(versus:.electric)
        XCTAssertEqual(s.other,.electric)
        XCTAssertEqual(s.pose.speed,0)
        s.setMode(false)
        XCTAssertFalse(s.playing)
        XCTAssertEqual(s.pose.station,0,accuracy:0.01)
    }
}

extension SessionTests {
    func testEveryLessonCanPlayAndScrub() {
        let s = Session(learn:true)
        s.circuitLab = true
        for venue in Venue.allCases {
            s.select(venue)
            for turn in s.track.corners {
                for topic in Topic.allCases {
                    s.startLesson(topic,turn:turn)
                    let run = s.study!
                    XCTAssertFalse(s.playing)
                    XCTAssertTrue(s.rewindLesson)
                    s.playPause()
                    XCTAssertEqual(s.lessonPosition,0,accuracy:0.001)
                    for _ in 0..<500 where s.playing { s.advance(0.05) }
                    XCTAssertEqual(s.lessonPosition,1,accuracy:0.001)
                    XCTAssertFalse(s.playing)
                    s.scrubLesson(0.61)
                    let a = s.lessonScene(run,right:false), b = s.lessonScene(run,right:true)
                    XCTAssertEqual(s.lessonPosition,0.61,accuracy:0.001)
                    XCTAssertEqual(a.pose.station,b.pose.station)
                    if topic == .body {
                        XCTAssertEqual(a.pose.speed,b.pose.speed)
                        XCTAssertEqual(a.pose.point,b.pose.point)
                        XCTAssertEqual(a.motion.look,b.motion.look)
                        XCTAssertEqual(a.model,b.model)
                        XCTAssertNotEqual(a.posture,b.posture)
                    } else { XCTAssertNotEqual(a.model,b.model) }
                }
            }
        }
    }

    func testAudioSignalAndPause() {
        for vehicle in Vehicle.allCases {
            var voice = EngineVoice()
            var state = SoundState(vehicle:vehicle,speed:14,throttle:0.85,kerb:1,slide:1,level:1)
            var peak: Float = 0
            for _ in 0..<12000 {
                let value = voice.sample(state)
                XCTAssertTrue(value.isFinite)
                peak = max(peak,abs(value))
            }
            XCTAssertGreaterThan(peak,0.05)
            XCTAssertLessThanOrEqual(peak,0.55)
            state.level = 0
            for _ in 0..<7200 { _ = voice.sample(state) }
            XCTAssertLessThan(abs(voice.sample(state)),0.0001)
        }
    }

    func testDriverAndCameraFollowTheCorner() {
        let s = Session(learn:true), turn = s.track.corners[0]
        s.startLesson(.body,turn:turn)
        s.scrubLesson((turn.apex-s.study!.start)/(s.study!.end-s.study!.start))
        let a = s.lessonScene(s.study!,right:false), b = s.lessonScene(s.study!,right:true)
        XCTAssertGreaterThan(a.motion.look,0.05)
        XCTAssertGreaterThan(b.rider.head.x-a.rider.head.x,0.03)
        XCTAssertLessThan(a.motion.lag,0)
        for scene in [a,b] {
            XCTAssertTrue(scene.vehicle().vertices.allSatisfy { v in
                v.position.x.isFinite && v.position.y.isFinite && v.position.z.isFinite
            })
        }
        s.setMode(true)
        XCTAssertNil(s.study)
        XCTAssertTrue(s.driving)
        XCTAssertEqual(s.pose.speed,0)
    }
}
