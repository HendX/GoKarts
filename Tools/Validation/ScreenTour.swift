// Run from the repository root with swift Tools/Validation/ScreenTour.swift OUTPUT.pdf
// Embed the reviewed JPEGs directly. Never stretch a phone layout to a TV aspect ratio.
import Foundation
import CoreGraphics
import CoreText
import ImageIO

let root = URL(fileURLWithPath:"Validation/ScreenTour", isDirectory:true)
let manifest = try String(contentsOf:root.appendingPathComponent("screens.js"), encoding:.utf8)
let rows = try JSONSerialization.jsonObject(with:Data(manifest.dropFirst("const screens = ".count).utf8)) as! [[Any]]
let profiles = [("mac","Mac · HD"),("small","Mac · window"),("port","Windows · host adapter"),
                ("phone","iPhone · layout"),("tablet","iPad · layout"),("tele","Apple TV · layout")]
var bounds = CGRect(x:0,y:0,width:1680,height:940)
let pdf = CGContext(URL(fileURLWithPath:CommandLine.arguments[1]) as CFURL, mediaBox:&bounds,nil)!
func color(_ rgb:Int) -> CGColor {
    CGColor(red:CGFloat(rgb >> 16)/255,green:CGFloat((rgb >> 8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
}
func label(_ title:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat = 20,_ tint:Int = 0xfff2d9,_ face:String = "Helvetica-Bold") {
    let attr = [kCTFontAttributeName:CTFontCreateWithName(face as CFString,size,nil),
                kCTForegroundColorAttributeName:color(tint)] as CFDictionary
    let line = CTLineCreateWithAttributedString(CFAttributedStringCreate(nil,title as CFString,attr))
    precondition(CTLineGetTypographicBounds(line,nil,nil,nil)+x < bounds.width)
    pdf.textPosition = CGPoint(x:x,y:y)
    CTLineDraw(line,pdf)
}
var seen = Set<String>()
for (i,row) in rows.enumerated() {
    let captures = row[3] as! [String], key = row[1] as! String
    precondition(!captures.isEmpty)
    pdf.beginPDFPage(nil)
    pdf.setFillColor(color(0x081613))
    pdf.fill(bounds)
    label("EMU KARTS     /     SCREEN TOUR     /     1.0 (176)",42,894,20,0x5edfc8,"Helvetica-BoldOblique")
    label((row[0] as! String).uppercased()+"     /     "+(row[2] as! String).uppercased(),42,841,38,0xfff2d9,"Helvetica-BoldOblique")
    label(String(format:"%02d  /  %02d",i+1,rows.count),1510,848,25)
    for (j,(profile,title)) in profiles.enumerated() {
        let x = CGFloat(42+540*(j%3)), y = CGFloat(476-372*(j/3))
        let area = CGRect(x:x,y:y,width:516,height:300)
        pdf.setFillColor(color(0x020a09))
        pdf.fill(area)
        label(title,x,y+314,20,captures.contains(profile) ? 0xfff2d9 : 0x81968f)
        guard captures.contains(profile) else {
            label("No capture",x+198,y+145,19,0x81968f)
            continue
        }
        let file = profile+"-"+key+".jpg"
        precondition(seen.insert(file).inserted)
        let src = CGImageSourceCreateWithURL(root.appendingPathComponent("shots/"+file) as CFURL,nil)!
        let image = CGImageSourceCreateImageAtIndex(src,0,nil)!
        let scale = min(area.width/CGFloat(image.width),area.height/CGFloat(image.height))
        let w = scale*CGFloat(image.width), h = scale*CGFloat(image.height)
        pdf.draw(image,in:CGRect(x:area.midX-w/2,y:area.midY-h/2,width:w,height:h))
    }
    label("OFFSCREEN REVIEW    /    All views generated on macOS. Mobile and TV layouts are projections. Windows uses a Mac test adapter.",42,58,19,0x5edfc8)
    let note: String
    switch key {
    case "porthold","portmerge","portreturn","gridhold","gridmerge","gridreturn","monartohold","monartomerge","monartoreturn": note = "Software fixture. Upstream and cleared opponent positions are staged separately. Return uses a scripted approach."
    case "pitcount": note = "Qualifying returns. Scripted Mac and portable runs. Staged count in phone, tablet and TV projections."
    case let key where key.hasPrefix("radar"): note = "Hindmarsh software preview. Fixed traffic or Ice underglow. Hardware appearance remains unverified."
    case "pitreturned","missed": note = "Mac EventTable at 1000 × 700. Same best lap. Check grid position after return or penalty."
    case "focuspause","focusfirstrule","focusrulesreturn": note = "Requested focus shown in a Mac layout projection. Native TV focus and remote input require separate testing."
    case "handoff","tinyhandoff": note = "Host callbacks. Tap plus from three laps, then controller Right. Check five laps with Length focused."
    case "binding","visor","plate": note = "Apple shows Reef. Portable shows an edited mixed kit. Compare available controls and the selected surface."
    case "editpreview","editcancel": note = "Portable Quick Race. Move from Hindmarsh to Port Melbourne, wait for the scene and cancel. Check Circuit focus and restored map."
    case "pre169layout": note = "Earlier portable picker. The map showed Infield before the 3D scene could follow the highlighted layout."
    case "oldbounds","newbounds": note = "Host views at 568 x 320 and 3840 x 2160 logical points. Previous portable selector at 960 x 540. See Alternate layout for current."

    case "tracks","layout": note = "Hindmarsh or Moore Park Infield. Apple Time Trial and portable Quick Race. Compare layout, selection and focus separately."
    case "filterfocus","filtered","returned": note = "Host replay. Follow State focus, NSW and return to the Infield card. No physical input."
    case let id where id.hasPrefix("seat"): note = "Hindmarsh seat profile, 163 and 164. Software preview with unchanged venue trim."
    case let id where id.hasPrefix("fleet"): note = "Matched Hindmarsh software views, 162 and 163. Reef uses a player kit. Other pairs use venue trim."
    case "oldfork","fork": note = "Hindmarsh, two metres before the last apex. Compare 161 and 162 at the same station. Mac software preview."
    case "six","seven": note = "Hindmarsh chicane. Unchanged racing line. These Mac software previews do not measure barrier clearance at the real venue."
    case "oldsettings","oldcontrols","oldresults","oldheat": note = "Build 158 reference. Compare the corresponding current page for changes in screen hierarchy."
    case "prevclassified","prevheat","prevpoints","prevgarage": note = "Build 159 reference. Compare finish actions and Garage exits with the current route."
    case "loading","emptyload": note = "Preloaded and empty maps in a fixed SwiftUI projection. Compare the Cancel position. No load duration measured."
    case "failure","longerror": note = "Staged interruption. Check message wrapping and the Main Menu action."
    case "classifying": note = "Staged Heat 2. Results remain pending and no exit is offered."
    case "timed": note = "Five-minute Quick Race. Check the shared finish rule and the length controls across all six profiles."
    case "pre165race": note = "Prior setup. Mobile host maps were still loading. Compare the TV format and length controls."
    case "returnsetup": note = "After a timed finish, Race setup returns to Hindmarsh with the one-minute duration retained."
    case "discard": note = "Unsaved changes starts on Keep editing. Compare explicit Discard on Apple with Back on the portable adapter."
    case "wasgarage","wasdiscard","wasclassified": note = "Playtest 160 reference. Compare with Garage, Unsaved changes and Classification."
    case "lap": note = "Apple uses lap one of a three-lap finish. Portable uses a separate timed run. Check sector flags and the clean best."
    case "kart","secondary","accent","helmetpaint","stripe","suitpaint","trim","gloves": note = "Same colour region in different kits. Portable shows starter colours only. Apple retains additional equipment choices."
    case "classified": note = "Race again, Race setup and Main Menu now appear in the same order. The selected lap now includes all three sectors."
    case "unlocks": note = "Isolated Apple scroll content. Store offline. No transaction performed."
    case "racehud","hud": note = "Grey backgrounds isolate mobile overlays. Camera and simulation state differ."
    case "pause","racepause": note = "Settings follows Resume on both paths. The portable trial shows one completed lap. Apple projections use a two-lap drive trace."
    case "prior": note = "Before the fix, Restart occupied the second row on the portable path. Compare the next page."
    case "picker","tuning","ghosts": note = "Direct page fixture. Shipping reachability unverified."
    case "results","qualifying","heat","second","final": note = "Mobile and TV use scripted Apple results. Windows uses an independent session. Compare hierarchy and available actions."
    default: note = "Blank cells indicate evidence gaps. Selected content may differ. Native focus, scrolling, safe areas and performance remain unverified."
    }
    label(note,42,27,18,0xbad1c9,"Helvetica")
    pdf.endPDFPage()
}
pdf.closePDF()
let files = try FileManager.default.contentsOfDirectory(atPath:root.appendingPathComponent("shots").path)
precondition(seen == Set(files.filter { $0.hasSuffix(".jpg") }))
let check = CGPDFDocument(URL(fileURLWithPath:CommandLine.arguments[1]) as CFURL)!
precondition(check.numberOfPages == rows.count)
print("Verified",rows.count,"pages and",seen.count,"captures")
