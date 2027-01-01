import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

public enum GrandPrix: String, CaseIterable, Sendable {
    case adelaide = "Adelaide GP"
    case adelaideMoto = "Adelaide MotoGP 2027"
    case gulf = "Gulf Coast Raceway"

    public var description: String {
        switch self {
        case .adelaide: "1985–95 · 3.780 km"
        case .adelaideMoto: "2027 proposed layout · 4.130 km"
        case .gulf: "Coastal circuit · 2.640 km"
        }
    }
    public var isStreet: Bool { self != .gulf }
    var length: Float { self == .adelaideMoto ? 4130 : self == .adelaide ? 3780 : 2640 }
    var width: Float { isStreet ? 12 : 14 }
    private var grid: (origin: V,forward: V) {
        let first = self == .adelaideMoto ? V(262,-584) : V(-118,156)
        let final = self == .adelaideMoto ? V(249,-44) : V(220,-290)
        let forward = normalize(first-final)
        // The new timing stripe sits partway along the Victoria Park straight.
        let stripe = self == .adelaideMoto ? V(252,-165) : .zero
        return (first + forward*dot(stripe-first,forward),forward)
    }
    func terrainPoint(_ p: V) -> V {
        let g = grid
        return g.origin + p.x*g.forward + p.y*left(g.forward) + V(233,-303)
    }

    var layout: [(Float, Float, Float, String)] {
        if self == .gulf {
            return [(250,0,40,"Beacon"),(296,95,62,"Headland"),(224,170,35,"Inlet"),
                    (178,155,38,"East Esses"),(121,209,48,"West Esses"),(18,239,76,"Salt Marsh"),
                    (-155,229,53,"Dunes"),(-231,148,31,"Jetty"),(-124,116,27,"Cove"),
                    (-128,71,28,"Sandbar"),(-227,50,19,"Breakwater"),(-207,0,33,"Home")]
        }
        // Tangent intersections in local east/north metres, fitted to the
        // 1985–95 geographic trace. See Tools/Adelaide-Track-Notice.txt.
        let junctions: [(Float, Float, Float, String)]
        if self == .adelaideMoto {
            // Centreline tangencies fitted to the 15-turn plan, registered to
            // the historic Stag junction and Rundle / Dequetteville bearings.
            // Empty names shape the road between numbered turns.
            junctions = [
                (262,-584,30,"Parklands hairpin"),(96,-374,169,"South sweep"),
                (134,-152,135,"Parklands return"),(-85,137,22,"Senna entry"),
                (-145,146,18,"Senna exit"),(-202,279,59,"Wakefield crossing"),
                (-367,275,46,"Parklands link"),(-708,612,20,"Bartels approach"),
                (-752,603,17,""),(-802,607,20,"East Terrace approach"),(-816,688,30,""),
                (-818,808,25,"Stag Corner"),(-468,831,30,"Brewery Bend"),
                (-376,773,135,""),(273,211,22.5,"Brabham hairpin"),
                (200,175,33,"Park return"),(217,107,144,"Park return"),
                (315,-22,15,"Grandstand kink"),(249,-44,51,"Pit straight")
            ]
        } else {
            junctions = [
                (-118,156,21,"Senna Chicane"),(-149,151,18,"Chicane Exit"),(-249,216,38,"Wakefield Road"),
                (-558,197,13,"East Terrace"),(-567,360,15,"Flinders Street"),(-723,350,15,"East Terrace North"),
                (-732,543,85,"Banana Bend"),(-799,604,49,"Fruit Markets"),(-818,808,14,"Stag Corner"),
                (-457,832,85,"Brewery Bend"),(-410,856,22,"Brewery Bend"),(-376,773,97,"Brewery Bend"),
                (273,211,16,"Brabham Hairpin"),(72,242,28,"Park Entry"),(12,172,22,"Victoria Park"),
                (61,53,55,"Racecourse"),(209,-85,78,"Park Sweeper"),(220,-290,16,"Racetrack Hairpin")
            ]
        }
        let (origin,forward) = grid
        return junctions.map { x,y,r,name in
            let delta = V(x,y)-origin
            return (dot(delta,forward),dot(delta,left(forward)),r,name)
        }
    }
}

extension Circuit {
    /// Both Adelaide layouts use one venue frame. The proposed pit straight
    /// runs towards the right on the published circuit diagram (south).
    public func adelaideDiagramPoint(_ point: V) -> V? {
        guard let gp = grandPrix, gp.isStreet else { return nil }
        let metres = gp.terrainPoint(point/geographicScale)
        return V(-metres.y,-metres.x)
    }
}
