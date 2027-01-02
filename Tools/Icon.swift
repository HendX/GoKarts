import AppKit

func chunk(_ key: String, _ bytes: Data) -> Data {
    var size = UInt32(bytes.count+8).bigEndian
    return Data(key.utf8) + withUnsafeBytes(of:&size) { Data($0) } + bytes
}

let artwork = NSImage(contentsOfFile:"Mobile/Resources/Assets.xcassets/AppIcon.appiconset/Icon.png")!
var icons = Data()
let keys = [["icp4","ic11"],["icp5","ic12"],["ic07","ic13"],["ic08","ic14"],["ic09","ic10"]]
for (i,points) in [16,32,128,256,512].enumerated() {
    for scale in [1,2] {
        let n = points*scale
        let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,
            hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:image)
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
        let rect = CGRect(x:85,y:85,width:854,height:854)
        let tile = NSBezierPath(roundedRect:rect,xRadius:190,yRadius:190)
        tile.addClip()
        artwork.draw(in:rect)
        icons += chunk(keys[i][scale-1],image.representation(using:.png,properties:[:])!)
    }
}
try chunk("icns",icons).write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
