// Mac host projection of the production SwiftUI views. No GPU, device or input simulation.
import SwiftUI
import RacingCore
@testable import Apex

@main struct StageReview {
    @MainActor static func main() throws {
        let output = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let track = EventTrack.kart(.hindmarsh)
        let circuit = track.circuit(reverse:false,terrain:nil)
        let stages: [(String,SessionStage)] = [
            ("emptyload",.loading),("loading",.loading),
            ("failure",.interrupted("Unable to load circuit")),
            ("longerror",.interrupted("Unable to save this result. Your previous checkpoint is unchanged.")),
            ("classifying",.classifying("Heat 2"))
        ]
        for (name,w,h) in [("compact",568,320),("phone",844,390),("large",932,430),
                           ("tablet",1194,834),("handheld",1280,800),("small",1000,700),
                           ("mac",1920,1080),("tele",1920,1080),("uhd",3840,2160),("wide",3440,1440)] {
            let size = CGSize(width:w,height:h)
            let m = SessionStageLayout(size)
            precondition(m.action >= 44 && m.column+2*m.inset <= size.width)
            precondition(!m.showsMap || m.column+3*m.inset+170 <= size.width)
            precondition(m.logo+m.heading*1.4+m.body*2+5*m.gap+m.action+m.inset+m.footer <= size.height)
            @MainActor func capture(_ key:String,_ view:some View) throws {
                try autoreleasepool {
                    let frame = view.frame(width:size.width,height:size.height)
                        .environment(\.colorScheme,.dark)
                    let renderer = ImageRenderer(content:frame)
                    renderer.scale = name == "phone" ? 2 : 1
                    guard let cg = renderer.cgImage, cg.width == Int(size.width*renderer.scale),
                          cg.height == Int(size.height*renderer.scale),
                          let data = NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
                    else { fatalError("Invalid frame: \(name)-\(key)") }
                    try data.write(to:output.appendingPathComponent("\(name)-\(key).png"))
                }
            }
            try capture("title",FinishTitle(time:3.2))
            for (key,stage) in stages {
                try capture(key,ZStack {
                    Color.base
                    CircuitLivery()
                    SessionStageView(stage:stage,track:track,circuit:["loading","classifying"].contains(key) ? circuit : nil,exit:{},preview:true)
                })
            }
            print(name,w,h,m.action,m.showsMap)
        }
    }
}
