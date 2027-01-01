import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

extension Vehicle {
    /// Half length and half width in metres. One footprint for both the
    /// contact solver and driver proximity display.
    public var contactHalfSize: V {
        self == .formula ? V(2.25,0.98) : V(1.02,0.70)
    }
}

/// Separating axes for two oriented car footprints. At 120 Hz even a
/// head-on closing speed of 190 m/s travels less than a Formula car length.
public struct CarContact {
    public let separation, impulse, impulseB: V  // velocity changes for the two cars
    public let closing, angularImpulseA, angularImpulseB: Float

    public init?(_ a: Pose, velocity va: V, _ b: Pose, velocity vb: V, vehicle: Vehicle, track: Circuit? = nil, yawA: Float = 0, yawB: Float = 0, massA: Float = 1, massB: Float = 1) {
        guard massA > 0, massB > 0, massA.isFinite, massB.isFinite else { return nil }
        let long = vehicle.contactHalfSize.x, wide = vehicle.contactHalfSize.y
        let delta = a.point-b.point
        guard length_squared(delta) < 4*(long*long+wide*wide) else { return nil }
        if let track, track.deckRoute != nil,
           abs(track.height(at:a.point,station:a.station)-track.height(at:b.point,station:b.station)) > 1.25 { return nil }
        let sideA = left(a.forward), sideB = left(b.forward)
        var normal = sideA, depth = Float.infinity
        for axis in [a.forward,sideA,b.forward,sideB] {
            let extent = long*(abs(dot(axis,a.forward))+abs(dot(axis,b.forward)))
                       + wide*(abs(dot(axis,sideA))+abs(dot(axis,sideB)))
            let signed = dot(axis,delta), overlap = extent-abs(signed)
            guard overlap > 0 else { return nil }
            if overlap < depth { depth = overlap; normal = signed >= 0 ? axis : -axis }
        }
        // Midpoint of the contact patch along the common bumper face. A
        // square rear tap acts through the centre; clipping a corner has a
        // lever arm. Use relative coordinates to retain precision on long circuits.
        let tangent = left(normal)
        func supportSpan(_ forward: V, side: V, toward: V, center: V) -> ClosedRange<Float> {
            var mid = dot(center,tangent), half: Float = 0
            for (axis,size) in [(forward,long),(side,wide)] {
                let alignment = dot(toward,axis), extent = dot(axis,tangent)*size
                if abs(alignment) < 0.025 { half += abs(extent) }
                else { mid += alignment > 0 ? extent : -extent }
            }
            return (mid-half)...(mid+half)
        }
        let aSpan = supportSpan(a.forward,side:sideA,toward:-normal,center:.zero)
        let bSpan = supportSpan(b.forward,side:sideB,toward:normal,center:-delta)
        let patch = (max(aSpan.lowerBound,bSpan.lowerBound)+min(aSpan.upperBound,bSpan.upperBound))/2
        let leverA = -patch, leverB = -(patch+dot(delta,tangent))
        let inverseInertia: Float = 3/(long*long+wide*wide)
        closing = max(0,-(dot(va-vb,normal)+yawA*leverA-yawB*leverB))
        let inverseA = 2*massB/(massA+massB), inverseB = 2*massA/(massA+massB)
        // Both cars use the same world-space patch. The tangential impulse
        // acts at the middle of the penetration along the separating axis.
        let reachA = long*abs(dot(normal,a.forward))+wide*abs(dot(normal,sideA))
        let ta = depth*0.5-reachA, tb = ta+dot(delta,normal)
        let slip = dot(va-vb,tangent)+yawA*ta-yawB*tb
        let nn = 2+(inverseA*leverA*leverA+inverseB*leverB*leverB)*inverseInertia
        let nt = (inverseA*leverA*ta+inverseB*leverB*tb)*inverseInertia
        let tt = 2+(inverseA*ta*ta+inverseB*tb*tb)*inverseInertia
        let kick = KartContacts.reaction(closing:closing,slip:-slip,nn:nn,nt:nt,tt:tt,
                                         friction:0.16,restitution:0.04)
        angularImpulseA = (leverA*kick.normal+ta*kick.friction)*inverseInertia*inverseA
        angularImpulseB = -(leverB*kick.normal+tb*kick.friction)*inverseInertia*inverseB
        separation = normal*((depth+0.002)*0.5)
        let change = normal*kick.normal+tangent*kick.friction
        impulse = change*inverseA
        impulseB = -change*inverseB
    }
}
