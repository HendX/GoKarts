import XCTest
import RacingCore
import simd
@testable import Apex

final class MeshEmissionTests: XCTestCase {
    func testSharedRimsMatchOriginalTriangleStreamAtArbitraryPose() {
        let a = P(-0.51,0,0.35), tint = P(0.15,0.36,0.92)
        for sides in [5,12,40,73] {
            for b in [P(0.15,0.21,0.04),a+up] {
                for radius: Float in [0,0.1,0.16] {
                    for kind: Float in [0,12,17] {
                        let m = Mesh(), reference = Mesh()
                        for mesh in [m,reference] {
                            mesh.place(V(77.3,-128.5),unit(0.73))
                            mesh.rotation = simd_float3x3(simd_quatf(angle:0.75,axis:across))
                            mesh.translation = P(0.02,0.15,0.5)
                        }
                        m.tube(a,b,0.1,tint,sides,end:radius,material:kind)
                        let axis = normalize(b-a), u = normalize(cross(axis,abs(axis.z)>0.95 ? along : up))
                        let v = cross(axis,u)
                        func spoke(_ i: Int) -> P {
                            let n = unit(2 * .pi * Float(i)/Float(sides))
                            return u*n.x+v*n.y
                        }
                        for i in 0..<sides {
                            let d = spoke(i), e = spoke(i+1)
                            let brightness = 0.78 + 0.31*dot((d+e)*0.5,P(-0.5,-0.45,0.74))
                            reference.quad(a+d*0.1,a+e*0.1,b+e*radius,b+d*radius,tint*brightness,kind)
                            reference.tri(a,a+d*0.1,a+e*0.1,tint*0.82,kind)
                            if radius>0 { reference.tri(b,b+d*radius,b+e*radius,tint,kind) }
                        }
                        let same = m.vertices.withUnsafeBytes { output in
                            reference.vertices.withUnsafeBytes { output.elementsEqual($0) }
                        }
                        XCTAssertTrue(same,"sides \(sides), end \(radius), material \(kind)")
                    }
                }
            }
        }
    }

    func testRuralBackdropStaysBeyondCourseAndHasBoundedGeometry() {
        for coastal in [true,false] {
            let m = Mesh()
            m.foothills(radius:124,coastal:coastal)
            XCTAssertLessThan(m.vertices.count,32000)
            XCTAssertFalse(m.vertices.isEmpty)
            XCTAssertTrue(m.vertices.allSatisfy {
                let p = $0.position
                return length(V(p.x,p.y)) > 180 && p.z.isFinite && $0.color.w == 19
            })
        }
    }
}
