import Foundation

typealias P = SIMD3<Float>
func ground(_ p: V,_ height: Float = 0) -> P { P(p.x,p.y,height) }

#if !canImport(simd) || PORTABLE_VECTORS
func dot(_ a:P,_ b:P) -> Float { a.x*b.x+a.y*b.y+a.z*b.z }
func distance(_ a:P,_ b:P) -> Float { dot(a-b,a-b).squareRoot() }
func cross(_ a:P,_ b:P) -> P {
    P(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)
}
func simd_min(_ a:P,_ b:P) -> P { P(min(a.x,b.x),min(a.y,b.y),min(a.z,b.z)) }
func simd_max(_ a:P,_ b:P) -> P { P(max(a.x,b.x),max(a.y,b.y),max(a.z,b.z)) }
#endif

struct Course {
    let lap: Lap
    init(_ track:Circuit = Circuit(.hindmarsh)) { lap = Lap(track,.electric) }
}
