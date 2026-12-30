import Foundation
import RacingCore
import simd

/// Only the landscape consumes these data. The Lap keeps the original
/// height field (including its gradient and collision coordinates).
enum District {
    static func resource<T: Decodable>(_ name: String) -> T? {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        guard let url = bundle.url(forResource:name,withExtension:"json",subdirectory:"Terrain"),
              let data = try? Data(contentsOf:url) else { return nil }
        return try? JSONDecoder().decode(T.self,from:data)
    }

    struct Field: Decodable {
        let side: Int, spacing: Float, dm,north: [Int16]
    }
    struct House: Decodable {
        let id: Int, outline: [V], faces: [Int], levels: Int?, kind: String, shape: String?
    }
    struct Street: Decodable { let a,b: V, width: Float }
    struct Map: Decodable { let buildings: [House], streets: [Street], canopy: [P] }
    static let data: Field? = resource("PortHeight")
    static let port: TerrainGrid? = {
        guard let field = data else { return nil }
        return TerrainGrid(side:field.side,spacing:field.spacing,heights:field.dm.map { Float($0)/10 })
    }()
    static func coastHeight(_ offset: V, grid: TerrainGrid) -> Float {
        guard offset.y>2304, let data, data.north.count == 97*49 else { return grid.height(offset) }
        let x = clamp(offset.x/48+48,0,96), y = clamp((offset.y-2304)/48,0,48)
        let i = min(95,Int(x)), j = min(47,Int(y))
        func row(_ n: Int) -> Float {
            let k = n*97+i
            return lerp(Float(data.north[k]),Float(data.north[k+1]),x-Float(i))
        }
        return lerp(row(j),row(j+1),y-Float(j))/10-grid.heights[grid.heights.count/2]
    }

    static let town: Map? = resource("PortDistrict")
    static let monarto = CircuitTerrainStore.bundledGrid(.monarto,radius:80)
    static let park = CircuitTerrainStore.bundledGrid(.nuriootpa,radius:30)

    // Never substitute a shipped district for a different/custom terrain.
    static func extends(_ base: TerrainGrid?, with outer: TerrainGrid?) -> Bool {
        guard let grid = base, let outer, grid.spacing == outer.spacing, outer.side > grid.side else { return false }
        let pad = (outer.side-grid.side)/2
        for i in 0..<grid.side {
            for j in 0..<grid.side where grid.heights[i*grid.side+j] != outer.heights[(i+pad)*outer.side+j+pad] { return false }
        }
        return true
    }
}

extension Mesh {
    /// Nested sample intervals share one grid. Coarse cells never terminate
    /// mid-edge. Keep the near site's original vertex pitch and offsets.
    func districtGround(_ track: Circuit, tint: P, recess: Float) -> Bool {
        let coast = track.worldCircuit == .portElliot
        let park = track.worldCircuit == .nuriootpa
        guard coast || park || track.venue == .monarto, let frame = track.siteFrame else { return false }
        let source = coast ? District.port : park ? District.park : District.monarto
        guard let field = source, District.extends(coast ? track.venueTerrain : track.terrain,with:field) else { return false }
        var landscape = track
        landscape.terrain = field
        // Monarto's timing-line frame is slightly rotated relative to ENU.
        let extent = coast ? 2304 : park ? 720 : 1680
        let close = coast ? 384 : park ? 192 : 288
        let pitch = coast ? 8 : park ? 12 : 6
        var steps = Array(stride(from:0,through:close,by:pitch))
        while let x = steps.last, x < extent {
            steps.append(min(extent,x+(x < 1152 ? 24 : 48)))
        }
        let samples = (steps.dropFirst().reversed().map { -$0 }+steps).map { Float($0) }
        place()
        var last = [P]()
        // The northern ridge, unlike the coast, lies beyond the inner DEM.
        let rows = coast ? samples+Array(stride(from:2352 as Float,through:4080,by:48)) : samples
        for y in rows {
            let row = samples.map { x -> P in
                let offset = V(x,y)
                let point = coast ? frame.portElliotPoint(offset) : park ? track.mapCenter+offset : offset
                let h = coast ? District.coastHeight(offset,grid:field) : landscape.height(at:point)
                return ground(point,recess+h-track.height(at:point))
            }
            if !last.isEmpty {
                for i in 1..<row.count {
                    let variation = 0.98+0.02*sinf(samples[i]*0.025)+0.015*cosf(y*0.036)
                    quad(last[i-1],last[i],row[i],row[i-1],tint*variation,2)
                }
            }
            last = row
        }
        if coast, let map = District.town { suburb(map,field,frame,track) }
        mappedHorizon = true
        return true
    }

    private func suburb(_ town: District.Map,_ field: TerrainGrid,_ frame: KartSiteFrame,_ track: Circuit) {
        // Cancel the common final drape at each point. Foundations follow
        // grade while the masonry courses, ridge and eaves remain level.
        func vertex(_ p: V,_ z: Float) -> P {
            let point = frame.portElliotPoint(p)
            return ground(point,z-track.height(at:point))
        }
        func road(_ p: V) -> P { vertex(p,field.height(p)+0.018) }
        for street in town.streets {
            let delta = street.b-street.a
            let side = left(normalize(delta))*(street.width/2)
            let count = max(1,Int(ceil(length(delta)/12)))
            for i in 0..<count {
                let a = street.a+delta*(Float(i)/Float(count)), b = street.a+delta*(Float(i+1)/Float(count))
                quad(road(a-side),road(b-side),road(b+side),road(a+side),rgb(0x797974))
            }
        }
        // Patches follow mapped boundaries. Density, height and
        // individual trees are inferred. Use lighter crowns in the distance.
        for (i,tree) in town.canopy.enumerated() {
            let p = V(tree.x,tree.y), h = tree.z
            let foot = vertex(p,field.height(p)-0.30)
            let far = length_squared(p)>420*420
            let color = [rgb(0x586449),rgb(0x485747),rgb(0x656f4a),rgb(0x465744)][i%4]
            if h>4 { tube(foot,foot+up*(h*0.61),0.025*h,rgb(0x6d6253),far ? 3 : 5,end:0.074) }
            let count = far ? 4 : 9
            for j in 0..<count {
                let f = Float(j)/Float(count)
                let offset = unit(Float(j*31+i)*2.4)*((1-f)*h*0.29)
                let centre = foot+ground(offset,h*(0.40+0.41*f))
                leafSpray(centre,P(0.31,0.31,0.27)*h,color*(0.81+0.26*f),i*17+j)
            }
        }
        let roofs = [0xb7b2a3,0x777979,0x945849,0x686763,0xb2aaa0,0xc2c0b4,0x806c5f]
        let paint = [0xbfa892,0xe6dac6,0xb48b6e,0xc5c0b1,0xd3bda6]
        for home in town.buildings {
            let p = home.outline, n = p.count
            let edges = p.indices.map { p[($0+1)%n]-p[$0] }
            guard let longest = edges.max(by:{ length_squared($0)<length_squared($1) }), length_squared(longest)>0 else { continue }
            let axis = normalize(longest), normal = left(axis)
            let across = p.map { dot($0,normal) }
            let lo = across.min()!, hi = across.max()!, mid = (hi+lo)/2
            let floor = p.map(field.height).max()!+0.14
            let eave = floor+Float(home.levels ?? 1)*2.85
            let pitch: Float = home.shape == "flat" ? 0 : min(0.38,4/max(1,hi-lo))
            let roof = rgb(roofs[home.id%roofs.count]), wall = rgb(paint[(home.id/7)%paint.count])
            let hip = n == 4 && abs(dot(normalize(edges[0]),normalize(edges[1]))) < 0.06 &&
                abs(dot(normalize(edges[0]),normalize(edges[2]))) > 0.999 && home.shape != "gabled"
            func cap(_ x: V) -> P { vertex(x,eave+pitch*max(0,(hi-lo)/2-abs(dot(x,normal)-mid))) }
            for i in p.indices {
                let a = p[i], b = p[(i+1)%n]
                let base = min(field.height(a),field.height(b))-0.6
                quad(vertex(a,base),vertex(b,base),vertex(b,eave),vertex(a,eave),wall)
                if !hip {
                    let l = dot(a,normal)-mid, r = dot(b,normal)-mid
                    let c = l*r < 0 ? a+(b-a)*(l/(l-r)) : b
                    for (u,v) in [(a,c),(c,b)] where u != v {
                        let a = vertex(u,eave), b = vertex(v,eave)
                        let top = cap(u), end = cap(v)
                        if end.z>b.z+0.0001 { tri(a,b,end,wall) }
                        if top.z>a.z+0.0001 { tri(a,end,top,wall) }
                    }
                }
            }
            if hip {
                let along = p.map { dot($0,axis) }
                let inset = min((hi-lo)*0.36,(along.max()!-along.min()!)*0.45)
                let ends = [along.min()!+inset,along.max()!-inset]
                for i in p.indices {
                    let j = (i+1)%n
                    let a = along[i] < (ends[0]+ends[1])/2 ? 0 : 1
                    let b = along[j] < (ends[0]+ends[1])/2 ? 0 : 1
                    let u = vertex(p[i],eave), v = vertex(p[j],eave)
                    let peak = cap(axis*ends[a]+normal*mid)
                    if a == b { tri(u,v,peak,roof) }
                    else { quad(u,v,cap(axis*ends[b]+normal*mid),peak,roof) }
                }
            } else {
                // Clip each triangulated footprint at its ridge. Concave
                // verandahs and courtyard notches must stay outside the roof.
                for k in stride(from:0,to:home.faces.count,by:3) {
                    let poly = (k..<k+3).map { p[home.faces[$0]] }
                    for sign: Float in [-1,1] {
                        var clipped = [V]()
                        for i in 0..<3 {
                            let a = poly[i], b = poly[(i+1)%3]
                            let l = (dot(a,normal)-mid)*sign, r = (dot(b,normal)-mid)*sign
                            if l >= 0 { clipped.append(a) }
                            if l*r < 0 { clipped.append(a+(b-a)*(l/(l-r))) }
                        }
                        if clipped.count >= 3 { tri(cap(clipped[0]),cap(clipped[1]),cap(clipped[2]),roof) }
                        if clipped.count == 4 { tri(cap(clipped[0]),cap(clipped[2]),cap(clipped[3]),roof) }
                    }
                }
            }
        }
    }
}
