@testable import Apex
import SwiftUI
import AppKit

// Author transparent components with the production Mac design system.
// The target runtime only reads the RGBA atlas and glyph advances.
@MainActor func bakeInterface(_ url: URL) throws {
    var bytes = MenuAtlas.signature
    func number(_ n: Int) { withUnsafeBytes(of:UInt32(n).littleEndian) { bytes.append(contentsOf:$0) } }
    func sprite(_ id: Int, _ image: CGImage, advance: Int = 0) {
        let w = image.width, h = image.height
        number(id); number(w); number(h); number(advance)
        let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                            space:CGColorSpace(name:CGColorSpace.sRGB)!,
                            bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        bytes.append(ctx.data!.assumingMemoryBound(to:UInt8.self),count:w*h*4)
    }
    let logo = NSImage(contentsOfFile:"Sources/Apex/Brand/Wordmark.png")!
    sprite(1,logo.cgImage(forProposedRect:nil,context:nil,hints:nil)!)
    for i in 0...1 {
        let tile = Color.clear.frame(width:i == 0 ? 434:450,height:66).raceTile(focused:i == 1,checks:75)
        sprite(2+i,ImageRenderer(content:tile).cgImage!)
    }
    sprite(4,ImageRenderer(content:CircuitLivery().frame(width:1280,height:720)).cgImage!)
    // Preserve the native selection stripe and focus treatment without
    // baking device glyphs, translated labels or a complete screen.
    for count in MenuAtlas.choices {
        for state in 0..<MenuAtlas.variants {
            let focused = state == 2, selected = state != 0
            let tile = Color.clear.frame(width:CGFloat(MenuAtlas.optionWidth(count)),height:CGFloat(MenuAtlas.height))
                .raceTile(focused:focused,selected:selected).padding(.bottom,4)
            sprite(MenuAtlas.tile(count,selected:selected,focused:focused),ImageRenderer(content:tile).cgImage!)
        }
    }
    for i in 32...126 {
        let label = Text(verbatim:String(UnicodeScalar(i)!)).font(.raceTiming(40,weight:.black)).foregroundStyle(.white)
        let glyph = ImageRenderer(content:label.fixedSize().padding(.horizontal,10)).cgImage!
        sprite(i,glyph,advance:glyph.width-20)
    }
    try bytes.write(to:url,options:.atomic)
}
