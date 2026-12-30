import SwiftUI
import RacingCore
@testable import Apex
@main struct StudioReview {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        func save(_ image:CGImage,_ name:String) throws {
            let bytes = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
            try bytes.write(to:root.appendingPathComponent(name+".png"))
        }
        let c = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        for (index,look) in [DriverLook(),DriverLook(name:"Jo",number:58,body:.red,helmet:.blue,stripe:.white,suit:.blue),DriverLook(name:"Jo",number:58,body:.gold,helmet:.lagoon,stripe:.gold,suit:.lagoon)].enumerated() {
            var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
            scene.showroom = true
            scene.showroomVehicle = .electric
            scene.wear(look)
            scene.studioRear = false
            try save(scene.preview(780,900),"finish-\(index)")
            scene.studioRear = true
            try save(scene.preview(780,900),"rear-\(index)")
        }
        for (name,w,h) in [("studio",1000,700),("compact",568,320),("tablet",1194,834)] {
            let screen = DriverStudio(store:ClubStore(),reviewCourse:c).frame(width:CGFloat(w),height:CGFloat(h))
            try save(ImageRenderer(content:screen).cgImage!,name)
        }
        for part in 1...3 {
            let club = ClubStore()
            club.saved = DriverLook(body:.blue,wrap:.chequer,decal:.graffiti,glow:.pink)
            let screen = DriverStudio(store:club,reviewCourse:c,reviewPart:part).frame(width:1000,height:700)
            try save(ImageRenderer(content:screen).cgImage!,"shop-\(part)")
        }
        let s = Session.mainMenu(storage:nil,features:.shipping)
        s.identity = DriverLook(name:"Jo",number:58)
        let screen = Dashboard(session:s,preview:true).frame(width:1000,height:700).preferredColorScheme(.dark)
        let renderer = ImageRenderer(content:screen)
        try save(renderer.cgImage!,"home")
    }
}
