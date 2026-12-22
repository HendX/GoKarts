import AppKit
import Metal
import simd
import RacingCore

/// Repeatable garage views and full-field rendering workloads for kart assets.
enum KartAssetReview {
    static func run(in folder: URL, track: Circuit = Circuit(world:.portElliot), vehicle: Vehicle = .four) throws {
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        if track.worldCircuit == .portElliot && !HireKartAsset.useOriginalForReview && HireKartAsset.vertices == nil {
            throw CocoaError(.fileReadCorruptFile)
        }
        if track.worldCircuit == .portElliot {
            print("Port Elliot body: "+(HireKartAsset.useOriginalForReview ? "original" : "ScadBox"))
        }
        print("\(folder.lastPathComponent) — \(vehicle.rawValue)")
        let course = Course(track:track,vehicle,versus:vehicle)
        func gridPose(_ slot: Int) -> Pose {
            let box = track.gridBox(slot)
            var kart = Drive(course.lap)
            kart.gridLane(box.lane,station:box.station)
            return kart.pose
        }
        var grid = Scene(course:course,pose:gridPose(7),camera:.chase,guide:false,compare:false,motion:Motion())
        grid.racers = (0..<7).map { slot in
            let p = gridPose(slot)
            return RaceEntry(number:slot+1,name:"Driver",paint:0xba5540,pace:1,lane:0,
                             distance:track.gridBox(slot).station,speed:0,pose:p,motion:Motion())
        }
        var garage = Scene(course:course,pose:course.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
        garage.showroom = true
        let bodyCam = Scene(course:course,pose:garage.pose,camera:.balance,guide:false,compare:false,motion:Motion())
        func save(_ name: String, _ scene: Scene, from frame: Frame? = nil) throws {
            let bitmap = NSBitmapImageRep(cgImage:scene.preview(1280,720,from:frame))
            guard let data = bitmap.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to:folder.appendingPathComponent(name+".png"),options:.atomic)
        }
        try save("Garage",garage)
        try save("Chase",grid)
        try save("Rear",bodyCam)

        // Close inspection uses the placed course meshes and the regular preview renderer.
        func detail(_ name: String, eye: P, target: P, zoom: Float = 1.9) throws {
            var frame = garage.frame(16.0/9)
            let axis = normalize(target-eye), right = normalize(cross(axis,up))
            frame.eye = Q(eye,zoom)
            frame.ahead = Q(axis,0)
            frame.above = Q(cross(right,axis),frame.above.w)
            frame.right = Q(right,frame.right.w)
            try save(name,garage,from:frame)
        }
        if track.worldCircuit == .portElliot, let site = track.siteFrame {
            func at(_ east: Float,_ north: Float,_ aboveGround: Float) -> P {
                let xy = site.portElliotPoint(V(east,north))
                return ground(xy,track.height(at:xy)+aboveGround)
            }
            try detail("Brickyard",eye:at(-20,-20,4.2),target:at(1,-13,1.7),zoom:1.6)
            try detail("South",eye:at(58,-65,1.0),target:at(81,-189,5.2),zoom:2.8)
            try detail("Site",eye:at(-139,-238,194),target:at(45,-60,0),zoom:1.30)
            let z = track.road.map { track.height(at:$0.point) }
            print(String(format:"Port Elliot lap relief %.2f m", z.max()!-z.min()!))
        }
        if track.venue == .hindmarsh {
            let section = track.section(track.corners[9].apex)
            let bay = section.across(track.wallOffset+3.4)
            let eye = ground(bay-section.forward*4.4+left(section.forward)*3.1,2.25)
            try detail("Lift",eye:eye,target:ground(bay,1.2))
            try detail("Extinguisher",eye:P(1.31,-2.02,1.37),target:P(0.4,-3.6,0.82))
        }
        if track.worldCircuit == .nuriootpa, let site = track.siteFrame {
            let wall = RobinsonPark.tyreWalls[5], point = site.point(wall[2])
            let along = normalize(site.point(wall[3])-point)
            let near = dot(track.mapCenter-point,left(along)) > 0 ? left(along) : -left(along)
            try detail("Tyres",eye:ground(point-along*2.25+near*1.2,0.95),target:ground(point,0.15))
        }
        func measure(_ title: String, count: Int, _ frame: () -> Int) {
            var samples: [Double] = []
            var expected = 0
            for i in 0..<(count+3) {
                let start = ProcessInfo.processInfo.systemUptime
                let units = autoreleasepool(invoking:frame)
                let ms = (ProcessInfo.processInfo.systemUptime-start)*1000
                if i == 0 { expected = units }
                precondition(units > 0 && expected == units)
                if i >= 3 { samples.append(ms) }
            }
            samples.sort()
            print(String(format:"%@  median %.2f ms  p95 %.2f ms  (%d frames)",
                         title,samples[samples.count/2],samples[Int(ceil(0.95*Double(count)))-1],count))
        }
        print("8 grid karts, \(grid.vehicle().vertices.count/3) moving triangles, \(course.landscape.vertices.count/3) landscape triangles")
        print("Metal device: "+(MTLCreateSystemDefaultDevice()?.name ?? "unavailable"))
        measure("CPU vehicle mesh assembly",count:101) { grid.vehicle().vertices.count }
        measure("Software full scene 880 × 495",count:31) { grid.preview(880,495).width }
    }
}
