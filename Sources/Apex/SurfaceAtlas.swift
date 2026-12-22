import Foundation
import RacingCore
import Metal
import simd

/// Equal-sized, seamless material slices. Linear data keeps albedo variation
/// and signed normal channels neutral when the sampler blends between mips.
struct SurfaceAtlas {
    static let side = 256, slices = 8
    static let shared: SurfaceAtlas? = {
        let url = Bundle.main.url(forResource:"Surfaces",withExtension:"rgba") ??
                  Bundle.module.url(forResource:"Surfaces",withExtension:"rgba")
        guard let url, let data = try? Data(contentsOf:url,options:.mappedIfSafe) else { return nil }
        return SurfaceAtlas(data)
    }()

    let levels: [[UInt8]]
    init?(_ data: Data) {
        var n = Self.side
        guard data.count == Self.slices*n*n*4 else { return nil }
        var levels = [Array(data)]
        while n>1 {
            let prev = levels[levels.count-1], half = n/2
            var next = [UInt8](repeating:0,count:Self.slices*half*half*4)
            for slice in 0..<Self.slices {
                for y in 0..<half {
                    for x in 0..<half {
                        let a = (slice*n*n+2*y*n+2*x)*4
                        let out = (slice*half*half+y*half+x)*4
                        for c in 0..<4 {
                            let row = Int(prev[a+c])+Int(prev[a+4+c])
                            let other = Int(prev[a+n*4+c])+Int(prev[a+n*4+4+c])
                            next[out+c] = UInt8((row+other+2)/4)
                        }
                    }
                }
            }
            levels.append(next)
            n = half
        }
        self.levels = levels
    }

    func texture(on gpu: MTLDevice) -> MTLTexture? {
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:Self.side,height:Self.side,mipmapped:true)
        spec.textureType = .type2DArray
        spec.arrayLength = Self.slices
        spec.storageMode = gpu.hasUnifiedMemory ? .shared : .managed
        spec.usage = .shaderRead
        guard let texture = gpu.makeTexture(descriptor:spec) else { return nil }
        texture.label = "Kart circuit materials"
        for (lod,level) in levels.enumerated() {
            let n = Self.side>>lod
            level.withUnsafeBytes { bytes in
                for slice in 0..<Self.slices {
                    texture.replace(region:MTLRegionMake2D(0,0,n,n),mipmapLevel:lod,slice:slice,
                                    withBytes:bytes.baseAddress!.advanced(by:slice*n*n*4),bytesPerRow:n*4,bytesPerImage:n*n*4)
                }
            }
        }
        return texture
    }

    func sample(_ uv: V,slice: Int,lod: Int) -> Q {
        let level = max(0,min(lod,levels.count-1)), n = Self.side>>level
        let p = (uv-uv.rounded(.down))*Float(n)
        let at = (slice*n*n+min(n-1,Int(p.y))*n+min(n-1,Int(p.x)))*4
        let data = levels[level]
        return Q(Float(data[at]),Float(data[at+1]),Float(data[at+2]),Float(data[at+3]))/255
    }
}
