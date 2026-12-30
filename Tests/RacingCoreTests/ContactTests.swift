import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class ContactTests: XCTestCase {
    func testSprintExitAtOriginalTargetsWithoutPedalIntervention() {
        for t in [Circuit(kartLayout:.monartoA), Circuit(world:.nuriootpa)] {
            for preview in [false,true] {
                let label = "\(t.venue) preview=\(preview)"
                var peak: Float = 0
                let laps = P1Benchmark(Lap(t,.two)).drivenLaps(fourContact:true,previewPilot:preview) {
                    peak = max(peak,abs($0.sideslip))
                }
                XCTAssertEqual(laps.count,3,label)
                XCTAssertTrue(laps.allSatisfy { $0.clean && $0.stayedOnRoad },label)
                XCTAssertLessThan(peak,0.25,label)
            }
        }
    }

    func testMelbourneRentalGuidesInBothDirections() {
        let venue = Circuit(.auscarts)
        for track in [venue,venue.reversed()] {
            for kart in [Vehicle.four,.electric] {
                let pilot = P1Benchmark(Lap(track,kart))
                for model in [false,true] {
                    for preview in [false,true] {
                        let label = "\(kart) reversed=\(track.isReversed) patches=\(model) preview=\(preview)"
                        var slip: Float = 0
                        let laps = pilot.drivenLaps(fourContact:model,previewPilot:preview) {
                            slip = max(slip,abs($0.sideslip))
                        }
                        XCTAssertEqual(laps.count,3,label)
                        XCTAssertTrue(laps.allSatisfy { $0.clean && $0.stayedOnRoad },label)
                        XCTAssertLessThan(slip,0.25,label)
                    }
                }
            }
        }
    }

    func testIndoorTransferAtUnmodifiedDriverTargets() {
        for venue in [Venue.indoor, .auscarts, .edmonton] {
            let pilot = P1Benchmark(Lap(Circuit(venue),.electric))
            for preview in [false,true] {
                let label = "\(venue) preview=\(preview)"
                var slide: Float = 0
                let runs = pilot.drivenLaps(fourContact:true,previewPilot:preview) { drive in
                    slide = max(slide,abs(drive.sideslip))
                }
                XCTAssertEqual(runs.count,3,label)
                XCTAssertTrue(runs.allSatisfy { $0.clean },label)
                // Even a lap without a wall hit used to include a 37° snap.
                XCTAssertLessThan(slide,0.25,label)
            }
        }
    }

    func testElectricCombinedSlipRemainsDissipativeAndMonotone() {
        for load: Float in [0,0.03,0.14,0.28,0.5,0.7] {
            for cross: Float in [-12,-2,0,0.2,3,11] {
                var p = KartContacts.Patch()
                p.prepare(load:load,reference:0.28,lateral:11,traction:12,grip:1,
                          steer:0,vx:8,vy:cross,camber:0,rate:34*1.03,dt:1/120,compliantRear:true)
                var previous: Float = -.infinity
                for i in -48...48 {
                    let relative = Float(i)*0.5
                    let f = p.forces(8+relative,slide:0)
                    XCTAssertGreaterThanOrEqual(f.x+0.00001,previous)
                    previous = f.x
                    XCTAssertLessThanOrEqual(f.y*cross-f.x*relative,0.00001)
                    if load > 0 {
                        XCTAssertLessThanOrEqual(hypot(f.x/p.capacity,f.y/p.lateralLimit),1.00001)
                    } else {
                        XCTAssertEqual(abs(f.x)+abs(f.y),0)
                    }
                }
            }
        }
    }

    func testRobinsonParkSprintLineRadiusAndClearance() {
        let t = Circuit(world:.nuriootpa), lap = Lap(t,.two)
        for (i,p) in lap.samples.enumerated() {
            let a = p.point-lap.samples[t.index(i-3)].point
            let b = lap.samples[t.index(i+3)].point-p.point
            let k = abs(2*dot(left(normalize(a)),normalize(b))/length(a+b))
            XCTAssertLessThan(k,1/6)
            let span = distance(p.point,t.road[i].point)+Vehicle.two.clearance
            XCTAssertLessThanOrEqual(span,t.width(at:t.station(i))/2-0.119)
        }
        for contacts in [false,true] {
            for preview in [false,true] {
                let r = P1Benchmark(lap).drivenLaps(fourContact:contacts,previewPilot:preview)
                XCTAssertEqual(r.count,3)
                XCTAssertTrue(r.allSatisfy { $0.clean && $0.stayedOnRoad })
            }
        }
    }

    func testReadoutUsesSolvedHubSpeedsAndNoFabricatedStandardValues() throws {
        let lap = Lap(.provingGround(narrow:false),.electric)
        for enabled in [false,true] {
            var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:10,fourContact:enabled)
            d.advance(0.35,Controls(steering:-0.15,gas:0.3),digital:false)
            if !enabled {
                XCTAssertNil(d.kartReadout)
                XCTAssertEqual(DriveDiagnostics.contactLine(d),"")
                continue
            }
            let w = try XCTUnwrap(d.kartReadout)
            XCTAssertLessThan(w.frontLeft,w.frontRight)
            XCTAssertGreaterThan(w.aligning,0)
            XCTAssertTrue(DriveDiagnostics.contactLine(d).contains("FL/FR/axle"))
            for i in 0...1 {
                let road = w.rearRoad[i]
                XCTAssertEqual(w.rearTread,road+w.rearRatio[i]*max(2,abs(road)),accuracy:0.00001)
                XCTAssertEqual(w.rearLoad[i],d.tyreContacts[2+i].normal,accuracy:0.001)
            }
        }
    }

    func testNoSteeringMomentWithoutGripAtWalkingSpeed() {
        let coast = Powertrain(lateral:10,drive:0,brake:0,drag:0,brakeLimit:8,driveLimit:9)
        for initial: Float in [0,0.2,-0.2] {
            var body = Chassis()
            body.yaw = initial
            for _ in 0..<60 {
                let motion = body.solveKart(.electric,mass:247,speed:1,beta:0,delta:0.35,power:coast,dt:1/120,lean:0,
                    frontGrip:.zero,rearGrip:.zero,frontKerb:.zero,rearKerb:.zero,frontLoss:.zero,rearLoss:.zero)
                XCTAssertEqual(body.yaw,initial)
                XCTAssertEqual(motion.course,0)
                XCTAssertEqual(motion.speed,1)
            }
        }
    }

    func testBumperFrictionBoundsAndEnergy() {
        let inertia = Vehicle.electric.yawInertiaPerMass
        for arm: Float in [-0.85,-0.1,0,0.7] {
            for vx: Float in [-3,0,1,6] {
                for vy: Float in [-12,0,0.1,8] {
                    for spin: Float in [-2,0,3] {
                        let reach: Float = 0.95
                        let closing = vx+spin*arm
                        let j = KartContacts.wallReaction(closing:closing,slip:vy+spin*reach,
                                                          arm:arm,tangentArm:reach,inertia:inertia)
                        XCTAssertGreaterThanOrEqual(j.normal,0)
                        XCTAssertLessThanOrEqual(abs(j.friction),0.25*j.normal)
                        let w = spin-(arm*j.normal+reach*j.friction)/inertia
                        let x = vx-j.normal, y = vy-j.friction
                        XCTAssertEqual(x+w*arm,min(0,closing),accuracy:0.00001)
                        XCTAssertLessThanOrEqual(x*x+y*y+inertia*w*w,vx*vx+vy*vy+inertia*spin*spin+0.00001)
                    }
                }
            }
        }
    }

    func testBrakingToRestBeforeSelectingReverse() {
        let lap = Lap(.provingGround(narrow:false),.electric)
        var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:7)
        d.directPedals = true
        for _ in 0..<340 { d.advance(1/120,Controls(steering:0.09,brake:1),digital:false) }
        XCTAssertEqual(d.pose.speed,0)
        XCTAssertEqual(d.yawRate,0,accuracy:0.001)
        XCTAssertFalse(d.inReverse)
        XCTAssertFalse(d.pose.reverseGear)
        d.advance(1/120,Controls(),digital:false)
        for _ in 0..<30 { d.advance(1/120,Controls(brake:1),digital:false) }
        XCTAssertTrue(d.inReverse)
        XCTAssertTrue(d.pose.reverseGear)
        XCTAssertLessThan(dot(d.velocity,d.pose.forward),0)
    }

    func testCadenceAndFractionalTicks() {
        let lap = Lap(.provingGround(narrow:false),.electric)
        for model in [false,true] {
            func simulate(_ hz: Int) -> Drive {
                var d = Drive(lap)
                if model { d.useExperimentalContacts() }
                for _ in 0..<(3*hz) { d.advance(1/Float(hz),Controls(steering:0.09,gas:1),digital:false) }
                return d
            }
            let reference = simulate(120)
            for hz in [30,60,90,144,165,240] {
                let actual = simulate(hz)
                XCTAssertEqual(actual.pose.point,reference.pose.point)
                XCTAssertEqual(actual.velocity,reference.velocity)
                XCTAssertEqual(actual.yawRate,reference.yawRate)
            }
        }
    }

    func testContactLoadsAndCommonAxle() {
        for vehicle in [Vehicle.electric,.rt8,.four,.two] {
            let lap = Lap(.provingGround(narrow:false),vehicle)
            var d = Drive(lab:lap,station:0,offset:0,heading:0,speed:10)
            for _ in 0..<90 {
                d.advance(1/120,Controls(steering:-0.14,gas:0.2),digital:false)
                let tyre = d.tyreContacts
                XCTAssertEqual(tyre.reduce(Float(0)) { $0+$1.normal },d.loadedMass*9.81,accuracy:0.01)
                XCTAssertTrue(tyre.allSatisfy { !$0.inferred && $0.normal >= 0 && (0...1).contains($0.usage) })
                let axle = d.kartState
                XCTAssertEqual(d.motion.rightFrontShare(vehicle),tyre[1].normal/(tyre[0].normal+tyre[1].normal),accuracy:0.00001)
                XCTAssertEqual(d.motion.rightRearShare(vehicle,.neutral),tyre[3].normal/(tyre[2].normal+tyre[3].normal),accuracy:0.00001)
                for patch in [axle.rl,axle.rr] {
                    let surface = patch.roadSpeed + patch.ratio*max(2,abs(patch.roadSpeed))
                    XCTAssertEqual(surface,axle.tread!,accuracy:0.00001)
                }
            }
            let w = d.tyreContacts
            XCTAssertGreaterThan(w[0].steer,w[1].steer)
            XCTAssertLessThan(w[2].normal,w[3].normal)
            XCTAssertGreaterThan(w[2].ratio!,w[3].ratio!)
            XCTAssertGreaterThan(d.yawRate,0)
        }
    }

    func testZeroLoadAndBrakingRecovery() {
        var patch = KartContacts.Patch()
        patch.prepare(load:0,reference:0.3,lateral:12,traction:12,grip:1,steer:0,vx:12,vy:5,camber:0,rate:24,dt:1/120)
        patch.commit(tread:0,slide:1)
        XCTAssertEqual(patch.tyre.longitudinal,0)
        XCTAssertEqual(patch.tyre.lateral,0)
        XCTAssertEqual(patch.tyre.scrub,0)
        var d = Drive(lab:Lap(.provingGround(narrow:false),.electric),station:0,offset:0,heading:0,speed:16)
        var maxSlip: Float = 0
        for _ in 0..<140 {
            d.advance(1/120,Controls(brake:1),digital:false)
            maxSlip = max(maxSlip,d.brakingSkid)
            XCTAssertGreaterThanOrEqual(d.kartState.tread!,0)
        }
        XCTAssertGreaterThan(maxSlip,0.5)
        d.advance(0.5,Controls(),digital:false)
        XCTAssertGreaterThan(d.kartState.tread!,0)
        XCTAssertLessThan(abs(d.kartState.rl.ratio),0.03)
    }

    func testOriginalDriverCanCompleteP1OnExperimentalModel() {
        let runs = P1Benchmark().drivenLaps(fourContact:true)
        XCTAssertEqual(runs.count,3)
        XCTAssertTrue(runs.allSatisfy { $0.clean })
        XCTAssertTrue(runs.dropFirst().allSatisfy { $0.time < 30 })
    }

    func testPreviewDriverCanCompleteP1OnExperimentalModel() {
        let runs = P1Benchmark().drivenLaps(fourContact:true,previewPilot:true)
        XCTAssertEqual(runs.count,3)
        XCTAssertTrue(runs.allSatisfy { $0.clean && $0.time < 32 })
    }
}
