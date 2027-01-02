import Foundation
import simd
import RacingCore

/// A portal bay is the unit for partitions, doors, services and advertising.
/// The club rooms are recesses beyond the building line, never track furniture.
final class IndoorVenue {
    private(set) var startPanels = [Mesh]()
    func addStartPanel(_ panel: Mesh) { startPanels.append(panel) }
    enum Part: Hashable {
        case fanCap, fanPhone, fanLean
        case fan, camera, power, exit, bollard, fire, chair, table, locker, tool, console, stair
        case charger, duct, sprinkler, airHandler, gate, spareTyre, drum, storedKart, connector, join, stagedElectric
    }
    struct Style {
        let name: String
        let paint, accent, wall, steelwork: P
        let seed: Int
        init(_ t: Circuit) {
            if let h = t.scenery?.finish?.hall {
                (name,paint,accent,wall,steelwork,seed) = (h.label,rgb(h.paint),rgb(h.accent),rgb(h.wall),rgb(h.steelwork),h.seed)
                return
            }
            typealias Scheme = (String,Int,Int,Int,Int,Int)
            let s: Scheme
            switch t.worldCircuit {
            case .thomastown: s = ("THOMASTOWN",0xc92465,0x44becf,0x545867,0x212735,63)
            case .bayswater: s = ("BAYSWATER",0xde5825,0xf2c83a,0x9c5940,0x282833,67)
            case .kingston: s = ("KINGSTON",0xb51e59,0x61efe7,0x535364,0x221c34,41)
            case .moorePark, .mooreSprint, .mooreInfield: s = ("MOORE PARK",0xb228c0,0x14d6f7,0x3a3846,0x242230,49)
            case .oxley: s = ("OXLEY",0xedac15,0xb195ff,0x333345,0x221c34,47)
            case .powerKart: s = ("CANBERRA",0x087c46,0x94e47e,0xc4c3bc,0x352e2c,43)
            case .ozEkarts: s = ("HOLDEN HILL",0x5338ab,0x20efd5,0x454158,0x222237,37)
            case .volt: s = ("VOLT",0x1478bc,0x87f5ee,0x87949c,0x193e55,12)
            case .dubai: s = ("DUBAI",0xcc3829,0xe9b864,0xbbb8ac,0x424951,17)
            case .canary: s = ("CANARY",0x9066df,0x57dfdb,0x505565,0x262736,14)
            case .queenstown: s = ("QUEENSTOWN",0x249892,0xf3ba57,0x909895,0x244141,23)
            default:
                switch t.venue {
                case .hindmarsh: s = ("HINDMARSH",0xd13936,0xfff1de,0xbcbab1,0x793c35,3)
                case .auscarts: s = ("MELBOURNE",0xd45327,0xffc335,0xaab1af,0x34525e,6)
                case .fortWayne: s = ("FORT WAYNE",0xa83137,0xe4ae61,0xbab1a4,0x304052,20)
                case .wandsworth: s = ("WANDSWORTH",0x9855ce,0xff8333,0x494451,0x252335,5)
                case .stratford: s = ("STRATFORD",0x1479b4,0x6beded,0x43485d,0x21273a,4)
                case .bibraLake: s = ("BIBRA LAKE",0x234295,0xc3e840,0x7489af,0x1c2a49,53)
                case .joondalup: s = ("JOONDALUP",0x097367,0xf0c842,0x85a5a8,0x152e37,59)
                case .malaga: s = ("MALAGA",0x58449a,0xade536,0x9291aa,0x252439,61)
                case .braybrook: s = ("BRAYBROOK",0x14517e,0xffab32,0x88a4bb,0x132b44,67)
                case .campbellfield: s = ("CAMPBELLFIELD",0xa63359,0x65e5ca,0xaa8f9f,0x34213a,71)
                case .moorabbin: s = ("MOORABBIN",0x136759,0xe8d552,0x839c90,0x193338,73)
                case .driftCity: s = ("ELIZABETH",0xbad83c,0x43d2c1,0x343739,0x202628,29)
                case .edmonton: s = ("EDMONTON",0xc4373a,0xfeb431,0x888987,0x2e3b4b,8)
                case .warrington: s = ("WARRINGTON",0xe03339,0xf1e5d5,0x686d72,0x293340,19)
                default: s = ("DOCK 12",0x585ac4,0x50def4,0x525e71,0x27354a,2)
                }
            }
            (name,paint,accent,wall,steelwork,seed) = (s.0,rgb(s.1),rgb(s.2),rgb(s.3),rgb(s.4),s.5)
        }
    }

    let mesh: Mesh
    let site: Circuit
    let style: Style
    let grid: HallLighting
    let center, span: V
    let height: Float
    let p1: Bool
    private var nextDecal = 0
    var ventilators: [P] { library[.fan]?.instances?.poses.map(\.point) ?? [] }
    private var library = [Part:Mesh]()
    private(set) var assets = [Mesh]()
    let pit: CircuitPitLane?

    init(_ lap: Lap, mesh: Mesh) {
        self.mesh = mesh
        let t = lap.track.isReversed ? lap.track.reversed() : lap.track
        site = t
        pit = lap.pitLane
        style = Style(t)
        grid = HallLighting(t)
        p1 = t.hasChargingHall
        if let layout = t.hallFixtures {
            center = layout.center
            span = layout.span
            height = layout.height
        } else if p1 {
            center = V(-9.5,10.5)
            span = V(75,79)
            height = 6.6
        } else {
            let dock = t.isDockHall
            center = dock ? V(0,25) : t.mapCenter
            var extent = dock ? V(64,40) : t.mapSpan/2+V(repeating:7.5)
            if let apron = t.compactDeck?.apron {
                for corner in apron.corners {
                    extent = simd_max(extent,abs(corner-center)+V(repeating:2.35))
                }
            }
            if let lane = lap.pitLane {
                for point in lane.path {
                    extent = simd_max(extent,abs(point.point-center)+V(repeating:lane.halfWidth+2.35))
                }
            }
            // The oval needs the depth of the five-row grandstand plus
            // a clear circulation strip between its fence and the pit lane.
            if t.venue == .fortWayne { extent.y += 4.65 }
            span = extent*2
            height = dock ? 9.4 : grid.fixtures.z+0.87
        }
    }

    /// Deterministic variation keyed by bay, independent of traversal order.
    func variation(_ i: Int) -> Float {
        var n = UInt32(truncatingIfNeeded:i &+ style.seed &* 4099)
        n = (n ^ (n>>16)) &* 0x7feb352d
        n = (n ^ (n>>15)) &* 0x846ca68b
        return Float(n & 65535)/65535
    }

    func part(_ key: Part,_ local: P, face: V = V(0,1), range: Float = 80, shadow: Bool = false,
              build: (Mesh)->Void) {
        let asset: Mesh
        if let found = library[key] { asset = found }
        else {
            asset = Mesh()
            build(asset)
            asset.instances = HallInstances(asset,limit:range,annex:p1,edge:site.scenery?.charging?.annexLeft)
            asset.hallCaster = shadow
            library[key] = asset
            assets.append(asset)
        }
        let dir = mesh.right*face.x + mesh.forward*face.y
        asset.instances?.poses.append(HallPose(mesh.world(local),V(dir.x,dir.y)))
    }

    func build(_ track: Circuit) {
        let m = mesh
        m.place()
        if let anchors = site.chargingIsland {
            let bounds = anchors.walls
            for i in bounds.indices {
                let a = bounds[i], b = bounds[(i+1)%bounds.count]
                wall((a+b)/2,left(normalize(b-a)),distance(a,b),side:i)
            }
            m.hindmarshHall(site)
            chargingIsland(anchors)
        } else {
            for (i,dir) in [V(0,-1),V(-1,0),V(0,1),V(1,0)].enumerated() {
                wall(center+dir*span/2,dir,dir.x == 0 ? span.x : span.y,side:i)
            }
        }
        m.place()
        if let station = site.stagingStation { loadingWalk(at:station) }
        services()
        m.ceilingLights(grid)
        trackFurniture(track)
        bridgeBanner(track)
        distantModels()
        m.place()
    }

    /// Keep a continuous silhouette when fine detail falls below useful
    /// screen size. These proxies share the same transform arrays by value.
    func distantModels() {
        for key: Part in [.chair,.duct,.fan,.gate,.power,.exit,.airHandler,.stair,.storedKart] {
            guard let source = library[key]?.instances else { continue }
            let m = Mesh()
            switch key {
            case .chair:
                m.box(P(0,0,0.46),P(0.49,0.46,0.08),style.paint)
                m.box(P(0,0.21,0.69),P(0.46,0.09,0.42),style.paint)
                m.box(P(0,0,0.23),P(0.32,0.25,0.45),graphite)
            case .duct: m.tube(-along*1.5,along*1.5,0.334,rgb(0x9ca8ac),8,material:17)
            case .fan:
                m.box(.zero,P(1.75,0.2,1.75),rgb(0x677073))
                m.tube(.zero,-along*0.15,0.795,graphite,10)
            case .gate:
                m.box(up*0.71,P(0.36,0.24,1.29),graphite)
                m.box(up*1.36,P(0.54,0.39,0.71),style.paint)
            case .power: m.box(up*1.47,P(1.19,0.34,1.46),rgb(0x969f9e))
            case .exit:
                m.box(P(0,-0.16,1.1),P(1.16,0.11,2.2),graphite)
                m.box(P(0,-0.24,2.52),P(0.92,0.25,0.32),rgb(0x009058),22)
            case .airHandler: m.box(.zero,P(1.94,0.58,1.15),steel)
            case .stair:
                m.tube(.zero,P(-4.59,0,3.14),0.26,steel,6)
            case .storedKart:
                m.box(up*0.2,P(1.17,1.64,0.23),graphite)
                m.box(P(0,-0.74,0.27),P(1.22,0.28,0.16),style.paint)
            default: continue
            }
            m.instances = HallInstances(m,limit:source.limit,annex:p1,edge:site.scenery?.charging?.annexLeft,distant:true)
            m.instances?.poses = source.poses
            assets.append(m)
        }
    }

    func wall(_ mid: V,_ outward: V,_ width: Float,side: Int) {
        let m = mesh, s = style
        let bays = max(1,Int(ceil(width/(p1 ? 7.6 : 9))))
        let pitch = width/Float(bays)
        let top: Float = p1 ? 7.2 : height
        let key = side*101+s.seed
        // Night-only styling on existing steelwork. Long runs, paired
        // uprights or split beams, with a four-bay colour progression.
        let pattern: Int
        if let warehouse = site.scenery?.warehouse { pattern = warehouse.pattern }
        else { switch site.worldCircuit {
        case .bayswater,.kingston: pattern = 0
        case .powerKart,.thomastown: pattern = 1
        case .moorePark,.mooreInfield,.mooreSprint,.oxley: pattern = 2
        default: pattern = s.seed % 3
        } }
        var lastPrint = -3
        // Sight lines along the grid and back straight terminate at occupied
        // bays. Keep the P1 pit annex, long lift corner and shutter end distinct.
        let gallery: Int?
        if p1 {
            gallery = side == 2 ? 0 : side == 6 ? 2 : nil
        } else {
            let target = site.section(site.stagingStation ?? 0).point
            let bay = Int((dot(target-mid,V(outward.y,-outward.x))+width/2)/pitch)
            gallery = site.stagingStation != nil && side == 1 ? max(0,min(bays-3,bay-1)) : side == 3 ? max(0,min(bays-3,bay-1)) : side == 2 && site.stagingStation == nil && !site.hasOvalSeating ? bays/2-1 : nil
        }
        m.place(mid,outward)
        if outward.y == 0 {
            let ridge = p1 ? (14-mid.y)*(-outward.x) : 0
            let crest: Float = p1 ? 9.4 : height+1.35
            m.tri(P(-width/2,0,top),P(width/2,0,top),P(max(-width/2,min(width/2,ridge)),0,crest),s.wall,8)
            if p1 { m.box(P(0,0,7.62),P(width,0.16,0.88),s.wall,8) }
        }
        for i in 0..<bays {
            let x = (Float(i)+0.5)*pitch-width/2
            let light = Float(pattern*4+(i+key)%4)
            let pt = mid+V(outward.y,-outward.x)*x
            m.place(pt,outward)
            if let g = gallery, i>=g && i<g+3 {
                if i==g {
                    m.place(pt+V(outward.y,-outward.x)*pitch,outward)
                    club(width:3*pitch,workshop:p1 ? side==6 : side==2)
                }
                m.place(pt,outward)
                m.box(P(0,0,(top+6.1)/2),P(pitch,0.21,top-6.1),s.wall,8)
                column(-pitch/2,top,light:light)
                continue
            }
            let gridWall = p1 && side == 0
            let tint = (gridWall ? rgb(0x525451) : s.wall)*(0.965+variation(i+key)*0.052)
            m.box(P(0,0,1.57),P(pitch+0.01,0.21,3.36),tint,9,bayLight:light)
            m.box(P(0,0,(3.25+top)/2),P(pitch+0.01,0.21,top-3.25),tint*0.92,8,bayLight:light)
            m.box(P(0,-0.12,0.40),P(pitch,0.10,0.83),rgb(0x535b60),9)
            if gridWall {
                for j in 1...6 {
                    m.box(P(0,-0.107,0.82+Float(j)*0.39),P(pitch,0.008,0.012),graphite,9)
                }
            } else {
                m.box(P(0,-0.13,0.96),P(pitch,0.065,0.21),s.paint,18)
                m.box(P(0,-0.125,1.15),P(pitch,0.06,0.044),s.accent)
            }
            m.box(P(0,-0.14,3.24),P(pitch,0.09,0.105),s.steelwork,18,bayLight:light)
            column(-pitch/2,top,light:light)
            let phase = (i+key)%8
            let mural = p1 && side==7 && i>=bays-2
            let loading = p1 ? (side==7 && i==2 || side==5 && i==bays-2) : i==1 && side<2 || phase==3 && bays>10
            if mural {
                if i==bays-2 {
                    m.place(pt+V(outward.y,-outward.x)*(pitch/2),outward)
                    racingMural(2*pitch)
                }
                continue
            }
            let upper = site.usesDeck && (height>10 || (!loading && phase != 1 && phase != 6 && phase != 4))
            if upper { upperTier(pitch,index:i,side:side) }
            if loading {
                roller(pitch,i+1)
            } else if p1 && side==0 && abs(pt.x)<pitch/2 {
                // The reel and its drop line have a separate position at the timing line.
                returnGrille()
            } else if phase==1 || (i == bays-1 && bays>3 && phase != 2) {
                emergency()
            } else if phase==4 || phase==6 || (p1 && side==1) {
                technicalBay(phase==4)
            } else if ((site.scenery?.warehouse != nil && site.camberedIsland == nil && !site.hasOvalSeating && !site.isDockHall) || site.worldCircuit != nil) && phase==0 {
                featureBay(pitch)
            } else if phase==0 || phase==5 {
                wallBrand(pitch,number:side+1)
            } else if i-lastPrint >= 2 && nextDecal < (p1 ? 7 : 8) && pitch >= 5 {
                // Only blank bays. Keep the venue lettering, exits and sight lines intact.
                // The Hindmarsh mural already carries print 5.
                let design = site.scenery?.finish?.hall?.prints[nextDecal]
                    ?? site.wallPrint(nextDecal)
                emuDecal(pitch,design:design)
                nextDecal += 1
                lastPrint = i
                // Dress only flat, clear bays. Keep pit access, neighbouring
                // shutters, corners, mezzanine supports and the annex free.
                let apron = pt-outward*1.55
                if i > 0 && i+1 < bays && pitch >= 6 && !site.usesDeck &&
                    !site.hasOvalSeating && (!p1 || pt.y > 5) &&
                    free(apron,margin:3.4) {
                    if nextDecal.isMultiple(of:2) {
                        m.box(P(0,-1.37,0.11),P(4.84,2.39,0.22),graphite,18)
                        railing(-2.35,2.35,-2.49,0.22)
                        fence(-2.35,2.35,y:-2.48,base:0.22,top:1.33)
                        spectators(P(0,-2.06,0.22),group:nextDecal)
                        m.box(P(0,-2.56,0.54),P(4.7,0.08,0.56),s.paint,18)
                        m.word("EMU KARTS",P(0,-2.61,0.54),0.36,white)
                    } else {
                        storageKart(P(-1.07,-1.49,0.53))
                        toolChest(P(1.12,-0.68,0))
                        for d: Float in [-1,1] { bollard(P(d*2.32,-2.6,0)) }
                        m.box(P(0,-2.64,0.011),P(4.55,0.095,0.012),s.accent)
                    }
                }
            } else {
                for d: Float in [-1,1] {
                    m.tube(P(-pitch*0.47*d,-0.21,1.28),P(pitch*0.47*d,-0.21,top-0.17),0.034,s.steelwork,6,material:18)
                }
            }
            if (!upper || height>10) && !loading && phase != 2 && phase != 7 {
                if phase==6 || phase==1 { fan(at:P(0,-0.22,top-1.55)) }
                else { clerestory(pitch,top-1.55) }
            }
            if phase==1 || phase==6 { camera(at:P(-pitch/2,-0.49,3.72)) }
        }
        m.place(mid,outward)
        // A continuous riser-fed pipe and cable ladder above the fitout.
        for j in 0...2 {
            let z = top-0.55+Float(j)*0.109
            m.tube(P(-width/2,-0.43,z),P(width/2,-0.43,z),j==0 ? 0.047 : 0.028,j==0 ? rgb(0xa43f31) : steel,7,material:18)
        }
        for i in 0..<bays {
            let x = -width/2+Float(i)*pitch
            m.box(P(x,-0.42,top-0.47),P(0.085,0.22,0.45),s.steelwork,18)
        }
        m.place()
    }
}

extension IndoorVenue {
    /// Garran 96–110 s and onboard 33–35 s. Local +Y follows the final
    /// straight. Only the side and ordering are known. No access path.
    private func loadingWalk(at station: Float) {
        let m = mesh
        let straight = site.section(station)
        m.place(straight.across(-site.wallOffset),straight.forward)
        defer { m.place() }
        m.box(P(3.45,0,-0.052),P(5.85,25,0.08),rgb(0x98958d),4)
        // Raised loading walk with metal nosing and repeated tread plates.
        m.box(P(1.12,0,0.144),P(0.88,20,0.29),graphite)
        for i in -10..<10 {
            let y = Float(i)+0.5
            m.box(P(1.12,y,0.306),P(0.93,0.984,0.047),alloy,17)
            m.box(P(0.65,y,0.265),P(0.02,0.98,0.041),steel,17)
        }
        for y: Float in [-10,0,10] {
            m.box(P(0.95,y,height/2),P(0.22,0.22,height),white,18)
            m.mould(P(0.95,y,0.81),P(0.36,0.36,0.95),graphite)
            for i in 0..<4 {
                m.box(P(0.833,y,1.47+Float(i)*0.14),P(0.02,0.235,0.077),style.paint)
            }
        }
        for i in -4...4 {
            let y = Float(i)*2.17
            m.box(P(2.45,y-1.05,0),P(1.59,0.043,0.01),white)
            part(.stagedElectric,P(2.46,y,-0.01),range:60,shadow:true) { b in
                let green = rgb(0x09ad54)
                b.mould(up*0.153,P(1.23,1.85,0.19),rubber)
                b.mould(up*0.24,P(1.13,1.72,0.12),carbon)
                b.mould(P(0,-0.27,0.37),P(0.42,0.45,0.15),graphite)
                b.mould(P(0,-0.48,0.61),P(0.4,0.124,0.61),ink)
                for side: Float in [-1,1] {
                    b.mould(P(side*0.44,0,0.34),P(0.25,0.87,0.18),graphite)
                    b.mould(P(side*0.44,0,0.436),P(0.18,0.64,0.022),green)
                    b.tube(P(side*0.22,-0.45,0.32),P(side*0.145,-0.58,1.18),0.034,graphite)
                    for dy: Float in [-0.5,0.5] {
                        b.tube(P(side*0.36,dy,0.145),P(side*0.55,dy,0.145),0.145,rubber,12)
                    }
                }
                b.mould(P(0,-0.58,1.13),P(0.34,0.099,0.2),graphite)
                b.tube(P(0,0.76,0.27),P(0,0.33,0.55),0.12,green,8,end:0.15)
                b.tube(P(0,0.33,0.55),P(0,0.21,0.63),0.164,ink,14)
            }
        }
    }
}

extension Circuit {
    func wallPrint(_ index: Int) -> Int {
        // The charging hall reserves design five for the mural.
        if hasChargingHall { return index >= 5 ? index+1 : index }
        return (index + (underpass != nil ? 4 : stagingStation != nil ? 2 : 6)) % 8
    }
}
