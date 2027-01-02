// Fixed consumer states. Mobile and remote layouts run as host projections.
// Preload the circuit and freeze its orientation to compare across runs.
import SwiftUI
import RacingCore
@testable import Apex

@main struct BrowserReview {
    @MainActor static func main() throws {
        let dir = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let desktop = Session.mainMenu(storage:nil,features:.shipping)
        desktop.nav.showPadHints = true
        desktop.chooseMode(.trial)
        let first = EventTrack.kart(.hindmarsh)
        let alternate = EventTrack.world(.moorePark).siteName
        var browser = OfflineCircuits.menu(first)
        for state in ["tracks","layout","filterfocus","filtered","returned","elevation"] {
            switch state {
            case "tracks": break
            case "layout":
                browser.send(.preview(alternate))
                browser.send(.move(0,-1))
                browser.send(.move(1,0))
                precondition(browser.choosingLayout && browser.layout == browser.layouts[1])
            case "filterfocus":
                browser.send(.move(0,-1))
                precondition(browser.filter == nil && browser.choosingLayout)
            case "elevation": browser.send(.preview(EventTrack.deck(.driftCity).siteName))
            case "filtered":
                browser.send(.move(0,1))
                precondition(browser.choices.isEmpty && browser.layout == browser.layouts[1])
            default:
                guard case .select(let id) = browser.send(.confirm) else { fatalError("No selection") }
                browser.restore(layout:id)
                precondition(browser.choices.isEmpty && browser.layout == id)
            }
            let site = OfflineCircuits.library.first { $0.name == browser.layout }!
            desktop.pickTrack(site)
            let circuit = site.circuit(reverse:false,terrain:nil)
            print(state,site.name,browser.visible.count)
            for (name,w,h) in [("compact",568,320),("phone",844,390),("large",932,430),
                               ("tablet",1194,834),("handheld",1280,800),("tele",1920,1080),
                               ("uhd",3840,2160),("small",1000,700),("mac",1920,1080),("wide",3440,1440)] {
                let mac = ["mac","small","wide"].contains(name)
                if mac && state != "elevation" && state != "tracks" && state != "layout" { continue }
                try autoreleasepool {
                    let touch = !["tele","uhd","handheld"].contains(name)
                    let inset: CGFloat = touch ? (h < 490 ? 10 : 30) : 36
                    let scene = Group {
                        if mac {
                            Dashboard(session:desktop,preview:true)
                        } else {
                            ZStack {
                                Color.base
                                CircuitLivery(lowStripes:true)
                                let picker = VenueScreen(menu:browser,mode:"Time Trial",inset:inset,safe:EdgeInsets(),
                                                         direct:touch,previewCircuit:circuit,send:{ _ in })
                                    .foregroundStyle(Color.racingCream)
                                if touch {
                                    picker.frame(height:MenuViewport(size:CGSize(width:w,height:h)).browserHeight)
                                } else {
                                    MenuForeground { picker }
                                }
                            }
                        }
                    }.frame(width:CGFloat(w),height:CGFloat(h)).environment(\.colorScheme,.dark)
                    let renderer = ImageRenderer(content:scene)
                    renderer.scale = name == "phone" ? 2 : 1
                    guard let cg = renderer.cgImage, cg.width == Int(CGFloat(w)*renderer.scale),
                          cg.height == Int(CGFloat(h)*renderer.scale),
                          let data = NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
                    else { fatalError("Invalid browser capture") }
                    try data.write(to:dir.appendingPathComponent(name+"-"+state+".png"))
                }
            }
        }
    }
}
