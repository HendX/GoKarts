import Optics
import XCTest
import Metal
import RacingCore
import simd
@testable import Apex

final class RenderTests: XCTestCase {
    func testKartSleevesClearLegsThroughSteeringAndPedalTravel() {
        func distanceToSegment(_ p: P, _ start: P, _ end: P) -> Float {
            let v = end-start
            return distance(p, start + v*clamp(dot(p-start,v)/length_squared(v)))
        }
        // Include the RT8 seat limits, load transfer under braking and both
        // directions of torso lean. The other karts share the centre seat.
        var minimum: Float = .infinity
        for seat: Float in [-0.06,0,0.06] {
            let vehicle: Vehicle = seat == 0 ? .electric : .rt8
            for lean: Float in [-1,0,1] {
                for braking: Float in [-6,0,10] {
                    var m = Motion()
                    m.lateral = lean*10
                    m.torsoShift = lean
                    m.braking = braking
                    for step in -12...12 {
                        let rider = Driver(m,vehicle,.neutral,seatOffset:seat,steering:Float(step)/12)
                        let wheel = KartSteeringPose(angle:vehicle.handwheelAngle(input:Float(step)/12))
                        for side: Float in [-1,1] {
                            let arm = rider.kartArm(side,wheel:wheel)
                            let (shoulder,elbow,wrist) = (arm.shoulder,arm.elbow,arm.wrist)
                            XCTAssertEqual(distance(shoulder,elbow),0.277,accuracy:0.0001)
                            XCTAssertEqual(distance(elbow,wrist),0.262,accuracy:0.0001)
                            for pressure: Float in [0,0.5,1] {
                                let ankle = KartPedalPose(side:side,pressure:pressure).ankle
                                let (hip,knee) = rider.kartLeg(side,ankle:ankle)
                                // Sample both sleeve centrelines against the padded trouser legs.
                                for i in -12...12 {
                                    let end = i < 0 ? shoulder : wrist
                                    let p = elbow + (end-elbow)*(Float(abs(i))/12)
                                    let d = min(distanceToSegment(p,hip,knee),distanceToSegment(p,knee,ankle))
                                    minimum = min(minimum,d)
                                }
                            }
                        }
                    }
                }
            }
        }
        // 8 cm knee pad plus 6.5 cm at the widest elbow fold.
        XCTAssertGreaterThan(minimum,0.145)
    }

    func testStaticBatchesAndReflectedCamera() {
        let c = Course(track:Circuit(world:.nuriootpa),.two,versus:.two,previewOnly:true)
        let s = Scene(course:c,pose:c.lap.pose(at:0),camera:.driver,guide:false,compare:false,motion:Motion())
        var f = s.frame(1.6)
        f.eye = Q(0,0,0,1)
        f.ahead = Q(0,1,0,0)
        f.right = Q(1,0,0,1.6)
        f.above = Q(0,0,1,0)
        let mesh = Mesh()
        for y: Float in [-2,2] {
            for _ in 0..<384 { mesh.tri(P(-1,y,0),P(1,y,0),P(0,y,1),white) }
        }
        let index = RenderVisibility(mesh)
        XCTAssertEqual(index.visible(RenderVisibility.cameraPlanes(f)),[1152..<2304])
        XCTAssertEqual(index.visible(RenderVisibility.cameraPlanes(f,mirror:Q(0,1,0,0))),[0..<1152])
        XCTAssertEqual(index.visible([]),[0..<2304])
    }

    func testDrivingTimingsCoverOnlyCurrentConfiguration() {
        let stats = RenderTelemetry()
        for i in 1...125 { stats.record(Double(i)*0.001,mode:"Ultra") }
        XCTAssertTrue(stats.report.contains("120 frames"))
        XCTAssertTrue(stats.report.contains("119.00 ms"))
        stats.record(0.007,mode:"Balanced")
        XCTAssertTrue(stats.report.contains("7.00 ms"))
        XCTAssertFalse(stats.report.contains("Ultra"))
    }

    func testGPUVertexLayoutAndSky() {
        XCTAssertEqual(MemoryLayout<Vertex>.stride,48)
        XCTAssertEqual(MemoryLayout<Frame>.stride,41*16)
        XCTAssertEqual(MemoryLayout<TrackShadow>.stride,48)
        XCTAssertEqual(MemoryLayout<TrackParticles.Sprite>.stride,32)
        XCTAssertEqual(MemoryLayout<RubberTrails.Segment>.stride,64)
        XCTAssertEqual(SkyProbe.pixels.count,(512*256*4)/3)
        XCTAssertTrue(SkyProbe.pixels.allSatisfy { unpackHalf($0.x).isFinite && unpackHalf($0.y).isFinite && unpackHalf($0.z).isFinite && unpackHalf($0.w).isFinite })
    }

    func testSkidTrailsFollowOnlyLoadedWheelAndStopOffRoad() {
        let c = Course(track:Circuit(kartLayout:.monartoA),.two,versus:.two,previewOnly:true)
        var trail = RubberTrails()
        func step(_ t: Float, _ station: Float, dirt: V = .zero) {
            let s = Scene(course:c,pose:c.lap.pose(at:station),camera:.chase,guide:false,
                          compare:false,motion:Motion(),running:true,weatherTime:t,
                          emission:WheelEmission(front:.zero,rear:V(0,1),dirt:dirt))
            trail.update(s,frame:s.frame(1.6))
        }
        step(0,0)
        step(0.02,0.4)
        step(0.04,0.8)
        XCTAssertEqual(trail.strips.count,1)
        step(0.06,1.2,dirt:.one)
        step(0.08,1.6)
        XCTAssertEqual(trail.strips.count,1)
        step(0.10,40)
        XCTAssertEqual(trail.strips.count,1)
        step(0,0)
        XCTAssertTrue(trail.strips.isEmpty)
    }

    func testKerbsRiseAbovePaintAndMeetRoadEdge() {
        let track = Circuit(kartLayout:.monartoA)
        let mesh = Mesh()
        mesh.ripple(track,3,1,white)
        let h = mesh.vertices.map { $0.position.z }
        XCTAssertGreaterThan(Set(h).count,5)
        XCTAssertGreaterThan(h.max()!,0.04)
        XCTAssertLessThan(h.min()!,0)
        let p = mesh.vertices[0].position
        XCTAssertEqual(distance(V(p.x,p.y),track.road[3].point),track.width(at:track.station(3))/2,accuracy:0.001)
    }

    func testSprayDependsOnWaterSpeedAndSimulationClock() {
        let c = Course(track:Circuit(world:.nuriootpa),.two,versus:.two,previewOnly:true)
        var s = Scene(course:c,pose:c.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion(),running:true)
        var field = TrackParticles()
        XCTAssertTrue(field.update(s,frame:s.frame(1.6)).isEmpty)
        s.weatherTime = 0.05
        XCTAssertTrue(field.update(s,frame:s.frame(1.6)).isEmpty)
        s.previewConditions = .init(.wet)
        s.weatherTime = 0.10
        let mist = field.update(s,frame:s.frame(1.6))
        XCTAssertFalse(mist.isEmpty)
        s.running = false
        XCTAssertEqual(mist.count,field.update(s,frame:s.frame(1.6)).count)
        s.weatherTime = 0
        XCTAssertTrue(field.update(s,frame:s.frame(1.6)).isEmpty)
        var stopped = s.pose
        stopped.speed = 0
        s = Scene(course:c,pose:stopped,camera:.chase,guide:false,compare:false,motion:Motion(),
                  running:true,previewConditions:.init(.wet),weatherTime:0.07)
        XCTAssertTrue(field.update(s,frame:s.frame(1.6)).isEmpty)
    }

    func testBrakeLightingTracksVisibleIndoorKartsOnly() {
        let hall = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        var p = hall.lap.pose(at:12)
        p.input.brake = 0
        var view = Scene(course:hall,pose:p,camera:.chase,guide:false,compare:false,motion:Motion())
        XCTAssertEqual(view.frame(1.6).brakes.1.w,0)
        view.pose.input.brake = 1
        let f = view.frame(1.6)
        XCTAssertEqual(f.brakes.1.w,1)
        XCTAssertEqual(f.brakes.0.w,0)
        XCTAssertEqual(f.brakes.3.w,0)
        XCTAssertEqual(distance(V(f.brakes.0.x,f.brakes.0.y),p.point),0.821,accuracy:0.001)
        view.lookingBack = true
        XCTAssertEqual(view.frame(1.6).brakes.1.w,0)
        let outside = Course(track:Circuit(kartLayout:.monartoA),.two,versus:.two,previewOnly:true)
        var outdoor = Scene(course:outside,pose:outside.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
        outdoor.pose.input.brake = 1
        XCTAssertEqual(outdoor.frame(1.6).brakes.1.w,0)
    }

    func testMetalDrawsAcrossQualityAndCameraChanges() throws {
        guard let gpu = MTLCreateSystemDefaultDevice() else { throw XCTSkip("Metal device unavailable") }
        let renderer = try MetalRenderer(gpu)
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:320,height:180,mipmapped:false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        let target = try XCTUnwrap(gpu.makeTexture(descriptor:spec))
        let c = Course(track:Circuit(kartLayout:.monartoA),.two,versus:.two,previewOnly:true)
        let hall = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        for quality in RenderQuality.allCases {
            let cockpit = Scene(course:hall,pose:hall.lap.pose(at:12),camera:.driver,guide:false,compare:false,motion:Motion())
            XCTAssertTrue(renderer.render(cockpit,to:target,quality:quality,measure:{ _,_ in }))
            var indoor = Scene(course:hall,pose:hall.lap.pose(at:12),camera:.chase,guide:false,compare:false,motion:Motion())
            indoor.pose.input.brake = 1
            XCTAssertTrue(renderer.render(indoor,to:target,quality:quality,measure:{ _,_ in }))
            for camera in [Camera.driver,.driver,.chase,.map] {
                var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:camera,guide:false,compare:false,motion:Motion())
                scene.previewConditions = .init(.wet)
                XCTAssertTrue(renderer.render(scene,to:target,quality:quality,measure:{ _,_ in }))
                var pixels = [UInt32](repeating:0,count:320*180)
                pixels.withUnsafeMutableBytes { target.getBytes($0.baseAddress!,bytesPerRow:1280,from:MTLRegionMake2D(0,0,320,180),mipmapLevel:0) }
                XCTAssertGreaterThan(Set(pixels).count,100)
            }
        }
    }
}

extension RenderTests {
    func testVertexReuseMatchesIndependentKartsOnBankedTrack() {
        let course = Course(track:Circuit(world:.nuriootpa),.two,versus:.two,previewOnly:true)
        let race = SprintRace(course.lap)
        let staging = Mesh()
        for camera in [Camera.driver,.chase,.driver] {
            var scene = Scene(course:course,pose:course.lap.pose(at:2),camera:camera,guide:false,
                              compare:false,motion:Motion())
            let expected = scene.vehicle()
            for car in race.entrants {
                let m = car.motion ?? course.lap.motion(at:car.pose.station)
                let other = Mesh()
                other.buildVehicle(car.pose,.two,.chase,m,.neutral,Driver(m,.two,.neutral),
                                   livery:rgb(car.paint),raceNumber:car.number,shells:course.kartShells)
                other.followSlope(course.lap.track,at:car.pose.point,station:car.pose.station)
                expected.vertices.append(contentsOf:other.vertices)
            }
            scene.racers = race.entrants
            let result = scene.vehicle(into:staging)
            XCTAssertTrue(result === staging)
            XCTAssertEqual(result.vertices.count,expected.vertices.count)
            let identical = expected.vertices.withUnsafeBytes { a in
                result.vertices.withUnsafeBytes { b in a.elementsEqual(b) }
            }
            XCTAssertTrue(identical)
        }
    }
}
