import Foundation
import CryptoKit
@testable import Apex
@testable import RacingCore

extension CircuitID {
    static var migrationInventory: [CircuitID] {
        let fixtures: [CircuitID] = [.kart(.indoor),.kart(.outdoor),.kart(.saltpan)] + GrandPrix.allCases.map(CircuitID.gp)
        return all + fixtures.filter { !all.contains($0) }
    }

    var isComplex: Bool {
        guard case .layout(let layout) = self else { return false }
        return layout.venue == .theBend
    }

    // Group by construction capabilities here only. No venue identity reaches
    // the new compiler or the shared procedural builders.
    var openGrounds: WorldCircuit? {
        guard case .world(let w) = self else { return nil }
        switch w {
        case .suzuka,.asum,.lonato,.trackhouse,.algarve,.kranji,.genk,.killarney,
             .bahrain,.leMans,.granja,.wackersdorf: return w
        default: return nil
        }
    }
    var warehouse: WorldCircuit? {
        guard case .world(let w) = self else { return nil }
        if w.isVictorianPlan || w.isMoorePark || [.kingston,.oxley,.canary,.volt,.dubai,.queenstown].contains(w) { return w }
        return nil
    }

    var localGrounds: Bool {
        switch self {
        case .world(let w): w.southern || w.evanston || w == .mallala || w == .kartmania
        case .kart(.outdoor), .kart(.saltpan): true
        default: false
        }
    }
    var hasFitout: Bool { self == .kart(.indoor) || self == .kart(.fortWayne) }

    var rentalFeatures: Bool {
        switch self {
        case .kart(.auscarts), .world(.powerKart), .world(.ozEkarts), .deck(.driftCity), .world(.kartmania): true
        default: false
        }
    }

    var referenceTerrain: CircuitTerrainStore.Site? {
        let site: CircuitTerrainStore.Site?
        switch self {
        case .layout: site = isMonarto ? .monarto : .bend
        case .world(.nuriootpa): site = .nuriootpa
        default: site = hasTerrain ? .adelaide : nil
        }
        return site
    }

    func referenceCircuit(_ reverse: Bool) -> Circuit {
        return circuit(reverse:reverse,terrain:referenceTerrain.flatMap { CircuitTerrainStore.bundledGrid($0) })
    }

    // Both Adelaide fixtures describe the same street venue.
    var migrationSite: String {
        if case .gp(let route) = self, route.isStreet { return "Adelaide" }
        return siteName
    }
    static func slug(_ label: String) -> String {
        label.folding(options:[.diacriticInsensitive],locale:Locale(identifier:"en_US_POSIX"))
            .lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator:"-")
    }
    var siteID: String { Self.slug(migrationSite) }
    var layoutID: String { Self.slug(name) }
    var directions: [Bool] { allowsReverse && Self.all.contains(self) ? [false,true] : [false] }
}

func makeCourse(_ t: Circuit,_ event: CircuitID) -> Course {
    if t.isFormulaCircuit { return Course(formula:t,setup:FormulaSetup()) }
    let vehicle = t.sessionRules?.vehicle ?? event.recommended
    return Course(track:t,vehicle,versus:vehicle)
}

// Hash the actual triangle stream including packed UVs and surface attributes.
// Vertices, HallPose and VenueEmitter consist exclusively of aligned float4s.
func signature<T>(_ items: [T]) -> String {
    items.withUnsafeBytes { SHA256.hash(data:$0).map { String(format:"%02x",$0) }.joined() }
}

func batches(_ c: Course) -> [(String,Mesh)] {
    var list = [("landscape",c.landscape),("roof",c.roof),("running",c.runningLights),
                ("paused",c.pausedLights),("map",c.mapEdges),("line",c.line)]
    for (name,group) in [("hall",c.hallAssets),("floor",c.floorAssets),("start",c.startPanels)] {
        for (i,m) in group.enumerated() { list.append(("\(name)-\(i)",m)) }
    }
    return list
}

func manifest(_ course: Course) -> String {
    var result = "batch,vertices,instances,emitters,material_codes,mesh,poses,lights,flags\n"
    for (key,m) in batches(course) {
        let poses = m.instances?.poses ?? []
        let codes = Set(m.vertices.lazy.map { $0.color.w.bitPattern }).sorted().map { String($0,radix:16) }.joined(separator:" ")
        let flags = "\(m.hallCaster) \(m.mappedHorizon) \(m.instances?.annex ?? false) \(m.instances?.distant ?? false) \(m.instances?.limit ?? 0)"
        result += "\(key),\(m.vertices.count),\(poses.count),\(m.emitters.count),\(codes),\(signature(m.vertices)),\(signature(poses)),\(signature(m.emitters)),\(flags)\n"
    }
    return result
}

// The rental benchmark overshoots Formula braking zones. Use the preview
// controller with a speed margin for repeatable inspection, never race AI.
extension P1Benchmark {
    func authoringLaps(count: Int, observe: ((Drive) -> Void)? = nil) -> [DrivenLap] {
        let formula = lap.vehicle == .formula
        return drivenLaps(count:count,previewPilot:formula,targetScale:formula ? 0.65 : nil,observe:observe)
    }
}
