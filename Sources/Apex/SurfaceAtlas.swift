import Foundation
import RacingCore
import Metal
import ImageIO
import simd

/// Equal-sized, seamless material slices. Linear data keeps albedo variation
/// and signed normal channels neutral when the sampler blends between mips.
struct SurfaceAtlas {
    static let side = 256, slices = 8
    // The first eight layers retain their original normal/roughness meaning.
    // Keep the total in sync with the software mip stride in Optics.cpp.
    static let layerCount = slices + 8*4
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
        var pixels = Array(data)
        guard Self.appendMurals(to:&pixels) else { return nil }
        var levels = [pixels]
        while n>1 {
            let prev = levels[levels.count-1], half = n/2
            var next = [UInt8](repeating:0,count:Self.layerCount*half*half*4)
            for slice in 0..<Self.layerCount {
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

    /// Pack four strips per mural into the existing mip chain. Sixteen pixels
    /// of horizontal bleed retain the neighbouring artwork at oblique angles.
    private static func appendMurals(to bytes: inout [UInt8]) -> Bool {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        guard let url = bundle.url(forResource:"Murals",withExtension:"png",subdirectory:"Brand")
                ?? bundle.url(forResource:"Murals",withExtension:"png"),
              let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(source,0,nil),
              let space = CGColorSpace(name:CGColorSpace.sRGB),
              let ctx = CGContext(data:nil,width:side,height:side,bitsPerComponent:8,bytesPerRow:side*4,
                                  space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let storage = ctx.data else { return false }
        bytes.reserveCapacity(layerCount*side*side*4)
        let rows = [0,222,443,665,887]
        for index in 0..<8 {
            let row = index/2
            let bounds = CGRect(x:index%2*887+2,y:rows[row]+2,width:883,height:rows[row+1]-rows[row]-4)
            guard let art = image.cropping(to:bounds) else { return false }
            for quarter in 0..<4 {
                ctx.draw(art,in:CGRect(x:16-224*quarter,y:16,width:896,height:224))
                let ptr = storage.assumingMemoryBound(to:UInt8.self)
                // Extend the outer edges so distant mip levels never wrap
                // onto an adjacent poster.
                for y in 16..<240 {
                    let line = ptr.advanced(by:y*side*4)
                    for x in 0..<16 {
                        if quarter == 0 { memcpy(line+x*4,line+64,4) }
                        if quarter == 3 { memcpy(line+(240+x)*4,line+239*4,4) }
                    }
                }
                for y in 0..<16 {
                    memcpy(ptr+y*1024,ptr+16*1024,1024)
                    memcpy(ptr+(y+240)*1024,ptr+239*1024,1024)
                }
                bytes.append(contentsOf:UnsafeBufferPointer(start:ptr,count:side*side*4))
            }
        }
        return true
    }

    func texture(on gpu: MTLDevice) -> MTLTexture? {
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:Self.side,height:Self.side,mipmapped:true)
        spec.textureType = .type2DArray
        spec.arrayLength = Self.layerCount
#if os(macOS)
        spec.storageMode = gpu.hasUnifiedMemory ? .shared : .managed
#else
        spec.storageMode = .shared
#endif
        spec.usage = .shaderRead
        guard let texture = gpu.makeTexture(descriptor:spec) else { return nil }
        texture.label = "Kart circuit materials"
        for (lod,level) in levels.enumerated() {
            let n = Self.side>>lod
            level.withUnsafeBytes { bytes in
                for slice in 0..<Self.layerCount {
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
