import Foundation
#if !BAKED_SCENE
import RacingCore
#endif
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Four incommensurate delays and a normalised Hadamard feedback matrix.
/// Each circulation loses more high frequencies. Fixed storage at 48 kHz.
struct DiffuseReturn {
    static let delays = SIMD4<Int>(1493,1801,2099,2381)
    private var lines = [SIMD4<Float>](repeating:.zero,count:4096)
    private var damped = SIMD4<Float>.zero
    private var cursor = 0
    mutating func sample(_ input: Float, feedback: SIMD4<Float>) -> V {
        let d = Self.delays
        let a = lines[(cursor-d.x)&4095].x, b = lines[(cursor-d.y)&4095].y
        let c = lines[(cursor-d.z)&4095].z, e = lines[(cursor-d.w)&4095].w
        let mixed = SIMD4(a+b+c+e,a-b+c-e,a+b-c-e,a-b-c+e)*0.5
        damped += (mixed-damped)*0.57
        lines[cursor] = damped*feedback + SIMD4(1,-1,-1,1)*Float(0.5*input)
        cursor = (cursor+1)&4095
        return V(a+b-c-e,a-b+c-e)*0.5
    }
}
