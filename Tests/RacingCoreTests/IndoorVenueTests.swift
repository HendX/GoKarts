import RacingCore
import XCTest
import simd
@testable import Apex

final class IndoorVenueTests: XCTestCase {
    func testPrototypeBasisAndCulling() throws {
        XCTAssertEqual(MemoryLayout<HallPose>.stride,32)
        let m = Mesh()
        m.tri(P(1,0,0),P(0,1,0),P(0,0,1),white)
        let batch = HallInstances(m,limit:50,annex:true)
        batch.poses = [
            HallPose(P(-26,-20,2),V(1,0)), HallPose(P(-36,-25,2),V(0,1)),
            HallPose(P(1,100,1),V(0,1))
        ]
        m.instances = batch
        let v = m.expandedHall(P(-26,-18,1)).vertices
        XCTAssertEqual(v.count,6)
        XCTAssertEqual(v[0].position,Q(-26,-21,2,1))
        XCTAssertEqual(v[1].position,Q(-25,-20,2,1))
        XCTAssertEqual(batch.visible([],eye:P(10,1,1)).count,0)
        XCTAssertEqual(batch.visible([Q(1,0,0,30)],eye:nil).count,2)
        XCTAssertEqual(batch.visible([],eye:nil).count,3)
    }

    func testDistanceModelsComplementDetailInEveryPreset() {
        let prototype = Mesh()
        prototype.box(.zero,P(1,1,1),white)
        let main = HallInstances(prototype,limit:20,annex:false)
        let lod = HallInstances(prototype,limit:20,annex:false,distant:true)
        main.poses = (0...40).map { HallPose(P(Float($0),0,0),V(0,1)) }
        lod.poses = main.poses
        for quality in RenderQuality.allCases {
            let near = main.visible([],eye:.zero,detailScale:quality.hallDetail)
            let far = lod.visible([],eye:.zero,detailScale:quality.hallDetail)
            XCTAssertFalse(near.isEmpty)
            XCTAssertFalse(far.isEmpty)
            XCTAssertEqual((near+far).map(\.origin),main.poses.map(\.origin))
        }
        XCTAssertTrue(lod.visible([],eye:nil).isEmpty)
    }

    func testBuildingRepeatabilityAndCameraVisibility() {
        let t = Circuit(.hindmarsh)
        let course = Course(track:t,.electric,versus:.electric,previewOnly:true)
        let other = IndoorVenue(course.lap,mesh:Mesh())
        other.build(t)
        XCTAssertEqual(course.roof.vertices.count,other.mesh.vertices.count)
        for i in stride(from:0,to:course.roof.vertices.count,by:257) {
            XCTAssertEqual(course.roof.vertices[i].position,other.mesh.vertices[i].position)
            XCTAssertEqual(course.roof.vertices[i].color,other.mesh.vertices[i].color)
        }
        XCTAssertEqual(course.hallAssets.map { $0.instances!.poses.count },other.assets.map { $0.instances!.poses.count })
        let s = Scene(course:course,pose:course.lap.pose(at:0),camera:.driver,guide:false,compare:false,motion:Motion())
        let map = Scene(course:course,pose:s.pose,camera:.map,guide:false,compare:false,motion:Motion())
        XCTAssertTrue(s.staticMeshes.contains { $0.instances != nil })
        // Trackside stacks stay in the map when the building lifts off.
        let mapInstances = map.staticMeshes.filter { $0.instances != nil }
        XCTAssertEqual(mapInstances.map(ObjectIdentifier.init),course.floorAssets.map(ObjectIdentifier.init))
        XCTAssertFalse(course.floorAssets.isEmpty)
        XCTAssertFalse(map.staticMeshes.contains { $0 === course.roof })
        XCTAssertTrue(Course(track:Circuit(.outdoor),.four,versus:.four,previewOnly:true).hallAssets.isEmpty)
    }

    func testFloorStaysBelowBanking() throws {
        for route in DeckRoute.allCases {
            let track = Circuit(deckRoute:route)
            let slab = Mesh()
            slab.indoorSlab(Lap(track,.electric))
            let top = try XCTUnwrap(slab.vertices.map { $0.position.z }.max())
            for i in track.road.indices {
                let s = track.station(i)
                for d: Float in [-1,1] {
                    let p = track.road[i].across(d*track.width(at:s)/2)
                    XCTAssertLessThan(top,track.height(at:p,station:s)-0.02,route.rawValue)
                }
            }
        }
    }

    func testRouteClearance() {
        let flat = Venue.allCases.filter { $0.isIndoor && $0.deckRoutes.isEmpty }.map { Circuit($0) }
        let worlds = WorldCircuit.allCases.filter(\.indoor).map { Circuit(world:$0) }
        let decks = DeckRoute.allCases.map { Circuit(deckRoute:$0) }
        for t in flat + worlds + decks {
            for track in [t,t.reversed()] {
                let lap = Lap(track,.electric)
                let building = IndoorVenue(lap,mesh:Mesh())
                building.build(track)
                let id = "\(t.venue) \(String(describing:t.worldCircuit)) \(String(describing:t.deckRoute)) reverse=\(track.isReversed)"
                XCTAssertFalse(building.assets.isEmpty,id)
                // Spatial hash of the driveable centre and pit corridors.
                var cells = [SIMD2<Int>:[P]]()
                func add(_ p: V,_ h: Float) {
                    let key = SIMD2<Int>(Int(floor(p.x/2)),Int(floor(p.y/2)))
                    cells[key,default:[]].append(ground(p,h))
                }
                for i in track.road.indices {
                    let s = track.station(i)
                    let n = Int(track.width(at:s)*0.5-0.65)
                    for dx in -n...n {
                        let p = track.road[i].across(Float(dx))
                        add(p,track.height(at:p,station:s))
                    }
                }
                if let pit = lap.pitLane {
                    for q in pit.path {
                        for dx: Float in [-1,0,1] {
                            let p = q.across(dx*(pit.halfWidth-0.78))
                            add(p,track.height(at:p,station:pit.gridStation(q.point,track:track)))
                        }
                    }
                }
                var hit: P?
                func check(_ p: P) {
                    if p.z<0.12 || hit != nil { return }
                    let x = Int(floor(p.x/2)), y = Int(floor(p.y/2))
                    for dx in -1...1 {
                        for dy in -1...1 {
                            guard let list = cells[SIMD2(x+dx,y+dy)] else { continue }
                            if list.contains(where:{ q in
                                p.z-q.z>0.12 && p.z-q.z<1.4 && length_squared(V(p.x-q.x,p.y-q.y))<0.60*0.60
                            }) { hit = p; return }
                        }
                    }
                }
                for v in building.mesh.vertices {
                    let p = v.position
                    if !p.x.isFinite || !p.y.isFinite || !p.z.isFinite { XCTFail(id); break }
                    check(P(p.x,p.y,p.z))
                }
                for asset in building.assets {
                    for pose in asset.instances!.poses {
                        check(pose.point)
                    }
                }
                XCTAssertNil(hit,id)
            }
        }
    }
}
