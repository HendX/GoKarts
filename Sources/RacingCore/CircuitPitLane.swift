import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Simulated marshal zones. The Monarto access road has a slower section
/// alongside the grid and timing cabin, in both directions of travel.
public enum PitSpeedZone: Equatable {
    case lane, access, grid

    public var limitKmh: Int {
        switch self {
        case .access: return 30
        case .grid, .lane: return HindmarshPitLane.speedLimitKmh
        }
    }
}

/// Service road shared by the renderer, tyre contact, barriers and timing.
public struct CircuitPitLane {
    public let path: [Section], halfWidth: Float, rails: [[V]]
    /// Most sites have a connected route. A distinct out-grid must never
    /// acquire a render, collision or minimap edge across the paddock.
    public let departure: [Section]
    public var branches: [[Section]] { departure.isEmpty ? [path] : [path,departure] }
    private let samples: [Section]
    let loop: PitLoop?
    public var islandBranches: (entry: Float, island: Float, exit: Float)? {
        loop.map { ($0.entryX, $0.islandX, $0.exitX) }
    }
    private let stations: [Float], mainRoad: [Section], low: V, high: V
    private let roadHalf: Float

    private let monartoGrid: Section?

    public func speedZone(at point: V) -> PitSpeedZone {
        guard let grid = monartoGrid else { return .lane }
        return abs(dot(point-grid.point,grid.forward)) <= 20 ? .grid : .access
    }

    init(_ track: Circuit) {
        if let lane = track.installation?.frame.pit {
            loop = lane.loop
            monartoGrid = lane.accessGrid
            path = lane.path
            samples = lane.path
            departure = []
            halfWidth = lane.width
            rails = lane.rails
            roadHalf = track.width/2
            stations = track.isReversed ? lane.stations.map { -$0 } : lane.stations
            mainRoad = lane.adjacent
            let points = lane.path.map(\.point)
            low = points.reduce(V(repeating:.infinity),simd_min)-lane.width-2
            high = points.reduce(V(repeating:-.infinity),simd_max)+lane.width+2
            return
        }
        if track.venue == .monarto, let site = track.siteFrame {
            let anchor = TrackDocument.Paddock.reference.control
            let cabin = site.point(anchor)
            monartoGrid = Section(point:cabin,forward:normalize(site.point(anchor+V(1,0))-cabin))
        } else { monartoGrid = nil }

        if track.venue == .hindmarsh {
            let pit = HindmarshPitLane(track)
            loop = HindmarshPitLane.loop
            path = HindmarshPitLane.path
            samples = path; departure = []
            halfWidth = HindmarshPitLane.halfWidth
            rails = pit.rails
            stations = []; mainRoad = []; low = .zero; high = .zero; roadHalf = track.width/2
            return
        }
        loop = nil
        let forward = track.isReversed ? track.reversed() : track
        var points: [V], launch: [V] = []
        var generatedStart: Float?, generatedSpan: Float = 0
        let split = track.splitAccess
        let w = split?.halfWidth ?? (track.worldCircuit == .portElliot ? PortElliot.pitHalfWidth : track.kartLayout?.pitHalfWidth ?? 1.85)
        halfWidth = w
        roadHalf = track.width/2
        func nearest(_ point: V) -> Int {
            forward.road.indices.min { distance_squared(forward.road[$0].point,point) < distance_squared(forward.road[$1].point,point) }!
        }
        if let split, let site = forward.siteFrame {
            // In the custom reverse, swap mouths AND reverse their tangents.
            let a = split.arrival.map(site.point), b = split.departure.map(site.point)
            points = track.isReversed ? Array(b.reversed()) : a
            launch = track.isReversed ? Array(a.reversed()) : b
        } else if forward.worldCircuit == .portElliot, let site = forward.siteFrame {
            points = PortElliot.pitRoad.map(site.point)
        } else if let site = forward.siteFrame, let layout = forward.kartLayout, layout != .bendChallenge {
            points = layout.pitRoad.map(site.point)
            if layout == .bendSprint {
                // The short course rejoins before the eastern end of the GP paddock.
                let a = points[0], b = points[1]
                let samples = (0...50).map { a+(b-a)*(Float($0)/50) }
                points = samples.filter { p in distance(forward.road[nearest(p)].point,p) < forward.wallOffset+4 }
            }
            let a = forward.station(nearest(points[0])), b = forward.station(nearest(points.last!))
            if forward.delta(a,b) < 0 { points.reverse() }
            if layout.venue != .monarto {
                let entry = forward.station(nearest(points[0]))-10
                let exit = forward.station(nearest(points.last!))+10
                points.insert(forward.section(entry).point,at:0)
                points.append(forward.section(exit).point)
            }
        } else {
            // Choose a straight with space on its service side. Prefer the grid straight
            // and a level floor when the layout crosses itself on multiple decks.
            let span = min(56,max(22,forward.length*0.085))
            var best: Float = -.infinity, middle: Float = 0, side: Float = -1
            for k in stride(from:0,to:forward.count,by:max(1,Int(5/forward.step))) {
                let s = forward.station(k), section = forward.road[k]
                let before = forward.section(s-span/2), after = forward.section(s+span/2)
                for sign: Float in [-1,1] {
                    let apron = section.across(sign*(forward.wallOffset+w+1.2))
                    var clearance: Float = 30
                    for j in stride(from:0,to:forward.count,by:max(1,Int(4/forward.step))) where abs(forward.delta(s,forward.station(j))) > span*0.7 {
                        clearance = min(clearance,distance(apron,forward.road[j].point))
                    }
                    let alignment = min(dot(before.forward,section.forward),dot(after.forward,section.forward))
                    let gridBias = min(10,abs(forward.delta(s,0))*0.08)
                    let height = !forward.usesDeck ? 0 : max(abs(forward.height(at:before.point,station:s-span/2)),abs(forward.height(at:after.point,station:s+span/2)))
                    let normal = left(section.forward)
                    let inside = dot(after.forward-before.forward,normal)*sign
                    let score = alignment*85+min(18,clearance)-gridBias-height*12-max(0,inside)*35
                    if score > best { best = score; middle = s; side = sign }
                }
            }
            generatedStart = middle-span/2
            generatedSpan = span
            points = (0...32).map { i in
                let t = Float(i)/32, s = middle+(t-0.5)*span
                let fraction = clamp(min(t,1-t)/0.34)
                let blend = fraction*fraction*(3-2*fraction)
                let offset = lerp(forward.width(at:s)*0.32,forward.barrierOffset(at:s,side:side)+w+1.15,blend)
                return forward.section(s).across(side*offset)
            }
        }
        // Resampling keeps projected stations, rail ends and pavement continuous even
        // on the long traced paddock straights at Monarto and The Bend.
        var route = [points[0]], fractions: [Float] = [0]
        for j in 1..<points.count {
            let a = points[j-1], b = points[j]
            if distance(a,b) < 0.03 { continue }
            let n = max(1,Int(ceil(distance(a,b)/1.3)))
            for i in 1...n {
                let t = Float(i)/Float(n)
                route.append(a+(b-a)*t)
                fractions.append((Float(j-1)+t)/Float(points.count-1))
            }
        }
        func sections(_ points:[V]) -> [Section] {
            points.indices.map { i in
                Section(point:points[i], forward:normalize(points[min(points.count-1,i+1)]-points[max(0,i-1)]))
            }
        }
        path = sections(route)
        departure = sections(launch)
        samples = launch.isEmpty ? path : path+departure
        route += launch
        let indices: [Int]
        if let generatedStart {
            indices = fractions.map { forward.index(Int(((generatedStart+generatedSpan*$0)/forward.step).rounded())) }
        } else { indices = route.map(nearest) }
        stations = indices.map { forward.station($0)*(track.isReversed ? -1 : 1) }
        mainRoad = indices.map { forward.road[$0] }
        low = route.reduce(V(repeating:.infinity),simd_min)-w-2
        high = route.reduce(V(repeating:-.infinity),simd_max)+w+2
        // Separate staging aprons have a hard stop at the return bay.
        if let split, !departure.isEmpty {
            let end = path.last!
            let stop = end.point+end.forward*split.stopOffset
            rails = [[stop-left(end.forward)*w,stop+left(end.forward)*w]]
            return
        }
        var walls = [[V]]()
        for side: Float in [-1,1] {
            var wall = [V]()
            for (section,index) in zip(path,indices) {
                let p = section.across(side*w), road = forward.road[index]
                // A generated rail must never end in the runoff inside
                // the main barrier. A glancing kart there would encounter
                // the exposed end head-on (Classic reverse, 25 m to go).
                let verge = forward.width(at:forward.station(index))/2+0.85
                let limit = generatedStart == nil ? verge : max(verge,forward.wallOffset)
                if abs(dot(p-road.point,left(road.forward))) > limit {
                    wall.append(p)
                } else if !wall.isEmpty {
                    if wall.count > 1 { walls.append(wall) }
                    wall = []
                }
            }
            if wall.count > 1 { walls.append(wall) }
        }
        rails = walls
    }

    func definition(obstacles: [[V]]) -> TrackDocument.Lane {
        precondition(departure.isEmpty, "Export split access in the original site frame")
        return .init(width:halfWidth,path:path,rails:rails,stations:stations,adjacent:mainRoad,
                     accessGrid:monartoGrid,loop:loop,obstacles:obstacles)
    }

    private func sample(_ p: V, margin: Float = 0) -> (i:Int,t:Float)? {
        guard p.x >= low.x, p.y >= low.y, p.x <= high.x, p.y <= high.y else { return nil }
        var best = (halfWidth+margin)*(halfWidth+margin)
        var found: (Int,Float)?
        for i in 1..<samples.count where i != path.count {
            let a = samples[i-1].point, d = samples[i].point-a
            let t = clamp(dot(p-a,d)/max(length_squared(d),0.00001))
            let gap = distance_squared(p,a+t*d)
            if gap <= best { best = gap; found = (i-1,t) }
        }
        return found
    }
    public func opensFace(_ a: V,_ b: V, track: Circuit, station: Float) -> Bool {
        if let loop { return loop.opensFace(a,b) }
        let midpoint = (a+b)/2
        guard sample(midpoint,margin:0.35) != nil else { return false }
        return sharesLevel(midpoint,track:track,station:station)
    }
    func sharesLevel(_ p: V, track: Circuit, station: Float) -> Bool {
        guard track.usesDeck else { return true }
        return abs(track.delta(station,gridStation(p,track:track))) < 10
    }
    public func contains(_ p: V) -> Bool {
        if let loop { return loop.contains(p) }
        guard let (i,t) = sample(p,margin:0.14) else { return false }
        let a = mainRoad[i], b = mainRoad[i+1]
        let onRoad = a.point+(b.point-a.point)*t
        let normal = left(normalize(a.forward+(b.forward-a.forward)*t))
        return abs(dot(p-onRoad,normal)) > roadHalf+0.35
    }
    func nearMouth(_ p: V) -> Bool {
        if let loop { return loop.nearMouth(p) }
        return sample(p,margin:0.9) != nil
    }
    public func gridStation(_ p: V,track: Circuit) -> Float {
        if let loop { return loop.gridStation(p,track:track) }
        guard let (i,t) = sample(p,margin:halfWidth+1) else { return 0 }
        return wrap(stations[i]+track.delta(stations[i],stations[i+1])*t,track.length)
    }
}

/// Operational policy over existing mapped lanes. Slot spacing and
/// deadlines are game rules, not measurements or venue regulations.
public struct QualifyingPits {
    static let releaseInterval: Float = 1.5
    static let minimumGrace: Float = 60
    static let graceLaps: Float = 2.5
    static let penalty = 3

    public var interval: Float
    public var grace: Float
    public var missedReturnPlaces: Int
    public let entry, exit: Float
    private let path: [V]
    private let merge, returnTarget: V
    public let instruction: String

    public init?(_ lap: Lap) {
        let track = lap.track
        guard track.hasPitStart, let lane = lap.pitLane else { return nil }
        var points = lane.path.map(\.point)
        if track.isReversed { points.reverse() }
        if let loop = lane.loop {
            let fork = loop.approach
            let straight = V(loop.exitX,0)
            merge = track.isReversed ? fork : straight+V(2.8,0)
            entry = track.isReversed ? -straight.x : track.corners.last!.apex
            exit = track.isReversed ? track.length-track.reversed().corners.last!.apex : track.length+straight.x
            returnTarget = points[0]+V(0,-4)
            instruction = track.isReversed ? "Turn left" : "Straight on"
        } else {
            let arrival = points
            if !lane.departure.isEmpty { points = lane.departure.map(\.point) }
            guard let first = arrival.firstIndex(where:lane.contains),
                  let last = points.lastIndex(where:lane.contains) else { return nil }
            entry = lane.gridStation(arrival[first],track:track)
            exit = lane.gridStation(points[last],track:track)
            returnTarget = arrival[min(first+5,arrival.count-1)]
            let road = track.section(entry)
            instruction = dot(returnTarget-road.point,left(road.forward)) > 0 ? "Turn left" : "Turn right"
            merge = track.section(exit+4).point
            points = Array(points[...last])
        }
        // Authoring samples are sparse along the straights. Keep the pursuit
        // target close through transitions without changing the physical rails.
        var dense = [points[0]]
        for (a,b) in zip(points,points.dropFirst()) {
            let count = max(1,Int(ceil(distance(a,b)/0.5)))
            for i in 1...count { dense.append(a+(b-a)*(Float(i)/Float(count))) }
        }
        path = dense
        guard (0..<8).allSatisfy({ rank in
            guard let bay = Self.bay(rank,path:dense) else { return false }
            return lane.contains(bay.point)
        }) else { return nil }
        let rules = track.sessionRules
        interval = rules?.interval ?? Self.releaseInterval
        missedReturnPlaces = rules?.missedPlaces ?? Self.penalty
        grace = max(rules?.minimumGrace ?? Self.minimumGrace,lap.duration*(rules?.graceLaps ?? Self.graceLaps))
    }

    public func slot(_ rank: Int) -> Section { Self.bay(rank,path:path)! }

    private static func bay(_ rank: Int, path: [V]) -> Section? {
        var remaining = Float(rank)*3.4+3
        for i in (1..<path.count).reversed() {
            let axis = path[i]-path[i-1], span = length(axis)
            if span >= remaining {
                let direction = axis/span
                return Section(point:path[i]-direction*remaining,forward:direction)
            }
            remaining -= span
        }
        return nil
    }

    public func returned(_ d: Drive) -> Bool {
        guard d.inPitLane else { return false }
        if d.lap.pitLane?.loop != nil {
            return distance(d.pose.point,path[0]) < 4 && d.pose.point.y < path[0].y-1
        }
        return distance(d.pose.point,returnTarget) < 3
    }

    /// Brake behind a slow queue or before committing to the merge.
    /// Test traffic along the racing surface, including across station zero.
    public func yieldRequired(_ d: Drive, to other: Pose, inLane: Bool) -> Bool {
        guard d.inPitLane else { return false }
        if inLane {
            let relative = other.point-d.pose.point
            let gap = dot(relative,d.pose.forward)
            // A kart turning across the queue may be moving fast but
            // making very little progress away from the following bumper.
            let closing = max(0,d.pose.speed-other.speed*dot(other.forward,d.pose.forward))
            return gap > 0 && gap < 2.65 + closing*0.38 + closing*closing/12 &&
                abs(dot(relative,left(d.pose.forward))) < 1.65
        }
        let remaining = distance(d.pose.point,path.last!)
        guard remaining > 1.3, remaining < 4.5 + d.pose.speed*d.pose.speed/10 else { return false }
        let ahead = d.lap.track.delta(exit,other.station)
        // Include the run-out beyond the mouth. A queue stopped just
        // beyond the exit still occupies the assisted steering corridor.
        let road = d.lap.track.section(other.station)
        let forward = max(0,dot(other.forward,road.forward)*other.speed)
        let clearance = max(5,9-forward)
        // A passing kart can be angled across the lane on corner exit.
        // Keep a conservative arrival window until it clears the mouth.
        let approach = max(forward,other.speed*0.8)
        return ahead > -max(5,approach*2.25) && ahead < clearance
    }

    /// Pure pursuit through the physical lane. The player controls departure
    /// throttle and braking. Steering assistance fades across the rejoin.
    public func departure(_ d: Drive, input: Controls) -> Controls {
        if !d.inPitLane {
            var controls = input
            let target = d.lap.pose(at:d.pose.station+2.6).point
            controls.steering = steering(d,target)
            let progress = d.lap.track.delta(exit,d.pose.station)
            let blend = clamp((progress-1)/4)
            controls.steering = lerp(controls.steering,input.steering,blend*blend*(3-2*blend))
            if d.pose.speed > 4+blend*4 { controls.gas = 0 }
            return controls
        }
        let p = d.pose.point
        var best = Float.infinity, target = merge
        for i in 1..<path.count {
            let axis = path[i]-path[i-1]
            let t = clamp(dot(p-path[i-1],axis)/length_squared(axis))
            let gap = distance_squared(p,path[i-1]+axis*t)
            if gap >= best { continue }
            best = gap
            var j = i
            while j < path.count && distance(path[j],p) < 1.8 { j += 1 }
            target = j < path.count ? path[j] : merge
        }
        var controls = input
        controls.steering = steering(d,target)
        return controls
    }

    private func steering(_ d: Drive,_ point: V) -> Float {
        let delta = point-d.pose.point
        return clamp(-atan(2*d.lap.vehicle.wheelbase*dot(delta,left(d.pose.forward))/max(0.1,length_squared(delta)))/0.46,-1,1)
    }

    /// AI and the automated driving test take the same branch. Human drivers
    /// must choose the fork themselves.
    public func approach(_ d: Drive) -> Controls? {
        let track = d.lap.track
        let gap = track.delta(d.pose.station,entry)
        guard d.inPitLane || (gap < 15 && gap > -8) else { return nil }
        let target = gap > 2.5 && !d.inPitLane ? track.section(min(entry,d.pose.station+2.8)).point : returnTarget
        let speed: Float = gap > 8 ? 5 : 3
        return Controls(steering:steering(d,target),gas:clamp(speed-d.pose.speed+0.2),brake:clamp(d.pose.speed-speed))
    }
}

extension Circuit {
    public var splitAccess: TrackDocument.SplitAccess? {
        if let installation { return installation.data.split }
        switch worldCircuit {
        case .pooraka: return .init(arrival:Pooraka.arrival,departure:Pooraka.departure)
        case .nuriootpa: return .init(arrival:RobinsonPark.pitRoad,departure:RobinsonPark.departure)
        default: return nil
        }
    }
}
