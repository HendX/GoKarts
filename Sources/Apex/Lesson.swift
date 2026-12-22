import SwiftUI
import RacingCore

struct Lesson: View {
    let s: Session
    var body: some View {
        let c = s.corner, a = CornerStudy(s.course.lap,c), b = CornerStudy(s.course.reference,c)
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Caption("Corner study")
                Spacer()
                Text("\(c.code)   \(c.name)   ·   \(c.direction)").bold()
            }
            Grid(alignment:.leading,horizontalSpacing:24,verticalSpacing:10) {
                GridRow {
                    Text("Demo inputs").foregroundStyle(Color.muted)
                    Text(s.vehicle.rawValue).foregroundStyle(Color.acid)
                    Text(s.other.rawValue).foregroundStyle(Color.ice)
                }.bold()
                row("First brake",a,b) { item in
                    item.brakingDistance.map { "\(Int($0.rounded())) m before" } ?? "No braking"
                }
                row("Speed at first brake",a,b) { item in
                    item.approachSpeed.map { "\($0) km/h" } ?? "—"
                }
                row("Closest to inside edge",a,b) { item in
                    let offset = Int(item.apexOffset.rounded())
                    return offset == 0 ? "At centre" : "\(abs(offset)) m " + (offset < 0 ? "before" : "after")
                }
                row("Exit speed",a,b) { "\($0.exitSpeed) km/h" }
            }.monospacedDigit()
            Text("Distances refer to the middle of the bend, marked by the grey band on the chart. In linked turns, one input can serve both corners.")
                .font(.callout).foregroundStyle(Color.muted)
            Divider()
            if !s.track.isReversed && s.track.venue == .hindmarsh {
                Link("P1 corner guide ↗",destination:Hindmarsh.guideURL)
                Text(Hindmarsh.cue(c))
            } else if s.vehicle == .formula || s.other == .formula {
                Text("This Formula example delays the apex to open the exit. It can brake harder, but a faster approach can still move the braking point further back. Watch how pressure falls as speed drops.")
            } else {
                Text(s.other.lesson)
            }
            Text(s.vehicle == .formula ? s.other.lesson : s.vehicle.lesson)
            Text("These are illustrative lines on the same layout. Real braking points depend on the kart, surface and conditions.")
                .foregroundStyle(Color.muted).font(.callout)
            if !s.driving {
                Button("Replay in slow motion") {
                    s.camera = .high
                    s.channel = .brake
                    s.compare = true
                    s.guide = true
                    s.rate = 0.5
                    s.repeatCorner = c
                    s.jump(c)
                    s.playing = true
                    s.studying = false
                }.buttonStyle(.borderedProminent).tint(Color.acid).foregroundStyle(Color.base)
            }
        }.padding(22).frame(width:470).fixedSize(horizontal:false,vertical:true)
            .preferredColorScheme(.dark)
    }
    func row(_ title: String,_ a: CornerStudy,_ b: CornerStudy,_ format: (CornerStudy)->String) -> some View {
        GridRow { Text(title); Text(format(a)); Text(format(b)) }
    }
}
