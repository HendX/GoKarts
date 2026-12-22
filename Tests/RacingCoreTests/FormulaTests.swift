import XCTest
import simd
import RacingCore
@testable import Apex

final class FormulaTests: XCTestCase {
    func testBoardAndGuideReferToSameTangent() {
        for shape in FormulaSection.allCases {
            for wide in [false,true] {
                var setup = FormulaSetup()
                setup.shape = shape
                setup.wide = wide
                let p = FormulaPlan(setup)
                let entry = p.lap.pose(at:p.turnIn)
                let board = p.lap.pose(at:p.turnIn-100)
                XCTAssertEqual(distance(board.point,entry.point),100,accuracy:0.01)
                let apex = p.lap.pose(at:p.turn.apex)
                let exit = p.lap.pose(at:p.unwind)
                // A tangent circle has the same centre at entry, apex and exit.
                let radius = distance(entry.point,exit.point)/(2*sin(shape.angle/2))
                let center = entry.point+left(board.forward)*shape.sign*radius
                for s in stride(from:p.turnIn,through:p.unwind,by:1) {
                    XCTAssertEqual(distance(p.lap.pose(at:s).point,center),radius,accuracy:0.02,shape.name)
                }
                let mid = p.lap.track.section(p.turn.apex)
                XCTAssertEqual(distance(apex.point,mid.across(setup.spread*shape.sign)),0,accuracy:0.02)
            }
        }
    }

    func testFoundryFullBrakeFrom100BoardStillCallsTurn() throws {
        let lab = FormulaLab(store:nil)
        lab.start()
        while lab.active && lab.run.position < lab.plan.turnIn-100 {
            let gas: Float = lab.run.drive.pose.speed*3.6 < 300 ? 1 : 0
            lab.advance(FormulaRun.dt,input:Controls(gas:gas),keyboard:true)
        }
        XCTAssertEqual(lab.run.drive.pose.kmh,300,accuracy:1)
        let start = lab.run.time
        var turnCue: Float?
        while lab.active && lab.run.position < lab.plan.turnIn {
            lab.advance(FormulaRun.dt,input:Controls(brake:1),keyboard:true)
            if lab.nextLandmark == .turn, turnCue == nil { turnCue = lab.run.time }
            if lab.run.position < lab.plan.turnIn-50 {
                XCTAssertEqual(PedalAction(lab.plan.lap.pedalGuide.pedals(at:lab.run.position,speed:lab.run.drive.pose.speed)),.brake)
            }
        }
        XCTAssertTrue(lab.active)
        XCTAssertEqual(lab.run.time-start,1.98,accuracy:0.10)
        XCTAssertEqual(lab.run.time - (try XCTUnwrap(turnCue)),0.23,accuracy:0.05)
        XCTAssertEqual(lab.nextLandmark,.turn)
        XCTAssertEqual(lab.run.drive.pose.input.brake,1)
        XCTAssertEqual(lab.run.drive.pose.input.steering,0)
    }

    func testMovingBrakeTargetUpdatesGuideWithoutMovingBoards() throws {
        let lab = FormulaLab(store:nil)
        let original = try XCTUnwrap(lab.scene.trainingLine)
        let course = lab.course
        let target = lab.targetPoint
        lab.offset = 10
        XCTAssertEqual(lab.targetPoint,target+10)
        XCTAssertTrue(lab.scene.course === course)
        let moved = try XCTUnwrap(lab.scene.trainingLine)
        let i = (Int(target+5)-Int(lab.plan.start))*6
        XCTAssertNotEqual(original.vertices[i].color,moved.vertices[i].color)
        lab.start(.reference)
        XCTAssertTrue(lab.scene.trainingLine === original)
    }

    func testFormulaClockKeepsPaceWhenDisplayMissesFrames() throws {
        let s = Session()
        s.openLab()
        let lab = try XCTUnwrap(s.lab)
        var now: Double = 0
        s.tick(now)
        for fps in [60,10,5] {
            for slow in [false,true] {
                lab.slow = slow
                lab.start()
                for _ in 0..<fps {
                    now += 1/Double(fps)
                    s.tick(now)
                }
                XCTAssertEqual(lab.run.time,slow ? 0.5 : 1,accuracy:0.01)
            }
        }
    }

    func testAllReferenceGatesAndEnergyConservation() throws {
        for shape in FormulaSection.allCases {
            for season in [2025,2026] {
                var c = FormulaSetup()
                c.shape = shape
                c.year = season
                let plan = FormulaPlan(c)
                XCTAssertGreaterThan(plan.brake,plan.start)
                XCTAssertLessThan(plan.brake,plan.turnIn)
                let demo = plan.replay(.reference)
                let exit = try XCTUnwrap(demo.result.exit), end = try XCTUnwrap(demo.result.finish)
                XCTAssertTrue(demo.result.clean)
                XCTAssertLessThan(exit.time,end.time)
                XCTAssertEqual(plan.finish-plan.exit,250,accuracy:0.01)
                XCTAssertGreaterThan(exit.gained,0)
                XCTAssertGreaterThan(end.used,exit.used)
                XCTAssertEqual(end.stored,Float(c.charge)*40+end.gained-end.used,accuracy:0.05)
                XCTAssertLessThanOrEqual(end.gained,Float(c.harvestRoom))
                XCTAssertEqual(demo.result.time,plan.replay(.reference).time)
            }
        }
    }
    func testEnergyCapsAndBrakingVariations() throws {
        var c = FormulaSetup()
        c.charge = 100
        c.deploy = .save
        let full = FormulaPlan(c).replay(.coast)
        XCTAssertEqual(full.system.recovered,0)
        XCTAssertEqual(full.system.spent,0)
        c.charge = 0
        c.harvestRoom = 120
        c.deploy = .push
        let run = FormulaPlan(c).replay(.reference)
        XCTAssertEqual(run.system.recovered,120,accuracy:0.01)
        XCTAssertLessThanOrEqual(run.system.spent,120.01)
        XCTAssertGreaterThanOrEqual(run.system.stored,0)
        let p = FormulaPlan(FormulaSetup())
        let early = p.replay(.early), late = p.replay(.later), coasting = p.replay(.coast)
        XCTAssertLessThan(try XCTUnwrap(early.result.brake),try XCTUnwrap(late.result.brake))
        XCTAssertLessThan(try XCTUnwrap(coasting.result.lift),p.brake-50)
        XCTAssertGreaterThan(early.system.recovered,late.system.recovered)
    }
    func testManualRunAndRepetition() {
        let s = Session(learn:true)
        s.openLab()
        let lab = s.lab!
        lab.continuous = true
        s.labKey(49)
        while lab.active {
            lab.advance(1/120,input:lab.run.target,keyboard:false)
        }
        XCTAssertTrue(lab.run.result.clean)
        XCTAssertGreaterThan(lab.countdown,0)
        XCTAssertNotNil(lab.best(false))
        XCTAssertNil(lab.best(true))
        lab.advance(5.1,input:Controls(),keyboard:true)
        XCTAssertTrue(lab.active)
        XCTAssertEqual(lab.run.time,0)
        XCTAssertNil(lab.ghostPose)
        lab.ghost = true
        XCTAssertNotNil(lab.ghostPose)
        s.pause()
        lab.advance(1,input:Controls(),keyboard:true)
        XCTAssertEqual(lab.run.time,0)
        lab.start(.reference)
        while lab.active { lab.advance(1/30,input:Controls(),keyboard:true) }
        XCTAssertEqual(lab.trials.count,1)
        XCTAssertEqual(lab.countdown,0)
        lab.configure { $0.task = .energy }
        XCTAssertNil(lab.best(false))
        s.closeLab()
        XCTAssertFalse(s.playing)
        XCTAssertNotNil(s.study)
    }
    func testDirectControlsAndAssists() {
        var c = FormulaSetup()
        c.task = .drive
        c.autoAero = false
        c.autoShift = false
        c.absOn = false
        var run = FormulaRun(FormulaPlan(c))
        run.options(aero:true,boost:true,sensitivity:1)
        for _ in 0..<22 { run.step(Controls(gas:1),keyboard:false) }
        XCTAssertTrue(run.system.lowDrag)
        for _ in 0..<280 { run.step(Controls(brake:1),keyboard:false) }
        XCTAssertFalse(run.system.lowDrag)
        XCTAssertGreaterThan(run.result.lockTime,0)
        let gear = run.system.gear
        run.shift(-1)
        XCTAssertEqual(run.system.gear,gear-1)
        c.task = .exit
        var exit = FormulaRun(FormulaPlan(c))
        while exit.position < exit.plan.turn.apex && !exit.ended {
            exit.step(exit.target,keyboard:false)
        }
        XCTAssertFalse(exit.ended)
        for _ in 0..<40 { exit.step(Controls(gas:1),keyboard:false) }
        XCTAssertGreaterThan(exit.drive.pose.input.gas,0.95)
    }
}

extension FormulaTests {
    func testConsistencyAndSlowPace() {
        let lab = FormulaLab(store:nil)
        lab.slow = true
        for _ in 0..<3 {
            lab.start()
            for _ in 0..<60 { lab.advance(1/60,input:lab.run.target,keyboard:false) }
            XCTAssertEqual(lab.run.time,0.5,accuracy:0.01)
            while lab.active {
                lab.advance(1/60,input:lab.run.target,keyboard:false)
            }
        }
        XCTAssertTrue(lab.programme(keyboard:false)[0].passed)
        XCTAssertFalse(lab.programme(keyboard:false)[1].passed)
        lab.slow = false
        XCTAssertFalse(lab.programme(keyboard:false)[0].passed)
    }
}

extension FormulaTests {
    func testDigitalInputsCanFinishEveryFormulaCorner() {
        // Approximate a keyboard driver looking half a second ahead. Only
        // change keys every 100 ms, without using the demo's analogue inputs.
        for shape in FormulaSection.allCases {
            var setup = FormulaSetup()
            setup.shape = shape
            let plan = FormulaPlan(setup)
            var run = FormulaRun(plan)
            while !run.ended {
                let pose = run.drive.pose
                let ahead = plan.lap.pose(at:run.position+pose.speed*0.55).point
                let offset = dot(ahead-pose.point,left(pose.forward))
                let steer: Float = abs(offset) < 0.42 ? 0 : offset > 0 ? -1 : 1
                let approach = run.position < plan.brake-4
                let braking = !approach && pose.speed > plan.minimum+1 && run.position < plan.turn.apex
                let gas = approach || run.position > plan.unwind || pose.speed < plan.minimum-1
                let keys = Controls(steering:steer,gas:gas ? 1 : 0,brake:braking ? 1 : 0)
                for _ in 0..<12 { run.step(keys,keyboard:true) }
            }
            XCTAssertTrue(run.result.clean,shape.name)
        }
    }
    func testEveryFocusUsesTheDriversInputsThroughExit() {
        for task in FormulaTask.allCases {
            var c = FormulaSetup()
            c.task = task
            c.autoAero = false
            c.autoShift = false
            let manual = FormulaRun(FormulaPlan(c))
            XCTAssertTrue(manual.ownsSteering && manual.ownsBoost && manual.ownsGears && manual.ownsAero)
            c.autoShift = true
            c.autoAero = true
            var run = FormulaRun(FormulaPlan(c))
            for station in [run.plan.start,run.plan.brake+6,run.plan.turnIn,run.plan.turn.apex+5,run.plan.exit] {
                while !run.ended && run.position < station {
                    run.step(run.target,keyboard:false)
                }
                XCTAssertFalse(run.ended,task.rawValue)
                var left = run, right = run
                for _ in 0..<6 {
                    left.step(Controls(steering:-0.25,brake:0.85),keyboard:false)
                    right.step(Controls(steering:0.25,gas:0.85),keyboard:false)
                }
                let l = left.drive.pose.input, r = right.drive.pose.input
                XCTAssertLessThan(l.steering,r.steering)
                XCTAssertGreaterThan(l.brake,r.brake)
                XCTAssertGreaterThan(r.gas,l.gas)
            }
            let watch = FormulaRun(run.plan,strategy:.early)
            XCTAssertFalse(watch.ownsSteering || watch.ownsGears || watch.ownsAero || watch.ownsBoost)
        }
    }
    func testReadyScreenAndReturnFromOptionalViews() throws {
        let s = Session.onGrid()
        XCTAssertTrue(s.driving && s.onTrack && !s.running)
        XCTAssertEqual(s.track.venue,.hindmarsh)
        XCTAssertNil(s.study)
        XCTAssertNil(s.trial.opponent)
        s.toggleDrive()
        s.advanceDrive(1,Controls(gas:1),digital:true)
        XCTAssertGreaterThan(s.pose.speed,0)
        s.back()
        XCTAssertFalse(s.running)
        s.startLesson(.line)
        XCTAssertFalse(s.onTrack)
        s.back()
        s.startDrill(s.corner)
        XCTAssertEqual(s.drill?.mode,.manual)
        s.changeDiscipline(formula:true)
        let lab = try XCTUnwrap(s.lab)
        s.toggleDrive()
        XCTAssertTrue(s.running && lab.run.ownsSteering)
        s.openPanel(.options)
        XCTAssertFalse(s.running)
        s.back()
        XCTAssertNil(s.panel)
        lab.start(.reference)
        s.changeDiscipline(formula:false)
        XCTAssertFalse(lab.run.isDemo)
        XCTAssertNil(s.lab)
        XCTAssertTrue(s.driving && s.onTrack && !s.running)
        s.startPractice()
        s.back()
        XCTAssertTrue(s.onTrack && !s.running)
        XCTAssertNil(s.practice)
    }
}
