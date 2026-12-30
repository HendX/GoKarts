import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class SouthAustralianKartTests: XCTestCase {
    func testControlSupportsClearTheLaneAndPitStraightFence() throws {
        for route in KartLayout.allCases where route.venue == .monarto {
            for reverse in [false,true] {
                let t = Circuit(kartLayout:route,anticlockwise:reverse)
                let frame = try XCTUnwrap(t.siteFrame)
                let mesh = Mesh()
                MonartoControl.build(mesh,in:frame)
                let pit = route.pitRoad.map(frame.point)
                let low = Set(mesh.vertices.compactMap { vertex -> V? in
                    let p = vertex.position
                    return p.z < 2.2 ? V(p.x,p.y) : nil
                })
                XCTAssertFalse(low.isEmpty)
                var lane: Float = .infinity, wall: Float = .infinity
                for p in low {
                    for (a,b) in zip(pit,pit.dropFirst()) {
                        let u = clamp(dot(p-a,b-a)/length_squared(b-a))
                        lane = min(lane,distance(p,a+(b-a)*u)-route.pitHalfWidth)
                    }
                    // The fence posts are 0.57 m beyond the outside wall.
                    for r in t.road { wall = min(wall,distance(p,r.point)-t.wallOffset-0.61) }
                }
                print("Cabin",route,reverse,lane,wall)
                XCTAssertGreaterThan(lane,0.15)
                XCTAssertGreaterThan(wall,0.15)
            }
        }
    }

    func testEveryRouteClosesAndCompletesAPlayableLap() {
        for layout in KartLayout.allCases {
            for reverse in (layout.venue == .monarto ? [false,true] : [false]) {
                let t = Circuit(kartLayout:layout,anticlockwise:reverse)
                let kart: Vehicle = layout.venue == .theBend ? .rt8 : .two
                let lap = Lap(t,kart)
                XCTAssertEqual(t.length,Float(layout.metres))
                XCTAssertEqual(t.corners.map(\.number),Array(1...t.corners.count))
                XCTAssertLessThan(distance(t.section(0).point,.zero),0.001)
                XCTAssertGreaterThan(dot(t.section(0).forward,V(1,0)),0.999)
                let length = t.road.indices.reduce(Float(0)) { $0+distance(t.road[$1].point,t.road[t.index($1+1)].point) }
                XCTAssertEqual(length,t.length,accuracy:0.15,t.name)
                XCTAssertTrue(Ghost(target:lap,pace:0.93,standing:false).valid(for:lap),t.name)
                for c in t.corners {
                    XCTAssertTrue(CornerRun(lap,c,mode:.manual).benchmarkClean,t.name+" "+c.code)
                }
                var drive = Drive(lap)
                for _ in 0..<Int((t.length/7+10)*60) {
                    let d = lap.pose(at:drive.pose.station+3.6).point-drive.pose.point
                    let curvature = 2*dot(d,left(drive.pose.forward))/max(1,length_squared(d))
                    drive.advance(1/60,Controls(steering:-atan(curvature*kart.wheelbase)/0.46,gas:drive.pose.speed<8 ? 1 : 0),digital:false)
                    if drive.laps>0 { break }
                }
                XCTAssertEqual(drive.laps,1,t.name)
                XCTAssertTrue(drive.lastWasClean,t.name)
            }
        }
    }

    func testMonartoReversesTheSameApexesAndKeepsSeparateRecords() {
        var identities = Set<String>()
        for layout in Venue.monarto.kartLayouts {
            let clockwise = Circuit(kartLayout:layout), anti = Circuit(kartLayout:layout,anticlockwise:true)
            for track in [clockwise,anti] { XCTAssertTrue(identities.insert(track.timingLayout).inserted) }
            for (a,b) in zip(clockwise.corners,anti.corners.reversed()) {
                XCTAssertEqual(a.sign,-b.sign)
                XCTAssertEqual(a.name,b.name)
                XCTAssertEqual(a.start+b.end,clockwise.length,accuracy:0.001)
                for s in [a.start,a.apex,a.end] {
                    let p = clockwise.section(s), q = anti.section(anti.length-s)
                    XCTAssertLessThan(distance(p.point,-q.point),0.001)
                    XCTAssertGreaterThan(dot(p.forward,q.forward),0.999)
                }
            }
        }
    }

    func testLayoutsFollowTheKartThroughLessonsAndDisciplineChanges() {
        let s = Session.onGrid()
        for (layout,count) in [(KartLayout.bendGP,16),(.bendSprint,6),(.bendChallenge,11)] {
            s.chooseKartTrack(.theBend,layout:layout)
            XCTAssertEqual(s.track.corners.count,count)
            XCTAssertEqual(s.vehicle,.rt8)
            XCTAssertEqual(s.track.speedLimit(s.vehicle)*3.6,70,accuracy:0.001)
        }
        s.chooseKartTrack(.monarto,layout:.monartoD,anticlockwise:true)
        s.select(vehicle:.two)
        s.startLesson(.line,turn:s.track.corners.last!)
        XCTAssertEqual(s.study?.turn.number,s.track.corners.count)
        s.setMode(true)
        s.changeDiscipline(formula:true)
        s.changeDiscipline(formula:false)
        XCTAssertEqual(s.track.kartLayout,.monartoD)
        XCTAssertTrue(s.track.anticlockwise)
        XCTAssertEqual(s.vehicle,.two)
    }
}

extension SouthAustralianKartTests {
    func testBundledTerrainDrivesEveryLocalLayoutOffline() throws {
        for site: CircuitTerrainStore.Site in [.monarto,.bend,.adelaide] {
            let grid = try XCTUnwrap(CircuitTerrainStore.bundledGrid(site),"Missing \(site) terrain")
            let layouts: [Circuit]
            switch site {
            case .monarto: layouts = Venue.monarto.kartLayouts.map { Circuit(kartLayout:$0) }
            case .bend: layouts = Venue.theBend.kartLayouts.map { Circuit(kartLayout:$0) }
            case .nuriootpa: layouts = [Circuit(world:.nuriootpa)]
            case .adelaide: layouts = [Circuit(grandPrix:.adelaide),Circuit(grandPrix:.adelaideMoto)]
            }
            for var circuit in layouts {
                circuit.terrain = grid
                let heights = circuit.road.map { circuit.height(at:$0.point) }
                let relief = heights.max()!-heights.min()!
                XCTAssertGreaterThan(relief,0.2,"\(circuit.name) shows a flat lap")
                XCTAssertLessThan(relief,50,"\(circuit.name) has implausible height discontinuities")
                let reverse = circuit.reversed()
                for i in stride(from:0,to:circuit.count,by:13) {
                    XCTAssertEqual(heights[i],reverse.height(at:reverse.section(-circuit.station(i)).point),accuracy:0.02)
                }
            }
        }
    }
}
