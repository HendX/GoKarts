import CryptoKit
import Foundation
import RacingCore

// Exact little-endian host fingerprints complement the rounded route CSV.
// Independent channels help isolate geometry, pit and planning regressions.
private struct Samples {
    var data = Data()
    mutating func add(_ values: Float...) {
        for value in values {
            var bits = value.bitPattern.littleEndian
            withUnsafeBytes(of:&bits) { data.append(contentsOf:$0) }
        }
    }
    mutating func section(_ s: Section) {
        add(s.point.x,s.point.y,s.forward.x,s.forward.y)
    }
    var digest: String {
        SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined()
    }
}

struct TrackBaseline {
    var csv = "name,reverse,family,samples,road,barrier_faces,pit_paths_and_rails,grid8,guide\n"

    mutating func record(_ lap: Lap, reverse: Bool, kartFixture: Bool = false) {
        let track = lap.track
        var road = Samples(), faces = Samples(), pits = Samples(), grid = Samples(), guide = Samples()
        road.add(track.length,track.step,track.grip)
        for (index,s) in track.road.enumerated() {
            let station = track.station(index)
            road.section(s)
            road.add(track.width(at:station),track.height(at:s.point,station:station))
            for side: Float in [-1,1] {
                let p = track.barrierPoint(index:index,side:side)
                faces.add(p.x,p.y,track.hasKerb(at:station,side:side) ? 1 : 0)
            }
        }
        for index in 0..<8 {
            let box = track.gridBox(index)
            grid.add(box.station,box.lane,box.length,box.width)
            grid.section(box.section)
        }
        if let pit = lap.pitLane {
            pits.add(pit.halfWidth,Float(pit.branches.count))
            for path in pit.branches {
                pits.add(Float(path.count))
                for s in path { pits.section(s) }
            }
            for rail in pit.rails {
                pits.add(Float(rail.count))
                for p in rail { pits.add(p.x,p.y) }
            }
        }
        for p in lap.samples {
            guide.add(p.station,p.point.x,p.point.y,p.forward.x,p.forward.y,p.speed,
                      p.input.gas,p.input.brake,p.input.steering)
        }
        for time in lap.times { guide.add(time) }
        // The source family is catalogue metadata. Standalone plans do not
        // carry the old constructor, and display text must never identify it.
        let family = kartFixture ? "kart" : track.usesDeck ? "deck" : track.usesSitePlan ? "kart-layout" :
            track.grandPrix != nil ? "gp" : track.worldCircuit != nil || track.scenery?.grounds != nil || track.scenery?.warehouse != nil || track.splitAccess != nil || track.hasCoastalSurvey ? "world" : "kart"
        let name = track.name.replacingOccurrences(of:"\"",with:"\"\"")
        let hashes = [road.digest,faces.digest,lap.pitLane == nil ? "-" : pits.digest,grid.digest,guide.digest]
        csv += "\"\(name)\",\(reverse),\(family),\(track.road.count),"+hashes.joined(separator:",")+"\n"
    }
}
