import AppKit

func chunk(_ key: String, _ bytes: Data) -> Data {
    var size = UInt32(bytes.count+8).bigEndian
    return Data(key.utf8) + withUnsafeBytes(of:&size) { Data($0) } + bytes
}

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
        NSGradient(starting:NSColor(srgbRed:0.18,green:0.21,blue:0.27,alpha:1),
                   ending:NSColor(srgbRed:0.033,green:0.04,blue:0.06,alpha:1))!.draw(in:tile,angle:-77)
        for i in 0..<3 {
            let x = CGFloat(171+i*176)
            ctx.move(to:CGPoint(x:x,y:280))
            ctx.addLine(to:CGPoint(x:x+135,y:280))
            ctx.addLine(to:CGPoint(x:x+332,y:744))
            ctx.addLine(to:CGPoint(x:x+197,y:744))
            ctx.closePath()
            ctx.setFillColor(red:0.755,green:1,blue:0.21,alpha:i == 0 ? 0.45 : 1)
            ctx.fillPath()
        }
        icons += chunk(keys[i][scale-1],image.representation(using:.png,properties:[:])!)
    }
}
try chunk("icns",icons).write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
