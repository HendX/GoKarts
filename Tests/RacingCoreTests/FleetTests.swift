import XCTest
import simd
@testable import Apex
import RacingCore

final class FleetTests: XCTestCase {
    func testFleetSeatHasAnOpenNeckAndIndependentOvalPad() {
        let mesh = Mesh()
        mesh.fleetBackrest(lime,number:27,wrap:.classic)
        let points = mesh.vertices.map { $0.position }
        let neck = points.filter { (0.68...0.735).contains($0.z) }
        // Only the two bent supports should bridge the bucket and head pad.
        for sign: Float in [-1,1] {
            XCTAssertTrue(neck.contains { sign*$0.x > 0.11 })
        }
        XCTAssertTrue(neck.allSatisfy { abs($0.x) > 0.11 })
        let pad = points.filter { $0.z > 0.75 }
        XCTAssertTrue(pad.contains { $0.z > 1.06 })
        XCTAssertTrue(pad.allSatisfy { abs($0.x) < 0.15 && $0.y < -0.44 })
        XCTAssertTrue(pad.filter { $0.z > 1.05 }.allSatisfy { abs($0.x) < 0.09 })
    }

    func testFleetIsDistinctFromGenericBodyAndBrakeStateIsLocalToKart() {
        let cache = KartShellCache()
        let generic = cache.body(.electric,paint:lime,braking:false,number:27)
        let body = cache.body(.electric,paint:lime,braking:false,number:27,fleet:true)
        let braking = cache.body(.electric,paint:lime,braking:true,number:27,fleet:true)
        XCTAssertFalse(body === generic)
        XCTAssertTrue(body === cache.body(.electric,paint:lime,braking:false,number:27,fleet:true))
        XCTAssertFalse(body === cache.body(.electric,paint:lime,braking:false,number:2,fleet:true))
        XCTAssertEqual(body.vertices.count,braking.vertices.count)
        let changed = zip(body.vertices,braking.vertices).filter { $0.color != $1.color }
        XCTAssertFalse(changed.isEmpty)
        XCTAssertTrue(changed.allSatisfy { a,b in
            a.position == b.position && abs(a.position.x) < 0.15 && a.position.y < -0.79 && a.color.x < b.color.x
        })
    }

    func testTeamPrintsSurviveBrakeChangesAndBothBodyStyles() {
        let cache = KartShellCache()
        let paints = [lime,rgb(0xf28a39),rgb(0x31baf0),rgb(0xd05da1)]
        for fleet in [false,true] {
            var designs = Set<Int>()
            for (number,paint) in paints.enumerated() {
                func printLayers(_ brake: Bool) -> Set<Int> {
                    let body = cache.body(.electric,paint:paint,braking:brake,number:number == 0 ? 27 : number,fleet:fleet)
                    return Set(body.vertices.compactMap { $0.color.w >= 64 ? Int($0.color.w) : nil })
                }
                let layers = printLayers(false)
                XCTAssertEqual(layers,printLayers(true))
                XCTAssertEqual(layers.count,4)
                designs.formUnion(layers)
            }
            XCTAssertEqual(designs.count,16)
        }
    }

    func testP1NumberBoardsShareInkAndLeaveTheBodyTransformIntact() {
        let m = Mesh()
        m.place(V(2,3),V(1,0))
        m.translation = P(0.03,0.02,0.01)
        let origin = m.world(.zero), nose = m.world(along)
        let board = NumberBoard.ocean
        m.hindmarshBody(lime,braking:false,number:58,wrap:KartVinyl(style:.classic,board:board))
        XCTAssertEqual(m.world(.zero),origin)
        XCTAssertEqual(m.world(along),nose)
        for colour in [board.base,board.digits] {
            let points = m.vertices.filter { P($0.color.x,$0.color.y,$0.color.z) == colour }
            XCTAssertTrue(points.contains { $0.position.x > origin.x+0.43 && $0.position.z > 0.45 })
            XCTAssertTrue(points.contains { $0.position.x < origin.x-0.53 && $0.position.z > 0.75 })
        }
    }

    func testP1PanelsClearSteeredTyresAndUnloadedRear() {
        let m = Mesh()
        m.hindmarshBody(lime,braking:false,number:27)
        let points = m.vertices.map(\.position)
        let xs = points.map(\.x), ys = points.map(\.y)
        XCTAssertEqual(xs.max()! - xs.min()!,1.410,accuracy:0.0001)
        XCTAssertEqual(ys.max()! - ys.min()!,2.036,accuracy:0.0001)
        // Sample triangle interiors too. The long, nearly straight side
        // rails can clear both wheels at the ends yet pass through a tread.
        var low: Float = 1
        for k in stride(from:0,to:m.vertices.count,by:3) {
            func point(_ i: Int) -> P {
                let p = m.vertices[k+i].position
                return P(p.x,p.y,p.z)
            }
            let a = point(0), b = point(1), c = point(2)
            if min(a.z,b.z,c.z) > 0.35 || max(abs(a.x),abs(b.x),abs(c.x)) < 0.35 { continue }
            for u in 0...10 {
                for v in 0...(10-u) {
                    let p = a+(b-a)*Float(u)*0.1+(c-a)*Float(v)*0.1
                    // Reflect left into right. Check both signs of rack angle.
                    let front = p.y > 0
                    let x = KartRear.halfTrack
                    let y = front ? -KartRear.longitudinal : KartRear.longitudinal
                    if abs(p.y-y) > 0.21 { continue }
                    for step in (front ? -12...12 : 0...1) {
                        let rack = Float(step)*0.46/12
                        let h = front ? Vehicle.electric.frontWheelAngle(rack:rack,offset:x) : 0
                        let radius = front ? FleetTyre.frontRadius : KartRear.radius
                        let z = radius+(front ? 0 : Float(step)*KartRear.lift(0))
                        let axle = P(cos(h),-sin(h),0)
                        let d = P(abs(p.x)-x,p.y-y,p.z-z)
                        let axial = dot(d,axle)
                        // Enclosing cylinders, including the rounded sidewalls.
                        let half = front ? FleetTyre.frontHalfWidth : FleetTyre.rearHalfWidth
                        let gap = max(abs(axial)-half*1.03,length(d-axle*axial)-radius)
                        low = min(low,gap)
                    }
                }
            }
        }
        XCTAssertGreaterThan(low,0.004)
    }
}
