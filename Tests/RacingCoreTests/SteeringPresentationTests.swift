import XCTest
@testable import RacingCore
@testable import Apex

final class SteeringPresentationTests: XCTestCase {
    func testLoadedDriverFollowsRackOnBothInputs() {
        for (vehicle,track) in [(Vehicle.two,Circuit(kartLayout:.monartoA)),(.electric,Circuit(.hindmarsh))] {
            let course = Course(track:track,vehicle,versus:vehicle,previewOnly:true)
            for wheel in [false,true] {
                var drive = Drive(lab:course.lap,station:0,offset:0,heading:0,speed:vehicle == .two ? 22 : 10)
                drive.thumbstickSteering = !wheel
                drive.directWheel = wheel
                for i in 0..<60 {
                    let stick: Float = i < 30 ? 0.73 : -0.66
                    drive.advance(1/120,Controls(steering:wheel ? stick/8 : stick,brake:i>35 ? 0.4 : 0),digital:false)
                    let scene = Scene(course:course,pose:drive.pose,camera:.driver,guide:false,compare:false,motion:drive.motion)
                    let angle = scene.rider.handwheel
                    XCTAssertEqual(angle,vehicle.handwheelAngle(input:drive.motion.roadAngle/0.46),accuracy:0.00001)
                    if wheel { XCTAssertEqual(angle,vehicle.handwheelAngle(input:stick/8),accuracy:0.00001) }
                    if !wheel && i == 29 { XCTAssertLessThan(abs(angle),abs(vehicle.handwheelAngle(input:drive.pose.input.steering))*0.6) }
                }
            }
        }
    }

    func testCircuitTravelAndReversal() {
        let circuit = StickResponse.circuit
        var last: Float = 0
        for i in 76...1000 {
            let axis = Float(i)/1000, d = circuit.demand(axis)
            XCTAssertGreaterThan(d,last)
            XCTAssertEqual(d,-circuit.demand(-axis))
            last = d
        }
        XCTAssertEqual(last,1,accuracy:0.000001)
        XCTAssertEqual(circuit.demand(0.10),StickResponse.low.demand(0.10),accuracy:0.00002)
        XCTAssertLessThan(1-circuit.demand(0.95),0.75*(1-StickResponse.low.demand(0.95)))
        for axis: Float in [0,1,-1] {
            XCTAssertEqual(circuit.steering(axis,from:0.2,dt:1/120),StickResponse.low.steering(axis,from:0.2,dt:1/120))
        }
    }

    func testRegionalFieldsPreserveTheExistingHeights() throws {
        let port = Circuit(world:.portElliot)
        XCTAssertTrue(District.extends(port.venueTerrain,with:District.port))
        XCTAssertTrue(District.extends(CircuitTerrainStore.bundledGrid(.monarto),with:District.monarto))
        XCTAssertTrue(District.extends(CircuitTerrainStore.bundledGrid(.nuriootpa),with:District.park))
        let field = try XCTUnwrap(District.port)
        for i in -48...48 {
            let x = Float(i*48)
            XCTAssertEqual(field.height(V(x,2304)),District.coastHeight(V(x,2304.001),grid:field),accuracy:0.002)
        }
        XCTAssertGreaterThan(District.coastHeight(V(37,3500),grid:field),field.height(V(37,2304))+50)
        let town = try XCTUnwrap(District.town)
        XCTAssertEqual(town.buildings.count,1175)
        let ids = Set(town.buildings.map(\.id))
        XCTAssertEqual(ids.count,town.buildings.count)
        XCTAssertTrue(ids.isDisjoint(with:PortElliotSurvey.buildings.map(\.id)))
        XCTAssertFalse(ids.contains(1432164936))
        for b in town.buildings {
            XCTAssertEqual(b.faces.count,(b.outline.count-2)*3)
            XCTAssertTrue(b.faces.allSatisfy { b.outline.indices.contains($0) })
        }
    }
}
