import XCTest
import simd
import RacingCore
@testable import Apex

final class GrandPrixTests: XCTestCase {
    func testRetiredTracksCannotReplaceCornerPractice() throws {
        let session = Session.onGrid()
        session.changeDiscipline(formula:true)
        let lab = try XCTUnwrap(session.lab)
        lab.configure { $0.autoShift = false; $0.year = 2025 }
        for race in GrandPrix.allCases {
            session.chooseRaceCircuit(race)
            XCTAssertTrue(session.lab === lab)
            XCTAssertNil(session.track.grandPrix)
        }
        session.changeDiscipline(formula:false)
        XCTAssertEqual(session.track.venue,.hindmarsh)
        XCTAssertEqual(session.vehicle,.electric)
        XCTAssertFalse(session.formulaSelected)
    }

    func testFullCircuitsCanBeLappedWithDriverInputs() {
        for circuit in GrandPrix.allCases {
            let lap = Lap(Circuit(grandPrix:circuit),.formula)
            var car = Drive(lap)
            let trial = TimeTrial(car,pace:.solo)
            for _ in 0..<32000 {
                let lastLap = car.laps
                let pose = car.pose
                let ahead = lap.pose(at:pose.station+max(5,pose.speed*0.39)).point-pose.point
                let curvature = 2*dot(ahead,left(pose.forward))/max(1,length_squared(ahead))
                let steer = -atan(lap.vehicle.wheelbase*curvature)/0.46
                let target = lap.pose(at:pose.station+max(5,pose.speed*0.65)).speed*0.81
                let error = target-pose.speed
                car.advance(1/120,Controls(steering:steer,gas:clamp(error*0.4),brake:clamp(-error*0.27)),digital:false)
                trial.update(car,finished:car.laps != lastLap)
                if car.laps == 2 { break }
            }
            XCTAssertEqual(car.laps,2,circuit.rawValue)
            XCTAssertTrue(car.lastWasClean,circuit.rawValue)
            XCTAssertTrue(trial.best?.valid(for:lap) == true,circuit.rawValue)
            XCTAssertGreaterThan(car.formula?.recovered ?? 0,Float(FormulaSetup().harvestRoom))
        }
    }
}
