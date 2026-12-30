import Optics
import Metal

enum SkyProbe {
    static let pixels: [SIMD4<Float16>] = {
        var data = [SIMD4<Float16>](repeating:.zero,count:512*256*4/3)
        buildSky(&data,512,256)
        return data
    }()

    static func texture(_ gpu: MTLDevice) -> MTLTexture? {
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:512,height:256,mipmapped:true)
        spec.mipmapLevelCount = 9
#if os(macOS)
        spec.storageMode = gpu.hasUnifiedMemory ? .shared : .managed
#else
        spec.storageMode = .shared
#endif
        spec.usage = .shaderRead
        guard let probe = gpu.makeTexture(descriptor:spec) else { return nil }
        probe.label = "Sky radiance coefficients"
        pixels.withUnsafeBytes { bytes in
            var offset = 0
            for level in 0..<9 {
                let w = 512>>level, h = 256>>level
                probe.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:level,
                              withBytes:bytes.baseAddress!.advanced(by:offset),bytesPerRow:w*8)
                offset += w*h*8
            }
        }
        return probe
    }
}
