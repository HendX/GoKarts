import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class DynamicsTests: XCTestCase {
    func testRearBrakingPitchAndTransientSlip() {
        let lap = Lap(Circuit(.outdoor),.electric)
        var base = Drive(lap,start:lap.pose(at:0),speed:13)
        base.advance(0.25,Controls(brake:0.7),digital:false)
        XCTAssertEqual(base.frontTyres.longitudinal,0)
        XCTAssertLessThan(base.rearTyres.longitudinal,-2)
        XCTAssertGreaterThan(base.frontTyres.load,0.48)
        XCTAssertEqual(base.frontTyres.load+base.rearTyres.load,1,accuracy:0.001)
        var left = base, right = base
        var peakSlip: Float = 0
        for i in 0..<30 {
            left.advance(1/120,Controls(steering:-0.18),digital:false)
            right.advance(1/120,Controls(steering:0.18),digital:false)
            peakSlip = max(peakSlip,abs(left.sideslip))
            if i == 0 {
                XCTAssertGreaterThan(left.frontTyres.slip,abs(left.rearTyres.slip))
                XCTAssertLessThan(left.yawRate,0.12)
            }
        }
        XCTAssertGreaterThan(left.yawRate,0.2)
        XCTAssertEqual(left.yawRate,-right.yawRate,accuracy:0.001)
        XCTAssertGreaterThan(peakSlip,0.001)
        XCTAssertLessThan(left.pose.speed,base.pose.speed)
        XCTAssertGreaterThan(left.rearTyres.usage,0.1)
        XCTAssertEqual(left.rearTyres.usage,right.rearTyres.usage,accuracy:0.001)
    }

    func testIndependentAxleLocksAndGripEllipse() {
        var c = FormulaSetup()
        c.absOn = false
        c.bias = 70
        var r = FormulaRun(FormulaPlan(c))
        for _ in 0..<30 { r.step(Controls(brake:1),keyboard:false) }
        XCTAssertTrue(r.drive.frontTyres.locked)
        XCTAssertFalse(r.drive.rearTyres.locked)
        XCTAssertGreaterThan(r.result.lockTime,0)
        let tyre = TyreState(slip:0.12,load:0.45,stiffness:20,limit:8,request:-10,capacity:10,canLock:false)
        let x = tyre.longitudinal/10, y = tyre.lateral/8
        XCTAssertEqual(x*x+y*y,1,accuracy:0.001)
        XCTAssertGreaterThan(y,0)
        XCTAssertGreaterThan(x,-1)
    }

    func testSetupRangesRoundTripAndPresetIsolation() throws {
        var a = FormulaSetup()
        XCTAssertEqual(Adjustment.allCases.count,21)
        for key in Adjustment.allCases {
            let spec = key.spec
            a[key] = spec.range.upperBound+2
            XCTAssertEqual(a[key],spec.range.upperBound)
            a[key] = spec.range.lowerBound-1
            XCTAssertEqual(a[key],spec.range.lowerBound)
            a[key] = spec.initial
        }
        XCTAssertEqual(a,FormulaSetup())
        a[.frontWing] = 41
        a[.rearRight] = 219
        let domain = "ApexTests-"+UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName:domain))
        defer { storage.removePersistentDomain(forName:domain) }
        let lab = FormulaLab(store:storage)
        var b = a
        b[.bias] = 60
        b[.onPower] = 95
        lab.applyCar(b,spare:a,slotB:true)
        let saved = FormulaLab(store:storage)
        XCTAssertEqual(saved.setup,b)
        XCTAssertTrue(saved.slotB)
        XCTAssertEqual(saved.spare,a)
        b.entry = 220
        b.charge = 13
        b.copyCar(from:a)
        XCTAssertEqual(b.entry,220)
        XCTAssertEqual(b.charge,13)
        XCTAssertEqual(b[.onPower],a[.onPower])
        XCTAssertEqual(b.bias,a.bias)
    }

    func testDefaultFormulaTurnsInUnderPowerWithStickAndWheel() throws {
        let lap = Lap(Circuit(grandPrix:.adelaide),.formula)
        let road = lap.track.section(40)
        var start = lap.pose(at:40)
        start.point = road.point; start.forward = road.forward
        func heading(_ setup: FormulaSetup, stick: Bool) -> Float {
            var drive = Drive(lap,start:start,speed:40)
            drive.formula = FormulaSystem(setup,lap.track.corners[0],tyreTemperature:89)
            drive.thumbstickSteering = stick; drive.directWheel = !stick
            let axis: Float = stick ? 0.78 : 0.084
            for _ in 0..<66 { drive.advance(1/120,Controls(steering:axis,gas:1),digital:false) }
            XCTAssertFalse(drive.touchedWall)
            return acos(clamp(dot(start.forward,drive.pose.forward),-1,1))*180 / .pi
        }
        let stock = FormulaSetup()
        var old = stock
        old[.frontWing] = 25; old[.frontBar] = 10; old[.frontToe] = 5
        old[.onPower] = 70; old[.offPower] = 35
        XCTAssertGreaterThan(heading(stock,stick:true),4.1)
        XCTAssertGreaterThan(heading(stock,stick:false),heading(old,stick:false)*1.03)

        var saved = try XCTUnwrap(JSONSerialization.jsonObject(with:JSONEncoder().encode(stock)) as? [String:Any])
        saved.removeValue(forKey:"presetRevision")
        XCTAssertEqual(try FormulaSetup.savedGarageSetup(from:JSONSerialization.data(withJSONObject:saved)),stock)
        saved["clicks"] = ["rearWing":32]
        let custom = try FormulaSetup.savedGarageSetup(from:JSONSerialization.data(withJSONObject:saved))
        XCTAssertEqual(custom[.frontWing],25)
        XCTAssertEqual(custom[.onPower],70)
        XCTAssertEqual(custom[.rearWing],32)
    }

    func testEachSettingChangesVehicleResponse() {
        // Compare the same timed steering, brake and throttle sequence, with
        // the same starting speed. No use of a setup-dependent demo line.
        func measure(_ key: Adjustment,_ value: Int) -> [Float] {
            var spec = FormulaSetup()
            spec[key] = value
            var run = FormulaRun(FormulaPlan(spec))
            var samples = [Float]()
            for step in 0..<160 {
                let input = Controls(steering:step > 35 ? -0.03 : 0,
                                     gas:step < 20 || step > 80 ? 1 : 0,
                                     brake:step >= 20 && step <= 80 ? 0.78 : 0)
                run.step(input,keyboard:false)
                let d = run.drive
                samples += [d.pose.speed,d.yawRate,d.sideslip,d.frontTyres.lateral,
                            d.rearTyres.lateral,d.frontTyres.longitudinal,d.rearTyres.longitudinal]
            }
            XCTAssertTrue(samples.allSatisfy { $0.isFinite })
            return samples
        }
        for key in Adjustment.allCases {
            let a = measure(key,key.spec.range.lowerBound)
            let b = measure(key,key.spec.range.upperBound)
            XCTAssertGreaterThan(zip(a,b).map { abs($0-$1) }.max() ?? 0,0.0001,key.rawValue)
        }
    }

    func testAeroFuelAndBrakeTradeoffs() {
        func approach(_ wing: Int, fuel: Int = 10) -> FormulaRun {
            var config = FormulaSetup()
            config[.frontWing] = wing
            config[.rearWing] = wing
            config[.fuel] = fuel
            var r = FormulaRun(FormulaPlan(config))
            for _ in 0..<180 { r.step(Controls(gas:1),keyboard:false) }
            return r
        }
        let high = approach(50), low = approach(0)
        XCTAssertLessThan(high.drive.pose.speed,low.drive.pose.speed)
        XCTAssertGreaterThan(high.plan.brake,low.plan.brake)
        XCTAssertLessThan(approach(25,fuel:110).drive.pose.speed,approach(25).drive.pose.speed)
        var config = FormulaSetup()
        config[.pressure] = 80
        XCTAssertLessThan(FormulaPlan(config).brake,FormulaPlan(FormulaSetup()).brake)
    }
}

extension DynamicsTests {
    func testReferenceRunsAtEveryIndividualSetupLimit() {
        for year in [2025,2026] {
            for shape in FormulaSection.allCases {
                for key in Adjustment.allCases {
                    for value in [key.spec.range.lowerBound,key.spec.range.upperBound] {
                        var c = FormulaSetup()
                        c.year = year
                        c.shape = shape
                        c[key] = value
                        let run = FormulaPlan(c).replay(.reference)
                        XCTAssertTrue(run.result.clean,"\(year) \(shape) \(key) \(value)")
                    }
                }
            }
        }
    }

    func testKartBenchmarkCanClearEveryBend() {
        for venue in Venue.allCases {
            let circuit = Circuit(venue)
            for vehicle in [Vehicle.four,.electric,.two] {
                let lap = Lap(circuit,vehicle)
                for turn in circuit.corners {
                    let run = CornerRun(lap,turn,mode:.manual)
                    XCTAssertTrue(run.benchmarkClean,"\(venue) \(vehicle) \(turn.code)")
                }
            }
        }
    }
}

extension DynamicsTests {
    func testSuzukaTwoStrokePadCanTrailOffTheBrakeAtTurnSix() {
        let track = Circuit(world:.suzuka), lap = Lap(track,.two)
        let turn = track.corners[5], entry = track.section(turn.start)
        var p = lap.pose(at:turn.start)
        p.point = entry.point
        p.forward = entry.forward
        for hz: Float in [60,120] {
            var drive = Drive(lap,start:p,speed:23)
            drive.thumbstickSteering = true
            var peak: Float = 0, cornering: Float = 0, onTrack: Float = 0
            for frame in 0..<Int(hz*1.4) {
                let t = Float(frame)/hz
                let brake = clamp(2-t*2.4)
                let stick = -turn.sign*clamp(t*120/28)
                drive.advance(1/hz,Controls(steering:stick,brake:brake),digital:false)
                if drive.verge>0.01 || drive.contact>0.01 { break }
                peak = max(peak,abs(drive.sideslip))
                cornering = max(cornering,abs(drive.motion.lateral))
                onTrack = t
            }
            XCTAssertGreaterThan(onTrack,0.95)
            XCTAssertLessThan(peak,0.14)
            XCTAssertGreaterThan(cornering,8)
            XCTAssertLessThan(drive.pose.speed,20)
        }
    }

    func testKartRearAxleCanLockUnderSustainedDemandAndRollAgainAfterRelease() {
        var track = Circuit(world:.suzuka)
        track.conditions = TrackConditions(.wet,tyres:.slick)
        let lap = Lap(track,.two)
        var d = Drive(lap,start:lap.pose(at:0),speed:25)
        d.thumbstickSteering = true
        d.advance(1/60,Controls(brake:1),digital:false)
        XCTAssertFalse(d.rearTyres.locked)
        var locked = false
        for _ in 0..<120 {
            d.advance(1/120,Controls(brake:1),digital:false)
            locked = locked || d.rearTyres.locked
        }
        XCTAssertTrue(locked)
        d.advance(0.45,.init(),digital:false)
        XCTAssertFalse(d.rearTyres.locked)
        XCTAssertFalse(d.frontTyres.locked)
    }
}
