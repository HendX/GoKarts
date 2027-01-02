import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// A regular east/north grid in metres, centred on the venue’s geographic anchor.
public struct TerrainGrid: Codable, Equatable, Sendable {
    var valid: Bool { TerrainGrid(side:side,spacing:spacing,heights:heights) != nil }
    public let side: Int
    public let spacing: Float
    public let heights: [Float]
    public init?(side: Int, spacing: Float, heights: [Float]) {
        guard (3...257).contains(side), side.isMultiple(of:2) == false,
              spacing.isFinite, spacing > 0, heights.count == side*side,
              heights.allSatisfy({ $0.isFinite && (-500...8000).contains($0) }) else { return nil }
        self.side = side; self.spacing = spacing; self.heights = heights
    }
    public func height(_ metres: V) -> Float {
        let uv = metres/spacing+V(repeating:Float(side/2))
        let u = clamp(uv.x,0,Float(side-1)), v = clamp(uv.y,0,Float(side-1))
        let x = min(side-2,Int(u)), y = min(side-2,Int(v)), i = y*side+x
        let a = lerp(heights[i],heights[i+1],u-Float(x))
        let b = lerp(heights[i+side],heights[i+side+1],u-Float(x))
        return lerp(a,b,v-Float(y))-heights[(side*side)/2]
    }
}

extension Circuit {
    public func height(at point: V) -> Float {
        if let installation {
            // A landscape pass can extend the local grid with a larger district.
            guard let grid = venueTerrain ?? terrain else { return 0 }
            let f = installation.frame
            let p = (point-f.terrainOrigin)*f.terrainScale
            return grid.height(V(p.x*f.east.x+p.y*f.east.y,p.y*f.east.x-p.x*f.east.y))
        }
        if venue == .auscarts { return melbourneHeight(point) }
        if let venueTerrain {
            if worldCircuit == .portElliot, let siteFrame {
                return venueTerrain.height(siteFrame.portElliotOffset(point))
            }
            return venueTerrain.height(point-mapCenter)
        }
        guard let terrain else { return 0 }
        if worldCircuit == .nuriootpa { return terrain.height(point-mapCenter) }
        if let gp = grandPrix, gp.isStreet { return terrain.height(gp.terrainPoint(point/geographicScale)) }
        guard let frame = siteFrame else { return 0 }
        if venue == .theBend {
            // Invert each layout’s timing-line transform before placing the
            // shared site in ENU. The paddock straight heads NW in the aerial.
            let local = point/frame.scale
            let site = frame.origin + local.x*frame.direction - local.y*left(frame.direction)
            let gp = Self.bendFrame
            let fromAnchor = gp.point(site)-gp.point(V(495,433))
            let along = V(Float(-0.745),Float(0.667))
            return terrain.height(fromAnchor.x*along+fromAnchor.y*left(along))
        }
        // The clockwise timing straight runs slightly west of true north in
        // the aerial. Undo the selected route's scale and direction first.
        let p = point*(Self.monartoScale/frame.scale)*(anticlockwise ? -1 : 1)
        return terrain.height(V(-0.045*p.x-0.999*p.y,0.999*p.x-0.045*p.y))
    }
    private static let bendFrame = Circuit(kartLayout:.bendGP).siteFrame!
    private static let monartoScale = Circuit(kartLayout:.monartoA).siteFrame!.scale
    public func gradient(at point: V) -> V {
        guard hasElevation else { return .zero }
        return V(height(at:point+V(2,0))-height(at:point-V(2,0)),
                 height(at:point+V(0,2))-height(at:point-V(0,2)))*0.25
    }
}
