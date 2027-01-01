import Foundation
// Road tangents and guide poses feed the fixed-step steering loop. Native
// reciprocal-square-root estimates can shift a qualifying return by several
// ticks. Use the same operation order for these directions on both paths.
@inline(__always) func planarUnit(_ v: V) -> V {
    v / (v.x*v.x + v.y*v.y).squareRoot()
}

// The simulation only uses planar Float vectors. Apple builds retain native simd.
#if !canImport(simd) || PORTABLE_VECTORS
func abs(_ v: V) -> V { V(Swift.abs(v.x),Swift.abs(v.y)) }
@inline(__always) func dot(_ a: V,_ b: V) -> Float { a.x*b.x + a.y*b.y }
@inline(__always) func length_squared(_ v: V) -> Float { dot(v,v) }
@inline(__always) func length(_ v: V) -> Float { length_squared(v).squareRoot() }
@inline(__always) func normalize(_ v: V) -> V { planarUnit(v) }
@inline(__always) func distance(_ a: V,_ b: V) -> Float { length(a-b) }
@inline(__always) func distance_squared(_ a: V,_ b: V) -> Float { length_squared(a-b) }
func simd_distance(_ a: V,_ b: V) -> Float { distance(a,b) }
func simd_distance_squared(_ a: V,_ b: V) -> Float { distance_squared(a,b) }
func simd_min(_ a: V,_ b: V) -> V { V(min(a.x,b.x),min(a.y,b.y)) }
func simd_max(_ a: V,_ b: V) -> V { V(max(a.x,b.x),max(a.y,b.y)) }
enum simd {
    static func length(_ v: V) -> Float { length_squared(v).squareRoot() }
}
#endif
