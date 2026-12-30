// Build tvOS layered icons and shelf compositions from the shared game artwork.
// Run via Mobile/generate.sh before opening the generated Xcode project.
import AppKit

let root = URL(fileURLWithPath:".build/TVAssets.xcassets")
let brand = root.appendingPathComponent("Console.brandassets")
let mark = NSImage(contentsOfFile:"Sources/Apex/Brand/Wordmark.png")!
let emu = NSImage(contentsOfFile:"Sources/Apex/Brand/Emu.png")!
func catalog(_ dir:URL,_ payload:[String:Any] = [:]) throws {
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    var data = payload
    data["info"] = ["version":1,"author":"xcode"]
    try JSONSerialization.data(withJSONObject:data,options:[.prettyPrinted,.sortedKeys])
        .write(to:dir.appendingPathComponent("Contents.json"))
}
func render(_ dir:URL,_ width:Int,_ height:Int,_ layer:String, retina:Bool) throws {
    var images = [[String:String]]()
    for scale in 1...(retina ? 2 : 1) {
        let w = CGFloat(width*scale), h = CGFloat(height*scale)
        let opaque = layer == "Base" || layer == "Shelf"
        let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(w),pixelsHigh:Int(h),bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:image)
        let context = NSGraphicsContext.current!.cgContext
        context.clear(CGRect(x:0,y:0,width:w,height:h))
        let green = NSColor(deviceRed:0.02,green:0.28,blue:0.14,alpha:1)
        if opaque {
            green.setFill()
            context.fill(CGRect(x:0,y:0,width:w,height:h))
            let size = h*0.93
            emu.draw(in:CGRect(x:w/2-h*(layer=="Shelf" ? 1.18 : 0.77),y:(h-size)/2,width:size,height:size))
        }
        if layer=="Stripe" || layer=="Shelf" {
            for (i,colour) in [NSColor.systemOrange,NSColor.white,NSColor.systemTeal].enumerated() {
                colour.setFill()
                let y = h*(0.13-0.045*CGFloat(i))
                context.move(to:CGPoint(x:0,y:y))
                context.addLine(to:CGPoint(x:w,y:y-h*0.04))
                context.addLine(to:CGPoint(x:w,y:y-h*0.067))
                context.addLine(to:CGPoint(x:0,y:y-h*0.027))
                context.fillPath()
            }
        }
        if layer=="Title" || layer=="Shelf" {
            let size = h*(layer=="Shelf" ? 1.32 : 0.72)
            let x = w/2+h*(layer=="Shelf" ? -0.20 : 0.01)
            mark.draw(in:CGRect(x:x,y:h*0.5-size*0.27,width:size,height:size*0.54))
        }
        let name = "art-\(scale)x.png"
        try image.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(name))
        images.append(["idiom":"tv","scale":"\(scale)x","filename":name])
    }
    try catalog(dir,["images":images])
}
try catalog(root)
var assets = [[String:String]]()
for (name,w,h,role) in [("Icon",400,240,"primary-app-icon"),("Store",1280,768,"primary-app-icon"),
                        ("Shelf",1920,720,"top-shelf-image"),("Wide",2320,720,"top-shelf-image-wide")] {
    let stack = role=="primary-app-icon"
    let path = name+(stack ? ".imagestack" : ".imageset")
    let folder = brand.appendingPathComponent(path)
    assets.append(["filename":path,"size":"\(w)x\(h)","idiom":"tv","role":role])
    try catalog(folder)
    if stack {
        let layers = ["Title","Stripe","Base"]
        try catalog(folder,["layers":layers.map { ["filename":$0+".imagestacklayer"] }])
        for layer in layers {
            let child = folder.appendingPathComponent(layer+".imagestacklayer")
            try catalog(child)
            let art = child.appendingPathComponent("Content.imageset")
            try catalog(art)
            try render(art,w,h,layer,retina:w==400)
        }
    } else { try render(folder,w,h,"Shelf",retina:true) }
}
try catalog(brand,["assets":assets])
