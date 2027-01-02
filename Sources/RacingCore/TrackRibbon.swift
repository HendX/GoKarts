import Foundation

extension TrackDocument {
    /// Lossless intermediate profile for an existing sampled route. This is a
    /// component, never sufficient on its own to admit a venue to a race.
    public struct Ribbon: Codable, Equatable, Sendable {
        public let length, step, grip: Float
        public let surface, environment: String
        public let reversible: Bool
        public let rotateReverseFrame: Bool
        /// x, y, tangent x/y. Ordinal 0 is the timing origin.
        public let centre: [SIMD4<Float>]
        public var forwardSections: [Section] {
            centre.map { Section(point:V($0.x,$0.y),forward:V($0.z,$0.w)) }
        }
        /// Width, centre elevation, positive and negative normal barrier distances.
        public let cross: [SIMD4<Float>]
        /// Uninterpolated deck height, bank and width. Empty for ground tracks.
        public let deck: [SIMD3<Float>]
        public let bends: [Corner]
        public let reverseBends: [Corner]
        public let lights: [Light]

        public struct Light: Codable, Equatable, Sendable {
            public let batch: String
            public let center, axis: SIMD4<Float>
            public let reverseCenter, reverseAxis: SIMD4<Float>?
            func resolved(_ reverse: Bool) -> Self {
                guard reverse else { return self }
                return .init(batch:batch,center:reverseCenter ?? center,axis:reverseAxis ?? axis,
                             reverseCenter:nil,reverseAxis:nil)
            }
        }

        func validate() throws {
            let n = centre.count
            guard (16...16384).contains(n), n == cross.count,
                  deck.isEmpty || deck.count == n,
                  (0.01...5).contains(step), length == Float(n)*step || step == length/Float(n),
                  (0.1...3).contains(grip), KartSurface(rawValue:surface) != nil,
                  ["Indoor","Outdoor","Hybrid"].contains(environment),
                  reversible || !rotateReverseFrame, !bends.isEmpty, bends.count <= 256, reversible == !reverseBends.isEmpty,
                  reverseBends.count <= 256, lights.count <= 4096 else {
                throw Issue("Inconsistent ribbon dimensions, direction or surface")
            }
            for i in centre.indices {
                let a = centre[i], b = centre[(i+1)%n], c = cross[i]
                let dx = b.x-a.x, dy = b.y-a.y
                guard abs(a.x) <= 100000, abs(a.y) <= 100000,
                      abs(a.z*a.z+a.w*a.w-1) < 0.001,
                      dx*dx+dy*dy <= 1.22*step*step, dx*dx+dy*dy > 0,
                      (1...100).contains(c.x), abs(c.y) < 10000,
                      (0.1...500).contains(c.z), (0.1...500).contains(c.w) else {
                    throw Issue("Invalid road or barrier at sample \(i)")
                }
                if !deck.isEmpty {
                    let d = deck[i]
                    guard abs(d.x) < 1000, abs(d.y) < 2, (1...100).contains(d.z) else {
                        throw Issue("Invalid deck at sample \(i)")
                    }
                }
            }
            for bend in bends + reverseBends {
                guard bend.start.isFinite, bend.end.isFinite, bend.apex.isFinite,
                      bend.radius.isFinite, abs(bend.sign) == 1, bend.name.count <= 128 else {
                    throw Issue("Invalid bend")
                }
            }
            for source in lights {
                guard reversible || (source.reverseCenter == nil && source.reverseAxis == nil) else {
                    throw Issue("Reverse light without direction")
                }
                for l in [source,source.resolved(true)] {
                    guard !l.batch.isEmpty, l.batch.count <= 64, l.axis.w == 1,
                          (0..<4).allSatisfy({ l.axis[$0].isFinite && l.center[$0].isFinite }) else {
                        throw Issue("Invalid emitter")
                    }
                }
            }
        }
    }

    public struct SampledRoad {
        public let sections: [Section]
        public let bends: [Corner]
        public let cross: [SIMD4<Float>]
        public let deck: [SIMD3<Float>]
        public let lights: [Ribbon.Light]
    }

    /// Reverse about the beam, swapping left and right. The floating-point
    /// samples themselves must never be resampled during migration.
    public func compileRoad(layout id: String, reverse: Bool = false) throws -> SampledRoad {
        try validate()
        guard let r = layouts.first(where: { $0.id == id })?.ribbon, !reverse || r.reversible else {
            throw Issue("Missing sampled layout or direction")
        }
        let order = r.centre.indices.map { reverse && $0 != 0 ? r.centre.count-$0 : $0 }
        let sections = order.map { i -> Section in
            let s = r.centre[i], f = V(s.z,s.w)
            let p = V(s.x,s.y)
            if reverse && r.rotateReverseFrame {
                // Match the site frame's reflected Y dot product, including
                // the sign of zero at the beam and along the start straight.
                return Section(point:V(0-p.x,-(0+p.y)),forward:f)
            }
            return Section(point:p,forward:reverse ? -f : f)
        }
        let profile = order.map { i -> SIMD4<Float> in
            let c = r.cross[i]
            return reverse ? .init(c.x,c.y,c.w,c.z) : c
        }
        let decks = r.deck.isEmpty ? [] : order.map { i -> SIMD3<Float> in
            let d = r.deck[i]
            return reverse ? .init(d.x,-d.y,d.z) : d
        }
        return SampledRoad(sections:sections,bends:reverse ? r.reverseBends : r.bends,
                           cross:profile,deck:decks,lights:r.lights.map { $0.resolved(reverse) })
    }
}
