import Metal
import simd
import RacingCore

/// The reflecting plane is tangent to the road underneath the kart. Only road
/// points close to this plane receive the image, so a hill cannot mirror a kart
/// on the far side of its crest.
struct RoadReflection {
    let plane: Q
    var finish: Q

    init(frame: Frame,track: Circuit,camera: Camera) {
        let n = normalize(P(-frame.surface.x,-frame.surface.y,1))
        plane = Q(n,-dot(n,P(frame.contact.x,frame.contact.y,frame.surface.z)))
        let dry: Float
        switch track.venue.surface {
        case .concrete: dry = 0.22
        case .sealed: dry = 0.32
        case .prepared: dry = 0.19
        case .indoorAsphalt: dry = 0.08
        case .asphalt: dry = 0
        }
        let wet = frame.surface.w
        let visible = camera != .map && camera != .high && track.deckRoute == nil
        finish = Q(visible ? max(dry,0.69*wet) : 0,3.1-2.1*wet,0,0)
    }
}

final class RoadReflectionTarget {
    let color, depth: MTLTexture
    init?(device: MTLDevice,width: Int,height: Int) {
        let colorSpec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:width,height:height,mipmapped:true)
        colorSpec.storageMode = .private
        colorSpec.usage = [.renderTarget,.shaderRead]
        let depthSpec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:width,height:height,mipmapped:false)
        depthSpec.storageMode = .private
        depthSpec.usage = .renderTarget
        guard let color = device.makeTexture(descriptor:colorSpec), let depth = device.makeTexture(descriptor:depthSpec) else { return nil }
        self.color = color
        self.depth = depth
    }
}
