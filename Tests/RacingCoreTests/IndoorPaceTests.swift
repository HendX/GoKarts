import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class IndoorPaceTests: XCTestCase {
    func testProPace() {
        for track in [Circuit(.hindmarsh),EventTrack.world(.powerKart).circuit(reverse:false,terrain:nil)] {
            let lap = Lap(track,.electric)
            var sportWinner: Float?
            for level in [RaceDifficulty.sport,.pro] {
                var field = SprintRace(lap,format:.laps(2),difficulty:level,seed:17)
                var dummy = Drive(lap)
                for _ in 0..<18000 {
                    field.advance(1/120)
                    field.resolveContacts(with:&dummy,playerActive:false)
                    if field.entrants.allSatisfy({ $0.finish != nil }) { break }
                }
                let times = field.entrants.compactMap(\.finish).sorted()
                print("PACE",track.venue,level,times)
                XCTAssertEqual(times.count,3)
                if level == .sport { sportWinner = times.first }
                else if let pro = times.first, let sportWinner { XCTAssertLessThan(pro,sportWinner) }
            }
        }
    }
}

extension IndoorPaceTests {
    func testStageAndRecover() throws {
        let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric)
        func run(_ early: Bool, lift: Bool = false, fps: Int = 60) -> Float {
            let session = SoloRun(course:course,racing:true,laps:1,difficulty:.pro,storage:nil,quickGrid:.eight)
            for tick in 0..<(3*fps) {
                session.advance(1/Float(fps),input:Controls(gas:early && (!lift || tick < fps*2) ? 1 : 0))
            }
            XCTAssertEqual(session.drive.pose.speed,0)
            XCTAssertEqual(session.field?.startingOrder,[7,6,5,4,3,2,1,27])
            for _ in 0..<fps/2 { session.advance(1/Float(fps),input:Controls(gas:1)) }
            let speed = session.drive.pose.speed
            for _ in 0..<fps { session.advance(1/Float(fps),input:Controls(gas:1)) }
            XCTAssertNil(session.field?.launchMessage)
            XCTAssertGreaterThan(session.drive.pose.speed,speed)
            return speed
        }
        let clean = run(false), bog = run(true)
        print("LAUNCH at 0.5 s",clean,bog)
        XCTAssertLessThan(bog,clean*0.75)
        XCTAssertEqual(run(true,lift:true),clean,accuracy:0.01)
        XCTAssertEqual(run(true,fps:30),bog,accuracy:0.01)
    }

    func testTrialTrafficIsUnclassifiedAndKeepsRunning() {
        let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric)
        for option in TrialTraffic.allCases {
            let run = SoloRun(course:course,racing:false,laps:1,difficulty:.club,storage:nil,traffic:option)
            XCTAssertNil(run.field)
            XCTAssertNil(run.position)
            XCTAssertEqual(run.scene.racers.count,option.opponents)
            for _ in 0..<300 { run.advance(1/60,input:Controls(gas:0.5)) }
            XCTAssertTrue(run.scene.racers.allSatisfy { $0.speed > 0 && $0.finish == nil })
            XCTAssertNil(run.position)
        }
        var group = SprintRace.traffic(.busy,lap:course.lap,difficulty:.sport,release:0)!
        for _ in 0..<18000 { group.advance(1/120) }
        XCTAssertTrue(group.entrants.allSatisfy { $0.distance > course.lap.track.length*3 && $0.finish == nil })
    }

    func testPreviewGrids() {
        let preview = GameFeatures(edition:.circuitPreview)
        for site in EventTrack.all where preview.admitsOffline(site) {
            let track = site.circuit(reverse:false,terrain:nil)
            let boxes = (0..<8).map(track.gridBox)
            for i in boxes.indices {
                for j in 0..<i {
                    let delta = boxes[i].section.point-boxes[j].section.point
                    XCTAssertGreaterThan(length(delta),1.4,"\\(site) boxes \\(i), \\(j)")
                }
            }
        }
    }
}

extension IndoorPaceTests {
    func testProClearsMovingKartOnHindmarshStraight() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        for speed: Float in [6,8] {
            for gap: Float in [6,8,10] {
                var race = SprintRace(lap,difficulty:.pro,seed:17,opponents:1)
                var rival = race.entrants[0]
                rival.distance = -32
                rival.gridBox = nil
                rival.trafficLane = 0
                var drive = Drive(lap,start:lap.pose(at:rival.distance),speed:12)
                drive.directWheel = rival.dynamics?.directWheel == true
                rival.sync(drive)
                race.entrants = [rival]
                // Advance the slower kart along the guide without yielding.
                var clear = false
                for tick in 0..<480 {
                    let station = -32+gap+speed*Float(tick)/120
                    var lead = lap.pose(at:station)
                    lead.speed = speed
                    race.advance(1/120,player:lead)
                    let car = race.entrants[0]
                    if CarContact(car.pose,velocity:car.dynamics!.velocity,lead,
                                  velocity:lead.forward*speed,vehicle:.electric) != nil {
                        XCTFail("Contact at speed \(speed) and gap \(gap)")
                        break
                    }
                    if car.distance > station+2.4 {
                        clear = true
                        break
                    }
                }
                XCTAssertTrue(clear,"Still following at speed \(speed) and gap \(gap)")
                XCTAssertEqual(race.entrants[0].dynamics?.impactCount,0)
            }
        }
    }
}
