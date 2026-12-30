import XCTest
import RacingCore
import simd
@testable import Apex

final class GridSignalTests: XCTestCase {
    func testTracksideBoardInViewFromEveryGridBox() throws {
        let venues = KartLayout.allCases.map { Circuit(kartLayout:$0) } + [Circuit(world:.nuriootpa),Circuit(world:.pooraka)]
        for site in venues {
            for t in [site,site.reversed()] {
                let course = Course(track:t,.two,versus:.two,previewOnly:true)
                let name = "\(t.venue) \(String(describing:t.kartLayout)) reverse=\(t.isReversed)"
                XCTAssertEqual(course.startPanels.count,SprintRace.lampCount,name)
                let board = try XCTUnwrap(GridBoard(course.lap))
                if t.worldCircuit == .nuriootpa {
                    // Both traced tyre rows at the beam are over 10 m out.
                    XCTAssertGreaterThan(abs(dot(board.point-t.road[0].point,left(t.road[0].forward))),11,name)
                }
                let lamps = try XCTUnwrap(course.startPanels.last)
                for i in 0..<4 {
                    var driver = Drive(course.lap)
                    let grid = t.gridBox(i)
                    driver.gridLane(grid.lane,station:grid.station)
                    var scene = Scene(course:course,pose:driver.pose,camera:.driver,guide:false,compare:false,motion:driver.motion)
                    scene.startLights = SprintRace.lampCount
                    XCTAssertTrue(scene.staticMeshes.contains { $0 === lamps })
                    let planes = RenderVisibility.cameraPlanes(scene.frame(16/9))
                    let visible = lamps.vertices.allSatisfy { vertex in
                        let p = vertex.position
                        return planes.allSatisfy { dot(Q(p.x,p.y,p.z,1),$0) > 0 }
                    }
                    XCTAssertTrue(visible,"\(name) grid box \(i)")
                    scene.startLights = 0
                    XCTAssertFalse(scene.staticMeshes.contains { $0 === lamps })
                }
            }
        }
        XCTAssertNil(GridBoard(Lap(Circuit(world:.portElliot),.four)))
    }

    func testMarshalBoardsAndGantryFollowRelease() throws {
        let s = Session(learn:true)
        let course = s.course
        var race = SprintRace(course.lap,withRivals:false)
        XCTAssertEqual(course.startPanels.count,SprintRace.lampCount)
        for count in 1...SprintRace.lampCount {
            s.raceEvent = race
            var scene = s.drivingScene
            scene.running = true
            XCTAssertEqual(scene.startLights,count)
            let lit = scene.staticMeshes.filter { m in course.startPanels.contains { $0 === m } }
            XCTAssertEqual(lit.count,1)
            XCTAssertTrue(lit.first === course.startPanels[count-1])
            XCTAssertTrue(scene.staticMeshes.contains { $0 === course.pausedLights })
            XCTAssertEqual(race.greenTime(1),0)
        }
        s.raceEvent = race
        var scene = s.drivingScene
        scene.running = true
        XCTAssertEqual(scene.startLights,0)
        XCTAssertFalse(scene.staticMeshes.contains { m in course.startPanels.contains { $0 === m } })
        XCTAssertTrue(scene.staticMeshes.contains { $0 === course.runningLights })
    }
}
