import AppKit
import simd
@testable import Apex
@testable import RacingCore

/// Probe rendered ground triangles, including the joints between mesh pitches.
/// The CSV is a consistency check against source samples, not surveyed truth.
@main enum DistrictReview {
    static func main() throws {
        let output = URL(fileURLWithPath:CommandLine.arguments[1])
        let track = Circuit(world:.portElliot)
        let frame = track.siteFrame!, grid = District.port!
        let eye = V(37,30), eyeZ = grid.height(eye)+0.96
        let start = ProcessInfo.processInfo.systemUptime
        let mesh = Mesh()
        precondition(mesh.districtGround(track,tint:rgb(0x869161),recess:-0.16))
        mesh.followGround(track)
        let time = ProcessInfo.processInfo.systemUptime-start
        print("Port terrain, housing, roads and canopy:",mesh.vertices.count/3,"triangles",mesh.vertices.count*MemoryLayout<Vertex>.stride,"bytes",time*1000,"ms warm (field loaded)")
        let vertices = mesh.vertices
        let tiles = stride(from:0,to:vertices.count,by:3).filter { vertices[$0].color.w == 2 }
        print(tiles.count,"ground triangles")
        func height(_ p: V) -> Float? {
            func xyz(_ i: Int) -> P {
                let a = vertices[i].position
                return P(a.x,a.y,a.z)
            }
            for i in tiles {
                let a = xyz(i), b = xyz(i+1), c = xyz(i+2)
                if p.x < min(a.x,b.x,c.x)-0.001 || p.x > max(a.x,b.x,c.x)+0.001 ||
                   p.y < min(a.y,b.y,c.y)-0.001 || p.y > max(a.y,b.y,c.y)+0.001 { continue }
                let u = b-a, v = c-a, r = ground(p)-a
                let det = cross(u,v).z
                let s = cross(r,v).z/det, t = cross(u,r).z/det
                if s >= -0.0001 && t >= -0.0001 && s+t <= 1.0001 { return a.z+s*u.z+t*v.z+0.16 }
            }
            return nil
        }
        var csv = "view,distance_m,east_m,north_m,source_m,mesh_m,mesh_minus_source_m,previous_clamped_field_m,ground_sight_deg\n"
        for (name,dir) in [("N",V(0,1)),("S",V(0,-1)),("E",V(1,0)),("W",V(-1,0))] {
            for metres in stride(from:0,through:name == "N" ? 4032 : 2208,by:6) {
                let point = eye+dir*Float(metres), world = frame.portElliotPoint(point)
                let generated = height(world)!, source = District.coastHeight(point,grid:grid)
                let elevation = atan2(generated-eyeZ,Float(metres))*180 / Float.pi
                let values = [point.x,point.y,source,generated,generated-source,track.height(at:world),elevation]
                csv += name+",\(metres),"+values.map { String(format:"%.4f",$0) }.joined(separator:",")+"\n"
            }
        }
        try csv.write(to:output.appendingPathComponent("port-profile.csv"),atomically:true,encoding:.utf8)
        let town = District.town!
        print(town.buildings.count,"buildings",town.streets.count,"road segments",town.canopy.count,"plants")
    }
}
