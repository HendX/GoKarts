import Foundation
import simd
@testable import RacingCore

// Fixed-step straight-wall strikes, independent of frame scheduling.
// One SVG second represents 1/6 s of driving. The red line is the impulse,
// cyan is the inward normal, and the white tick identifies the nose.
@main struct WallReview {
    static func main() throws {
        let folder = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let track = Circuit(.indoor)
        var csv = "kart,angle_deg,initial_mps,tick,material,x,y,nx,ny,vx_before,vy_before,vx_after,vy_after,yaw_before,yaw_after,Jx_Ns,Jy_Ns,depth_m,loss_J,duration_s\n"
        for vehicle: Vehicle in [.electric,.four,.rt8,.two] {
            let lap = Lap(track,vehicle)
            for degrees: Float in [5,15,30,45,90] {
                for speed: Float in [1,6,12,18] {
                    let a = degrees * .pi/180
                    let extent = vehicle == .electric ? ElectricFootprint.lateralExtent(along:cos(a),across:sin(a)) : 0.44*cos(a)+0.66*sin(a)+0.24
                    var pose = lap.pose(at:4)
                    pose.point = track.section(4).across(track.wallOffset-extent-0.002)
                    pose.forward = unit(a)
                    var d = Drive(lap,start:pose,speed:speed)
                    let replay = vehicle == .electric && speed == 12
                    var frames = ""
                    for tick in 0..<120 {
                        d.advance(1/120,Controls(),digital:false)
                        if let h = d.wallStrike {
                            let values: [Float] = [h.point.x,h.point.y,h.inward.x,h.inward.y,h.before.x,h.before.y,h.after.x,h.after.y,h.yawBefore,h.yawAfter,h.impulse.x,h.impulse.y,h.penetration,h.lostJoules,d.continuousWallSeconds]
                            csv += "\(vehicle.rawValue),\(degrees),\(speed),\(tick),\(h.material),"+values.map { String($0) }.joined(separator:",")+"\n"
                        }
                        if replay {
                            func project(_ v: V) -> V { V(110,64)+(v-V(pose.point.x,track.wallOffset))*V(60,-60) }
                            let p = project(d.pose.point)
                            let r = -atan2(d.pose.forward.y,d.pose.forward.x)*180/Float.pi
                            frames += """
                            <g visibility="hidden"><set attributeName="visibility" to="visible" begin="\(Double(tick)/20)s;loop.begin+\(Double(tick)/20)s" dur="0.05s"/>
                            <g transform="translate(\(p.x) \(p.y)) rotate(\(r))"><rect x="-61" y="-42" width="122" height="84" rx="14" fill="#13796d" stroke="#fce6bf"/><path d="M30 0H57" stroke="white" stroke-width="5"/></g>
                            """
                            if let h = d.wallStrike {
                                let start = project(h.point)
                                for (v,color) in [(h.inward,"cyan"),(h.impulse/150,"#ff5522")] {
                                    let end = project(h.point+v)
                                    frames += """
                                    <path d="M\(start.x) \(start.y)L\(end.x) \(end.y)" stroke="\(color)" stroke-width="3"/>
                                    """
                                }
                            }
                            frames += "</g>"
                        }
                    }
                    if replay {
                        let svg = """
                        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 980 310">
                        <rect width="980" height="310" fill="#13191c"/><path d="M0 64H980" stroke="#f5aa44" stroke-width="3"/>
                        <text x="25" y="36" fill="white" font-family="sans-serif">\(Int(degrees))° · 12 m/s · 1/6 speed</text>
                        <set id="loop" attributeName="visibility" to="visible" begin="6s;loop.end" dur="6s"/>
                        \(frames)</svg>
                        """
                        try svg.write(to:folder.appendingPathComponent("strike-\(Int(degrees)).svg"),atomically:true,encoding:.utf8)
                    }
                }
            }
        }
        try csv.write(to:folder.appendingPathComponent("contacts.csv"),atomically:true,encoding:.utf8)
    }
}
