import Foundation
import ImageIO
import Observation
import RacingCore

@Observable final class CircuitTerrainStore {
    private(set) var grid: TerrainGrid?
    private(set) var status = "Elevation map"
    private(set) var loading = false
    enum Site {
        case monarto, bend, adelaide, nuriootpa
        var filename: String { "\(self)-\(tile.x)-\(tile.y)" }
        var tile: (x: Int,y: Int) {
            switch self {
            case .nuriootpa: (3629,2466)
            case .monarto: (3631,2475)
            case .bend: (3635,2477)
            case .adelaide: (3625,2472)
            }
        }
        var anchor: (lat: Double,lon: Double) {
            switch self {
            case .nuriootpa: (-34.4591,138.98665)
            case .monarto: (-35.11984,139.17395)
            case .bend: (-35.31416,139.51173)
            case .adelaide: (-34.927,138.6173)
            }
        }
        var radius: Int {
            switch self { case .nuriootpa: 12; case .monarto: 16; case .bend: 10; case .adelaide: 46 }
        }
    }
    @ObservationIgnored var onLoad: (() -> Void)?
    private let site: Site
    private let cache: URL
    init(_ site: Site) {
        self.site = site
        cache = FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("local.apex.kartlab/\(site.filename).png")
        if let shipped = Self.bundledGrid(site) {
            grid = shipped
            status = "Terrain loaded"
        } else if let data = try? Data(contentsOf:cache), let saved = Self.decode(data,site:site) {
            grid = saved
            status = "Terrain loaded"
        }
    }

    static func bundledGrid(_ site: Site,radius: Int? = nil) -> TerrainGrid? {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        let url = bundle.url(forResource:site.filename,withExtension:"png",subdirectory:"Terrain")
        guard let url, let data = try? Data(contentsOf:url) else { return nil }
        return decode(data,site:site,radius:radius)
    }

    @MainActor func fetch() async {
        guard grid == nil, !loading else { return }
        loading = true
        defer { loading = false }
        if let data = try? Data(contentsOf:cache), let saved = Self.decode(data,site:site) {
            grid = saved; status = "Terrain loaded"; onLoad?(); return
        }
        guard GameFeatures.shipping.network else { status = "Terrain unavailable · offline"; return }
        status = "Loading terrain…"
        do {
            var request = URLRequest(url:URL(string:"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/12/\(site.tile.x)/\(site.tile.y).png")!)
            request.timeoutInterval = 12
            let (data,response) = try await URLSession.shared.data(for:request)
            guard (response as? HTTPURLResponse)?.statusCode == 200, let result = Self.decode(data,site:site) else { throw URLError(.cannotDecodeContentData) }
            grid = result
            status = "Terrain loaded"
            onLoad?()
            try? FileManager.default.createDirectory(at:cache.deletingLastPathComponent(),withIntermediateDirectories:true)
            try? data.write(to:cache,options:.atomic)
        } catch { status = "Terrain unavailable · flat fallback" }
    }
    func load() { Task { @MainActor in await fetch() } }

    static func decode(_ data: Data, site: Site,radius: Int? = nil) -> TerrainGrid? {
        guard let source = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateImageAtIndex(source,0,nil), image.width == 256, image.height == 256 else { return nil }
        // Preserve channel values. Terrarium stores metres as R*256+G+B/256−32768.
        let space = CGColorSpaceCreateDeviceRGB()
        guard let raw = image.copy(colorSpace:space) else { return nil }
        var rgba = [UInt8](repeating:0,count:256*256*4)
        let ok = rgba.withUnsafeMutableBytes { bytes -> Bool in
            guard let ctx = CGContext(data:bytes.baseAddress,width:256,height:256,bitsPerComponent:8,bytesPerRow:1024,
                                      space:space,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else { return false }
            ctx.draw(raw,in:CGRect(x:0,y:0,width:256,height:256))
            return true
        }
        guard ok else { return nil }
        let lat = site.anchor.lat*Double.pi/180, lon = site.anchor.lon
        let anchorX = ((lon+180)/360*4096-Double(site.tile.x))*256-0.5
        let anchorY = ((1-asinh(tan(lat))/Double.pi)/2*4096-Double(site.tile.y))*256-0.5
        let metresPerPixel = 40075016.6856*cos(lat)/(4096*256)
        func sample(_ x: Int,_ y: Int) -> Float {
            let k = (y*256+x)*4
            return Float(Int(rgba[k])*256+Int(rgba[k+1])-32768)+Float(rgba[k+2])/256
        }
        let size = radius ?? site.radius
        guard (1...128).contains(size) else { return nil }
        var values = [Float]()
        for n in -size...size {
            for e in -size...size {
                let u = anchorX+Double(e*24)/metresPerPixel, v = anchorY-Double(n*24)/metresPerPixel
                let x = Int(floor(u)), y = Int(floor(v))
                guard x >= 0, x < 255, y >= 0, y < 255 else { return nil }
                let f = Float(u-Double(x))
                values.append(lerp(lerp(sample(x,y),sample(x+1,y),f),lerp(sample(x,y+1),sample(x+1,y+1),f),Float(v-Double(y))))
            }
        }
        return TerrainGrid(side:2*size+1,spacing:24,heights:values)
    }
}
