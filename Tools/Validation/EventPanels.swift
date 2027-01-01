import SwiftUI
import RacingCore
@testable import Apex

/// Static host captures of shared panel content, independent of native scrolling.
@main struct EventPanels {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        var race = RaceMeeting.make(.custom,rules:.init(qualifier:.three,second:.pair,finale:.double,scoring:.wins),opponents:7)
        let setup = race
        precondition(race.recordQualifying(round:0,best:[1:30,3:31,2:32,5:33,27:30.1,4:31,6:34]))
        let grid = race.report!
        precondition(race.record(round:1,finishers:[27,1,2,3,4,5,6]))
        let heat = race.report!
        precondition(race.record(round:2,finishers:[1,2,27,3,4,5,6,7]))
        precondition(race.record(round:3,finishers:[27,1,2,3,4,5,6,7]))
        let names = ["","Sam","Alex","Ari","Morgan","Riley","Blake","Ellis"]
        for (width,size) in [(276,16),(420,17),(860,29)] {
            @MainActor func capture<V: View>(_ name:String,_ content:V) throws {
                let view = content.frame(width:CGFloat(width)).padding(12)
                    .background(Color.paddockGreen).environment(\.colorScheme,.dark)
                let renderer = ImageRenderer(content:view)
                renderer.scale = 2
                let image = renderer.cgImage!
                let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
                try data.write(to:root.appendingPathComponent("\(name)-\(width).png"))
            }
            try capture("order",EventSchedule(meeting:setup,format:.minutes(5),size:CGFloat(width == 276 ? 12 : size)))
            for (name,report) in [("grid",grid),("heat",heat),("winner",race.report!)] {
                try capture(name,EventTable(report:report,size:CGFloat(size)) { $0 == 27 ? "You" : names[$0] })
            }
        }
    }
}
